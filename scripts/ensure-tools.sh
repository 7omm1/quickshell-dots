#!/usr/bin/env bash
# Instala dependencias de usuario para las herramientas del sidebar.
# En NixOS usa el perfil de usuario (no requiere root). En otras distros
# usa pkexec/polkit para el gestor de paquetes del sistema.
set -u

DISTRO="unknown"
[ -r /etc/os-release ] && . /etc/os-release && DISTRO="${ID:-unknown}"

has() { command -v "$1" >/dev/null 2>&1; }

nix_install() {
    if has nix; then
        nix profile add --accept-flake-config "$@" && return 0
    fi
    return 1
}

pkg_install() {
    if [ "$DISTRO" = "nixos" ]; then
        nix_install "$@"
        return $?
    fi

    local -a runner=()
    if [ "$(id -u)" -eq 0 ]; then
        runner=()
    elif [ -n "${QS_SUDO_ASKPASS:-}" ] && [ -x "${QS_SUDO_ASKPASS}" ] && has sudo; then
        runner=(env SUDO_ASKPASS="$QS_SUDO_ASKPASS" sudo -A -p "")
    elif has pkexec; then
        runner=(pkexec)
    elif has sudo; then
        runner=(sudo)
    else
        echo "No hay pkexec ni sudo para instalar paquetes." >&2
        return 1
    fi

    case "$DISTRO" in
        arch|endeavouros|manjaro|cachyos|garuda)
            "${runner[@]}" pacman -S --needed --noconfirm "$@"
            ;;
        fedora)
            "${runner[@]}" dnf install -y "$@"
            ;;
        debian|ubuntu|linuxmint|pop)
            "${runner[@]}" apt-get update && "${runner[@]}" apt-get install -y "$@"
            ;;
        opensuse*|suse)
            "${runner[@]}" zypper --non-interactive install "$@"
            ;;
        *)
            echo "Distro no reconocida: instala manualmente: $*" >&2
            return 1
            ;;
    esac
}

case "${1:-}" in
    cast)
        has gnome-network-displays && exit 0
        if has flatpak && flatpak info org.gnome.NetworkDisplays >/dev/null 2>&1; then
            exit 0
        fi
        case "$DISTRO" in
            nixos)
                nix_install nixpkgs#gnome-network-displays nixpkgs#avahi
                ;;
            arch|endeavouros|manjaro|cachyos|garuda)
                pkg_install flatpak avahi &&
                    flatpak install --user --noninteractive --assumeyes \
                        https://flathub.org/repo/appstream/org.gnome.NetworkDisplays.flatpakref
                ;;
            *)
                pkg_install gnome-network-displays avahi
                ;;
        esac
        ;;
    keyboard)
        has wvkbd-mobintl && exit 0
        if [ "$DISTRO" = "nixos" ]; then
            nix_install nixpkgs#wvkbd
        else
            pkg_install wvkbd
        fi
        ;;
    print)
        local_missing=0
        has lpstat || local_missing=1
        has lpadmin || local_missing=1
        has system-config-printer || local_missing=1
        has lsusb || local_missing=1
        [ "$local_missing" -eq 0 ] && exit 0
        case "$DISTRO" in
            nixos)
                nix_install nixpkgs#cups nixpkgs#cups-filters \
                    nixpkgs#system-config-printer nixpkgs#usbutils nixpkgs#gutenprint
                ;;
            arch|endeavouros|manjaro|cachyos|garuda)
                pkg_install cups cups-filters system-config-printer usbutils \
                    gutenprint foomatic-db-gutenprint-ppds
                ;;
            debian|ubuntu|linuxmint|pop)
                pkg_install cups cups-client cups-filters system-config-printer \
                    usbutils printer-driver-gutenprint
                ;;
            fedora)
                pkg_install cups cups-filters system-config-printer usbutils gutenprint
                ;;
            opensuse*|suse)
                pkg_install cups cups-filters system-config-printer usbutils gutenprint
                ;;
            *)
                pkg_install cups cups-client system-config-printer usbutils
                ;;
        esac
        ;;
    voice)
        missing=()
        has python3 || missing+=("python3")
        has wtype || missing+=("wtype")
        has curl || missing+=("curl")
        [ ${#missing[@]} -eq 0 ] && exit 0
        if [ "$DISTRO" = "nixos" ]; then
            nix_install nixpkgs#python3 nixpkgs#python3Packages.pip nixpkgs#wtype nixpkgs#curl
        else
            pkg_install python3 python3-pip wtype curl
        fi
        ;;
    *)
        echo "uso: $0 {cast|keyboard|print|voice}" >&2
        exit 2
        ;;
esac
