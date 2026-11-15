#!/usr/bin/env bash
# Quickshell Dots installer.
# Copies this repo to ~/.config/quickshell, installs the UI font and
# optionally the SDDM theme. It hints the packages needed per distro but
# never installs packages on its own.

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
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
FONT_DIR="$HOME/.local/share/fonts"
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"

# Normalize distro families: ID from /etc/os-release, falling back to
# ID_LIKE for derivatives.
detect_distro() {
    local id="" like=""
    if [ -f /etc/os-release ]; then
        id="$(. /etc/os-release; echo "${ID:-unknown}")"
        like="$(. /etc/os-release; echo "${ID_LIKE:-}")"
    fi

    case "$id" in
        arch|endeavouros|manjaro|cachyos|garuda|arcolinux|artix) echo "arch" ;;
        fedora) echo "fedora" ;;
        ubuntu|pop|neon|zorin|linuxmint|elementary) echo "debian" ;;
        debian|kali|raspbian) echo "debian" ;;
        opensuse-tumbleweed|opensuse-leap|suse) echo "opensuse" ;;
        nixos) echo "nixos" ;;
        *)
            case "$like" in
                *arch*)  echo "arch" ;;
                *fedora*|*rhel*) echo "fedora" ;;
                *debian*) echo "debian" ;;
                *suse*)  echo "opensuse" ;;
                *)       echo "unknown" ;;
            esac
            ;;
    esac
}

DISTRO="$(detect_distro)"

# Package hint per distro family. Hyprland comes first: it is required, not
# optional. Quickshell itself is not packaged everywhere, so the official
# docs stay the source of truth for it.
pkg_hint() {
    case "$DISTRO" in
        arch)
            echo "sudo pacman -S --needed hyprland qt6-base qt6-declarative qt6-5compat pipewire wireplumber brightnessctl networkmanager bluez bluez-utils power-profiles-daemon wf-recorder slurp grim swappy hyprsunset"
            echo "AUR helper (paru on CachyOS, yay elsewhere): swww mpvpaper gpu-screen-recorder"
            echo "quickshell: paru -S quickshell-git (or follow the official docs)"
            ;;
        fedora)
            echo "sudo dnf install hyprland qt6-qtbase qt6-qtdeclarative qt6-qt5compat pipewire wireplumber brightnessctl NetworkManager bluez power-profiles-daemon wf-recorder slurp grim swappy"
            echo "swww, mpvpaper, gpu-screen-recorder: from COPR or build from source"
            ;;
        debian)
            echo "sudo apt install pipewire wireplumber brightnessctl network-manager bluez power-profiles-daemon grim slurp"
            echo "hyprland: in the repos on recent releases only; on older ones build from source (see the Hyprland wiki)"
            echo "qt6-5compat: install qt6 packages as needed by the official Quickshell guide"
            echo "wf-recorder, swww, mpvpaper, gpu-screen-recorder: build from source or check for PPAs"
            ;;
        opensuse)
            echo "sudo zypper install hyprland pipewire wireplumber brightnessctl NetworkManager bluez grim slurp"
            echo "qt6, quickshell and the screen recorders: see the official docs / OBS repos"
            ;;
        nixos)
            echo "environment.systemPackages = with pkgs; [ quickshell hyprland brightnessctl swww mpvpaper power-profiles-daemon wf-recorder slurp grim swappy hyprsunset ];"
            echo "services.pipewire.enable = true; networking.networkmanager.enable = true; hardware.bluetooth.enable = true;"
            ;;
        *)
            echo "Install Hyprland and the Quickshell dependencies for your distro."
            ;;
    esac
}

check_quickshell() {
    if command -v quickshell &>/dev/null; then
        success "Quickshell found"
    else
        warn "Quickshell not found"
        echo -e "    ${CYAN}Follow the official guide: https://quickshell.outfoxxed.me/docs/getting-started${NC}"
    fi
}

check_compositor() {
    if command -v hyprctl &>/dev/null || pgrep -x Hyprland &>/dev/null; then
        success "Hyprland found"
    else
        warn "Hyprland not found"
        echo -e "    ${CYAN}This shell requires Hyprland: workspaces, IPC and window recording use its API.${NC}"
        echo -e "    ${CYAN}Other compositors (niri, sway, etc.) are not supported yet.${NC}"
    fi
}

check_dependencies() {
    local required=(pactl brightnessctl nmcli)
    local optional=(swww mpvpaper bluetoothctl powerprofilesctl wf-recorder slurp grim swappy gpu-screen-recorder hyprsunset
                    lpstat system-config-printer nerd-dictation wvkbd-mobintl gnome-network-displays)
    local missing=() miss_opt=() cmd

    for cmd in "${required[@]}"; do
        if command -v "$cmd" &>/dev/null; then
            success "$cmd found"
        else
            error "$cmd not found (required)"
            missing+=("$cmd")
        fi
    done

    for cmd in "${optional[@]}"; do
        if command -v "$cmd" &>/dev/null; then
            success "$cmd found"
        else
            miss_opt+=("$cmd")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        echo ""
        warn "Missing required dependencies: ${missing[*]}"
        echo ""
        pkg_hint | while IFS= read -r line; do echo -e "    ${CYAN}$line${NC}"; done
        echo ""
    fi

    if [ ${#miss_opt[@]} -gt 0 ]; then
        info "Optional packages not found: ${miss_opt[*]} (wallpapers, bluetooth, power profiles)"
    fi
}

install_font() {
    if fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
        success "JetBrainsMono Nerd Font already installed"
        return 0
    fi

    echo ""
    read -rp "Install JetBrainsMono Nerd Font? [Y/n] " answer
    answer="${answer:-Y}"
    if [[ ! "$answer" =~ ^[Yy]$ ]]; then
        warn "Skipping font installation (the shell needs this font for icons)"
        return 0
    fi

    info "Downloading JetBrainsMono Nerd Font..."
    mkdir -p "$FONT_DIR"
    if command -v curl &>/dev/null; then
        curl -fLo /tmp/JetBrainsMono.zip \
            "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
    elif command -v wget &>/dev/null; then
        wget -qO /tmp/JetBrainsMono.zip \
            "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
    else
        error "Neither curl nor wget found; install the font manually"
        return 1
    fi

    unzip -qo /tmp/JetBrainsMono.zip -d "$FONT_DIR/JetBrainsMono"
    rm -f /tmp/JetBrainsMono.zip
    fc-cache -f 2>/dev/null
    success "Font installed"
}

install_config() {
    echo ""

    # If the config dir IS this repo and it is a git clone, just pull:
    # quickshell hot-reloads the changes and nothing needs to be restarted.
    if [ "$SCRIPT_DIR" = "$CONFIG_DIR" ] && git -C "$CONFIG_DIR" remote get-url origin &>/dev/null; then
        info "Configuration folder is a git clone; updating it with git pull"
        if git -C "$CONFIG_DIR" pull --ff-only; then
            success "Configuration updated (quickshell hot-reloads the changes)"
        else
            warn "git pull failed; resolve it manually with git in $CONFIG_DIR"
        fi
        return 0
    fi

    # Replacing files under a running quickshell makes it reload repeatedly
    # and often error mid-copy. Offer to stop it and restart after.
    local shell_running=0
    if pgrep -x quickshell &>/dev/null || pgrep -x ".quickshell-wrapped" &>/dev/null; then
        shell_running=1
        warn "Quickshell is running; it may reload or error while files are replaced"
        read -rp "Stop quickshell for the install and restart it after? [Y/n] " answer
        answer="${answer:-Y}"
        if [[ "$answer" =~ ^[Yy]$ ]]; then
            pkill -x quickshell 2>/dev/null || true
            pkill -x ".quickshell-wrapped" 2>/dev/null || true
            sleep 0.5
            success "Quickshell stopped"
        else
            shell_running=2
        fi
    fi

    if [ -d "$CONFIG_DIR" ] && [ "$SCRIPT_DIR" != "$CONFIG_DIR" ] && [ -n "$(ls -A "$CONFIG_DIR" 2>/dev/null)" ]; then
        warn "Existing configuration found at $CONFIG_DIR"
        read -rp "Back it up and overwrite? [Y/n] " answer
        answer="${answer:-Y}"
        if [[ "$answer" =~ ^[Yy]$ ]]; then
            local backup="${CONFIG_DIR}.backup.$(date +%Y%m%d_%H%M%S)"
            mv "$CONFIG_DIR" "$backup"
            success "Backed up to $backup"
        else
            warn "Skipping configuration copy"
            return 0
        fi
    fi

    if [ "$SCRIPT_DIR" = "$CONFIG_DIR" ]; then
        success "Already running from $CONFIG_DIR"
    else
        mkdir -p "$CONFIG_DIR"
        cp -r "$SCRIPT_DIR"/. "$CONFIG_DIR/"
        rm -rf "$CONFIG_DIR/.git"
        success "Configuration installed to $CONFIG_DIR"
    fi

    if [ "$shell_running" = "1" ]; then
        if [ -n "${WAYLAND_DISPLAY:-}" ]; then
            nohup quickshell >/dev/null 2>&1 &
            success "Quickshell restarted"
        else
            warn "No Wayland session detected; run 'quickshell' inside your session"
        fi
    fi
}

setup_dirs() {
    mkdir -p "$WALLPAPER_DIR"
    success "Wallpaper directory ready: $WALLPAPER_DIR"

    mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell"
    success "Data directory ready"
}

install_sddm() {
    local sddm_src="$SCRIPT_DIR/sddm-theme-quickshell"
    local sddm_dest="/usr/share/sddm/themes/quickshell"

    if [ ! -d "$sddm_src" ]; then
        warn "SDDM theme folder not found in this repo; skipping"
        return 0
    fi

    echo ""
    read -rp "Install SDDM login theme? (requires sudo) [y/N] " answer
    answer="${answer:-N}"
    if [[ "$answer" =~ ^[Yy]$ ]]; then
        sudo mkdir -p "$sddm_dest"
        sudo cp -r "$sddm_src"/. "$sddm_dest/"
        success "SDDM theme installed to $sddm_dest"
        echo -e "    ${CYAN}Set it in /etc/sddm.conf: [Theme] Current=quickshell${NC}"
    else
        info "Skipping SDDM theme"
    fi
}

print_summary() {
    echo ""
    echo -e "${PURPLE}${BOLD}Installation complete${NC}"
    echo ""
    echo -e "${BOLD}Start the shell:${NC}  quickshell"
    echo -e "${BOLD}Or autostart:${NC}    exec-once = quickshell   (in hyprland.conf)"
    echo ""
    echo -e "${BOLD}Keybinds (hyprland.conf):${NC}"
    echo -e "  ${CYAN}bind = SUPER, Space, exec, qs ipc call shell toggleLauncher${NC}"
    echo -e "  ${CYAN}bind = SUPER, A,     exec, qs ipc call shell toggleLeft${NC}"
    echo -e "  ${CYAN}bind = SUPER, D,     exec, qs ipc call shell toggleRight${NC}"
    echo -e "  ${CYAN}bind = SUPER, C,     exec, qs ipc call shell toggleCalendar${NC}"
    echo -e "  ${CYAN}bind = SUPER, W,     exec, qs ipc call shell toggleWallpapers${NC}"
    echo ""
    echo -e "${BOLD}Switch theme:${NC}  echo \"catppuccin\" > ~/.cache/quickshell_theme"
    echo -e "${BOLD}Wallpapers:${NC}    ~/Pictures/Wallpapers/"
}

main() {
    echo ""
    echo -e "${PURPLE}${BOLD}Quickshell Dots installer${NC}"
    echo ""

    check_quickshell
    check_compositor
    echo ""
    info "Detected distro family: ${BOLD}${DISTRO}${NC}"
    check_dependencies

    echo ""
    install_font
    install_config
    setup_dirs
    install_sddm
    print_summary
}

main "$@"
