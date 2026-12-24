#!/usr/bin/env bash
# Grabación de pantalla, región o ventana mediante gpu-screen-recorder.
# La ventana se selecciona en el portal PipeWire; no se mueve ni se crean outputs.
set -u
mode=${1:-}
cache=${XDG_CACHE_HOME:-$HOME/.cache}
mkdir -p "$cache"
state="$cache/qs-record-process"
cancel="$cache/qs-record-cancel"
log="$cache/qs-record.log"

if [ "$mode" = status ]; then
    if [ -f "$state" ]; then
        read -r owner child session phase < "$state" || true
        if [[ ${owner:-} =~ ^[0-9]+$ && ${session:-} =~ ^[0-9]+$ ]] &&
            kill -0 "$owner" 2>/dev/null &&
            tr '\0' '\n' < "/proc/$owner/cmdline" 2>/dev/null | grep -Fxq "$0"; then
            printf '%s\n' "$session"
        fi
    fi
    exit 0
fi

if [ "$mode" = stop ]; then
    token=${2:-}
    printf '%s\n' "$token" > "$cancel"
    if [ -f "$state" ]; then
        read -r owner child session phase < "$state" || true
        if [ "${session:-}" = "$token" ]; then
            [ -n "${owner:-}" ] && kill -TERM "$owner" 2>/dev/null || true
        fi
    fi
    exit 0
fi

screen=${2:-}
cursor=${3:-yes}
desktop=${4:-yes}
microphone=${5:-no}
fps=${6:-auto}
quality=${7:-ultra}
format=${8:-mp4}
token=${9:-}
case "$mode" in screen|region|window) ;; *) exit 2 ;; esac
case "$cursor" in yes|no) ;; *) exit 2 ;; esac
case "$desktop" in yes|no) ;; *) exit 2 ;; esac
case "$microphone" in yes|no) ;; *) exit 2 ;; esac
[[ "$fps" = auto || "$fps" =~ ^[1-9][0-9]{0,3}$ ]] || exit 2
case "$quality" in high|very_high|ultra) ;; *) exit 2 ;; esac
case "$format" in mp4|mkv) ;; *) exit 2 ;; esac

exec >> "$log" 2>&1
printf '\n--- %s mode=%s ---\n' "$(date)" "$mode"
child=''
phase=starting
cleanup() {
    if [ -n "$child" ] && kill -0 "$child" 2>/dev/null; then
        if [ "$phase" = selecting ]; then kill -TERM "$child" 2>/dev/null || true
        else kill -INT "$child" 2>/dev/null || true; fi
        wait "$child" 2>/dev/null || true
    fi
    if [ -f "$state" ] && [ "$(awk '{print $1}' "$state")" = "$$" ]; then rm -f "$state"; fi
}
trap cleanup EXIT
trap 'exit 0' TERM INT
is_cancelled() { [ -n "$token" ] && [ -f "$cancel" ] && [ "$(cat "$cancel")" = "$token" ]; }
publish() { printf '%s %s %s %s\n' "$$" "${child:-0}" "$token" "$phase" > "$state"; }
publish
is_cancelled && exit 0

if ! command -v gpu-screen-recorder >/dev/null 2>&1; then
    notify-send "Grabación" "Instala gpu-screen-recorder para grabar."
    exit 1
fi

case "$mode" in
    screen)
        [ -n "$screen" ] || { notify-send "Grabación" "No se encontró la pantalla."; exit 1; }
        source=$screen
        ;;
    region)
        # slurp usa coordenadas globales y gpu-screen-recorder acepta WxH+X+Y.
        tmp="$cache/qs-record-region-$$"
        phase=selecting
        slurp -f '%x %y %w %h' > "$tmp" & child=$!; publish
        wait "$child" || { child=''; rm -f "$tmp"; exit 0; }
        child=''
        read -r x y w h < "$tmp" || true
        rm -f "$tmp"
        [[ ${x:-} =~ ^-?[0-9]+$ && ${y:-} =~ ^-?[0-9]+$ && ${w:-} =~ ^[0-9]+$ && ${h:-} =~ ^[0-9]+$ ]] || exit 0
        source=region
        region=( -region "${w}x${h}+${x}+${y}" )
        ;;
    window) source=portal ;;
esac
is_cancelled && exit 0

if [ "$fps" = auto ]; then
    # Usa la frecuencia activa del monitor desde el que se inició la captura.
    # El portal puede seleccionar otra ventana; en ese caso es solo un límite.
    fps=$(hyprctl monitors -j 2>/dev/null | python3 -c '
import json, math, sys
try:
    monitors = json.load(sys.stdin)
    monitor = next(m for m in monitors if m.get("name") == sys.argv[1])
    hz = float(monitor["refreshRate"])
    print(round(hz) if math.isfinite(hz) and 1 <= hz <= 1000 else 60)
except (ValueError, TypeError, KeyError, StopIteration):
    print(60)
' "$screen") || fps=60
fi
printf 'fps=%s screen=%s\n' "$fps" "$screen"

videos=$(xdg-user-dir VIDEOS 2>/dev/null || true)
[ -n "$videos" ] || videos="$HOME/Videos"
mkdir -p "$videos"
file="$videos/Rec_$(date +%Y-%m-%d_%H-%M-%S).$format"
args=(-w "$source" -f "$fps" -k h264 -q "$quality" -cursor "$cursor" -o "$file")
[ "$mode" = region ] && args+=("${region[@]}")
[ "$mode" = window ] && args+=(-restore-portal-session no)
[ "$desktop" = yes ] && args+=(-a default_output)
[ "$microphone" = yes ] && args+=(-a default_input)
phase=recording
printf 'backend=gpu-screen-recorder\n'
gpu-screen-recorder "${args[@]}" & child=$!; publish
if is_cancelled; then exit 0; fi
wait "$child"; result=$?
child=''
if [ "$result" -ne 0 ] && ! is_cancelled; then
    notify-send "Grabación" "No se pudo iniciar la grabación. Revisa ~/.cache/qs-record.log."
fi
exit "$result"
