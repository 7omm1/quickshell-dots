#!/usr/bin/env bash
# Sincroniza el tema activo de Quickshell con aplicaciones externas:
#   - Bordes de ventanas de Hyprland (activo/inactivo).
#   - Hoja de estilos de Wofi (~/.cache/quickshell_wofi.css).
#
# Los colores se reciben por argumentos o, si no, se leen de
# ~/.cache/quickshell_theme_colors (lo escribe services/Theme.qml).
#
# Uso:
#   sync-theme-external.sh
#   sync-theme-external.sh --primary '#1B4532' --fg '#EEE2CB' --accent '#EE4129'
#
# Es seguro ejecutarlo aunque Hyprland no esté corriendo: en ese caso solo
# genera la hoja de estilos de Wofi.

set -euo pipefail

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
COLORS_FILE="$CACHE_DIR/quickshell_theme_colors"
WOFI_CSS="$CACHE_DIR/quickshell_wofi.css"

PRIMARY=""
FG=""
ACCENT=""

while [ $# -gt 0 ]; do
    case "$1" in
        --primary) PRIMARY="${2:?}"; shift 2 ;;
        --fg)      FG="${2:?}";      shift 2 ;;
        --accent)  ACCENT="${2:?}";  shift 2 ;;
        *) shift ;;
    esac
done

# Fallback: fichero de colores generado por el shell.
if [ -z "$PRIMARY" ] || [ -z "$FG" ] || [ -z "$ACCENT" ]; then
    if [ -r "$COLORS_FILE" ]; then
        # shellcheck disable=SC1090
        . "$COLORS_FILE"
        PRIMARY="${PRIMARY:-${PRIMARY_HEX:-}}"
        FG="${FG:-${FG_HEX:-}}"
        ACCENT="${ACCENT:-${ACCENT_HEX:-}}"
    fi
fi

# Último recurso: paleta por defecto (forest-vermilion).
PRIMARY="${PRIMARY:-#1B4532}"
FG="${FG:-#EEE2CB}"
ACCENT="${ACCENT:-#EE4129}"

# Normaliza a RRGGBB (sin '#').
norm_hex() {
    local h="${1#\#}"
    h="${h,,}"
    if [ ${#h} -eq 3 ]; then
        h="${h:0:1}${h:0:1}${h:1:1}${h:1:1}${h:2:1}${h:2:1}"
    fi
    printf '%s' "${h:0:6}"
}

hex_rgb() {
    local h
    h="$(norm_hex "$1")"
    printf '%d %d %d' $((16#${h:0:2})) $((16#${h:2:2})) $((16#${h:4:2}))
}

rgba() { # color alpha(0-1)
    local r g b
    read -r r g b < <(hex_rgb "$1")
    printf 'rgba(%d, %d, %d, %s)' "$r" "$g" "$b" "$2"
}

mix() { # colorA colorB porcentaje(0-100) de B
    local a b t r1 g1 b1 r2 g2 b2 r g bl
    a="$(norm_hex "$1")"
    b="$(norm_hex "$2")"
    t="$3"
    r1=$((16#${a:0:2})); g1=$((16#${a:2:2})); b1=$((16#${a:4:2}))
    r2=$((16#${b:0:2})); g2=$((16#${b:2:2})); b2=$((16#${b:4:2}))
    r=$(( (r1 * (100 - t) + r2 * t) / 100 ))
    g=$(( (g1 * (100 - t) + g2 * t) / 100 ))
    bl=$(( (b1 * (100 - t) + b2 * t) / 100 ))
    printf '%02x%02x%02x' "$r" "$g" "$bl"
}

P_HEX="$(norm_hex "$PRIMARY")"
F_HEX="$(norm_hex "$FG")"
A_HEX="$(norm_hex "$ACCENT")"

# Segundo extremo del gradiente activo y color inactivo derivados del tema.
A_LIGHT="$(mix "$A_HEX" "$F_HEX" 45)"
INACTIVE="$(mix "$P_HEX" "$F_HEX" 22)"

# ── Hyprland: bordes de ventanas ─────────────────────────────────────────
if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    LUA_CONFIG='hl.config({ general = { ["col.active_border"] = { colors = { "rgba('"$A_HEX"'ff)", "rgba('"$A_LIGHT"'ff)" }, angle = 45 }, ["col.inactive_border"] = { colors = { "rgba('"$INACTIVE"'aa)" } } } })'
    hyprctl eval "$LUA_CONFIG" >/dev/null 2>&1 || true
fi

# ── Wofi: hoja de estilos generada ───────────────────────────────────────
mkdir -p "$CACHE_DIR"
cat > "$WOFI_CSS" <<EOF
/* Generado por sync-theme-external.sh — no editar a mano. */

window {
    background-color: transparent;
}

#outer-box {
    background-color: $(rgba "$P_HEX" 0.38);
    border: 1px solid $(rgba "$A_HEX" 0.42);
    border-radius: 24px;
    padding: 20px;
}

#input {
    background-color: $(rgba "$F_HEX" 0.07);
    border: 1px solid $(rgba "$F_HEX" 0.14);
    border-radius: 14px;
    color: $(rgba "$F_HEX" 0.95);
    caret-color: $ACCENT;
    padding: 12px 15px;
    font-weight: bold;
    font-size: 14px;
    margin-bottom: 15px;
}

#scroll {
    background-color: transparent;
}

#entry {
    padding: 10px;
    border-radius: 12px;
    color: $(rgba "$F_HEX" 0.78);
    outline: none;
}

#entry:focus,
#entry:selected,
#entry:selected:focus {
    outline: none;
}

#entry:hover {
    background-color: $(rgba "$F_HEX" 0.08);
    color: $(rgba "$F_HEX" 0.95);
}

#entry:selected {
    background-color: $(rgba "$A_HEX" 0.18);
    border: 1px solid $(rgba "$A_HEX" 0.45);
    color: $(rgba "$F_HEX" 0.98);
}

#entry img {
    margin-right: 15px;
}
#img {
    margin-right: 15px;
    margin-left: 5px;
}
EOF

printf 'sync-theme-external: bordes + wofi actualizados (%s / %s / %s)\n' "$PRIMARY" "$FG" "$ACCENT" >&2
