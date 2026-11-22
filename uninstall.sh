#!/usr/bin/env bash
# ===========================================================
#  Quickshell Dots uninstaller
#  Quita los symlinks instalados y restaura los backups más
#  recientes de Hyprland. No borra este repositorio ni tu
#  carpeta de wallpapers.
# ===========================================================

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; PURPLE='\033[0;35m'; CYAN='\033[0;36m'
BOLD='\033[1m'; NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[ OK ]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CONFIG_DIR="$CONFIG_HOME/quickshell"
HYPR_DIR="$CONFIG_HOME/hypr"
ASSUME_YES=0

confirm() {
    local prompt="$1" default="${2:-N}" answer=""
    if [ "$ASSUME_YES" = "1" ]; then return 0; fi
    if [ ! -t 0 ]; then [ "$default" = "Y" ]; return; fi
    read -rp "$prompt " answer || answer=""
    answer="${answer:-$default}"
    [[ "$answer" =~ ^[Yy]$ ]]
}

run_root() {
    if [ "$(id -u)" -eq 0 ]; then "$@"
    elif command -v sudo &>/dev/null; then sudo "$@"
    elif command -v pkexec &>/dev/null; then pkexec "$@"
    else warn "No hay sudo/pkexec"; return 1; fi
}

latest_backup() {
    local base="$1"
    ls -1d "$base".backup.* 2>/dev/null | sort -r | head -n 1 || true
}

uninstall_quickshell() {
    if [ -L "$CONFIG_DIR" ] && [ "$(readlink -f "$CONFIG_DIR" 2>/dev/null)" = "$SCRIPT_DIR" ]; then
        rm "$CONFIG_DIR"
        success "Enlace eliminado: $CONFIG_DIR"
        local backup
        backup="$(latest_backup "$CONFIG_DIR")"
        if [ -n "$backup" ] && confirm "¿Restaurar el respaldo anterior ($backup)? [Y/n]" "Y"; then
            mv "$backup" "$CONFIG_DIR"
            success "Restaurado $CONFIG_DIR"
        fi
    elif [ "$SCRIPT_DIR" = "$CONFIG_DIR" ]; then
        warn "Este repo ES $CONFIG_DIR; muévelo a otra ruta antes de desinstalar"
    elif [ -e "$CONFIG_DIR" ]; then
        if confirm "¿Borrar también $CONFIG_DIR (config copiada, no symlink)? [y/N]" "N"; then
            rm -rf "$CONFIG_DIR"
            success "Eliminado $CONFIG_DIR"
        else
            info "Se deja $CONFIG_DIR intacto"
        fi
    else
        info "No hay instalación en $CONFIG_DIR"
    fi
}

uninstall_hypr() {
    local dest="$HYPR_DIR/hyprland.lua"
    if [ -L "$dest" ] && [ "$(readlink -f "$dest")" = "$(readlink -f "$SCRIPT_DIR/hypr/hyprland.lua")" ]; then
        rm "$dest"
        success "Enlace eliminado: $dest"
        local backup
        backup="$(latest_backup "$dest")"
        if [ -n "$backup" ]; then
            if confirm "¿Restaurar tu configuración anterior ($backup)? [Y/n]" "Y"; then
                mv "$backup" "$dest"
                success "Restaurado $dest"
            fi
        fi
    else
        info "No hay enlace de Hyprland que quitar"
    fi

    if [ -e "$HYPR_DIR/quickshell-host.lua" ]; then
        info "Se conserva $HYPR_DIR/quickshell-host.lua (tus ajustes por equipo)"
    fi
}

uninstall_sddm() {
    local dest="/usr/share/sddm/themes/quickshell"
    local conf="/etc/sddm.conf.d/quickshell.conf"
    [ -e "$dest" ] || [ -e "$conf" ] || return 0
    if confirm "¿Quitar el tema SDDM y su configuración? (sudo) [y/N]" "N"; then
        run_root rm -rf "$dest"
        run_root rm -f "$conf"
        success "Tema SDDM eliminado"
    else
        info "Se deja el tema SDDM instalado"
    fi
}

main() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -y|--yes) ASSUME_YES=1 ;;
            -h|--help)
                echo "Usage: ./uninstall.sh [--yes]"
                exit 0
                ;;
            *) warn "Opción desconocida: $1" ;;
        esac
        shift
    done

    echo ""
    echo -e "${PURPLE}${BOLD}Quickshell Dots uninstaller${NC}"
    echo ""

    if pidof quickshell &>/dev/null || pgrep -x quickshell &>/dev/null || pgrep -f "/bin/quickshell" &>/dev/null; then
        if confirm "¿Detener quickshell antes de desinstalar? [Y/n]" "Y"; then
            pkill -x quickshell 2>/dev/null || true
            pkill -f "/bin/quickshell" 2>/dev/null || true
            success "Quickshell detenido"
        fi
    fi

    uninstall_quickshell
    uninstall_hypr
    uninstall_sddm

    echo ""
    echo -e "${GREEN}${BOLD}Desinstalación terminada${NC}"
    echo -e "  El repositorio sigue en: ${CYAN}$SCRIPT_DIR${NC}"
    echo -e "  Imágenes en: ${CYAN}${XDG_PICTURES_DIR:-$HOME/Pictures}/Wallpapers${NC}"
}

main "$@"
