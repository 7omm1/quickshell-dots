#!/usr/bin/env bash
# ===========================================================
#  Quickshell Dots updater
#  Pulls the latest changes and re-links everything with
#  install.sh --update.
#
#  Usage: ./update.sh [--lang en|es] [install.sh options]
# ===========================================================

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LANG_MODE="auto"
LANG_CODE="en"

set_lang() {
    case "$LANG_MODE" in
        en|es) LANG_CODE="$LANG_MODE" ;;
        *)
            case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in
                es*|*_ES*|*_es*|*_ES.*) LANG_CODE="es" ;;
                *) LANG_CODE="en" ;;
            esac
            ;;
    esac
}

say() {
    if [ "$LANG_CODE" = "es" ]; then echo -e "$2"; else echo -e "$1"; fi
}

args=()
while [ $# -gt 0 ]; do
    case "$1" in
        --lang)   LANG_MODE="${2:-auto}"; shift ;;
        --lang=*) LANG_MODE="${1#*=}" ;;
        *)        args+=("$1") ;;
    esac
    shift
done
set_lang

cd "$DIR"

say "Quickshell Dots updater" "Actualizador de Quickshell Dots"
echo ""

if git -C "$DIR" rev-parse --git-dir >/dev/null 2>&1; then
    if [ -n "$(git -C "$DIR" status --porcelain 2>/dev/null)" ]; then
        say "Local changes detected. Commit or stash them first; nothing was updated." \
            "Hay cambios locales. Haz commit o guárdalos primero; no se actualizó nada."
        exit 1
    fi

    say "Pulling the latest changes..." "Descargando los últimos cambios..."
    if ! git -C "$DIR" pull --ff-only; then
        say "git pull failed. Resolve it manually and try again." \
            "git pull falló. Resuélvelo a mano y vuelve a intentarlo."
        exit 1
    fi
else
    say "This is not a git clone; only re-linking the current files." \
        "Esto no es un clon de git; solo vuelvo a enlazar los archivos actuales."
fi

echo ""
export QS_DOTS_SELF_UPDATED=1
exec "$DIR/install.sh" --update --lang "$LANG_CODE" "${args[@]}"
