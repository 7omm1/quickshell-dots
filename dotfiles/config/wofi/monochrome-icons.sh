#!/usr/bin/env bash
# Genera un tema de iconos en escala de grises para wofi.
# Vuelve a ejecutarlo cuando instales/quites aplicaciones.
set -euo pipefail

THEME_NAME="wofi-mono"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
THEME_DIR="$DATA_HOME/icons/$THEME_NAME"

# Directorios donde GTK busca iconos.
IFS=':' read -r -a XDG_DIRS <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
ICON_ROOTS=()
for d in "${XDG_DIRS[@]}" "$DATA_HOME" "$HOME/.icons"; do
    [ -d "$d/icons" ] && ICON_ROOTS+=("$d/icons")
done

declare -A BEST=()
declare -A BEST_RANK=()

rank_of() {
    local f="$1" size
    case "$f" in
        */scalable/apps/*.svg) echo 100000 ;;
        *.png)
            size=$(sed -n 's#.*/\([0-9]\+\)x\1/apps/.*#\1#p' <<< "$f")
            echo "${size:-0}"
            ;;
        *.svg) echo 8000 ;;
        *.xpm) echo 10 ;;
        *.ico) echo 5 ;;
        *) echo 1 ;;
    esac
}

# Recorre todos los iconos de aplicaciones y se queda con la mejor versión
# de cada nombre (SVG escalable o el PNG de mayor tamaño).
while IFS= read -r -d '' file; do
    # Los iconos simbólicos los sigue gestionando Adwaita/GTK.
    case "$file" in
        */symbolic/*) continue ;;
    esac

    base="${file##*/}"
    name="${base%.*}"
    case "$name" in
        .*|*-symbolic) continue ;;
    esac

    rank=$(rank_of "$file")
    prev="${BEST_RANK[$name]:-}"
    if [[ -z "$prev" || "$rank" -gt "$prev" ]]; then
        BEST["$name"]="$file"
        BEST_RANK["$name"]="$rank"
    fi
done < <(find -L "${ICON_ROOTS[@]}" -type f \
    \( -path '*/apps/*.png' -o -path '*/apps/*.svg' \
       -o -path '*/apps/*.xpm' -o -path '*/apps/*.ico' \) \
    -print0 2>/dev/null)

if [[ ${#BEST[@]} -eq 0 ]]; then
    echo "No se encontraron iconos de aplicaciones." >&2
    exit 1
fi

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

mkdir -p "$tmpdir/24x24/apps" "$tmpdir/48x48/apps" "$tmpdir/96x96/apps"

count=0
for name in "${!BEST[@]}"; do
    src="${BEST[$name]}"
    ok=1
    for size in 24 48 96; do
        if ! magick -background none "$src" \
            -resize "${size}x${size}" \
            -colorspace Gray \
            -strip \
            "$tmpdir/${size}x${size}/apps/${name}.png" 2>/dev/null; then
            ok=0
            break
        fi
    done
    if [[ "$ok" -eq 1 ]]; then
        count=$((count + 1))
    fi
done

cat > "$tmpdir/index.theme" <<'EOF'
[Icon Theme]
Name=wofi-mono
Comment=Iconos en escala de grises para wofi
Inherits=Adwaita,hicolor
Directories=24x24/apps,48x48/apps,96x96/apps

[24x24/apps]
Size=24
Type=Fixed
Context=Apps

[48x48/apps]
Size=48
Type=Fixed
Context=Apps

[96x96/apps]
Size=96
Type=Fixed
Context=Apps
EOF

mkdir -p "$DATA_HOME/icons"
if [[ -e $THEME_DIR || -L $THEME_DIR ]]; then
    backup=$(mktemp -d "$THEME_DIR.backup.XXXXXXXX")
    mv -T -- "$THEME_DIR" "$backup/original"
fi
mv -T -- "$tmpdir" "$THEME_DIR"
trap - EXIT

echo "Tema '$THEME_NAME' generado en $THEME_DIR ($count iconos)."
