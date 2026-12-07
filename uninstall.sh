#!/usr/bin/env bash
# ===========================================================
#  Quickshell Dots uninstaller
#  Removes the installed links and restores the latest
#  Hyprland backup. The repo and wallpapers are left intact.
# ===========================================================

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; PURPLE='\033[0;35m'; CYAN='\033[0;36m'
BOLD='\033[1m'; NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CONFIG_DIR="$CONFIG_HOME/quickshell"
HYPR_DIR="$CONFIG_HOME/hypr"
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
success() { echo -e "${GREEN}[ OK ]${NC}  $(pick "$1" "$2")"; }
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

run_root() {
    if [ "$(id -u)" -eq 0 ]; then "$@"
    elif command -v sudo &>/dev/null; then sudo "$@"
    elif command -v pkexec &>/dev/null; then pkexec "$@"
    else
        warn "No sudo/pkexec available" "No hay sudo/pkexec disponible"
        return 1
    fi
}

latest_backup() {
    local base="$1"
    ls -1d "$base".backup.* 2>/dev/null | sort -r | head -n 1 || true
}

uninstall_quickshell() {
    if [ -L "$CONFIG_DIR" ] && [ "$(readlink -f "$CONFIG_DIR" 2>/dev/null)" = "$SCRIPT_DIR" ]; then
        rm "$CONFIG_DIR"
        success "Link removed: $CONFIG_DIR" "Enlace eliminado: $CONFIG_DIR"
        local backup
        backup="$(latest_backup "$CONFIG_DIR")"
        if [ -n "$backup" ] && confirm "Restore the previous backup ($backup)? [Y/n]" "¿Restaurar el respaldo anterior ($backup)? [Y/n]" Y; then
            mv "$backup" "$CONFIG_DIR"
            success "Restored $CONFIG_DIR" "Restaurado $CONFIG_DIR"
        fi
    elif [ "$SCRIPT_DIR" = "$CONFIG_DIR" ]; then
        warn "This repo IS $CONFIG_DIR; move it elsewhere before uninstalling" \
             "Este repo ES $CONFIG_DIR; muévelo a otra ruta antes de desinstalar"
    elif [ -e "$CONFIG_DIR" ]; then
        if confirm "Also delete $CONFIG_DIR (copied config, not a symlink)? [y/N]" "¿Borrar también $CONFIG_DIR (config copiada, no symlink)? [y/N]" N; then
            rm -rf "$CONFIG_DIR"
            success "Deleted $CONFIG_DIR" "Eliminado $CONFIG_DIR"
        else
            info "Leaving $CONFIG_DIR untouched" "Se deja $CONFIG_DIR intacto"
        fi
    else
        info "No installation found at $CONFIG_DIR" "No hay instalación en $CONFIG_DIR"
    fi
}

uninstall_hypr() {
    local dest="$HYPR_DIR/hyprland.lua"
    if [ -L "$dest" ] && [ "$(readlink -f "$dest")" = "$(readlink -f "$SCRIPT_DIR/hypr/hyprland.lua")" ]; then
        rm "$dest"
        success "Link removed: $dest" "Enlace eliminado: $dest"
        local backup
        backup="$(latest_backup "$dest")"
        if [ -n "$backup" ]; then
            if confirm "Restore your previous configuration ($backup)? [Y/n]" "¿Restaurar tu configuración anterior ($backup)? [Y/n]" Y; then
                mv "$backup" "$dest"
                success "Restored $dest" "Restaurado $dest"
            fi
        fi
    else
        info "No Hyprland link to remove" "No hay enlace de Hyprland que quitar"
    fi

    if [ -e "$HYPR_DIR/quickshell-host.lua" ]; then
        info "Keeping $HYPR_DIR/quickshell-host.lua (your per-machine settings)" \
             "Se conserva $HYPR_DIR/quickshell-host.lua (tus ajustes por equipo)"
    fi
}

uninstall_sddm() {
    local dest="/usr/share/sddm/themes/quickshell"
    local conf="/etc/sddm.conf.d/quickshell.conf"
    [ -e "$dest" ] || [ -e "$conf" ] || return 0
    if confirm "Remove the SDDM theme and its config? (sudo) [y/N]" "¿Quitar el tema SDDM y su configuración? (sudo) [y/N]" N; then
        run_root rm -rf "$dest"
        run_root rm -f "$conf"
        success "SDDM theme removed" "Tema SDDM eliminado"
    else
        info "Leaving the SDDM theme installed" "Se deja el tema SDDM instalado"
    fi
}

main() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --lang=*) LANG_MODE="${arg#*=}" ;;
        esac
    done
    while [ $# -gt 0 ]; do
        case "$1" in
            -y|--yes) ASSUME_YES=1 ;;
            --lang)   LANG_MODE="${2:-auto}"; shift ;;
            -h|--help)
                set_lang
                echo "$(pick "Usage: ./uninstall.sh [--yes] [--lang en|es]" "Uso: ./uninstall.sh [--yes] [--lang en|es]")"
                exit 0
                ;;
            *) warn "Unknown option: $1" "Opción desconocida: $1" ;;
        esac
        shift
    done
    set_lang

    echo ""
    echo -e "${PURPLE}${BOLD}$(pick "Quickshell Dots uninstaller" "Desinstalador de Quickshell Dots")${NC}"
    echo ""

    if pidof quickshell &>/dev/null || pgrep -x quickshell &>/dev/null || pgrep -f "/bin/quickshell" &>/dev/null; then
        if confirm "Stop quickshell before uninstalling? [Y/n]" "¿Detener quickshell antes de desinstalar? [Y/n]" Y; then
            pkill -x quickshell 2>/dev/null || true
            pkill -f "/bin/quickshell" 2>/dev/null || true
            success "Quickshell stopped" "Quickshell detenido"
        fi
    fi

    uninstall_quickshell
    uninstall_hypr
    uninstall_sddm

    echo ""
    echo -e "${GREEN}${BOLD}$(pick "Uninstall complete" "Desinstalación terminada")${NC}"
    echo -e "  $(pick "The repository is still at:" "El repositorio sigue en:") ${CYAN}$SCRIPT_DIR${NC}"
    echo -e "  $(pick "Wallpapers are still at:" "Las imágenes siguen en:") ${CYAN}${XDG_PICTURES_DIR:-$HOME/Pictures}/Wallpapers${NC}"
}

main "$@"
