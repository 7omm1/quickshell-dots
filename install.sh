#!/usr/bin/env bash
# Quickshell Dots installer.
# Copies this repo to ~/.config/quickshell, installs the UI font and
# optionally the SDDM theme. It hints the packages needed per distro but
# never installs packages on its own.
#
# Running it again on an existing installation updates it in place:
# git clones are pulled, plain folders are backed up and refreshed.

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

UPDATE_ONLY=0
ASSUME_YES=0
RESTART="1"
INSTALL_SDDM=0
ACTION="installed"

usage() {
    printf '%b\n' "$(cat <<EOF
${BOLD}Quickshell Dots installer${NC}

Usage: ./install.sh [options]

Options:
  -u, --update       Update an existing installation in place. Skips the font
                     and SDDM prompts and does not touch extra files.
  -y, --yes          Assume "yes" for every prompt.
      --no-restart   Do not restart a running quickshell after updating.
      --sddm         Ask to install/update the SDDM login theme.
  -h, --help         Show this help.

Without options the installer detects an existing installation at
$CONFIG_DIR and updates it instead of overwriting it.
EOF
)"
}

confirm() {
    local prompt="$1" default="${2:-Y}" answer=""
    if [ "$ASSUME_YES" = "1" ]; then
        return 0
    fi
    read -rp "$prompt " answer || answer=""
    answer="${answer:-$default}"
    [[ "$answer" =~ ^[Yy]$ ]]
}

# ---------------------------------------------------------------------------
# Distro / dependency checks
# ---------------------------------------------------------------------------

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

# ---------------------------------------------------------------------------
# Git helpers
# ---------------------------------------------------------------------------

is_git_repo() {
    git -C "$1" rev-parse --git-dir &>/dev/null
}

# Compare remotes ignoring a trailing slash or .git suffix.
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

# Pull an existing git clone. Returns 0 when updated/up to date, 1 when it
# could not be updated (so the caller can fall back to copying files).
update_git_clone() {
    local dir="$1" before after short_before short_after

    if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
        warn "Local changes detected in $dir"
        if [ "$ASSUME_YES" != "1" ] && ! confirm "Try 'git pull' anyway (conflicts abort safely)? [y/N]" "N"; then
            warn "Skipping git update; commit or stash your changes and run this script again"
            return 1
        fi
    fi

    before="$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo "")"
    info "Pulling the latest changes in $dir"
    if ! git -C "$dir" pull --ff-only; then
        error "git pull failed in $dir"
        echo -e "    ${CYAN}Resolve it manually (git status / git stash / git pull), then start quickshell.${NC}"
        return 1
    fi

    after="$(git -C "$dir" rev-parse HEAD 2>/dev/null || echo "")"
    if [ "$before" = "$after" ]; then
        success "Already up to date (${after:0:7})"
    else
        short_before="${before:0:7}"
        short_after="${after:0:7}"
        success "Updated $short_before -> $short_after"
        ACTION="updated"
    fi
    return 0
}

# ---------------------------------------------------------------------------
# Install / update steps
# ---------------------------------------------------------------------------

install_font() {
    if fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
        success "JetBrainsMono Nerd Font already installed"
        return 0
    fi

    if [ "$UPDATE_ONLY" = "1" ] || [ "$ASSUME_YES" = "1" ]; then
        warn "JetBrainsMono Nerd Font not found; the shell needs it for icons"
        echo -e "    ${CYAN}Re-run ./install.sh without --update to install it.${NC}"
        return 0
    fi

    echo ""
    if ! confirm "Install JetBrainsMono Nerd Font? [Y/n]"; then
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

quickshell_running() {
    pgrep -x quickshell &>/dev/null || pgrep -f quickshell-wrapped &>/dev/null
}

restart_shell() {
    [ "$RESTART" = "1" ] || return 0
    if ! quickshell_running; then
        return 0
    fi

    info "Restarting quickshell to load the updated code"
    if command -v qs &>/dev/null && qs ipc call shell restartShell &>/dev/null; then
        success "Quickshell restarted"
        return 0
    fi

    pkill -x quickshell 2>/dev/null || true
    pkill -f quickshell-wrapped 2>/dev/null || true
    sleep 0.5
    if [ -n "${WAYLAND_DISPLAY:-}" ]; then
        nohup quickshell >/dev/null 2>&1 &
        success "Quickshell restarted"
    else
        warn "No Wayland session detected; start quickshell inside your session"
    fi
}

backup_config() {
    local backup="${CONFIG_DIR}.backup.$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$backup"
    cp -a "$CONFIG_DIR/." "$backup/"
    success "Backup created at $backup"
}

# Copy the repo over CONFIG_DIR. If CONFIG_DIR was not a git clone, the .git
# folder from this checkout is removed so the result stays a plain folder.
copy_config() {
    local had_git=0
    [ -d "$CONFIG_DIR/.git" ] && had_git=1

    mkdir -p "$CONFIG_DIR"
    cp -a "$SCRIPT_DIR/." "$CONFIG_DIR/"
    if [ "$had_git" = "0" ] && [ "$SCRIPT_DIR" != "$CONFIG_DIR" ]; then
        rm -rf "$CONFIG_DIR/.git"
    fi
    success "Configuration copied to $CONFIG_DIR"
}

install_config() {
    echo ""

    # Case 1: already running from the config folder.
    if [ "$SCRIPT_DIR" = "$CONFIG_DIR" ]; then
        if is_git_repo "$CONFIG_DIR"; then
            if update_git_clone "$CONFIG_DIR"; then
                restart_shell
            fi
        else
            success "Configuration already lives in $CONFIG_DIR; nothing to copy"
            if [ "$UPDATE_ONLY" = "1" ]; then
                warn "This folder is not a git clone, so there is nothing to pull"
                echo -e "    ${CYAN}Update it manually or clone the repo into $CONFIG_DIR.${NC}"
            fi
        fi
        return 0
    fi

    # Case 2: an installation already exists elsewhere.
    if [ -f "$CONFIG_DIR/shell.qml" ]; then
        info "Existing installation found at $CONFIG_DIR; updating it"

        if is_git_repo "$CONFIG_DIR" && is_git_repo "$SCRIPT_DIR" && same_remote "$SCRIPT_DIR" "$CONFIG_DIR"; then
            if update_git_clone "$CONFIG_DIR"; then
                restart_shell
                return 0
            fi
            warn "Falling back to copying the files from this checkout"
        elif is_git_repo "$CONFIG_DIR"; then
            warn "The installed folder is a git clone but points to a different remote"
            info "Updating the files in place; git metadata is preserved"
        else
            info "The installed folder is not a git clone; copying the files over it"
        fi

        if ! confirm "Update the existing installation (a timestamped backup is created)? [Y/n]"; then
            warn "Skipping configuration update"
            return 0
        fi
        backup_config
        copy_config
        ACTION="updated"
        restart_shell
        return 0
    fi

    # Case 3: fresh install.
    if [ -d "$CONFIG_DIR" ] && [ -n "$(ls -A "$CONFIG_DIR" 2>/dev/null)" ]; then
        warn "Existing non-Quickshell configuration found at $CONFIG_DIR"
        if ! confirm "Back it up and replace it with Quickshell Dots? [Y/n]"; then
            warn "Skipping configuration copy"
            return 0
        fi
        backup_config
        # Replace, not merge, so no stale files or git metadata survive.
        [ -n "$CONFIG_DIR" ] && rm -rf "$CONFIG_DIR"
    fi
    copy_config

    if quickshell_running; then
        warn "Quickshell is running; restarting it to load the new configuration"
        restart_shell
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

    if [ "$UPDATE_ONLY" = "1" ] && [ "$INSTALL_SDDM" != "1" ]; then
        if [ -d "$sddm_dest" ]; then
            info "SDDM theme already installed; use --sddm to refresh it"
        fi
        return 0
    fi

    echo ""
    if ! confirm "Install/update the SDDM login theme? (requires sudo) [y/N]" "N"; then
        info "Skipping SDDM theme"
        return 0
    fi

    sudo mkdir -p "$sddm_dest"
    sudo cp -r "$sddm_src"/. "$sddm_dest/"
    success "SDDM theme installed to $sddm_dest"
    echo -e "    ${CYAN}Set it in /etc/sddm.conf: [Theme] Current=quickshell${NC}"
}

print_summary() {
    echo ""
    if [ "$ACTION" = "updated" ]; then
        echo -e "${PURPLE}${BOLD}Update complete${NC}"
    else
        echo -e "${PURPLE}${BOLD}Installation complete${NC}"
    fi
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

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            -u|--update)   UPDATE_ONLY=1 ;;
            -y|--yes)      ASSUME_YES=1 ;;
            --no-restart)  RESTART="0" ;;
            --sddm)        INSTALL_SDDM=1 ;;
            -h|--help)     usage; exit 0 ;;
            *)
                error "Unknown option: $1"
                usage
                exit 2
                ;;
        esac
        shift
    done
}

main() {
    parse_args "$@"

    echo ""
    echo -e "${PURPLE}${BOLD}Quickshell Dots installer${NC}"
    echo ""

    if [ "$UPDATE_ONLY" = "1" ] && [ ! -f "$CONFIG_DIR/shell.qml" ]; then
        warn "No existing installation found at $CONFIG_DIR"
        info "Running a normal installation instead"
        UPDATE_ONLY=0
    fi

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
