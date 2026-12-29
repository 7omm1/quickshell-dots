#!/usr/bin/env bash
# Aplica un perfil de energía de forma real, no solo cambiando la etiqueta:
#   - powerprofilesctl mueve el EPP del CPU (power / balance_performance).
#   - En ahorro, Hyprland baja la pantalla a la frecuencia más baja con la
#     misma resolución (normalmente 60 Hz), desactiva blur, sombras y
#     animaciones. Todo se restaura al volver a equilibrado/rendimiento.
#
# Uso: power-profile.sh power-saver|balanced|performance
# El estado original (modo de pantalla y efectos) se guarda en
# $XDG_RUNTIME_DIR para que el cambio sea reversible y sobreviva a un
# reinicio de Quickshell.
set -u

PROFILE="${1:-balanced}"
STATE="${XDG_RUNTIME_DIR:-/tmp}/quickshell-power-profile.state"

have() { command -v "$1" >/dev/null 2>&1; }

eval_lua() {
    have hyprctl || return 0
    hyprctl eval "$1" >/dev/null 2>&1 || true
}

set_ppd() {
    have powerprofilesctl || return 0
    powerprofilesctl set "$1" >/dev/null 2>&1 || true
}

get_bool() {
    local value
    value=$(hyprctl getoption "$1" 2>/dev/null | awk -F': *' '/^(bool|int):/ { print $2; exit }')
    case "$value" in
        true|1) echo true ;;
        false|0) echo false ;;
        *) echo true ;;
    esac
}

# Una línea por monitor:
#   nombre|modo_actual|x|y|escala|modo_ahorro
# modo_actual usa la resolución y el refresco actuales (p. ej. 1920x1200@165).
# modo_ahorro es el refresco más bajo >= 50 Hz con la misma resolución.
monitor_rows() {
    have hyprctl || return 0
    hyprctl monitors -j 2>/dev/null | awk '
        function flush() {
            if (name == "") return
            cur = width "x" height "@" int(refresh + 0.5)
            best = 1e9
            chosen = ""
            n = split(modes, arr, ",")
            for (i = 1; i <= n; i++) {
                m = arr[i]
                gsub(/[ \t"]/, "", m)
                sub(/Hz$/, "", m)
                if (m == "") continue
                mm = m
                sub(/@.*$/, "", mm)
                rr = m
                sub(/^.*@/, "", rr)
                r = rr + 0
                if (mm == width "x" height && r >= 50 && r < best) {
                    best = r
                    chosen = mm "@" int(r + 0.5)
                }
            }
            if (chosen == "") {
                best = 1e9
                for (i = 1; i <= n; i++) {
                    m = arr[i]
                    gsub(/[ \t"]/, "", m)
                    sub(/Hz$/, "", m)
                    if (m == "") continue
                    rr = m
                    sub(/^.*@/, "", rr)
                    r = rr + 0
                    if (r > 0 && r < best) { best = r; chosen = m }
                }
            }
            if (chosen == "") chosen = cur
            printf "%s|%s|%s|%s|%s|%s\n", name, cur, x, y, scale, chosen
            name = ""
        }
        /^    "name": /            { if (name != "") flush(); v=$0; sub(/^    "name": "/,"",v); sub(/",?$/,"",v); name=v }
        /^    "width": /           { v=$0; sub(/^    "width": /,"",v); sub(/,$/,"",v); width=v }
        /^    "height": /          { v=$0; sub(/^    "height": /,"",v); sub(/,$/,"",v); height=v }
        /^    "refreshRate": /     { v=$0; sub(/^    "refreshRate": /,"",v); sub(/,$/,"",v); refresh=v }
        /^    "x": /               { v=$0; sub(/^    "x": /,"",v); sub(/,$/,"",v); x=v }
        /^    "y": /               { v=$0; sub(/^    "y": /,"",v); sub(/,$/,"",v); y=v }
        /^    "scale": /           { v=$0; sub(/^    "scale": /,"",v); sub(/,$/,"",v); scale=v }
        /^    "availableModes": \[/ { v=$0; sub(/^    "availableModes": \[/,"",v); sub(/\].*$/,"",v); modes=v; flush() }
        END { if (name != "") flush() }
    '
}

set_monitor() {
    local output="$1" mode="$2" pos="$3" scale="$4"
    eval_lua "hl.monitor({ output = \"$output\", mode = \"$mode\", position = \"$pos\", scale = $scale })"
}

save_state() {
    # Si ya estamos en ahorro, no se pisa el estado original.
    if [ -f "$STATE" ] && grep -q '^profile=power-saver$' "$STATE" 2>/dev/null; then
        return
    fi

    mkdir -p "$(dirname "$STATE")"
    {
        echo "profile=power-saver"
        echo "animations=$(get_bool animations:enabled)"
        echo "blur=$(get_bool decoration:blur:enabled)"
        echo "shadow=$(get_bool decoration:shadow:enabled)"
        monitor_rows | while IFS='|' read -r name current x y scale _saver; do
            [ -n "$name" ] || continue
            printf 'monitor=%s|%s|%s|%s|%s\n' "$name" "$current" "$x" "$y" "$scale"
        done
    } > "$STATE" 2>/dev/null || true
}

apply_saver() {
    eval_lua 'hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false } } })'

    monitor_rows | while IFS='|' read -r name _current x y scale saver; do
        [ -n "$name" ] || continue
        set_monitor "$name" "$saver" "${x}x${y}" "$scale"
    done
}

restore_state() {
    [ -f "$STATE" ] || return 0

    local animations=true blur=true shadow=true
    while IFS='=' read -r key value; do
        case "$key" in
            animations) animations="$value" ;;
            blur)       blur="$value" ;;
            shadow)     shadow="$value" ;;
            monitor)
                local name mode x y scale
                IFS='|' read -r name mode x y scale <<< "$value"
                [ -n "$name" ] && [ -n "$mode" ] && set_monitor "$name" "$mode" "${x}x${y}" "$scale"
                ;;
        esac
    done < "$STATE"

    # Los valores del estado solo pueden ser true/false.
    [ "$animations" = "true" ] || animations=false
    [ "$blur" = "true" ]       || blur=false
    [ "$shadow" = "true" ]     || shadow=false
    eval_lua "hl.config({ animations = { enabled = $animations }, decoration = { blur = { enabled = $blur }, shadow = { enabled = $shadow } } })"

    rm -f "$STATE" 2>/dev/null || true
}

case "$PROFILE" in
    restore-desktop)
        if [ -f "$STATE" ]; then
            restore_state
            eval_lua 'hl.config({ animations = { enabled = true }, decoration = { blur = { enabled = true }, shadow = { enabled = true } } })'
        fi
        ;;
    power-saver)
        save_state
        set_ppd power-saver
        apply_saver
        ;;
    balanced|performance)
        set_ppd "$PROFILE"
        restore_state
        ;;
    *)
        echo "Perfil desconocido: $PROFILE" >&2
        exit 1
        ;;
esac
