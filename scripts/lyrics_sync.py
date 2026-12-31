"""Monotone lyric alignment and per-application audio sampling."""
import bisect
import difflib
import json
import os
import subprocess
import wave


def anchors_for(lines, words, normalize):
    tokens, spans = [], []
    for line in lines:
        start = len(tokens)
        tokens.extend(filter(None, map(normalize, line["text"].split())))
        spans.append((start, len(tokens)))
    heard = [w["token"] for w in words]
    if not tokens or not heard or len(tokens) * len(heard) > 16000000:
        return []
    # Match the entire sequence so a repeated chorus cannot reuse earlier words.
    matches = {}
    for i, j, n in difflib.SequenceMatcher(None, tokens, heard, autojunk=False).get_matching_blocks():
        if n >= 2:
            matches.update((i + k, j + k) for k in range(n))
    anchors = []
    for index, (a, b) in enumerate(spans):
        hits = [matches[k] for k in range(a, b) if k in matches]
        if a not in matches or len(hits) < max(2, (b - a) * 0.6):
            continue
        start = words[hits[0]]["start"]
        if words[hits[-1]]["start"] - start > max(8, (b - a) * 1.6):
            continue
        if not anchors or start > anchors[-1][1]:
            anchors.append((index, start))
    return anchors


def adapt(lines, anchors, estimated=False):
    if len(anchors) < max(2, len(lines) * (0.35 if estimated else 0.2)):
        return False
    original = [line["time"] for line in lines]
    indices = [i for i, _ in anchors]
    times = []
    for i, t in enumerate(original):
        j = bisect.bisect_right(indices, i)
        if j == 0 or j == len(anchors):
            k, start = anchors[0 if j == 0 else -1]
            value = start + t - original[k]
        else:
            a, start = anchors[j - 1]
            b, end = anchors[j]
            span = original[b] - original[a]
            fraction = (t - original[a]) / span if span > 0 else (i - a) / (b - a)
            value = start + fraction * (end - start)
        times.append(max(0, value))
    if any(b <= a for a, b in zip(times, times[1:])):
        return False
    for line, t in zip(lines, times):
        line["time"] = t
    return True


def select_stream(streams, app):
    name = os.path.basename(app).lower().removesuffix(".desktop")
    candidates = []
    for stream in streams:
        props = stream["properties"]
        names = {str(props.get(k, "")).lower() for k in
                 ("application.process.binary", "application.name", "application.id")}
        if name and name in names and stream.get("corked") in (False, "no"):
            candidates.append(stream)
    if len(candidates) != 1:
        raise ValueError("No se encontró una única salida activa de esta aplicación.")
    return candidates[0]


def capture(app, path):
    def listing(kind):
        return json.loads(subprocess.check_output(["pactl", "-f", "json", "list", kind], timeout=4))
    stream = select_stream(listing("sink-inputs"), app)
    sink = next(s for s in listing("sinks") if int(s["index"]) == int(stream["sink"]))
    # Never fall back to the default recording source (potentially a microphone).
    monitor = sink["name"] + ".monitor"
    cmd = ["parec", "--raw", "--format=s16le", "--rate=16000", "--channels=1",
           "--device=" + monitor, "--monitor-stream=" + str(stream["index"])]
    with subprocess.Popen(cmd, stdout=subprocess.PIPE) as proc:
        try:
            import select
            import time
            deadline = time.monotonic() + 25
            data = bytearray()
            while len(data) < 18 * 32000:
                if not select.select([proc.stdout], [], [], max(0, deadline - time.monotonic()))[0]:
                    raise ValueError("La captura tardó demasiado.")
                chunk = os.read(proc.stdout.fileno(), 8192)
                if not chunk:
                    raise ValueError("Se interrumpió la salida de audio.")
                data.extend(chunk)
        finally:
            proc.terminate()
    with wave.open(path, "wb") as wav:
        wav.setparams((1, 2, 16000, 0, "NONE", ""))
        wav.writeframes(data)
