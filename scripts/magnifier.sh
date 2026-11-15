#!/usr/bin/env bash
# Lupa de Hyprland.
#   on     Activa el zoom y enlaza la rueda del ratón + pellizco de dos dedos.
#   off    Desactiva el zoom y retira los enlaces.
#   in     Acerca un paso (rueda hacia arriba).
#   out    Aleja un paso (rueda hacia abajo).
#   status Imprime el factor actual.
set -u

STEP="${ZOOM_STEP:-0.2}"
MIN="${ZOOM_MIN:-1.0}"
MAX="${ZOOM_MAX:-8.0}"

get_factor() {
    hyprctl getoption cursor:zoom_factor 2>/dev/null \
        | awk '/^float:/ { print $2; exit }'
}

set_factor() {
    local value="$1"
    awk -v v="$value" 'BEGIN { if (v < '"$MIN"') v = '"$MIN"'; if (v > '"$MAX"') v = '"$MAX"'; printf "%.3f", v }'
}

apply_factor() {
    local value="$1"
    eval_lua "hl.config({ cursor = { zoom_factor = $value, zoom_rigid = false } })"
}

eval_lua() {
    hyprctl eval "$1" >/dev/null 2>&1 || true
}

bind_wheel() {
    local self="$HOME/.config/quickshell/scripts/magnifier.sh"
    eval_lua "hl.bind(\"mouse_up\", hl.dsp.exec_cmd(\"bash $self in\"))"
    eval_lua "hl.bind(\"mouse_down\", hl.dsp.exec_cmd(\"bash $self out\"))"
}

unbind_wheel() {
    eval_lua 'hl.unbind("mouse_up")'
    eval_lua 'hl.unbind("mouse_down")'
}

bind_pinch() {
    # Pellizco de dos dedos: zoom continuo anclado al cursor.
    eval_lua 'hl.gesture({ fingers = 2, direction = "pinch", action = "cursor_zoom", zoom_level = 1, mode = "live" })'
}

unbind_pinch() {
    eval_lua 'hl.gesture({ fingers = 2, direction = "pinch", action = "unset", zoom_level = 1, mode = "live" })'
}

case "${1:-status}" in
    on)
        eval_lua 'hl.config({ cursor = { zoom_rigid = false } })'
        apply_factor 1.6
        bind_wheel
        bind_pinch
        ;;
    off)
        unbind_wheel
        unbind_pinch
        apply_factor 1.0
        ;;
    in)
        current="$(get_factor)"
        [ -z "$current" ] && current=1.6
        apply_factor "$(set_factor "$(awk -v c="$current" -v s="$STEP" 'BEGIN { print c + s }')")"
        ;;
    out)
        current="$(get_factor)"
        [ -z "$current" ] && current=1.6
        apply_factor "$(set_factor "$(awk -v c="$current" -v s="$STEP" 'BEGIN { print c - s }')")"
        ;;
    status)
        get_factor
        ;;
    *)
        echo "uso: $0 {on|off|in|out|status}" >&2
        exit 2
        ;;
esac
