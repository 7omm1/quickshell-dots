#!/usr/bin/env bash
# Envía el audio a la salida virtual mientras se captura su monitor.
set -u

previous_sink=
cast_sink=

move_inputs() {
    local origin="$1" destination="$2" origin_id stream_id sink_id rest
    origin_id=$(pactl list short sinks | awk -v name="$origin" '$2 == name { print $1; exit }')
    [[ -n "$origin_id" ]] || return 0
    while read -r stream_id sink_id rest; do
        if [[ "$sink_id" == "$origin_id" ]]; then
            pactl move-sink-input "$stream_id" "$destination" 2>/dev/null || true
        fi
    done < <(pactl list short sink-inputs)
}

restore_audio() {
    if [[ -n "$previous_sink" ]]; then
        if [[ "$(pactl get-default-sink)" == "$cast_sink" ]]; then
            pactl set-default-sink "$previous_sink"
        fi
        move_inputs "$cast_sink" "$previous_sink"
    fi
    previous_sink=
    cast_sink=
}

trap restore_audio EXIT
trap 'exit 0' INT TERM

while true; do
    active_sink=$(awk '
        NR == FNR { if ($2 ~ /^gnome_network_displays_.*\.monitor$/) monitors[$1] = $2; next }
        $2 in monitors { sub(/\.monitor$/, "", monitors[$2]); print monitors[$2]; exit }
    ' <(pactl list short sources) <(pactl list short source-outputs))

    if [[ "$active_sink" != "$cast_sink" ]]; then
        restore_audio
        if [[ -n "$active_sink" ]]; then
            current_sink=$(pactl get-default-sink)
            if [[ -n "$current_sink" && "$current_sink" != "$active_sink" ]] &&
                pactl set-default-sink "$active_sink"; then
                previous_sink=$current_sink
                move_inputs "$previous_sink" "$active_sink"
            fi
            cast_sink=$active_sink
        fi
    fi
    sleep 1
done
