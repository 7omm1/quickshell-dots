#!/usr/bin/env python3
"""Alinea la letra de una canción con el audio real usando WhisperX.

Se ejecuta desde el sidebar de Quickshell con el Python del perfil
~/.local/share/quickshell-lyrics/profile (whisperx + yt-dlp + ffmpeg).

Entrada:
  --title / --artist / --duration
  --url        URL de YouTube (o file://) de donde sacar el audio
  --audio      archivo local (alternativa a --url)
  --lyrics     archivo LRC/texto plano (si no se pasa, se busca en LRCLIB)
  --model      modelo de faster-whisper (small por defecto)
  --force      ignora la caché

Salida: JSON por stdout con líneas y tiempos por palabra:
  {"ok":true,"language":"es","anchors":12,
   "lines":[{"time":12.4,"text":"...","words":[{"offset":0,"time":12.4}]}]}
Los mensajes de progreso van por stderr con el prefijo "STATUS:".
"""

import argparse
from lyrics_sync import adapt, anchors_for, capture
import signal
import shutil
import statistics
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import unicodedata
import urllib.parse
import urllib.request

# Un SIGFPE nativo de torch/ctranslate2 imprime el stack en vez de morir mudo.
try:
    import faulthandler
    faulthandler.enable()
except Exception:
    pass

CACHE_DIR = os.path.expanduser("~/.cache/quickshell-lyrics")
os.makedirs(CACHE_DIR, exist_ok=True)
os.environ.setdefault("HF_HOME", os.path.join(CACHE_DIR, "hf"))
os.environ.setdefault("TORCH_HOME", os.path.join(CACHE_DIR, "torch"))
os.environ.setdefault("XDG_CACHE_HOME", os.path.join(CACHE_DIR, "xdg"))
os.environ.setdefault("NLTK_DATA", os.path.join(CACHE_DIR, "nltk_data"))
# WhisperX usa punkt_tab de NLTK; el proxy del sistema necesita este opt-in
# para la descarga puntual del recurso (queda cacheado en CACHE_DIR).
os.environ.setdefault("NLTK_ALLOW_PROXIED_URLOPEN", "1")
# El perfil de nix pone ffmpeg/yt-dlp en el mismo bin que este Python.
PROFILE_BIN = os.path.dirname(os.path.abspath(sys.executable))
os.environ["PATH"] = PROFILE_BIN + os.pathsep + os.environ.get("PATH", "")
os.environ.setdefault("OMP_NUM_THREADS", str(max(2, (os.cpu_count() or 4) - 2)))


def log(msg):
    print("STATUS:" + msg, file=sys.stderr, flush=True)


def fail(msg):
    print("ERROR:" + msg, file=sys.stderr, flush=True)
    sys.exit(1)


def http_json(url, timeout=20):
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "quickshell-lyrics-align/1.0 (local)"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.load(resp)


def norm_token(s):
    s = s.replace("’", "'")
    s = unicodedata.normalize("NFD", s.lower())
    s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    s = re.sub(r"[^\w']+", "", s, flags=re.UNICODE)
    return s


def lrc_ts_to_sec(m):
    return (int(m.group(1)) or 0) * 60 + (int(m.group(2)) or 0) + (
        float("0." + m.group(3)) if m.group(3) else 0.0
    )


def parse_lrc(text):
    lines = []
    offset = 0.0
    om = re.search(r"\[offset:\s*([+-]?\d+)\s*\]", text, re.I)
    if om:
        offset = int(om.group(1)) / 1000.0

    time_re = re.compile(r"\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]")
    word_re = re.compile(r"<(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?>")
    for raw in text.splitlines():
        times = [lrc_ts_to_sec(m) + offset for m in time_re.finditer(raw)]
        if not times:
            continue
        body = time_re.sub("", raw)
        # Conserva los tiempos por palabra del LRC enriquecido.
        clean = ""
        stamps = []
        last = 0
        for wm in word_re.finditer(body):
            clean += body[last:wm.start()]
            stamps.append((len(clean), lrc_ts_to_sec(wm) + offset))
            last = wm.end()
        clean += body[last:]
        lead = len(clean) - len(clean.lstrip())
        txt = clean.strip()
        if not txt:
            continue
        if txt[0] in "℗©":
            continue
        if re.match(r"^(lyrics|composed|produced|arranged|written|mixed|mastered|recorded|performed|vocals|music|words|op|sp)\s*(by)?\s*[:：]", txt, re.I):
            continue
        if re.match(r"^(作词|作曲|编曲|制作人|混音|母带|和声|录音|监制|出品|发行)\s*[:：]", txt):
            continue
        for t in times:
            entry = {"time": t, "text": txt}
            if len(stamps) > 1:
                entry["words"] = [
                    {"offset": max(0, off - lead), "time": wt} for off, wt in stamps
                ]
            lines.append(entry)
    lines.sort(key=lambda x: x["time"])
    return lines


def fetch_lyrics(title, artist, duration):
    """Devuelve (lineas, fuente). Busca en LRCLIB."""
    base = "https://lrclib.net/api"
    if title and artist and duration > 30:
        try:
            d = http_json(
                base + "/get?artist_name=" + urllib.parse.quote(artist)
                + "&track_name=" + urllib.parse.quote(title)
                + "&album_name=&duration=" + str(int(duration))
            )
            if d.get("syncedLyrics"):
                return parse_lrc(d["syncedLyrics"]), "lrclib"
            if d.get("plainLyrics"):
                return plain_lines(d["plainLyrics"], duration), "lrclib-plain"
        except Exception:
            pass
    for q in (
        base + "/search?track_name=" + urllib.parse.quote(title)
        + "&artist_name=" + urllib.parse.quote(artist),
        base + "/search?q=" + urllib.parse.quote((title + " " + artist).strip()),
    ):
        try:
            data = http_json(q)
        except Exception:
            continue
        if not isinstance(data, list):
            data = [data]
        cands = [x for x in data if x.get("syncedLyrics")]
        if cands:
            best = min(
                cands,
                key=lambda x: abs((x.get("duration") or 0) - duration) if duration else 0,
            )
            return parse_lrc(best["syncedLyrics"]), "lrclib"
        for x in data:
            if x.get("plainLyrics"):
                return plain_lines(x["plainLyrics"], duration), "lrclib-plain"
    return [], ""


def media_duration(path):
    """Duración real del audio en segundos (0 si no se puede leer)."""
    ffprobe = shutil.which("ffprobe") or "ffprobe"
    try:
        out = subprocess.run(
            [ffprobe, "-v", "error", "-show_entries", "format=duration",
             "-of", "default=nw=1:nk=1", path],
            check=True, capture_output=True, text=True,
        ).stdout
        return float(out.strip())
    except Exception:
        return 0.0


def lyrics_span_ok(lines, audio_duration):
    """Descarta letras que no pueden corresponder al audio: un LRC de otra
    versión o generado con una duración errónea termina en los primeros
    segundos y hace que el karaoke salte al final."""
    if audio_duration <= 0 or not lines:
        return True
    last = max(float(l["time"]) for l in lines)
    first = min(float(l["time"]) for l in lines)
    if audio_duration > 60:
        if last < audio_duration * 0.20:
            return False
        if first > audio_duration * 0.85:
            return False
    return True


def lyric_coverage(lines, trans_words):
    """Proporción de palabras únicas de la letra que aparecen en la
    transcripción. Sirve para detectar letras de otra canción."""
    lyr = [norm_token(w) for line in lines for w in line["text"].split()]
    lyr = set(w for w in lyr if w)
    if not lyr or len(trans_words) < 20:
        return 1.0
    heard = set(w["token"] for w in trans_words)
    return sum(1 for w in lyr if w in heard) / len(lyr)


def plain_lines(text, duration):
    raw = [l.strip() for l in (text or "").splitlines()]
    lines = [l for l in raw if l and not re.match(r"^\[.*\]$", l)]
    if not lines:
        return []
    total = duration if duration > 0 else len(lines) * 3.2
    # Una duración absurda para el número de versos (p. ej. milisegundos
    # tomados como segundos) comprimiría toda la letra en unos segundos.
    if total < len(lines) * 0.9:
        total = len(lines) * 3.2
    # Los videos de YouTube suelen tener intro/outro; un arranque fijo de 4 s
    # adelantaba toda la letra plana. Se estima un margen más realista.
    start = min(20.0, max(5.0, total * 0.06))
    outro = min(20.0, max(5.0, total * 0.05))
    usable = max(1.0, total - start - outro)
    weights = [max(8, len(l)) for l in lines]
    acc = 0.0
    out = []
    for line, w in zip(lines, weights):
        out.append({"time": start + usable * acc / sum(weights), "text": line})
        acc += w
    return out


def prepare_audio(url, audio, tmpdir):
    if audio:
        src = audio[7:] if audio.startswith("file://") else audio
        return src
    if not url:
        fail("No hay URL de audio para esta pista.")
    if "open.spotify.com" in url or url.startswith("spotify:"):
        fail("Spotify no permite descargar el audio. Usa YouTube o un archivo local.")
    if url.startswith("file://"):
        return urllib.parse.unquote(url[7:])
    if not re.match(r"^https?://", url):
        return url

    log("Descargando audio…")
    ytdlp = os.path.join(PROFILE_BIN, "yt-dlp")
    ffmpeg = shutil.which("ffmpeg") or "ffmpeg"
    outtmpl = os.path.join(tmpdir, "source.%(ext)s")
    cmd = [ytdlp, "--no-playlist", "--no-warnings", "-f", "bestaudio/best",
           "--ffmpeg-location", os.path.dirname(ffmpeg), "-o", outtmpl, url]
    try:
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL,
                       stderr=subprocess.PIPE)
    except subprocess.CalledProcessError as e:
        detail = (e.stderr or b"").decode("utf-8", "replace").strip().splitlines()
        fail("yt-dlp falló: " + (detail[-1] if detail else "sin detalle"))
    src = None
    for f in os.listdir(tmpdir):
        if f.startswith("source."):
            src = os.path.join(tmpdir, f)
            break
    if not src:
        fail("No se descargó el audio.")
    wav = os.path.join(tmpdir, "audio.wav")
    log("Convirtiendo audio…")
    try:
        subprocess.run([ffmpeg, "-y", "-i", src, "-vn", "-ar", "16000", "-ac", "1",
                        wav], check=True, stdout=subprocess.DEVNULL,
                       stderr=subprocess.PIPE)
    except subprocess.CalledProcessError:
        fail("ffmpeg no pudo convertir el audio.")
    return wav


def transcribe_words(audio_path, model_name, language=None):
    log("Transcribiendo para detectar el desfase…")
    from faster_whisper import WhisperModel
    model = WhisperModel(
        model_name,
        device="cpu",
        compute_type="int8",
        cpu_threads=max(2, (os.cpu_count() or 4) - 2),
        download_root=os.path.join(CACHE_DIR, "models"),
    )
    segments, info = model.transcribe(
        audio_path,
        language=language,
        beam_size=1,
        vad_filter=True,
        word_timestamps=True,
        condition_on_previous_text=False,
    )
    words = []
    for seg in segments:
        for w in (seg.words or []):
            tok = norm_token(w.word or "")
            if tok:
                words.append({"token": tok, "start": float(w.start), "end": float(w.end), "word": w.word})
    return (info.language or "en"), words


def transcript_lines(words):
    result, group = [], []
    for i, w in enumerate(words):
        group.append(w)
        if (len(group) >= 8 or i + 1 == len(words)
                or words[i + 1]["start"] - w["end"] > 0.7
                or w["word"].rstrip().endswith((".", "!", "?"))):
            text = " ".join(x["word"].strip() for x in group)
            result.append({"time": group[0]["start"], "end": w["end"],
                           "text": text, "words": char_offsets(text, group)})
            group = []
    return result


def char_offsets(text, words):
    low = text.lower().replace("’", "'")
    pos = 0
    out = []
    for w in words:
        raw = (w.get("word") or "").strip()
        if not raw:
            continue
        key = re.sub(r"^[^\w]+|[^\w]+$", "", raw, flags=re.UNICODE)
        key = key.replace("’", "'").lower()
        if not key:
            continue
        idx = low.find(key, pos)
        if idx < 0:
            idx = low.find(key)
        if idx < 0 and len(key) > 4:
            idx = low.find(key[:4], pos)
        if idx < 0:
            # Sin coincidencia exacta: reparte de forma proporcional.
            idx = min(len(text) - 1, pos) if text else 0
        idx = max(0, min(idx, max(0, len(text) - 1)))
        out.append({
            "offset": int(idx),
            "time": round(float(w["start"]), 3),
            "end": round(float(w.get("end") or w["start"]), 3),
        })
        pos = max(pos, idx + len(key))
    # offsets estrictamente crecientes (el relleno los recorre en orden)
    last = -1
    for o in out:
        if o["offset"] <= last:
            o["offset"] = min(max(0, len(text) - 1), last + 1)
        last = o["offset"]
    for o in out:
        o["offset"] = len(text[:o["offset"]].encode("utf-16-le")) // 2
    return out


def align_lines(audio_path, lines, language):
    import whisperx
    device = "cpu"
    log("Cargando modelo de alineación (la primera vez puede tardar)…")
    try:
        align_model, metadata = whisperx.load_align_model(
            language_code=language, device=device
        )
    except Exception as e:
        log("Idioma no soportado por el alineador (%s); se usan tiempos de línea." % language)
        return None
    segments = []
    for i, line in enumerate(lines):
        start = max(0.0, float(line["time"]))
        if i + 1 < len(lines):
            end = max(start + 0.4, float(lines[i + 1]["time"]) - 0.05)
        else:
            end = start + max(2.0, len(line["text"]) * 0.15)
        segments.append({"start": start, "end": end, "text": line["text"]})
    log("Alineando la letra con la voz…")
    try:
        result = whisperx.align(
            segments, align_model, metadata, audio_path, device,
            return_char_alignments=False,
        )
    except Exception as e:
        log("La alineación falló (%s); se usan tiempos de línea." % e)
        return None
    out = result.get("segments") or []
    if len(out) != len(segments):
        # Empareja por texto si el alineador descartó/partió segmentos.
        matched = []
        cursor = 0
        for seg in segments:
            found = None
            for j in range(cursor, len(out)):
                cand = out[j]
                if (cand.get("text") or "").strip() == seg["text"].strip():
                    cursor = j + 1
                    found = cand
                    break
            matched.append(found)
        out = matched
    return out


def stop_requested(signum, frame):
    # Let temporary recordings and child processes unwind on cancellation.
    raise SystemExit(128 + signum)


def main():
    signal.signal(signal.SIGTERM, stop_requested)
    ap = argparse.ArgumentParser()
    ap.add_argument("--title", default="")
    ap.add_argument("--artist", default="")
    ap.add_argument("--duration", type=float, default=0.0)
    ap.add_argument("--url", default="")
    ap.add_argument("--audio", default="")
    ap.add_argument("--lyrics", default="")
    ap.add_argument("--lrc-text", default="")
    ap.add_argument("--model", default="small")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--estimated", action="store_true")
    ap.add_argument("--transcribe-only", action="store_true")
    ap.add_argument("--out", default="")
    ap.add_argument("--capture", default="")
    ap.add_argument("--position", type=float, default=0)
    ap.add_argument("--generate", action="store_true")
    args = ap.parse_args()

    # Fase aislada: CTranslate2 (faster-whisper) y torch no conviven en el
    # mismo proceso; juntos provocan un SIGFPE nativo en esta build.
    if args.transcribe_only:
        if not args.audio:
            fail("Falta --audio en la fase de transcripción.")
        language, words = transcribe_words(args.audio, args.model)
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump({"language": language, "words": words}, f)
        return

    source_path = args.audio or urllib.parse.unquote(args.url.removeprefix("file://"))
    revision = str(os.stat(source_path).st_mtime_ns) if os.path.isfile(source_path) else ""
    local_text = ""
    if args.lyrics:
        with open(os.path.expanduser(args.lyrics), encoding="utf-8") as f:
            local_text = f.read()
    key_src = "|".join(["v7", revision, local_text, str(args.generate), args.title, args.artist, str(int(args.duration)),
                        args.url, args.audio, args.model, str(args.estimated), args.lrc_text])
    key = hashlib.sha1(key_src.encode("utf-8")).hexdigest()[:16]
    cache_path = os.path.join(CACHE_DIR, key + ".json")
    if os.path.exists(cache_path) and not args.force and not args.capture:
        log("Usando letra alineada en caché.")
        sys.stdout.write("__ALIGN_JSON__" + open(cache_path, encoding="utf-8").read())
        return

    if args.generate and args.capture:
        fail("La captura solo se usa para calibrar letras existentes.")
    if args.generate:
        lines, source = [], "transcript"
    elif args.lrc_text:
        lines = parse_lrc(args.lrc_text)
        source = "karaoke"
    elif args.lyrics:
        src = local_text
        lines = parse_lrc(src) or plain_lines(src, args.duration)
        source = "archivo"
    else:
        log("Buscando letra…")
        lines, source = fetch_lyrics(args.title, args.artist, args.duration)
    if not lines and not args.generate:
        fail("No se encontró letra para alinear.")
    log("Letra encontrada (%d líneas)." % len(lines))

    with tempfile.TemporaryDirectory(prefix="qs-lyrics-") as tmp:
        if args.capture:
            audio_path = os.path.join(tmp, "sample.wav")
            log("Escuchando la aplicación durante 18 s…")
            try:
                capture(args.capture, audio_path)
            except (OSError, ValueError, StopIteration, subprocess.SubprocessError) as exc:
                fail("Captura no disponible: " + str(exc))
            log("Muestra lista")
        else:
            audio_path = prepare_audio(args.url, args.audio, tmp)
        if not audio_path or not os.path.exists(audio_path):
            fail("No se pudo obtener el audio.")
        audio_duration = media_duration(audio_path)
        if lines and not args.capture and not lyrics_span_ok(lines, audio_duration):
            fail("La letra no cuadra con la duración del audio "
                 "(parece de otra versión o de otra canción).")
        trans_path = os.path.join(tmp, "transcript.json")
        log("Transcribiendo…")
        try:
            subprocess.run(
                [sys.executable, os.path.abspath(__file__), "--transcribe-only",
                 "--audio", audio_path, "--model", args.model, "--out", trans_path],
                check=True,
            )
        except subprocess.CalledProcessError:
            fail("La transcripción falló.")
        with open(trans_path, encoding="utf-8") as f:
            trans = json.load(f)
        language = trans.get("language") or "en"
        trans_words = trans.get("words") or []

        if not trans_words:
            fail("No se detectó voz.")
        if args.generate:
            generated = transcript_lines(trans_words)
            sys.stdout.write("__ALIGN_JSON__" + json.dumps(
                {"ok": True, "lines": generated, "source": "transcript"}, ensure_ascii=False))
            return
        if args.capture:
            nearby = [l for l in lines if args.position - 12 <= l["time"] <= args.position + 30]
            anchors = anchors_for(nearby, trans_words, norm_token)
            shifts = [args.position + t - nearby[i]["time"] for i, t in anchors]
            if len(shifts) < 2 or max(shifts) - min(shifts) > 1.5:
                fail("Muestra insuficiente. Prueba durante otra estrofa.")
            sys.stdout.write("__ALIGN_JSON__" + json.dumps({"ok": True, "delay": statistics.median(shifts)}))
            return

        def try_alignment(candidate, origin):
            if not candidate or lyric_coverage(candidate, trans_words) < 0.15:
                return []
            points = anchors_for(candidate, trans_words, norm_token)
            approximate = origin == "lrclib-plain" or (origin == "karaoke" and args.estimated)
            return points if adapt(candidate, points, approximate) else []

        anchors = try_alignment(lines, source)
        if not anchors and args.lrc_text and args.title:
            log("Comprobando otra versión de la letra…")
            alternative, origin = fetch_lyrics(args.title, args.artist, args.duration)
            anchors = try_alignment(alternative, origin)
            if anchors:
                lines, source = alternative, origin
        if not anchors:
            fail("Coincidencias insuficientes para corregir la letra con seguridad.")
        log("Versos identificados: %d" % len(anchors))
        aligned = align_lines(audio_path, lines, language)

    out_lines = []
    aligned_hits = 0
    for i, line in enumerate(lines):
        text = line["text"]
        line_start = float(line["time"])
        if i + 1 < len(lines):
            line_end = max(line_start + 0.4, float(lines[i + 1]["time"]) - 0.05)
        else:
            line_end = line_start + max(2.0, len(text) * 0.15)
        stamps = []
        if aligned and i < len(aligned) and aligned[i]:
            seg = aligned[i]
            words = [w for w in (seg.get("words") or []) if w.get("start") is not None]
            stamps = char_offsets(text, words)
        entry = {"time": round(line_start, 3), "text": text}
        # Solo se aceptan palabras que caigan dentro de la ventana de su
        # verso; si el alineador se va a otro estribillo se conserva el LRC.
        if len(stamps) >= 2:
            first = stamps[0]["time"]
            last_w = stamps[-1]["time"]
            if (line_start <= first <= last_w <= line_end + 0.05
                    and all(a["time"] <= b["time"] for a, b in zip(stamps, stamps[1:]))):
                entry["time"] = round(first, 3)
                entry["words"] = stamps
                entry["end"] = min(line_end, stamps[-1]["end"])
                aligned_hits += 1
        out_lines.append(entry)
    out_lines.sort(key=lambda x: x["time"])

    # Una alineación que aplasta la letra al principio no es utilizable.
    span_orig = max(float(l["time"]) for l in lines) if lines else 0.0
    span_new = out_lines[-1]["time"] if out_lines else 0.0
    if aligned_hits > 0 and span_orig > 30 and span_new < span_orig * 0.5:
        log("La alineación no es fiable; se conservan los tiempos del LRC.")
        out_lines = [{"time": round(float(l["time"]), 3), "text": l["text"]}
                     for l in lines]
        out_lines.sort(key=lambda x: x["time"])

    if not lyrics_span_ok(out_lines, audio_duration):
        fail("El resultado alineado no es coherente con la duración del audio.")

    result = {"ok": True, "language": language, "anchors": len(anchors),
              "source": source, "lines": out_lines}
    payload = json.dumps(result, ensure_ascii=False)
    with tempfile.NamedTemporaryFile(mode="w", dir=CACHE_DIR, delete=False, encoding="utf-8") as f:
        f.write(payload)
    os.replace(f.name, cache_path)
    sys.stdout.write("__ALIGN_JSON__" + payload)


if __name__ == "__main__":
    main()
