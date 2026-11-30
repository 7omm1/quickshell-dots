#!/usr/bin/env bash
# ===========================================================
#  Quickshell Dots installer
#  Hyprland + Quickshell desktop for Arch, Debian/Ubuntu,
#  Fedora, openSUSE y NixOS.
#
#  - Instala dependencias con el gestor de paquetes de tu distro.
#  - Enlaza (symlink) el shell y la config de Hyprland, así que
#    actualizar es solo `git pull`.
#  - Instala la fuente Nerd Font y, opcionalmente, el tema SDDM.
#  - En NixOS no toca /usr ni /lib: usa el perfil de usuario y
#    módulos declarativos.
#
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

info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[ OK ]${NC}  $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error()   { echo -e "${RED}[FAIL]${NC}  $*"; }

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

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

usage() {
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
      --sddm         Install/update the SDDM login theme.
      --no-sddm      Skip the SDDM theme.
      --dotfiles     Install/update the app configs (wofi, kitty, zsh, yazi...).
      --no-dotfiles  Leave ~/.config app folders untouched.
      --no-font      Skip the JetBrainsMono Nerd Font.
      --copy         Copy files instead of creating symlinks.
      --no-restart   Do not restart a running quickshell.
      --uninstall    Remove the installed links/config.
  -h, --help         Show this help.

Installed paths:
  shell      $CONFIG_DIR
  hyprland   $HYPR_DIR/hyprland.lua  +  $HYPR_DIR/quickshell-host.lua
  sddm       /usr/share/sddm/themes/quickshell (except on NixOS)
EOF
)"
}

confirm() {
    local prompt="$1" default="${2:-Y}" answer=""
    if [ "$ASSUME_YES" = "1" ]; then
        return 0
    fi
    if [ ! -t 0 ]; then
        [ "$default" = "Y" ]
        return
    fi
    read -rp "$prompt " answer || answer=""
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
            --uninstall)
                shift
                local extra=()
                [ "$ASSUME_YES" = "1" ] && extra=(-y)
                exec "$SCRIPT_DIR/uninstall.sh" "${extra[@]}" "$@"
                ;;
            -h|--help)     usage; exit 0 ;;
            *)
                error "Unknown option: $1"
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
        error "Se necesita root (sudo/pkexec) para: $*"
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
            echo "AUR: quickshell-git swww mpvpaper gpu-screen-recorder"
            ;;
        fedora)
            echo "sudo dnf install hyprland qt6-qtbase qt6-qtdeclarative qt6-qt5compat qt6-qtsvg pipewire wireplumber brightnessctl NetworkManager bluez power-profiles-daemon wf-recorder slurp grim swappy libnotify cliphist wl-clipboard translate-shell"
            echo "quickshell y los grabadores: COPR o compilar (ver docs oficiales)"
            ;;
        debian)
            echo "sudo apt install pipewire wireplumber brightnessctl network-manager bluez power-profiles-daemon grim slurp wf-recorder swappy libnotify-bin wl-clipboard cliphist translate-shell"
            echo "hyprland y quickshell: repos recientes o compilar (ver wiki/docs)"
            ;;
        opensuse)
            echo "sudo zypper install hyprland pipewire wireplumber brightnessctl NetworkManager bluez power-profiles-daemon grim slurp wf-recorder swappy libnotify-tools cliphist wl-clipboard translate-shell"
            echo "quickshell: ver docs oficiales"
            ;;
        nixos)
            echo "Añade a configuration.nix:"
            echo "  environment.systemPackages = with pkgs; [ quickshell hyprland brightnessctl swww mpvpaper power-profiles-daemon wf-recorder slurp grim swappy hyprsunset cliphist wl-clipboard translate-shell ];"
            echo "O instala quickshell sin root: nix profile add nixpkgs#quickshell"
            ;;
        *)
            echo "Instala Hyprland, Quickshell y sus dependencias para tu distro."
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
        run_root apt-get update || warn "apt-get update falló; continúo con las listas actuales"
    fi
}

install_dependencies() {
    if [ "$DISTRO" = "nixos" ]; then
        install_dependencies_nixos
        return 0
    fi
    if [ "$DISTRO" = "unknown" ]; then
        warn "Distro no reconocida; instala las dependencias a mano:"
        pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        return 0
    fi

    local core=() extra=() hypr=()
    case "$DISTRO" in
        arch)
            core=(qt6-base qt6-declarative qt6-5compat qt6-svg pipewire wireplumber
                  brightnessctl networkmanager bluez bluez-utils power-profiles-daemon
                  grim slurp wf-recorder swappy libnotify kitty wofi zsh neovim)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   hyprsunset nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme pokemon-colorscripts qtengine translate-shell)
            ;;
        fedora)
            core=(qt6-qtbase qt6-qtdeclarative qt6-qt5compat qt6-qtsvg pipewire
                  wireplumber brightnessctl NetworkManager bluez power-profiles-daemon
                  grim slurp wf-recorder swappy libnotify kitty wofi zsh neovim)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   hyprsunset nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme translate-shell)
            ;;
        debian)
            core=(pipewire wireplumber brightnessctl network-manager bluez
                  power-profiles-daemon grim slurp wf-recorder swappy libnotify-bin
                  kitty wofi zsh neovim)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme translate-shell)
            ;;
        opensuse)
            core=(pipewire wireplumber brightnessctl NetworkManager bluez
                  power-profiles-daemon grim slurp wf-recorder swappy libnotify-tools
                  kitty wofi zsh neovim)
            hypr=(hyprland)
            extra=(cliphist wl-clipboard cups system-config-printer usbutils swww mpvpaper gpu-screen-recorder
                   hyprsunset nerd-dictation wvkbd gnome-network-displays btop cava yazi
                   imv zathura mpv papirus-icon-theme translate-shell)
            ;;
        *) return 0 ;;
    esac

    if [ "$DEPS_MODE" != "yes" ] && ! confirm "¿Instalar los paquetes del sistema con el gestor de ${DISTRO}? [Y/n]" "Y"; then
        info "Omito la instalación de paquetes"
        pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        return 0
    fi

    apt_update_once

    info "Instalando dependencias base..."
    if ! install_pkgs "${core[@]}"; then
        warn "Algunos paquetes base no se pudieron instalar; revisa los avisos de arriba"
    fi

    info "Instalando Hyprland..."
    if ! install_pkgs "${hypr[@]}"; then
        warn "Hyprland no está en los repos de tu distro; instálalo desde el repo/COPR oficial"
    fi

    if confirm "¿Instalar paquetes opcionales (impresoras, casting, grabadores, dictado)? [Y/n]" "Y"; then
        info "Instalando dependencias opcionales (los que no existan se omiten)..."
        local p
        for p in "${extra[@]}"; do
            install_pkgs "$p" >/dev/null 2>&1 || true
        done
        success "Paquetes opcionales procesados"
    fi

    # Quickshell no está empaquetado en todas las distros.
    if ! command -v quickshell &>/dev/null; then
        info "Intentando instalar Quickshell con el gestor de paquetes..."
        install_pkgs quickshell >/dev/null 2>&1 || true

        if ! command -v quickshell &>/dev/null; then
            case "$DISTRO" in
                arch)
                    local helper
                    for helper in paru yay; do
                        if command -v "$helper" &>/dev/null; then
                            info "Instalando Quickshell desde AUR con $helper..."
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
    printf '%b\n' "$(cat <<EOF
    ${BOLD}NixOS:${NC} no hay /usr/lib ni paquetes "del sistema" que copiar.
    Hyprland y Quickshell se declaran en configuration.nix:

      environment.systemPackages = with pkgs; [
        quickshell hyprland qt6.qt5compat qt6.qtdeclarative
        brightnessctl swww mpvpaper power-profiles-daemon
        wf-recorder slurp grim swappy hyprsunset cliphist wl-clipboard
        kitty wofi zsh neovim btop cava yazi imv zathura mpv papirus-icon-theme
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
    if ! command -v quickshell &>/dev/null && confirm "¿Instalar quickshell en tu perfil de usuario con nix profile? [Y/n]" "Y"; then
        if ! nix profile add nixpkgs#quickshell 2>/dev/null; then
            nix profile install nixpkgs#quickshell || warn "No se pudo instalar quickshell con nix profile"
        fi
    fi
    if [ -f "$SCRIPT_DIR/nixos/quickshell-services.nix" ]; then
        info "Servicios de impresión/casting: importa $SCRIPT_DIR/nixos/quickshell-services.nix"
    fi
}

check_dependencies() {
    local required=(pactl brightnessctl nmcli hyprctl quickshell)
    local optional=(awww swww mpvpaper bluetoothctl powerprofilesctl wf-recorder slurp grim
                    swappy gpu-screen-recorder hyprsunset lpstat system-config-printer
                    nerd-dictation wvkbd-mobintl gnome-network-displays cliphist wl-copy trans)
    local missing=() miss_opt=() cmd

    for cmd in "${required[@]}"; do
        command -v "$cmd" &>/dev/null && success "$cmd found" || { error "$cmd not found (required)"; missing+=("$cmd"); }
    done
    for cmd in "${optional[@]}"; do
        command -v "$cmd" &>/dev/null || miss_opt+=("$cmd")
    done

    if [ ${#missing[@]} -gt 0 ]; then
        echo ""
        warn "Faltan dependencias requeridas: ${missing[*]}"
        if [ "$DEPS_MODE" != "yes" ]; then
            echo ""
            pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        fi
        echo ""
    fi
    if [ ${#miss_opt[@]} -gt 0 ]; then
        info "Opcionales no encontrados: ${miss_opt[*]}"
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
        success "JetBrainsMono Nerd Font already installed"
        return 0
    fi
    if [ "$FONT_MODE" = "no" ]; then
        warn "JetBrainsMono Nerd Font not found (the shell needs it for icons)"
        return 0
    fi
    if [ "$FONT_MODE" = "ask" ] && ! confirm "¿Instalar JetBrainsMono Nerd Font? [Y/n]" "Y"; then
        warn "Skipping font installation (the shell needs this font for icons)"
        return 0
    fi

    info "Downloading JetBrainsMono Nerd Font..."
    mkdir -p "$FONT_DIR"
    local zip="/tmp/JetBrainsMono.zip"
    if command -v curl &>/dev/null; then
        curl -fLo "$zip" "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
    elif command -v wget &>/dev/null; then
        wget -qO "$zip" "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
    else
        error "Neither curl nor wget found; install the font manually"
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
        error "No hay unzip, bsdtar ni python3 para extraer la fuente"
        return 1
    fi
    rm -f "$zip"
    fc-cache -f 2>/dev/null || true
    success "Font installed"
}

# ---------------------------------------------------------------------------
# Quickshell config (symlink by default)
# ---------------------------------------------------------------------------

backup_path() {
    local dest="$1"
    local backup="${dest}.backup.${STAMP}"
    mv "$dest" "$backup"
    success "Backup: $backup"
}

update_git_clone() {
    local dir="$1" before after

    if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
        warn "Local changes detected in $dir"
        warn "Skipping git update; commit or stash your changes and run this script again"
        return 1
    fi

    before="$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo "")"
    info "Pulling the latest changes in $dir"
    if ! git -C "$dir" pull --ff-only; then
        error "git pull failed in $dir"
        echo -e "    ${CYAN}Resuélvelo a mano (git status / git stash / git pull) y reinicia el shell.${NC}"
        return 1
    fi
    after="$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo "")"
    if [ "$before" = "$after" ]; then
        success "Already up to date (${after:0:7})"
    else
        success "Updated ${before:0:7} -> ${after:0:7}"
        ACTION="updated"
    fi
    return 0
}

copy_config_tree() {
    # Copia el shell (no el repo completo) a CONFIG_DIR.
    local entries=(shell.qml bar launcher notifications osd services sidebar wallpapers scripts avatar.png LICENSE)
    mkdir -p "$CONFIG_DIR"
    local e
    for e in "${entries[@]}"; do
        [ -e "$SCRIPT_DIR/$e" ] || continue
        cp -a "$SCRIPT_DIR/$e" "$CONFIG_DIR/"
    done
    success "Configuration copied to $CONFIG_DIR"
}

install_config() {
    echo ""

    # Caso 1: el repo ya vive en la carpeta de configuración.
    if [ "$SCRIPT_DIR" = "$CONFIG_DIR" ]; then
        if is_git_repo "$CONFIG_DIR" && [ "$UPDATE_ONLY" = "1" ]; then
            update_git_clone "$CONFIG_DIR" || true
            restart_shell
        fi
        success "Repo already lives at $CONFIG_DIR"
        return 0
    fi

    # Caso 2: ya hay un symlink apuntando a este repo.
    if [ -L "$CONFIG_DIR" ]; then
        if [ "$(readlink -f "$CONFIG_DIR")" = "$SCRIPT_DIR" ]; then
            success "$CONFIG_DIR already points to this repo"
            if [ "$UPDATE_ONLY" = "1" ] && is_git_repo "$SCRIPT_DIR"; then
                update_git_clone "$SCRIPT_DIR" || true
            fi
            restart_shell
            return 0
        fi
        warn "Repointing $CONFIG_DIR -> $SCRIPT_DIR"
        backup_path "$CONFIG_DIR"
        ln -s "$SCRIPT_DIR" "$CONFIG_DIR"
        success "Linked $CONFIG_DIR -> $SCRIPT_DIR"
        if [ "$UPDATE_ONLY" = "1" ] && is_git_repo "$SCRIPT_DIR"; then
            update_git_clone "$SCRIPT_DIR" || true
        fi
        restart_shell
        return 0
    fi

    # Caso 3: hay una instalación antigua (carpeta real).
    if [ -e "$CONFIG_DIR" ]; then
        if [ ! -f "$CONFIG_DIR/shell.qml" ]; then
            warn "Existing non-Quickshell folder at $CONFIG_DIR"
        else
            info "Existing installation found at $CONFIG_DIR"
        fi
        if ! confirm "¿Respaldarla y usar este repo en su lugar? [Y/n]" "Y"; then
            warn "Skipping configuration install"
            return 0
        fi
        backup_path "$CONFIG_DIR"
    fi

    mkdir -p "$CONFIG_HOME"
    if [ "$USE_SYMLINK" = "1" ]; then
        ln -s "$SCRIPT_DIR" "$CONFIG_DIR"
        success "Linked $CONFIG_DIR -> $SCRIPT_DIR"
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
        info "Backup: ${dest}.backup.${STAMP}"
    fi
    ln -s "$(readlink -f "$src")" "$dest"
}

install_dotfiles() {
    local base="$SCRIPT_DIR/dotfiles"
    [ -d "$base" ] || return 0

    if [ "$DOTFILES_MODE" = "no" ]; then
        info "Omito las configs de aplicaciones"
        return 0
    fi
    if [ "$DOTFILES_MODE" = "ask" ] \
       && ! confirm "¿Instalar configs de wofi, kitty, zsh, yazi, cava, btop y GTK/Qt? [Y/n]" "Y"; then
        info "Omito las configs de aplicaciones"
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

    success "Configs de aplicaciones enlazadas (wofi, kitty, cava, yazi, btop, GTK/Qt)"
    if [ -f "$HOME/.zshrc" ]; then
        success "zsh: $HOME/.zshrc"
    fi

    # Plugin de wofi que hace que la selección siga al ratón.
    local wofidir="$base/config/wofi"
    if command -v gcc &>/dev/null && [ -x "$wofidir/build-hover.sh" ]; then
        if ( cd "$wofidir" && ./build-hover.sh >/dev/null 2>&1 ); then
            link_dotfile "$wofidir/libwofi-hover.so" "$CONFIG_HOME/wofi/libwofi-hover.so"
            success "Plugin wofi-hover compilado"
        else
            warn "No se pudo compilar wofi-hover; wofi funciona sin seguir al ratón"
        fi
    elif [ ! -f "$wofidir/libwofi-hover.so" ]; then
        warn "gcc no encontrado: wofi funciona sin seguir al ratón"
    fi

    # Iconos monocromo para wofi (si el script está disponible).
    if [ -x "$wofidir/monochrome-icons.sh" ] && command -v wofi &>/dev/null; then
        if bash "$wofidir/monochrome-icons.sh" >/dev/null 2>&1; then
            success "Tema de iconos wofi-mono generado"
        fi
    fi

    if command -v zsh &>/dev/null && [ "${SHELL:-}" != "$(command -v zsh)" ]; then
        info "Para usar zsh por defecto: chsh -s $(command -v zsh)"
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
            warn "Hyprland config found at $HYPR_DIR/hyprland.lua"
            if ! confirm "¿Reemplazarla por la de Quickshell Dots (se guarda backup)? [Y/n]" "Y"; then
                HYPR_MODE="no"
            else
                HYPR_MODE="yes"
            fi
        elif confirm "¿Instalar también la configuración de Hyprland (keybinds, reglas, animaciones)? [Y/n]" "Y"; then
            HYPR_MODE="yes"
        else
            HYPR_MODE="no"
        fi
    fi

    [ "$HYPR_MODE" = "yes" ] || { info "Omito la configuración de Hyprland"; return 0; }

    mkdir -p "$HYPR_DIR"

    if [ -L "$HYPR_DIR/hyprland.lua" ] && [ "$(readlink -f "$HYPR_DIR/hyprland.lua")" = "$(readlink -f "$src")" ]; then
        success "Hyprland config already linked"
    else
        if [ -e "$HYPR_DIR/hyprland.lua" ] || [ -L "$HYPR_DIR/hyprland.lua" ]; then
            backup_path "$HYPR_DIR/hyprland.lua"
        fi
        if [ "$USE_SYMLINK" = "1" ]; then
            ln -s "$(readlink -f "$src")" "$HYPR_DIR/hyprland.lua"
            success "Linked $HYPR_DIR/hyprland.lua"
        else
            cp "$src" "$HYPR_DIR/hyprland.lua"
            success "Copied $HYPR_DIR/hyprland.lua"
        fi
    fi

    # Configuración por equipo (monitores, GPU, teclado). Nunca se pisa.
    if [ ! -e "$HYPR_DIR/quickshell-host.lua" ]; then
        cp "$SCRIPT_DIR/hypr/quickshell-host.example.lua" "$HYPR_DIR/quickshell-host.lua"
        info "Creado $HYPR_DIR/quickshell-host.lua (edítalo: monitores, teclado, GPU)"
    else
        success "Host overrides already present: $HYPR_DIR/quickshell-host.lua"
    fi
    HYPR_INSTALLED=1
}

reload_hypr() {
    [ "${HYPR_INSTALLED:-0}" = "1" ] || return 0
    [ "$RESTART" = "1" ] || return 0
    if command -v hyprctl &>/dev/null && hyprctl monitors &>/dev/null; then
        if confirm "¿Recargar Hyprland ahora para aplicar los cambios? [Y/n]" "Y"; then
            hyprctl reload >/dev/null 2>&1 && success "Hyprland reloaded" || warn "hyprctl reload falló"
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

    info "Restarting quickshell to load the updated code"
    if command -v qs &>/dev/null && qs ipc call shell restartShell &>/dev/null; then
        success "Quickshell restarted"
        return 0
    fi
    pkill -x quickshell 2>/dev/null || true
    pkill -f "/bin/quickshell" 2>/dev/null || true
    sleep 0.5
    if [ -n "${WAYLAND_DISPLAY:-}" ]; then
        nohup quickshell >/dev/null 2>&1 &
        success "Quickshell restarted"
    else
        warn "No Wayland session detected; start quickshell inside your session"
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
        if ! confirm "¿Instalar/actualizar el tema SDDM? (requiere sudo) [y/N]" "N"; then
            info "Omito el tema SDDM"
            return 0
        fi
    fi

    if [ "$DISTRO" = "nixos" ]; then
        info "NixOS: el tema SDDM se instala de forma declarativa."
        echo -e "    ${CYAN}1) Copia el módulo:${NC}"
        echo -e "      sudo cp $src/nixos.nix /etc/nixos/quickshell-sddm.nix"
        echo -e "    ${CYAN}2) Añade a configuration.nix:${NC}"
        echo -e "      imports = [ ./quickshell-sddm.nix ];"
        echo -e "    ${CYAN}3) Aplica:${NC}  sudo nixos-rebuild switch"
        if confirm "¿Copiar el módulo a /etc/nixos/quickshell-sddm.nix? [y/N]" "N"; then
            run_root cp "$src/nixos.nix" /etc/nixos/quickshell-sddm.nix
            success "Módulo copiado; añade el import y ejecuta nixos-rebuild switch"
        fi
        return 0
    fi

    command -v sddm &>/dev/null || warn "SDDM no detectado; el tema se instala igualmente"

    local dest="/usr/share/sddm/themes/quickshell"
    run_root mkdir -p "$dest"
    run_root cp -r "$src"/. "$dest"/
    success "Tema SDDM instalado en $dest"

    if [ -f /etc/sddm.conf.d/quickshell.conf ]; then
        run_root cp /etc/sddm.conf.d/quickshell.conf "/etc/sddm.conf.d/quickshell.conf.bak.$STAMP" || true
    fi
    run_root mkdir -p /etc/sddm.conf.d
    printf '[Theme]\nCurrent=quickshell\n' | run_root tee /etc/sddm.conf.d/quickshell.conf >/dev/null
    success "Tema activado en /etc/sddm.conf.d/quickshell.conf"
}

# ---------------------------------------------------------------------------
# Dirs and summary
# ---------------------------------------------------------------------------

setup_dirs() {
    mkdir -p "$WALLPAPER_DIR"
    success "Wallpaper directory ready: $WALLPAPER_DIR"
    mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell"
    success "Data directory ready"
}

print_summary() {
    echo ""
    if [ "$ACTION" = "updated" ]; then
        echo -e "${PURPLE}${BOLD}Update complete${NC}"
    else
        echo -e "${PURPLE}${BOLD}Installation complete${NC}"
    fi
    echo ""
    echo -e "${BOLD}Start:${NC}        qs        ${CYAN}(o añade exec-once = qs en Hyprland)${NC}"
    echo -e "${BOLD}Reload hypr:${NC}  hyprctl reload"
    echo ""
    echo -e "${BOLD}Keybinds incluidos:${NC}"
    echo -e "  ${CYAN}SUPER+Space${NC} lanzador    ${CYAN}SUPER+A/D${NC} sidebars"
    echo -e "  ${CYAN}SUPER+W${NC} wallpapers    ${CYAN}SUPER+X${NC} calendario"
    echo -e "  ${CYAN}SUPER+M${NC} bloquear      ${CYAN}SUPER+S${NC} captura de región"
    echo ""
    echo -e "${BOLD}Per-machine:${NC}  $HYPR_DIR/quickshell-host.lua"
    echo -e "${BOLD}Themes:${NC}       echo \"forest-vermilion\" > ~/.cache/quickshell_theme"
    echo -e "${BOLD}Wallpapers:${NC}   $WALLPAPER_DIR/"
    echo -e "${BOLD}Update:${NC}       git pull && ./install.sh --update"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    parse_args "$@"

    echo ""
    echo -e "${PURPLE}${BOLD}Quickshell Dots installer${NC}"
    echo ""

    # Self-update: en modo --update trae la última versión del instalador
    # antes de continuar (evita quedarse con lógica vieja).
    if [ "$UPDATE_ONLY" = "1" ] && [ "${QS_DOTS_SELF_UPDATED:-0}" != "1" ] \
       && is_git_repo "$SCRIPT_DIR" && [ -z "$(git -C "$SCRIPT_DIR" status --porcelain)" ]; then
        if git -C "$SCRIPT_DIR" pull --ff-only >/dev/null 2>&1; then
            export QS_DOTS_SELF_UPDATED=1
            exec "$SCRIPT_DIR/install.sh" "$@"
        fi
    fi

    if [ "$UPDATE_ONLY" = "1" ] && [ "$SCRIPT_DIR" != "$CONFIG_DIR" ] \
       && [ ! -e "$CONFIG_DIR" ] && [ ! -L "$CONFIG_DIR" ]; then
        warn "No existing installation found; running a normal install"
        UPDATE_ONLY=0
        DEPS_MODE="ask"; HYPR_MODE="ask"; SDDM_MODE="ask"; DOTFILES_MODE="ask"; FONT_MODE="ask"
    fi

    DISTRO="$(detect_distro)"
    info "Detected distro family: ${BOLD}${DISTRO}${NC}"
    [ "$UPDATE_ONLY" = "1" ] && ACTION="updated" || true

    if [ "$DEPS_MODE" = "yes" ]; then
        install_dependencies
    elif [ "$DEPS_MODE" = "ask" ] && quickshell_deps_missing; then
        if confirm "¿Instalar los paquetes que faltan con el gestor de ${DISTRO}? [Y/n]" "Y"; then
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
        success "Quickshell found"
    else
        warn "Quickshell not found"
        echo -e "    ${CYAN}Docs: https://quickshell.outfoxxed.me/docs/getting-started${NC}"
    fi
}

check_compositor() {
    if command -v hyprctl &>/dev/null || pgrep -x Hyprland &>/dev/null; then
        success "Hyprland found"
    else
        warn "Hyprland not found: the shell needs its workspaces, IPC and capture API"
    fi
}

main "$@"
