#!/usr/bin/env bash
# ===========================================================
#  Quickshell Dots installer
#  Hyprland + Quickshell desktop for Arch, Debian/Ubuntu,
#  Fedora, openSUSE and NixOS.
#
#  Installs distro packages, links the shell/Hyprland/app
#  configs and optionally installs the Nerd Font and SDDM
#  theme. On NixOS it never writes to /usr or /lib.
#
#  Run ./install.sh --help for the options.
#  Ejecuta ./install.sh --help para ver las opciones.
# ===========================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CONFIG_DIR="$CONFIG_HOME/quickshell"
HYPR_DIR="$CONFIG_HOME/hypr"
FONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
WALLPAPER_DIR="${XDG_PICTURES_DIR:-$HOME/Pictures}/Wallpapers"
STAMP="$(date +%Y%m%d_%H%M%S)"

UPDATE_ONLY=0
ASSUME_YES=0
RESTART="1"
USE_SYMLINK=1
DEPS_MODE="ask"      # ask | yes | no
HYPR_MODE="ask"      # ask | yes | no
SDDM_MODE="ask"      # ask | yes | no
DOTFILES_MODE="ask"  # ask | yes | no
FONT_MODE="ask"      # ask | yes | no
ACTION="installed"
DISTRO=""
LANG_MODE="auto"     # auto | en | es
LANG_CODE="en"

# ---------------------------------------------------------------------------
# Translations (English / Spanish)
# ---------------------------------------------------------------------------

declare -A MSG=(
    [en_root_needed]="Root (sudo/pkexec) is required for: %s"
    [es_root_needed]="Se necesita root (sudo/pkexec) para: %s"
    [en_unknown_option]="Unknown option: %s"
    [es_unknown_option]="Opción desconocida: %s"

    [en_apt_update_failed]="apt-get update failed; continuing with the current lists"
    [es_apt_update_failed]="apt-get update falló; continúo con las listas actuales"
    [en_unknown_distro]="Unrecognized distro; install the dependencies manually:"
    [es_unknown_distro]="Distro no reconocida; instala las dependencias a mano:"
    [en_confirm_pkgs]="Install the system packages with your package manager? [Y/n]"
    [es_confirm_pkgs]="¿Instalar los paquetes del sistema con el gestor de tu distro? [Y/n]"
    [en_skip_pkgs]="Skipping package installation"
    [es_skip_pkgs]="Omito la instalación de paquetes"
    [en_installing_core]="Installing base dependencies..."
    [es_installing_core]="Instalando dependencias base..."
    [en_core_failed]="Some base packages could not be installed; check the messages above"
    [es_core_failed]="Algunos paquetes base no se pudieron instalar; revisa los avisos de arriba"
    [en_installing_hypr]="Installing Hyprland..."
    [es_installing_hypr]="Instalando Hyprland..."
    [en_hypr_failed]="Hyprland is not in your distro repos; install it from the official repo/COPR"
    [es_hypr_failed]="Hyprland no está en los repos de tu distro; instálalo desde el repo/COPR oficial"
    [en_confirm_optional]="Install optional packages (printers, casting, recorders, dictation)? [Y/n]"
    [es_confirm_optional]="¿Instalar paquetes opcionales (impresoras, casting, grabadores, dictado)? [Y/n]"
    [en_installing_optional]="Installing optional dependencies (missing ones are skipped)..."
    [es_installing_optional]="Instalando dependencias opcionales (los que no existan se omiten)..."
    [en_optional_done]="Optional packages processed"
    [es_optional_done]="Paquetes opcionales procesados"
    [en_installing_qs]="Trying to install Quickshell with the package manager..."
    [es_installing_qs]="Intentando instalar Quickshell con el gestor de paquetes..."
    [en_installing_aur]="Installing Quickshell from the AUR with %s..."
    [es_installing_aur]="Instalando Quickshell desde AUR con %s..."

    [en_nixos_profile_confirm]="Install quickshell in your user profile with nix profile? [Y/n]"
    [es_nixos_profile_confirm]="¿Instalar quickshell en tu perfil de usuario con nix profile? [Y/n]"
    [en_nixos_profile_failed]="Could not install quickshell with nix profile"
    [es_nixos_profile_failed]="No se pudo instalar quickshell con nix profile"
    [en_nixos_services]="Printing/casting services: import %s"
    [es_nixos_services]="Servicios de impresión/casting: importa %s"

    [en_dep_found]="%s found"
    [es_dep_found]="%s encontrado"
    [en_dep_missing]="%s not found (required)"
    [es_dep_missing]="%s no encontrado (requerido)"
    [en_required_missing]="Missing required dependencies: %s"
    [es_required_missing]="Faltan dependencias requeridas: %s"
    [en_optional_missing]="Optional dependencies not found: %s"
    [es_optional_missing]="Opcionales no encontrados: %s"

    [en_font_installed]="JetBrainsMono Nerd Font already installed"
    [es_font_installed]="JetBrainsMono Nerd Font ya está instalada"
    [en_font_missing]="JetBrainsMono Nerd Font not found (the shell needs it for icons)"
    [es_font_missing]="No se encontró JetBrainsMono Nerd Font (la shell la necesita para los iconos)"
    [en_font_confirm]="Install JetBrainsMono Nerd Font? [Y/n]"
    [es_font_confirm]="¿Instalar JetBrainsMono Nerd Font? [Y/n]"
    [en_font_skip]="Skipping font installation (the shell needs this font for icons)"
    [es_font_skip]="Omito la instalación de la fuente (la shell la necesita para los iconos)"
    [en_font_downloading]="Downloading JetBrainsMono Nerd Font..."
    [es_font_downloading]="Descargando JetBrainsMono Nerd Font..."
    [en_font_no_curl]="Neither curl nor wget found; install the font manually"
    [es_font_no_curl]="No se encontró curl ni wget; instala la fuente manualmente"
    [en_font_no_extract]="No unzip, bsdtar or python3 available to extract the font"
    [es_font_no_extract]="No hay unzip, bsdtar ni python3 para extraer la fuente"
    [en_font_done]="Font installed"
    [es_font_done]="Fuente instalada"

    [en_backup]="Backup: %s"
    [es_backup]="Copia de seguridad: %s"
    [en_local_changes]="Local changes detected in %s"
    [es_local_changes]="Cambios locales detectados en %s"
    [en_skip_git_update]="Skipping git update; commit or stash your changes and run this script again"
    [es_skip_git_update]="Omito la actualización git; haz commit o guarda tus cambios y vuelve a ejecutar"
    [en_pulling]="Pulling the latest changes in %s"
    [es_pulling]="Descargando los últimos cambios en %s"
    [en_pull_failed]="git pull failed in %s"
    [es_pull_failed]="git pull falló en %s"
    [en_resolve_manual]="Resolve it manually (git status / git stash / git pull) and restart the shell."
    [es_resolve_manual]="Resuélvelo a mano (git status / git stash / git pull) y reinicia la shell."
    [en_up_to_date]="Already up to date (%s)"
    [es_up_to_date]="Ya está actualizado (%s)"
    [en_updated]="Updated %s -> %s"
    [es_updated]="Actualizado %s -> %s"

    [en_config_copied]="Configuration copied to %s"
    [es_config_copied]="Configuración copiada a %s"
    [en_repo_at]="Repo already lives at %s"
    [es_repo_at]="El repo ya está en %s"
    [en_already_points]="%s already points to this repo"
    [es_already_points]="%s ya apunta a este repo"
    [en_repointing]="Repointing %s -> %s"
    [es_repointing]="Reapuntando %s -> %s"
    [en_linked]="Linked %s -> %s"
    [es_linked]="Enlazado %s -> %s"
    [en_existing_nonqs]="Existing non-Quickshell folder at %s"
    [es_existing_nonqs]="Hay una carpeta que no es de Quickshell en %s"
    [en_existing_install]="Existing installation found at %s"
    [es_existing_install]="Instalación existente encontrada en %s"
    [en_confirm_backup_use]="Back it up and use this repo instead? [Y/n]"
    [es_confirm_backup_use]="¿Respaldarla y usar este repo en su lugar? [Y/n]"
    [en_skip_config]="Skipping configuration install"
    [es_skip_config]="Omito la instalación de la configuración"

    [en_skip_dotfiles]="Skipping app configs"
    [es_skip_dotfiles]="Omito las configs de aplicaciones"
    [en_confirm_dotfiles]="Install configs for wofi, kitty, nvim, zsh, yazi, cava, btop and GTK/Qt? [Y/n]"
    [es_confirm_dotfiles]="¿Instalar configs de wofi, kitty, nvim, zsh, yazi, cava, btop y GTK/Qt? [Y/n]"
    [en_dotfiles_linked]="App configs linked (wofi, kitty, nvim, cava, yazi, btop, GTK/Qt)"
    [es_dotfiles_linked]="Configs de aplicaciones enlazadas (wofi, kitty, nvim, cava, yazi, btop, GTK/Qt)"
    [en_zsh_linked]="zsh: %s"
    [es_zsh_linked]="zsh: %s"
    [en_wofi_plugin_ok]="wofi-hover plugin built"
    [es_wofi_plugin_ok]="Plugin wofi-hover compilado"
    [en_wofi_plugin_fail]="Could not build wofi-hover; wofi works without mouse-follow"
    [es_wofi_plugin_fail]="No se pudo compilar wofi-hover; wofi funciona sin seguir al ratón"
    [en_wofi_no_gcc]="gcc not found: wofi works without mouse-follow"
    [es_wofi_no_gcc]="gcc no encontrado: wofi funciona sin seguir al ratón"
    [en_wofi_icons_ok]="wofi-mono icon theme generated"
    [es_wofi_icons_ok]="Tema de iconos wofi-mono generado"
    [en_zsh_chsh]="To use zsh by default: chsh -s %s"
    [es_zsh_chsh]="Para usar zsh por defecto: chsh -s %s"
    [en_compat]="%s -> %s (compatibility alias for %s)"
    [es_compat]="%s -> %s (alias de compatibilidad para %s)"

    [en_hypr_found]="Hyprland config found at %s"
    [es_hypr_found]="Configuración de Hyprland encontrada en %s"
    [en_hypr_replace_confirm]="Replace it with the Quickshell Dots config (a backup is kept)? [Y/n]"
    [es_hypr_replace_confirm]="¿Reemplazarla por la de Quickshell Dots (se guarda copia)? [Y/n]"
    [en_hypr_install_confirm]="Install the Hyprland config too (keybinds, rules, animations)? [Y/n]"
    [es_hypr_install_confirm]="¿Instalar también la configuración de Hyprland (keybinds, reglas, animaciones)? [Y/n]"
    [en_skip_hypr]="Skipping the Hyprland config"
    [es_skip_hypr]="Omito la configuración de Hyprland"
    [en_hypr_linked]="Hyprland config already linked"
    [es_hypr_linked]="La configuración de Hyprland ya está enlazada"
    [en_hypr_link]="Linked %s"
    [es_hypr_link]="Enlazado %s"
    [en_hypr_copied]="Copied %s"
    [es_hypr_copied]="Copiado %s"
    [en_hypr_host_created]="Created %s (edit it: monitors, keyboard, GPU)"
    [es_hypr_host_created]="Creado %s (edítalo: monitores, teclado, GPU)"
    [en_hypr_host_present]="Host overrides already present: %s"
    [es_hypr_host_present]="Ajustes por equipo ya presentes: %s"

    [en_reload_confirm]="Reload Hyprland now to apply the changes? [Y/n]"
    [es_reload_confirm]="¿Recargar Hyprland ahora para aplicar los cambios? [Y/n]"
    [en_reloaded]="Hyprland reloaded"
    [es_reloaded]="Hyprland recargado"
    [en_reload_failed]="hyprctl reload failed"
    [es_reload_failed]="hyprctl reload falló"

    [en_restarting]="Restarting quickshell to load the updated code"
    [es_restarting]="Reiniciando quickshell para cargar el código actualizado"
    [en_restarted]="Quickshell restarted"
    [es_restarted]="Quickshell reiniciado"
    [en_no_wayland]="No Wayland session detected; start quickshell inside your session"
    [es_no_wayland]="No se detectó una sesión Wayland; inicia quickshell dentro de tu sesión"

    [en_sddm_confirm]="Install/update the SDDM theme? (requires sudo) [y/N]"
    [es_sddm_confirm]="¿Instalar/actualizar el tema SDDM? (requiere sudo) [y/N]"
    [en_sddm_skip]="Skipping the SDDM theme"
    [es_sddm_skip]="Omito el tema SDDM"
    [en_sddm_copy_confirm]="Copy the module to /etc/nixos/quickshell-sddm.nix? [y/N]"
    [es_sddm_copy_confirm]="¿Copiar el módulo a /etc/nixos/quickshell-sddm.nix? [y/N]"
    [en_sddm_module_copied]="Module copied; add the import and run nixos-rebuild switch"
    [es_sddm_module_copied]="Módulo copiado; añade el import y ejecuta nixos-rebuild switch"
    [en_sddm_not_detected]="SDDM is not installed; the theme was copied but NOT activated"
    [es_sddm_not_detected]="SDDM no está instalado; el tema se copió pero NO se activó"
    [en_sddm_pkg_confirm]="SDDM is not installed. Install it now? [Y/n]"
    [es_sddm_pkg_confirm]="SDDM no está instalado. ¿Instalarlo ahora? [S/n]"
    [en_sddm_pkg_installed]="SDDM installed"
    [es_sddm_pkg_installed]="SDDM instalado"
    [en_sddm_pkg_failed]="Could not install SDDM; install it and rerun ./install.sh --sddm"
    [es_sddm_pkg_failed]="No se pudo instalar SDDM; instálalo y vuelve a ejecutar ./install.sh --sddm"
    [en_sddm_enable_hint]="Enable it as the login manager: sudo systemctl enable sddm"
    [es_sddm_enable_hint]="Actívalo como gestor de login: sudo systemctl enable sddm"
    [en_sddm_test_hint]="Preview the theme: QT_QPA_PLATFORM=xcb sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/quickshell"
    [es_sddm_test_hint]="Previsualiza el tema: QT_QPA_PLATFORM=xcb sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/quickshell"
    [en_sddm_installed]="SDDM theme installed at %s"
    [es_sddm_installed]="Tema SDDM instalado en %s"
    [en_sddm_activated]="Theme enabled in /etc/sddm.conf.d/quickshell.conf"
    [es_sddm_activated]="Tema activado en /etc/sddm.conf.d/quickshell.conf"

    [en_wallpaper_ready]="Wallpaper directory ready: %s"
    [es_wallpaper_ready]="Carpeta de fondos lista: %s"
    [en_data_ready]="Data directory ready"
    [es_data_ready]="Carpeta de datos lista"

    [en_no_existing]="No existing installation found; running a normal install"
    [es_no_existing]="No hay instalación existente; hago una instalación normal"
    [en_detected]="Detected distro family: %s"
    [es_detected]="Familia de distro detectada: %s"
    [en_install_missing]="Install the missing packages with your package manager? [Y/n]"
    [es_install_missing]="¿Instalar los paquetes que faltan con el gestor de tu distro? [Y/n]"

    [en_qs_found]="Quickshell found"
    [es_qs_found]="Quickshell encontrado"
    [en_qs_not_found]="Quickshell not found"
    [es_qs_not_found]="Quickshell no encontrado"
    [en_docs]="Docs: https://quickshell.outfoxxed.me/docs/getting-started"
    [es_docs]="Documentación: https://quickshell.outfoxxed.me/docs/getting-started"
    [en_hyprland_found]="Hyprland found"
    [es_hyprland_found]="Hyprland encontrado"
    [en_hyprland_not_found]="Hyprland not found: the shell needs its workspaces, IPC and capture API"
    [es_hyprland_not_found]="Hyprland no encontrado: la shell necesita sus workspaces, IPC y API de captura"

    [en_hint_nixos_add]="Add to configuration.nix:"
    [es_hint_nixos_add]="Añade a configuration.nix:"
    [en_hint_nixos_noroot]="Or install quickshell without root: nix profile add nixpkgs#quickshell"
    [es_hint_nixos_noroot]="O instala quickshell sin root: nix profile add nixpkgs#quickshell"
    [en_hint_fedora_note]="quickshell and recorders: COPR or build from source (see official docs)"
    [es_hint_fedora_note]="quickshell y los grabadores: COPR o compilar (ver docs oficiales)"
    [en_hint_debian_note]="hyprland and quickshell: recent repos or build from source (see wiki/docs)"
    [es_hint_debian_note]="hyprland y quickshell: repos recientes o compilar (ver wiki/docs)"
    [en_hint_opensuse_note]="quickshell: see official docs"
    [es_hint_opensuse_note]="quickshell: ver docs oficiales"
    [en_hint_unknown]="Install Hyprland, Quickshell and their dependencies for your distro."
    [es_hint_unknown]="Instala Hyprland, Quickshell y sus dependencias para tu distro."
)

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

t() {
    local key="$1"; shift
    local fmt="${MSG[${LANG_CODE}_${key}]:-${MSG[en_${key}]:-$key}}"
    if [ "$#" -gt 0 ]; then
        # shellcheck disable=SC2059
        printf "$fmt" "$@"
    else
        printf '%s' "$fmt"
    fi
}

info()    { echo -e "${BLUE}[INFO]${NC}  $(t "$@")"; }
success() { echo -e "${GREEN}[ OK ]${NC}  $(t "$@")"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $(t "$@")"; }
error()   { echo -e "${RED}[FAIL]${NC}  $(t "$@")"; }

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

usage() {
    if [ "$LANG_CODE" = "es" ]; then
        printf '%b\n' "$(cat <<EOF
${PURPLE}${BOLD}Quickshell Dots — instalador${NC}

Uso: ./install.sh [opciones]

Opciones:
  -u, --update       Actualizar una instalación existente (git pull + reinicio).
                     Omite las preguntas de dependencias/fuente/SDDM.
  -y, --yes          Responder "sí" a todas las preguntas.
      --deps         Instalar los paquetes del sistema que necesita la shell.
      --no-deps      No tocar paquetes.
      --hypr         Instalar/actualizar la config de Hyprland (con copia).
      --no-hypr      No tocar ~/.config/hypr.
      --sddm         Instalar/actualizar el tema de login SDDM (instala
                     el paquete sddm si falta).
      --no-sddm      Omitir el tema SDDM.
      --dotfiles     Instalar/actualizar las configs de apps (wofi, kitty, nvim, zsh...).
      --no-dotfiles  No tocar las carpetas de ~/.config.
      --no-font      Omitir la fuente JetBrainsMono Nerd Font.
      --copy         Copiar archivos en vez de crear symlinks.
      --no-restart   No reiniciar un quickshell en ejecución.
      --lang en|es   Elegir idioma (por defecto: según LANG).
      --uninstall    Quitar los enlaces/config instalados.
  -h, --help         Mostrar esta ayuda.

Rutas instaladas:
  shell      $CONFIG_DIR
  hyprland   $HYPR_DIR/hyprland.lua  +  $HYPR_DIR/quickshell-host.lua
  sddm       /usr/share/sddm/themes/quickshell (excepto en NixOS)
EOF
)"
    else
        printf '%b\n' "$(cat <<EOF
${PURPLE}${BOLD}Quickshell Dots installer${NC}

Usage: ./install.sh [options]

Options:
  -u, --update       Update an existing installation (git pull + restart).
                     Skips dependency/font/SDDM prompts.
  -y, --yes          Assume "yes" for every prompt.
      --deps         Install the distro packages the shell needs.
      --no-deps      Do not touch packages.
      --hypr         Install/update the Hyprland config (with backup).
      --no-hypr      Do not touch ~/.config/hypr.
      --sddm         Install/update the SDDM login theme (installs the
                     sddm package if it is missing).
      --no-sddm      Skip the SDDM theme.
      --dotfiles     Install/update the app configs (wofi, kitty, nvim, zsh...).
      --no-dotfiles  Leave ~/.config app folders untouched.
      --no-font      Skip the JetBrainsMono Nerd Font.
      --copy         Copy files instead of creating symlinks.
      --no-restart   Do not restart a running quickshell.
      --lang en|es   Choose language (default: from LANG).
      --uninstall    Remove the installed links/config.
  -h, --help         Show this help.

Installed paths:
  shell      $CONFIG_DIR
  hyprland   $HYPR_DIR/hyprland.lua  +  $HYPR_DIR/quickshell-host.lua
  sddm       /usr/share/sddm/themes/quickshell (except on NixOS)
EOF
)"
    fi
}

confirm() {
    local key="$1" default="${2:-Y}" answer=""
    if [ "$ASSUME_YES" = "1" ]; then
        return 0
    fi
    if [ ! -t 0 ]; then
        [ "$default" = "Y" ]
        return
    fi
    read -rp "$(t "$key") " answer || answer=""
    answer="${answer:-$default}"
    [[ "$answer" =~ ^[Yy]$ ]]
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -u|--update)   UPDATE_ONLY=1 ;;
            -y|--yes)      ASSUME_YES=1 ;;
            --deps)        DEPS_MODE="yes" ;;
            --no-deps)     DEPS_MODE="no" ;;
            --hypr)        HYPR_MODE="yes" ;;
            --no-hypr)     HYPR_MODE="no" ;;
            --sddm)        SDDM_MODE="yes" ;;
            --no-sddm)     SDDM_MODE="no" ;;
            --dotfiles)    DOTFILES_MODE="yes" ;;
            --no-dotfiles) DOTFILES_MODE="no" ;;
            --no-font)     FONT_MODE="no" ;;
            --copy)        USE_SYMLINK=0 ;;
            --no-restart)  RESTART="0" ;;
            --lang)        LANG_MODE="${2:-auto}"; shift; set_lang ;;
            --lang=*)      LANG_MODE="${1#*=}"; set_lang ;;
            --uninstall)
                shift
                local extra=()
                [ "$ASSUME_YES" = "1" ] && extra=(-y)
                exec "$SCRIPT_DIR/uninstall.sh" "${extra[@]}" "$@"
                ;;
            -h|--help)     set_lang; usage; exit 0 ;;
            *)
                error unknown_option "$1"
                usage
                exit 2
                ;;
        esac
        shift
    done

    if [ "$UPDATE_ONLY" = "1" ]; then
        [ "$DEPS_MODE" = "ask" ] && DEPS_MODE="no" || true
        [ "$HYPR_MODE" = "ask" ] && HYPR_MODE="no" || true
        [ "$SDDM_MODE" = "ask" ] && SDDM_MODE="no" || true
        [ "$DOTFILES_MODE" = "ask" ] && DOTFILES_MODE="yes" || true
        [ "$FONT_MODE" = "ask" ] && FONT_MODE="no" || true
    fi
}

run_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo &>/dev/null; then
        sudo "$@"
    elif command -v pkexec &>/dev/null; then
        pkexec "$@"
    else
        error root_needed "$*"
        return 1
    fi
}

is_git_repo() {
    git -C "$1" rev-parse --git-dir &>/dev/null
}

normalize_remote() {
    local url="$1"
    url="${url%%/}"
    url="${url%.git}"
    echo "$url"
}

same_remote() {
    local a b
    a="$(git -C "$1" remote get-url origin 2>/dev/null || true)"
    b="$(git -C "$2" remote get-url origin 2>/dev/null || true)"
    [ -n "$a" ] && [ -n "$b" ] || return 1
    [ "$(normalize_remote "$a")" = "$(normalize_remote "$b")" ]
}

# ---------------------------------------------------------------------------
# Distro detection
# ---------------------------------------------------------------------------

detect_distro() {
    local id="" like=""
    if [ -f /etc/os-release ]; then
        id="$(. /etc/os-release; echo "${ID:-unknown}")"
        like="$(. /etc/os-release; echo "${ID_LIKE:-}")"
    fi

    case "$id" in
        arch|endeavouros|manjaro|cachyos|garuda|arcolinux|artix) echo "arch" ;;
        fedora|rhel|centos) echo "fedora" ;;
        ubuntu|pop|neon|zorin|linuxmint|elementary|debian|kali|raspbian|mx) echo "debian" ;;
        opensuse*|suse|sles) echo "opensuse" ;;
        nixos) echo "nixos" ;;
        *)
            case "$like" in
                *arch*)  echo "arch" ;;
                *fedora*|*rhel*) echo "fedora" ;;
                *debian*|*ubuntu*) echo "debian" ;;
                *suse*)  echo "opensuse" ;;
                *)       echo "unknown" ;;
            esac
            ;;
    esac
}

pkg_hint() {
    case "$DISTRO" in
        arch)
            echo "sudo pacman -S --needed hyprland qt6-base qt6-declarative qt6-5compat qt6-svg pipewire wireplumber brightnessctl networkmanager bluez bluez-utils power-profiles-daemon wf-recorder slurp grim swappy hyprsunset libnotify cliphist wl-clipboard translate-shell"
            echo "Neovim (LazyVim): sudo pacman -S --needed neovim ripgrep fd unzip gcc make git nodejs npm lazygit"
            echo "AUR: quickshell-git swww mpvpaper gpu-screen-recorder"
            ;;
        fedora)
            echo "sudo dnf install hyprland qt6-qtbase qt6-qtdeclarative qt6-qt5compat qt6-qtsvg pipewire wireplumber brightnessctl NetworkManager bluez power-profiles-daemon wf-recorder slurp grim swappy libnotify cliphist wl-clipboard translate-shell"
            echo "Neovim (LazyVim): sudo dnf install neovim ripgrep fd-find unzip gcc make git nodejs npm lazygit"
            echo "$(t hint_fedora_note)"
            ;;
        debian)
            echo "sudo apt install pipewire wireplumber brightnessctl network-manager bluez power-profiles-daemon grim slurp wf-recorder swappy libnotify-bin wl-clipboard cliphist translate-shell"
            echo "Neovim (LazyVim): sudo apt install neovim ripgrep fd-find unzip build-essential git nodejs npm lazygit"
            echo "$(t hint_debian_note)"
            ;;
        opensuse)
            echo "sudo zypper install hyprland pipewire wireplumber brightnessctl NetworkManager bluez power-profiles-daemon grim slurp wf-recorder swappy libnotify-tools cliphist wl-clipboard translate-shell"
            echo "Neovim (LazyVim): sudo zypper install neovim ripgrep fd unzip gcc make git nodejs npm lazygit"
            echo "$(t hint_opensuse_note)"
            ;;
        nixos)
            echo "$(t hint_nixos_add)"
            echo "  environment.systemPackages = with pkgs; [ quickshell hyprland brightnessctl swww mpvpaper power-profiles-daemon wf-recorder slurp grim swappy hyprsunset cliphist wl-clipboard translate-shell ];"
            echo "$(t hint_nixos_noroot)"
            ;;
        *)
            echo "$(t hint_unknown)"
            ;;
    esac
}

# ---------------------------------------------------------------------------
# Package installation
# ---------------------------------------------------------------------------

install_pkgs() {
    local pkgs=("$@")
    [ ${#pkgs[@]} -gt 0 ] || return 0

    case "$DISTRO" in
        arch)    run_root pacman -S --needed --noconfirm "${pkgs[@]}" ;;
        fedora)  run_root dnf install -y "${pkgs[@]}" ;;
        debian)  run_root apt-get install -y "${pkgs[@]}" ;;
        opensuse) run_root zypper --non-interactive install "${pkgs[@]}" ;;
        *)       return 1 ;;
    esac
}

apt_update_once() {
    if [ "$DISTRO" = "debian" ]; then
        run_root apt-get update || warn apt_update_failed
    fi
}

install_dependencies() {
    if [ "$DISTRO" = "nixos" ]; then
        install_dependencies_nixos
        return 0
    fi
    if [ "$DISTRO" = "unknown" ]; then
        warn unknown_distro
        pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        return 0
    fi

    local core=() extra=() hypr=()
    case "$DISTRO" in
        arch)
            core=(qt6-base qt6-declarative qt6-5compat qt6-svg pipewire wireplumber
                  brightnessctl networkmanager bluez bluez-utils power-profiles-daemon
                  grim slurp wf-recorder swappy libnotify kitty wofi zsh neovim
                  ripgrep fd unzip gcc make git nodejs npm)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   hyprsunset nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme pokemon-colorscripts qtengine translate-shell lazygit)
            ;;
        fedora)
            core=(qt6-qtbase qt6-qtdeclarative qt6-qt5compat qt6-qtsvg pipewire
                  wireplumber brightnessctl NetworkManager bluez power-profiles-daemon
                  grim slurp wf-recorder swappy libnotify kitty wofi zsh neovim
                  ripgrep fd-find unzip gcc make git nodejs npm)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   hyprsunset nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme translate-shell lazygit)
            ;;
        debian)
            core=(pipewire wireplumber brightnessctl network-manager bluez
                  power-profiles-daemon grim slurp wf-recorder swappy libnotify-bin
                  kitty wofi zsh neovim ripgrep fd-find unzip gcc make git nodejs npm)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme translate-shell lazygit)
            ;;
        opensuse)
            core=(pipewire wireplumber brightnessctl NetworkManager bluez
                  power-profiles-daemon grim slurp wf-recorder swappy libnotify-tools
                  kitty wofi zsh neovim ripgrep fd unzip gcc make git nodejs npm)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   hyprsunset nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme translate-shell lazygit)
            ;;
        *) return 0 ;;
    esac

    if [ "$DEPS_MODE" != "yes" ] && ! confirm confirm_pkgs; then
        info skip_pkgs
        pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        return 0
    fi

    apt_update_once

    info installing_core
    if ! install_pkgs "${core[@]}"; then
        warn core_failed
    fi

    info installing_hypr
    if ! install_pkgs "${hypr[@]}"; then
        warn hypr_failed
    fi

    if confirm confirm_optional; then
        info installing_optional
        local p
        for p in "${extra[@]}"; do
            install_pkgs "$p" >/dev/null 2>&1 || true
        done
        success optional_done
    fi

    # Quickshell no está empaquetado en todas las distros.
    if ! command -v quickshell &>/dev/null; then
        info installing_qs
        install_pkgs quickshell >/dev/null 2>&1 || true

        if ! command -v quickshell &>/dev/null; then
            case "$DISTRO" in
                arch)
                    local helper
                    for helper in paru yay; do
                        if command -v "$helper" &>/dev/null; then
                            info installing_aur "$helper"
                            "$helper" -S --needed --noconfirm quickshell-git || "$helper" -S --needed quickshell || true
                            break
                        fi
                    done
                    ;;
                *) : ;;
            esac
        fi
    fi
}

install_dependencies_nixos() {
    if [ "$LANG_CODE" = "es" ]; then
        printf '%b\n' "$(cat <<EOF
    ${BOLD}NixOS:${NC} no hay /usr/lib ni paquetes "del sistema" que copiar.
    Hyprland y Quickshell se declaran en configuration.nix:

      environment.systemPackages = with pkgs; [
        quickshell hyprland qt6.qt5compat qt6.qtdeclarative
        brightnessctl swww mpvpaper power-profiles-daemon
        wf-recorder slurp grim swappy hyprsunset cliphist wl-clipboard
        kitty wofi zsh neovim btop cava yazi imv zathura mpv papirus-icon-theme
        ripgrep fd unzip gcc make git nodejs npm lazygit
      ];
      programs.hyprland.enable = true;
      services.pipewire.enable = true;
      networking.networkmanager.enable = true;
      hardware.bluetooth.enable = true;

    Después: sudo nixos-rebuild switch

    Si quieres Quickshell sin tocar el sistema:
      nix profile add nixpkgs#quickshell
EOF
)"
    else
        printf '%b\n' "$(cat <<EOF
    ${BOLD}NixOS:${NC} there is no /usr/lib and no "system" packages to copy.
    Hyprland and Quickshell are declared in configuration.nix:

      environment.systemPackages = with pkgs; [
        quickshell hyprland qt6.qt5compat qt6.qtdeclarative
        brightnessctl swww mpvpaper power-profiles-daemon
        wf-recorder slurp grim swappy hyprsunset cliphist wl-clipboard
        kitty wofi zsh neovim btop cava yazi imv zathura mpv papirus-icon-theme
        ripgrep fd unzip gcc make git nodejs npm lazygit
      ];
      programs.hyprland.enable = true;
      services.pipewire.enable = true;
      networking.networkmanager.enable = true;
      hardware.bluetooth.enable = true;

    Then: sudo nixos-rebuild switch

    To install Quickshell without touching the system:
      nix profile add nixpkgs#quickshell
EOF
)"
    fi
    if ! command -v quickshell &>/dev/null && confirm nixos_profile_confirm; then
        if ! nix profile add nixpkgs#quickshell 2>/dev/null; then
            nix profile install nixpkgs#quickshell || warn nixos_profile_failed
        fi
    fi
    if [ -f "$SCRIPT_DIR/nixos/quickshell-services.nix" ]; then
        info nixos_services "$SCRIPT_DIR/nixos/quickshell-services.nix"
    fi
}

check_dependencies() {
    local required=(pactl brightnessctl nmcli hyprctl quickshell)
    local optional=(awww swww mpvpaper bluetoothctl powerprofilesctl wf-recorder slurp grim
                    swappy gpu-screen-recorder hyprsunset lpstat system-config-printer
                    nerd-dictation wvkbd-mobintl gnome-network-displays cliphist wl-copy trans)
    local missing=() miss_opt=() cmd

    for cmd in "${required[@]}"; do
        command -v "$cmd" &>/dev/null && success dep_found "$cmd" || { error dep_missing "$cmd"; missing+=("$cmd"); }
    done
    for cmd in "${optional[@]}"; do
        command -v "$cmd" &>/dev/null || miss_opt+=("$cmd")
    done

    if [ ${#missing[@]} -gt 0 ]; then
        echo ""
        warn required_missing "${missing[*]}"
        if [ "$DEPS_MODE" != "yes" ]; then
            echo ""
            pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        fi
        echo ""
    fi
    if [ ${#miss_opt[@]} -gt 0 ]; then
        info optional_missing "${miss_opt[*]}"
    fi
}

quickshell_deps_missing() {
    local cmd
    for cmd in pactl brightnessctl nmcli hyprctl quickshell; do
        command -v "$cmd" &>/dev/null || return 0
    done
    return 1
}

# ---------------------------------------------------------------------------
# Font
# ---------------------------------------------------------------------------

install_font() {
    if fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
        success font_installed
        return 0
    fi
    if [ "$FONT_MODE" = "no" ]; then
        warn font_missing
        return 0
    fi
    if [ "$FONT_MODE" = "ask" ] && ! confirm font_confirm; then
        warn font_skip
        return 0
    fi

    info font_downloading
    mkdir -p "$FONT_DIR"
    local zip="/tmp/JetBrainsMono.zip"
    if command -v curl &>/dev/null; then
        curl -fLo "$zip" "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
    elif command -v wget &>/dev/null; then
        wget -qO "$zip" "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
    else
        error font_no_curl
        return 1
    fi
    if command -v unzip &>/dev/null; then
        unzip -qo "$zip" -d "$FONT_DIR/JetBrainsMono"
    elif command -v bsdtar &>/dev/null; then
        mkdir -p "$FONT_DIR/JetBrainsMono"
        bsdtar -xf "$zip" -C "$FONT_DIR/JetBrainsMono"
    elif command -v python3 &>/dev/null; then
        python3 - "$zip" "$FONT_DIR/JetBrainsMono" <<'PY'
import sys, zipfile
zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])
PY
    else
        error font_no_extract
        return 1
    fi
    rm -f "$zip"
    fc-cache -f 2>/dev/null || true
    success font_done
}

# ---------------------------------------------------------------------------
# Quickshell config (symlink by default)
# ---------------------------------------------------------------------------

backup_path() {
    local dest="$1"
    local backup="${dest}.backup.${STAMP}"
    mv "$dest" "$backup"
    success backup "$backup"
}

update_git_clone() {
    local dir="$1" before after

    if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
        warn local_changes "$dir"
        warn skip_git_update
        return 1
    fi

    before="$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo "")"
    info pulling "$dir"
    if ! git -C "$dir" pull --ff-only; then
        error pull_failed "$dir"
        echo -e "    ${CYAN}$(t resolve_manual)${NC}"
        return 1
    fi
    after="$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo "")"
    if [ "$before" = "$after" ]; then
        success up_to_date "${after:0:7}"
    else
        success updated "${before:0:7}" "${after:0:7}"
        ACTION="updated"
    fi
    return 0
}

copy_config_tree() {
    # Copia el shell (no el repo completo) a CONFIG_DIR.
    local entries=(shell.qml bar launcher notifications osd services sidebar wallpapers scripts LICENSE)
    mkdir -p "$CONFIG_DIR"
    local e
    for e in "${entries[@]}"; do
        [ -e "$SCRIPT_DIR/$e" ] || continue
        cp -a "$SCRIPT_DIR/$e" "$CONFIG_DIR/"
    done
    success config_copied "$CONFIG_DIR"
}

install_config() {
    echo ""

    # Caso 1: el repo ya vive en la carpeta de configuración.
    if [ "$SCRIPT_DIR" = "$CONFIG_DIR" ]; then
        if is_git_repo "$CONFIG_DIR" && [ "$UPDATE_ONLY" = "1" ]; then
            update_git_clone "$CONFIG_DIR" || true
            restart_shell
        fi
        success repo_at "$CONFIG_DIR"
        return 0
    fi

    # Caso 2: ya hay un symlink apuntando a este repo.
    if [ -L "$CONFIG_DIR" ]; then
        if [ "$(readlink -f "$CONFIG_DIR")" = "$SCRIPT_DIR" ]; then
            success already_points "$CONFIG_DIR"
            if [ "$UPDATE_ONLY" = "1" ] && is_git_repo "$SCRIPT_DIR"; then
                update_git_clone "$SCRIPT_DIR" || true
            fi
            restart_shell
            return 0
        fi
        warn repointing "$CONFIG_DIR" "$SCRIPT_DIR"
        backup_path "$CONFIG_DIR"
        ln -s "$SCRIPT_DIR" "$CONFIG_DIR"
        success linked "$CONFIG_DIR" "$SCRIPT_DIR"
        if [ "$UPDATE_ONLY" = "1" ] && is_git_repo "$SCRIPT_DIR"; then
            update_git_clone "$SCRIPT_DIR" || true
        fi
        restart_shell
        return 0
    fi

    # Caso 3: hay una instalación antigua (carpeta real).
    if [ -e "$CONFIG_DIR" ]; then
        if [ ! -f "$CONFIG_DIR/shell.qml" ]; then
            warn existing_nonqs "$CONFIG_DIR"
        else
            info existing_install "$CONFIG_DIR"
        fi
        if ! confirm confirm_backup_use; then
            warn skip_config
            return 0
        fi
        backup_path "$CONFIG_DIR"
    fi

    mkdir -p "$CONFIG_HOME"
    if [ "$USE_SYMLINK" = "1" ]; then
        ln -s "$SCRIPT_DIR" "$CONFIG_DIR"
        success linked "$CONFIG_DIR" "$SCRIPT_DIR"
    else
        copy_config_tree
    fi
    if [ "$UPDATE_ONLY" = "1" ] && is_git_repo "$SCRIPT_DIR"; then
        update_git_clone "$SCRIPT_DIR" || true
    fi
    restart_shell
}

# ---------------------------------------------------------------------------
# App configs (wofi, kitty, zsh, yazi, cava, btop, GTK/Qt...)
# ---------------------------------------------------------------------------

link_dotfile() {
    local src="$1" dest="$2"
    if [ -L "$dest" ] && [ "$(readlink -f "$dest")" = "$(readlink -f "$src")" ]; then
        return 0
    fi
    mkdir -p "$(dirname "$dest")"
    if [ -e "$dest" ] || [ -L "$dest" ]; then
        mv "$dest" "${dest}.backup.${STAMP}"
        info backup "${dest}.backup.${STAMP}"
    fi
    ln -s "$(readlink -f "$src")" "$dest"
}

install_dotfiles() {
    local base="$SCRIPT_DIR/dotfiles"
    [ -d "$base" ] || return 0

    if [ "$DOTFILES_MODE" = "no" ]; then
        info skip_dotfiles
        return 0
    fi
    if [ "$DOTFILES_MODE" = "ask" ] \
       && ! confirm confirm_dotfiles; then
        info skip_dotfiles
        return 0
    fi

    local src rel dest
    while IFS= read -r -d '' src; do
        rel="${src#"$base/config/"}"
        link_dotfile "$src" "$CONFIG_HOME/$rel"
    done < <(find "$base/config" -type f -print0)

    while IFS= read -r -d '' src; do
        rel="${src#"$base/home/"}"
        link_dotfile "$src" "$HOME/$rel"
    done < <(find "$base/home" -type f -print0)

    success dotfiles_linked
    if [ -f "$HOME/.zshrc" ]; then
        success zsh_linked "$HOME/.zshrc"
    fi

    # Plugin de wofi que hace que la selección siga al ratón.
    local wofidir="$base/config/wofi"
    if command -v gcc &>/dev/null && [ -x "$wofidir/build-hover.sh" ]; then
        if ( cd "$wofidir" && ./build-hover.sh >/dev/null 2>&1 ); then
            link_dotfile "$wofidir/libwofi-hover.so" "$CONFIG_HOME/wofi/libwofi-hover.so"
            success wofi_plugin_ok
        else
            warn wofi_plugin_fail
        fi
    elif [ ! -f "$wofidir/libwofi-hover.so" ]; then
        warn wofi_no_gcc
    fi

    # Iconos monocromo para wofi (si el script está disponible).
    if [ -x "$wofidir/monochrome-icons.sh" ] && command -v wofi &>/dev/null; then
        if bash "$wofidir/monochrome-icons.sh" >/dev/null 2>&1; then
            success wofi_icons_ok
        fi
    fi

    if command -v zsh &>/dev/null && [ "${SHELL:-}" != "$(command -v zsh)" ]; then
        info zsh_chsh "$(command -v zsh)"
    fi

    # Debian/Ubuntu renombran fd y bat; LazyVim espera los nombres cortos.
    local bin_dir="$HOME/.local/bin" tool short
    for tool in fdfind:fd batcat:bat; do
        short="${tool#*:}"; tool="${tool%%:*}"
        if ! command -v "$short" &>/dev/null && command -v "$tool" &>/dev/null; then
            mkdir -p "$bin_dir"
            ln -sf "$(command -v "$tool")" "$bin_dir/$short"
            success compat "$short" "$bin_dir/$short" "$tool"
        fi
    done

    # Genera ya los temas de Kitty y Yazi desde la paleta activa (o la de
    # fábrica si aún no hay ninguna guardada) y enlaza ~/.config/yazi/theme.toml.
    # Así las dos apps funcionan desde el primer arranque, sin esperar a que
    # Quickshell vuelva a lanzar la sincronización.
    if [ -x "$SCRIPT_DIR/scripts/sync-theme-external.sh" ]; then
        "$SCRIPT_DIR/scripts/sync-theme-external.sh" >/dev/null 2>&1 || true
    fi
}

# ---------------------------------------------------------------------------
# Hyprland config
# ---------------------------------------------------------------------------

install_hypr() {
    local src="$SCRIPT_DIR/hypr/hyprland.lua"
    [ -f "$src" ] || return 0

    if [ "$HYPR_MODE" = "ask" ]; then
        if [ -e "$HYPR_DIR/hyprland.lua" ] || [ -L "$HYPR_DIR/hyprland.lua" ]; then
            warn hypr_found "$HYPR_DIR/hyprland.lua"
            if ! confirm hypr_replace_confirm; then
                HYPR_MODE="no"
            else
                HYPR_MODE="yes"
            fi
        elif confirm hypr_install_confirm; then
            HYPR_MODE="yes"
        else
            HYPR_MODE="no"
        fi
    fi

    [ "$HYPR_MODE" = "yes" ] || { info skip_hypr; return 0; }

    mkdir -p "$HYPR_DIR"

    if [ -L "$HYPR_DIR/hyprland.lua" ] && [ "$(readlink -f "$HYPR_DIR/hyprland.lua")" = "$(readlink -f "$src")" ]; then
        success hypr_linked
    else
        if [ -e "$HYPR_DIR/hyprland.lua" ] || [ -L "$HYPR_DIR/hyprland.lua" ]; then
            backup_path "$HYPR_DIR/hyprland.lua"
        fi
        if [ "$USE_SYMLINK" = "1" ]; then
            ln -s "$(readlink -f "$src")" "$HYPR_DIR/hyprland.lua"
            success hypr_link "$HYPR_DIR/hyprland.lua"
        else
            cp "$src" "$HYPR_DIR/hyprland.lua"
            success hypr_copied "$HYPR_DIR/hyprland.lua"
        fi
    fi

    # Configuración por equipo (monitores, GPU, teclado). Nunca se pisa.
    if [ ! -e "$HYPR_DIR/quickshell-host.lua" ]; then
        cp "$SCRIPT_DIR/hypr/quickshell-host.example.lua" "$HYPR_DIR/quickshell-host.lua"
        info hypr_host_created "$HYPR_DIR/quickshell-host.lua"
    else
        success hypr_host_present "$HYPR_DIR/quickshell-host.lua"
    fi
    HYPR_INSTALLED=1
}

reload_hypr() {
    [ "${HYPR_INSTALLED:-0}" = "1" ] || return 0
    [ "$RESTART" = "1" ] || return 0
    if command -v hyprctl &>/dev/null && hyprctl monitors &>/dev/null; then
        if confirm reload_confirm; then
            hyprctl reload >/dev/null 2>&1 && success reloaded || warn reload_failed
        fi
    fi
}

# ---------------------------------------------------------------------------
# Shell restart
# ---------------------------------------------------------------------------

quickshell_running() {
    pidof quickshell &>/dev/null || pgrep -x quickshell &>/dev/null || pgrep -f "/bin/quickshell" &>/dev/null
}

restart_shell() {
    [ "$RESTART" = "1" ] || return 0
    quickshell_running || return 0

    info restarting
    if command -v qs &>/dev/null && qs ipc call shell restartShell &>/dev/null; then
        success restarted
        return 0
    fi
    pkill -x quickshell 2>/dev/null || true
    pkill -f "/bin/quickshell" 2>/dev/null || true
    sleep 0.5
    if [ -n "${WAYLAND_DISPLAY:-}" ]; then
        nohup quickshell >/dev/null 2>&1 &
        success restarted
    else
        warn no_wayland
    fi
}

# ---------------------------------------------------------------------------
# SDDM
# ---------------------------------------------------------------------------

install_sddm() {
    local src="$SCRIPT_DIR/sddm-theme-quickshell"
    [ -d "$src" ] || return 0

    [ "$SDDM_MODE" = "no" ] && return 0

    if [ "$SDDM_MODE" = "ask" ]; then
        if ! confirm sddm_confirm N; then
            info sddm_skip
            return 0
        fi
    fi

    if [ "$DISTRO" = "nixos" ]; then
        if [ "$LANG_CODE" = "es" ]; then
            info "NixOS: el tema SDDM se instala de forma declarativa."
            echo -e "    ${CYAN}1) Copia el módulo:${NC}"
            echo -e "      sudo cp $src/nixos.nix /etc/nixos/quickshell-sddm.nix"
            echo -e "    ${CYAN}2) Añade a configuration.nix:${NC}"
            echo -e "      imports = [ ./quickshell-sddm.nix ];"
            echo -e "    ${CYAN}3) Aplica:${NC}  sudo nixos-rebuild switch"
        else
            info "NixOS: the SDDM theme is installed declaratively."
            echo -e "    ${CYAN}1) Copy the module:${NC}"
            echo -e "      sudo cp $src/nixos.nix /etc/nixos/quickshell-sddm.nix"
            echo -e "    ${CYAN}2) Add it to configuration.nix:${NC}"
            echo -e "      imports = [ ./quickshell-sddm.nix ];"
            echo -e "    ${CYAN}3) Apply:${NC}  sudo nixos-rebuild switch"
        fi
        if confirm sddm_copy_confirm N; then
            run_root cp "$src/nixos.nix" /etc/nixos/quickshell-sddm.nix
            success sddm_module_copied
        fi
        return 0
    fi

    if ! command -v sddm &>/dev/null; then
        if [ "$DISTRO" != "unknown" ] && [ "$DISTRO" != "nixos" ] \
           && confirm sddm_pkg_confirm Y; then
            apt_update_once
            if install_pkgs sddm; then
                success sddm_pkg_installed
            else
                warn sddm_pkg_failed
            fi
        fi
    fi

    local dest="/usr/share/sddm/themes/quickshell"
    run_root mkdir -p "$dest"
    run_root cp -r "$src"/. "$dest"/

    # Follow the shell's active theme (see scripts/sync-sddm-theme.sh).
    # Falls back to the palette already present in the repo's theme.conf.
    if [ -x "$SCRIPT_DIR/scripts/sync-sddm-theme.sh" ]; then
        "$SCRIPT_DIR/scripts/sync-sddm-theme.sh" --print \
            | run_root tee "$dest/theme.conf" >/dev/null
    fi
    success sddm_installed "$dest"

    if ! command -v sddm &>/dev/null; then
        warn sddm_not_detected
        return 0
    fi

    if [ -f /etc/sddm.conf.d/quickshell.conf ]; then
        run_root cp /etc/sddm.conf.d/quickshell.conf "/etc/sddm.conf.d/quickshell.conf.bak.$STAMP" || true
    fi
    run_root mkdir -p /etc/sddm.conf.d
    printf '[Theme]\nCurrent=quickshell\n' | run_root tee /etc/sddm.conf.d/quickshell.conf >/dev/null
    success sddm_activated

    if command -v systemctl &>/dev/null && ! systemctl is-enabled sddm &>/dev/null; then
        info sddm_enable_hint
    fi
    info sddm_test_hint
}

# ---------------------------------------------------------------------------
# Dirs and summary
# ---------------------------------------------------------------------------

setup_dirs() {
    mkdir -p "$WALLPAPER_DIR"
    success wallpaper_ready "$WALLPAPER_DIR"
    mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell"
    success data_ready
}

print_summary() {
    echo ""
    if [ "$LANG_CODE" = "es" ]; then
        [ "$ACTION" = "updated" ] \
            && echo -e "${PURPLE}${BOLD}Actualización completada${NC}" \
            || echo -e "${PURPLE}${BOLD}Instalación completada${NC}"
        echo ""
        echo -e "${BOLD}Iniciar:${NC}      qs        ${CYAN}(o añade exec-once = qs en Hyprland)${NC}"
        echo -e "${BOLD}Recargar:${NC}     hyprctl reload"
        echo ""
        echo -e "${BOLD}Atajos incluidos:${NC}"
        echo -e "  ${CYAN}SUPER+Space${NC} lanzador    ${CYAN}SUPER+A/D${NC} barras laterales"
        echo -e "  ${CYAN}SUPER+W${NC} fondos        ${CYAN}SUPER+X${NC} calendario"
        echo -e "  ${CYAN}SUPER+M${NC} bloquear      ${CYAN}SUPER+S${NC} captura de región"
        echo ""
        echo -e "${BOLD}Por equipo:${NC}   $HYPR_DIR/quickshell-host.lua"
        echo -e "${BOLD}Temas:${NC}        echo \"forest-vermilion\" > ~/.cache/quickshell_theme"
        echo -e "${BOLD}Fondos:${NC}       $WALLPAPER_DIR/"
        echo -e "${BOLD}Actualizar:${NC}   ./update.sh"
    else
        [ "$ACTION" = "updated" ] \
            && echo -e "${PURPLE}${BOLD}Update complete${NC}" \
            || echo -e "${PURPLE}${BOLD}Installation complete${NC}"
        echo ""
        echo -e "${BOLD}Start:${NC}        qs        ${CYAN}(or add exec-once = qs to Hyprland)${NC}"
        echo -e "${BOLD}Reload:${NC}       hyprctl reload"
        echo ""
        echo -e "${BOLD}Included keybinds:${NC}"
        echo -e "  ${CYAN}SUPER+Space${NC} launcher    ${CYAN}SUPER+A/D${NC} sidebars"
        echo -e "  ${CYAN}SUPER+W${NC} wallpapers    ${CYAN}SUPER+X${NC} calendar"
        echo -e "  ${CYAN}SUPER+M${NC} lock          ${CYAN}SUPER+S${NC} region capture"
        echo ""
        echo -e "${BOLD}Per-machine:${NC}  $HYPR_DIR/quickshell-host.lua"
        echo -e "${BOLD}Themes:${NC}       echo \"forest-vermilion\" > ~/.cache/quickshell_theme"
        echo -e "${BOLD}Wallpapers:${NC}   $WALLPAPER_DIR/"
        echo -e "${BOLD}Update:${NC}       ./update.sh"
    fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    set_lang
    parse_args "$@"

    echo ""
    echo -e "${PURPLE}${BOLD}Quickshell Dots installer${NC}"
    echo ""

    # Self-update: en modo --update trae la última versión del instalador
    # antes de continuar.
    if [ "$UPDATE_ONLY" = "1" ] && [ "${QS_DOTS_SELF_UPDATED:-0}" != "1" ] \
       && is_git_repo "$SCRIPT_DIR" && [ -z "$(git -C "$SCRIPT_DIR" status --porcelain)" ]; then
        if git -C "$SCRIPT_DIR" pull --ff-only >/dev/null 2>&1; then
            export QS_DOTS_SELF_UPDATED=1
            exec "$SCRIPT_DIR/install.sh" "$@"
        fi
    fi

    if [ "$UPDATE_ONLY" = "1" ] && [ "$SCRIPT_DIR" != "$CONFIG_DIR" ] \
       && [ ! -e "$CONFIG_DIR" ] && [ ! -L "$CONFIG_DIR" ]; then
        warn no_existing
        UPDATE_ONLY=0
        DEPS_MODE="ask"; HYPR_MODE="ask"; SDDM_MODE="ask"; DOTFILES_MODE="ask"; FONT_MODE="ask"
    fi

    DISTRO="$(detect_distro)"
    info detected "${BOLD}${DISTRO}${NC}"
    [ "$UPDATE_ONLY" = "1" ] && ACTION="updated" || true

    if [ "$DEPS_MODE" = "yes" ]; then
        install_dependencies
    elif [ "$DEPS_MODE" = "ask" ] && quickshell_deps_missing; then
        if confirm install_missing; then
            DEPS_MODE="yes"
            install_dependencies
        fi
    fi

    check_quickshell
    check_compositor
    check_dependencies

    echo ""
    install_font
    install_config
    install_dotfiles
    install_hypr
    setup_dirs
    install_sddm
    reload_hypr
    print_summary
}

check_quickshell() {
    if command -v quickshell &>/dev/null; then
        success qs_found
    else
        warn qs_not_found
        echo -e "    ${CYAN}$(t docs)${NC}"
    fi
}

check_compositor() {
    if command -v hyprctl &>/dev/null || pgrep -x Hyprland &>/dev/null; then
        success hyprland_found
    else
        warn hyprland_not_found
    fi
}

main "$@"
