#!/usr/bin/env bash
# Instalación idempotente de nerd-dictation + Vosk para el dictado por voz.
# No necesita root: todo vive en ~/.local y ~/.config.
set -u

HOME_DIR="${HOME:-$USER}"
DATA_DIR="$HOME_DIR/.local/share/nerd-dictation"
CONFIG_DIR="$HOME_DIR/.config/nerd-dictation"
BIN_DIR="$HOME_DIR/.local/bin"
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
