#!/usr/bin/env bash
# ===========================================================
#  Quickshell Dots uninstaller
#  Restore recorded originals and archive installed copies.
# ===========================================================

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; PURPLE='\033[0;35m'; CYAN='\033[0;36m'
BOLD='\033[1m'; NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ASSUME_YES=0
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

pick() {
    if [ "$LANG_CODE" = "es" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi
}

info()    { echo -e "${BLUE}[INFO]${NC}  $(pick "$1" "$2")"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $(pick "$1" "$2")"; }

confirm() {
    local en="$1" es="$2" default="${3:-N}" answer="" prompt
    if [ "$ASSUME_YES" = "1" ]; then return 0; fi
    if [ ! -t 0 ]; then [ "$default" = "Y" ]; return; fi
    prompt="$(pick "$en" "$es")"
    read -rp "$prompt " answer || answer=""
    answer="${answer:-$default}"
    [[ "$answer" =~ ^[Yy]$ ]]
}

main() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -y|--yes) ASSUME_YES=1 ;;
            --lang)   LANG_MODE="${2:?en|es}"; shift ;;
            --lang=*) LANG_MODE="${1#*=}" ;;
            -h|--help)
                set_lang
                echo "$(pick "Usage: ./uninstall.sh [--yes] [--lang en|es]" "Uso: ./uninstall.sh [--yes] [--lang en|es]")"
                exit 0
                ;;
            *) warn "Unknown option: $1" "Opción desconocida: $1"; exit 2 ;;
        esac
        shift
    done
    set_lang

    echo ""
    echo -e "${PURPLE}${BOLD}$(pick "Quickshell Dots uninstaller" "Desinstalador de Quickshell Dots")${NC}"
    echo ""

    local mode=keep
    if confirm "Restore recorded originals? [Y/n]" "¿Restaurar los originales registrados? [Y/n]" Y; then
        mode=restore
    fi
    python3 "$SCRIPT_DIR/scripts/install-files.py" remove "$mode"
    info "Keeping user data, host settings, fonts and system files (including SDDM)." \
         "Se conservan datos, ajustes del equipo, fuentes y archivos del sistema (incluido SDDM)."

    echo ""
    echo -e "${GREEN}${BOLD}$(pick "Uninstall complete" "Desinstalación terminada")${NC}"
    echo -e "  $(pick "The repository is still at:" "El repositorio sigue en:") ${CYAN}$SCRIPT_DIR${NC}"
    echo -e "  $(pick "Wallpapers are still at:" "Las imágenes siguen en:") ${CYAN}${XDG_PICTURES_DIR:-$HOME/Pictures}/Wallpapers${NC}"
}

main "$@"
