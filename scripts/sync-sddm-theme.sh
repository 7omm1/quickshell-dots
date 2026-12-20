#!/usr/bin/env bash
# Sync the installed SDDM theme with the shell's current colour theme.
#
# The shell stores its active theme in ~/.cache/quickshell_theme. This script
# reads that file, maps the theme to its three colours (bg / fg / accent) and
# writes them to the SDDM theme's theme.conf, so the login screen follows the
# desktop without hand-editing QML.
#
# Usage:
#   ./scripts/sync-sddm-theme.sh                 # update the installed theme
#   ./scripts/sync-sddm-theme.sh --conf-only     # only rewrite theme.conf
#   ./scripts/sync-sddm-theme.sh --print         # print theme.conf to stdout
#   ./scripts/sync-sddm-theme.sh --theme aubergine-amber
#   ./scripts/sync-sddm-theme.sh --dest /tmp/theme-preview
#
# After changing the theme from the shell, run it again (it needs root only to
# write under /usr/share, and will use sudo/pkexec when available).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
SRC="$REPO_DIR/sddm-theme-quickshell"

CACHE="${HOME}/.cache/quickshell_theme"
DEST="/usr/share/sddm/themes/quickshell"
THEME_OVERRIDE=""
PRINT_ONLY=0
CONF_ONLY=0

usage() {
    sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die() {
    echo "sync-sddm-theme: $*" >&2
    exit 1
}

say() {
    echo "  $*"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --cache)     CACHE="${2:?--cache needs a path}"; shift 2 ;;
        --dest)      DEST="${2:?--dest needs a path}"; shift 2 ;;
        --theme)     THEME_OVERRIDE="${2:?--theme needs a name}"; shift 2 ;;
        --print)     PRINT_ONLY=1; shift ;;
        --conf-only) CONF_ONLY=1; shift ;;
        -h|--help)   usage; exit 0 ;;
        *)           die "unknown option: $1 (try --help)" ;;
    esac
done

[ -d "$SRC" ] || die "theme source not found: $SRC"

theme_id="$THEME_OVERRIDE"
if [ -z "$theme_id" ] && [ -r "$CACHE" ]; then
    theme_id="$(head -n 1 "$CACHE" | tr -d '[:space:]')"
fi
[ -n "$theme_id" ] || theme_id="forest-vermilion"

# The three-colour palettes mirror services/Theme.qml. `pywal` (and anything
# unknown) falls back to the default theme rather than guessing.
case "$theme_id" in
    forest-vermilion) bg="#EEE2CB"; fg="#1B4532"; accent="#EE4129"; accent_fg="#EEE2CB" ;;
    aubergine-amber)  bg="#2B1C33"; fg="#D9D3CC"; accent="#FF8C12"; accent_fg="#2B1C33" ;;
    midnight-lime)    bg="#8E7FE3"; fg="#1E1830"; accent="#C6FF24"; accent_fg="#1E1830" ;;
    ocean-coral)      bg="#102B46"; fg="#DCEFF4"; accent="#FF755C"; accent_fg="#102B46" ;;
    sand-teal)        bg="#F2D3A2"; fg="#372E3C"; accent="#087F8C"; accent_fg="#F2D3A2" ;;
    *)
        bg="#EEE2CB"; fg="#1B4532"; accent="#EE4129"; accent_fg="#EEE2CB"
        echo "sync-sddm-theme: tema '$theme_id' sin paleta propia; uso forest-vermilion" >&2
        ;;
esac

conf() {
    cat <<EOF
[General]
background=background.jpg
bg=$bg
fg=$fg
accent=$accent
accentFg=$accent_fg
EOF
}

if [ "$PRINT_ONLY" = "1" ]; then
    conf
    exit 0
fi

run_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo &>/dev/null; then
        sudo "$@"
    elif command -v pkexec &>/dev/null; then
        pkexec "$@"
    else
        die "need root to write $DEST (install sudo or run as root)"
    fi
}

# True when this user can create/write the destination directly.
dest_writable() {
    mkdir -p "$DEST" 2>/dev/null && [ -w "$DEST" ]
}

# Copy the theme files only when the destination is writable without root;
# otherwise let run_root handle it. theme.conf is written afterwards so the
# generated palette always wins over the copy shipped in the repo.
if [ "$CONF_ONLY" = "0" ]; then
    if dest_writable; then
        cp -r "$SRC"/. "$DEST"/
    else
        run_root mkdir -p "$DEST"
        run_root cp -r "$SRC"/. "$DEST"/
    fi
    say "tema copiado en $DEST"
fi

if dest_writable; then
    conf > "$DEST/theme.conf"
else
    conf | run_root tee "$DEST/theme.conf" >/dev/null
fi

say "theme.conf actualizado ($theme_id: $bg / $fg / $accent)"
say "cierra sesión para verlo; prueba antes con:"
say "  QT_QPA_PLATFORM=xcb sddm-greeter-qt6 --test-mode --theme $DEST"
