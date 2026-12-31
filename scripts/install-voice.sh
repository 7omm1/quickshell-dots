#!/usr/bin/env bash
# Instalación idempotente de nerd-dictation + Vosk para el dictado por voz.
# No necesita root: todo vive en ~/.local y ~/.config.
set -u

HOME_DIR="${HOME:-$USER}"
DATA_DIR="$HOME_DIR/.local/share/nerd-dictation"
CONFIG_DIR="$HOME_DIR/.config/nerd-dictation"
BIN_DIR="$HOME_DIR/.local/bin"
MODE="${1:-es}"
case "$MODE" in es|en|mix) ;; *) echo "Idioma no válido" >&2; exit 2 ;; esac
MODEL_NAME="${VOICE_MODEL:-vosk-model-small-es-0.42}"
MODEL_URL="https://alphacephei.com/vosk/models/${MODEL_NAME}.zip"

notify() {
    command -v notify-send >/dev/null 2>&1 && notify-send "Dictado por voz" "$*" >/dev/null 2>&1 || true
}

log() { echo "[voice] $*"; }

mkdir -p "$DATA_DIR" "$CONFIG_DIR" "$BIN_DIR"

# 1. Herramientas base (python3, wtype, curl)
if ! command -v python3 >/dev/null 2>&1 \
   || ! command -v wtype >/dev/null 2>&1 \
   || ! command -v curl >/dev/null 2>&1 \
   || ! command -v pw-cat >/dev/null 2>&1; then
    log "Instalando python3, wtype y curl…"
    if ! bash "$(dirname "$0")/ensure-tools.sh" voice; then
        log "No se pudieron instalar las dependencias. Se canceló la autorización o falló el gestor de paquetes."
        exit 1
    fi
fi

for tool in python3 wtype curl pw-cat; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        log "No se encontró $tool después de instalar."
        exit 1
    fi
done

# NixOS: libvosk.so necesita libstdc++.so.6 (vive en el store de GCC).
LIBSTD=""
if command -v gcc >/dev/null 2>&1; then
    cand="$(gcc -print-file-name=libstdc++.so.6 2>/dev/null)"
    [ -f "$cand" ] && LIBSTD="$(dirname "$cand")"
fi
if [ -z "$LIBSTD" ]; then
    cand="$(find /nix/store -maxdepth 4 -path '*gcc*-lib/lib/libstdc++.so.6' 2>/dev/null | head -n 1)"
    [ -n "$cand" ] && LIBSTD="$(dirname "$cand")"
fi
if [ -n "$LIBSTD" ]; then
    export LD_LIBRARY_PATH="$LIBSTD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi

# Each mode keeps its own model so switching does not replace an existing download.
if [ ! -x "$DATA_DIR/venv/bin/python" ]; then
    log "Creando entorno virtual…"
    python3 -m venv "$DATA_DIR/venv" || exit 1
fi

if [ "$MODE" = mix ]; then
    if ! "$DATA_DIR/venv/bin/python" -c 'import faster_whisper' >/dev/null 2>&1; then
        log "Instalando reconocimiento multilingüe…"
        "$DATA_DIR/venv/bin/pip" install --disable-pip-version-check faster-whisper || exit 1
    fi
    target="$CONFIG_DIR/model-whisper"
    if [ ! -s "$target/model.bin" ] || [ ! -s "$target/config.json" ] || [ ! -s "$target/tokenizer.json" ]; then
        stage="$(mktemp -d "$CONFIG_DIR/.whisper.XXXXXX")" || exit 1
        log "Descargando modelo multilingüe…"
        if ! "$DATA_DIR/venv/bin/python" - "$stage" <<'PYMODEL'
import sys
from faster_whisper.utils import download_model
download_model('base', output_dir=sys.argv[1])
PYMODEL
        then
            rm -rf "$stage"
            exit 1
        fi
        if [ ! -s "$stage/model.bin" ] || [ ! -s "$stage/config.json" ] || [ ! -s "$stage/tokenizer.json" ]; then
            rm -rf "$stage"
            log "La descarga del modelo está incompleta."
            exit 1
        fi
        rm -rf "$target"
        mv "$stage" "$target" || exit 1
    fi
    exit 0
fi

if [ "$MODE" = en ]; then
    if ! "$DATA_DIR/venv/bin/python" -c 'import vosk' >/dev/null 2>&1; then
        "$DATA_DIR/venv/bin/pip" install --disable-pip-version-check vosk || exit 1
    fi
    target="$CONFIG_DIR/model-en"
    if [ ! -s "$target/am/final.mdl" ] || [ ! -s "$target/conf/model.conf" ]; then
        stage="$(mktemp -d "$CONFIG_DIR/.vosk-en.XXXXXX")" || exit 1
        log "Descargando modelo de inglés…"
        if ! curl -fL --max-time 600 https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip -o "$stage/model.zip" ||
           ! "$DATA_DIR/venv/bin/python" - "$stage/model.zip" "$stage" <<'PYMODEL'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    root = __import__('pathlib').Path(sys.argv[2]).resolve()
    if any(not (root / name).resolve().is_relative_to(root) for name in archive.namelist()):
        raise ValueError('Invalid model archive path')
    archive.extractall(root)
PYMODEL
        then
            rm -rf "$stage"
            exit 1
        fi
        extracted="$stage/vosk-model-small-en-us-0.15"
        if [ ! -s "$extracted/am/final.mdl" ] || [ ! -s "$extracted/conf/model.conf" ]; then
            rm -rf "$stage"
            exit 1
        fi
        rm -rf "$target"
        mv "$extracted" "$target" || exit 1
        rm -rf "$stage"
    fi
    exit 0
fi

# 2. Entorno virtual con vosk y sounddevice
if [ ! -x "$DATA_DIR/venv/bin/python" ]; then
    log "Creando entorno virtual…"
    python3 -m venv "$DATA_DIR/venv" || exit 1
fi
if ! "$DATA_DIR/venv/bin/python" -c 'import vosk' >/dev/null 2>&1; then
    log "Instalando vosk con pip…"
    "$DATA_DIR/venv/bin/pip" install --disable-pip-version-check -q vosk || exit 1
fi

# 3. Script de nerd-dictation
if [ ! -s "$DATA_DIR/nerd-dictation" ]; then
    log "Descargando nerd-dictation…"
    curl -fsSL --max-time 60 \
        "https://raw.githubusercontent.com/ideasman42/nerd-dictation/main/nerd-dictation" \
        -o "$DATA_DIR/nerd-dictation" || exit 1
fi
chmod +x "$DATA_DIR/nerd-dictation"

# 4. Modelo de voz
if [ ! -d "$CONFIG_DIR/model" ]; then
    log "Descargando modelo de voz ${MODEL_NAME}…"
    tmpzip="$(mktemp /tmp/vosk-model.XXXXXX.zip)"
    if curl -fL --max-time 600 "$MODEL_URL" -o "$tmpzip"; then
        tmpdir="$(mktemp -d /tmp/vosk-model.XXXXXX)"
        "$DATA_DIR/venv/bin/python" - "$tmpzip" "$tmpdir" <<'PY'
import sys, zipfile
zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])
PY
        extracted="$(find "$tmpdir" -maxdepth 1 -mindepth 1 -type d | head -n 1)"
        if [ -n "$extracted" ]; then
            rm -rf "$CONFIG_DIR/model"
            mv "$extracted" "$CONFIG_DIR/model"
        fi
        rm -rf "$tmpdir"
    fi
    rm -f "$tmpzip"
fi

if [ ! -d "$CONFIG_DIR/model" ]; then
    notify "No se pudo descargar el modelo de voz. Revisa la conexión."
    exit 1
fi

# 5. Wrapper con libstdc++ de NixOS cuando haga falta
cat > "$BIN_DIR/nerd-dictation" <<EOF
#!/usr/bin/env bash
${LIBSTD:+export LD_LIBRARY_PATH="$LIBSTD\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"}
exec "$DATA_DIR/venv/bin/python" "$DATA_DIR/nerd-dictation" "\$@"
EOF
chmod +x "$BIN_DIR/nerd-dictation"

# 6. Prueba rápida de carga
if "$BIN_DIR/nerd-dictation" --help >/dev/null 2>&1; then
    notify "Dictado por voz listo. Usa el botón «Interacción por voz»."
else
    notify "La instalación terminó, pero la prueba de nerd-dictation falló. Revisa /tmp/quickshell-voice-install.log"
    exit 1
fi
