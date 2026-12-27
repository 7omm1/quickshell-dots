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
#   sync-theme-external.sh --primary '#EEE2CB' --fg '#1B4532' --accent '#EE4129'
#
# Es seguro ejecutarlo aunque Hyprland no esté corriendo: en ese caso solo
# genera la hoja de estilos de Wofi.

set -euo pipefail

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
COLORS_FILE="$CACHE_DIR/quickshell_theme_colors"
WOFI_CSS="$CACHE_DIR/quickshell_wofi.css"

APPLY=1
PRIMARY=""
FG=""
ACCENT=""

while [ $# -gt 0 ]; do
    case "$1" in
        --generate-only) APPLY=0; shift ;;
        --primary) PRIMARY="${2:?}"; shift 2 ;;
        --fg)      FG="${2:?}";      shift 2 ;;
        --accent)  ACCENT="${2:?}";  shift 2 ;;
        *) shift ;;
    esac
done

# Fallback: fichero de colores generado por el shell.
if [ -z "$PRIMARY" ] || [ -z "$FG" ] || [ -z "$ACCENT" ]; then
    if [ -r "$COLORS_FILE" ]; then
        while IFS='=' read -r key value; do
            [[ $value =~ ^#[[:xdigit:]]{6}$ ]] || continue
            case "$key" in
                PRIMARY|PRIMARY_HEX) PRIMARY="${PRIMARY:-$value}" ;;
                FG|FG_HEX) FG="${FG:-$value}" ;;
                ACCENT|ACCENT_HEX) ACCENT="${ACCENT:-$value}" ;;
            esac
        done < "$COLORS_FILE"
    fi
fi

# Último recurso: paleta por defecto (forest-vermilion).
PRIMARY="${PRIMARY:-#EEE2CB}"
FG="${FG:-#1B4532}"
ACCENT="${ACCENT:-#EE4129}"

for color in "$PRIMARY" "$FG" "$ACCENT"; do
    [[ $color =~ ^#?([[:xdigit:]]{3}|[[:xdigit:]]{6})$ ]] || exit 1
done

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

# Tonos derivados para la interfaz de Yazi.
DIM_HEX="$(mix "$F_HEX" "$P_HEX" 35)"
MUTE_HEX="$(mix "$F_HEX" "$P_HEX" 55)"
SURF_HEX="$(mix "$P_HEX" "$F_HEX" 10)"
SURF2_HEX="$(mix "$P_HEX" "$F_HEX" 18)"
BORDER_HEX="$(mix "$P_HEX" "$F_HEX" 30)"
ACC_SOFT_HEX="$(mix "$P_HEX" "$A_HEX" 22)"
ACC_SOFT2_HEX="$(mix "$P_HEX" "$A_HEX" 34)"

# Texto legible sobre el acento (elige entre fondo y texto del tema).
lum_hex() {
    local r g b
    read -r r g b < <(hex_rgb "$1")
    echo $(( (r * 299 + g * 587 + b * 114) / 1000 ))
}
LA="$(lum_hex "$A_HEX")"; LP="$(lum_hex "$P_HEX")"; LF="$(lum_hex "$F_HEX")"
DAP=$(( LA > LP ? LA - LP : LP - LA ))
DAF=$(( LA > LF ? LA - LF : LF - LA ))
if [ "$DAP" -ge "$DAF" ]; then ON_ACC="$P_HEX"; else ON_ACC="$F_HEX"; fi

# ── Hyprland: bordes de ventanas ─────────────────────────────────────────
if [[ $APPLY == 1 ]] && command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    LUA_CONFIG='hl.config({ general = { ["col.active_border"] = { colors = { "rgba('"$A_HEX"'ff)", "rgba('"$A_LIGHT"'ff)" }, angle = 45 }, ["col.inactive_border"] = { colors = { "rgba('"$INACTIVE"'aa)" } } } })'
    hyprctl eval "$LUA_CONFIG" >/dev/null 2>&1 || true
fi

# ── Wofi: hoja de estilos generada ───────────────────────────────────────
mkdir -p "$CACHE_DIR"
for output in "$WOFI_CSS" "$CACHE_DIR/quickshell_yazi_theme.toml" "$CACHE_DIR/quickshell_kitty.conf"; do
    if [[ -L $output || ( -e $output && ! -f $output ) ]]; then
        echo "Unsafe cache destination: $output" >&2
        exit 1
    fi
done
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

# ── Yazi: theme.toml generado ─────────────────────────────────────────────
YAZI_THEME="$CACHE_DIR/quickshell_yazi_theme.toml"

cat > "$YAZI_THEME" <<EOF
# Generado por sync-theme-external.sh — no editar a mano.
# Se regenera al cambiar el tema desde Quickshell.

[mgr]
cwd = { fg = "#$A_HEX", bold = true }
find_keyword = { fg = "#$A_HEX", bold = true }
find_position = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }
symlink_target = { fg = "#$DIM_HEX", italic = true }
marker_selected = { fg = "#$A_HEX", bg = "#$ACC_SOFT_HEX" }
marker_copied = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }
marker_cut = { fg = "#$A_HEX", bg = "#$SURF2_HEX" }
marker_marked = { fg = "#$A_HEX", bold = true }
count_selected = { fg = "#$A_HEX", bg = "#$ACC_SOFT_HEX", bold = true }
count_copied = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }
count_cut = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }
border_symbol = "│"
border_style = { fg = "#$BORDER_HEX" }

[indicator]
parent = { fg = "#$BORDER_HEX" }
current = { fg = "#$A_HEX" }
preview = { fg = "#$DIM_HEX" }

[tabs]
active = { fg = "#$A_HEX", bold = true }
inactive = { fg = "#$DIM_HEX" }
sep_inner = { open = "[", close = "]" }

[mode]
normal_main = { fg = "#$ON_ACC", bg = "#$A_HEX", bold = true }
normal_alt = { fg = "#$A_HEX", bg = "#$SURF2_HEX" }
select_main = { fg = "#$ON_ACC", bg = "#$A_HEX", bold = true }
select_alt = { fg = "#$A_HEX", bg = "#$SURF2_HEX" }
unset_main = { fg = "#$P_HEX", bg = "#$F_HEX", bold = true }
unset_alt = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }

[status]
overall = { fg = "#$F_HEX", bg = "#$SURF_HEX" }
perm_type = { fg = "#$A_HEX" }
perm_read = { fg = "#$F_HEX" }
perm_write = { fg = "#$A_HEX" }
perm_exec = { fg = "#$A_HEX" }
perm_sep = { fg = "#$DIM_HEX" }
progress_label = { fg = "#$A_HEX", bold = true }
progress_normal = { fg = "#$A_HEX", bg = "#$SURF2_HEX" }
progress_error = { fg = "#$F_HEX", bg = "#$A_HEX" }

[which]
border = { fg = "#$BORDER_HEX" }
cand = { fg = "#$A_HEX", bold = true }
rest = { fg = "#$F_HEX" }
desc = { fg = "#$DIM_HEX" }
separator = " -> "
separator_style = { fg = "#$DIM_HEX" }

[confirm]
border = { fg = "#$A_HEX" }
title = { fg = "#$A_HEX", bold = true }
body = { fg = "#$F_HEX" }
list = { fg = "#$F_HEX" }
btn_yes = { fg = "#$ON_ACC", bg = "#$A_HEX", bold = true }
btn_no = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }
btn_labels = [ "  Sí  ", "  No  " ]

[spot]
border = { fg = "#$BORDER_HEX" }
title = { fg = "#$A_HEX" }
tbl_col = { fg = "#$A_HEX" }
tbl_cell = { fg = "#$F_HEX", bg = "#$SURF2_HEX" }

[notify]
title_info = { fg = "#$A_HEX", bold = true }
title_warn = { fg = "#$A_HEX", bold = true }
title_error = { fg = "#$ON_ACC", bg = "#$A_HEX", bold = true }

[pick]
border = { fg = "#$BORDER_HEX" }
active = { fg = "#$A_HEX", bg = "#$ACC_SOFT_HEX" }
inactive = { fg = "#$DIM_HEX" }

[input]
border = { fg = "#$A_HEX" }
title = { fg = "#$A_HEX" }
value = { fg = "#$F_HEX" }
selected = { fg = "#$ON_ACC", bg = "#$A_HEX" }

[cmp]
border = { fg = "#$BORDER_HEX" }
active = { fg = "#$A_HEX", bg = "#$ACC_SOFT_HEX" }
inactive = { fg = "#$DIM_HEX" }

[tasks]
border = { fg = "#$BORDER_HEX" }
title = { fg = "#$A_HEX" }
hovered = { fg = "#$A_HEX", bg = "#$ACC_SOFT_HEX" }

[help]
border = { fg = "#$BORDER_HEX" }
chord = { fg = "#$A_HEX" }
action = { fg = "#$F_HEX" }
hovered = { fg = "#$ON_ACC", bg = "#$A_HEX" }

[filetype]
rules = [
    { url = "*/", fg = "#$A_HEX", bold = true },
    { mime = "image/*", fg = "#$A_HEX" },
    { mime = "{audio,video}/*", fg = "#$F_HEX" },
    { mime = "application/*", fg = "#$F_HEX" },
    { mime = "inode/empty", fg = "#$DIM_HEX" },
    { url = "*", is = "orphan", fg = "#$A_HEX" },
]

[git]
unknown = { fg = "#$MUTE_HEX" }
ignored = { fg = "#$MUTE_HEX" }
untracked = { fg = "#$A_HEX" }
unstaged = { fg = "#$F_HEX" }
staged = { fg = "#$A_HEX" }
added = { fg = "#$A_HEX" }
deleted = { fg = "#$A_HEX" }
updated = { fg = "#$A_HEX" }
clean = { fg = "#$DIM_HEX" }
EOF

KITTY_THEME="$CACHE_DIR/quickshell_kitty.conf"
K_C2="$(mix "$A_HEX" "$F_HEX" 55)"
K_C3="$(mix "$A_HEX" "$F_HEX" 45)"
K_C4="$(mix "$A_HEX" "$P_HEX" 45)"
K_C5="$(mix "$A_HEX" "$F_HEX" 20)"
K_C6="$(mix "$A_HEX" "$F_HEX" 65)"
K_C10="$(mix "$A_HEX" "$F_HEX" 75)"
K_C12="$(mix "$A_HEX" "$F_HEX" 35)"
K_C14="$(mix "$A_HEX" "$F_HEX" 80)"

cat > "$KITTY_THEME" <<EOF
# Generado por sync-theme-external.sh — no editar a mano.
# Se regenera al cambiar el tema desde Quickshell.

foreground #$F_HEX
background #$P_HEX
selection_foreground #$ON_ACC
selection_background #$A_HEX
cursor #$A_HEX
cursor_text_color #$ON_ACC
url_color #$A_HEX

active_tab_foreground #$ON_ACC
active_tab_background #$A_HEX
inactive_tab_foreground #$DIM_HEX
inactive_tab_background #$SURF_HEX
tab_bar_background #$P_HEX

active_border_color #$A_HEX
inactive_border_color #$BORDER_HEX
bell_border_color #$A_HEX
visual_bell_color #$A_HEX

color0 #$SURF2_HEX
color8 #$BORDER_HEX
color1 #$A_HEX
color9 #$A_LIGHT
color2 #$K_C2
color10 #$K_C10
color3 #$K_C3
color11 #$K_C10
color4 #$K_C4
color12 #$K_C12
color5 #$K_C5
color13 #$A_LIGHT
color6 #$K_C6
color14 #$K_C14
color7 #$F_HEX
color15 #$F_HEX
EOF

# Recarga Kitty en caliente (SIGUSR1 relee la configuración).
if [[ $APPLY == 1 ]] && command -v pkill >/dev/null 2>&1; then
    pkill -USR1 -x kitty >/dev/null 2>&1 || true
fi

printf 'sync-theme-external: bordes + wofi + yazi + kitty actualizados (%s / %s / %s)\n' "$PRIMARY" "$FG" "$ACCENT" >&2
