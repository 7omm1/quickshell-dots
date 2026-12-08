#!/usr/bin/env bash
# Miracast / Chromecast con gnome-network-displays.
#   status  Estado de dependencias y proceso.
#   start   Abre el buscador de pantallas compatibles.
#   stop    Detiene la transmisión.
#   prepare Instala/habilita los servicios del sistema necesarios.
set -u

export LC_ALL=C
has() { command -v "$1" >/dev/null 2>&1; }

notify() {
    has notify-send && notify-send "Transmitir" "$*" >/dev/null 2>&1 || true
}

avahi_running() { pgrep -x avahi-daemon >/dev/null 2>&1 || systemctl is-active --quiet avahi-daemon 2>/dev/null; }

avahi_service() {
    if ! has systemctl; then echo "unknown"; return; fi
    if systemctl cat avahi-daemon.service >/dev/null 2>&1; then
        if systemctl is-active --quiet avahi-daemon.service 2>/dev/null; then echo "active"; else echo "inactive"; fi
    else
        echo "missing"
    fi
}

status() {
    echo "AVAILABLE=$(has gnome-network-displays && echo 1 || echo 0)"
    echo "RUNNING=$(pgrep -f '[g]nome-network-displays' >/dev/null 2>&1 && echo 1 || echo 0)"
    echo "AVAHI=$(avahi_running && echo 1 || echo 0)"
    echo "AVAHI_SERVICE=$(avahi_service)"
    echo "NM=$(systemctl is-active --quiet NetworkManager 2>/dev/null && echo 1 || echo 0)"
    echo "P2P=$(nmcli device status 2>/dev/null | grep -q 'wifi-p2p' && echo 1 || echo 0)"
}

prepare_system() {
    if ! has gnome-network-displays; then
        bash "$HOME/.config/quickshell/scripts/ensure-tools.sh" cast || true
    fi
    if avahi_running; then
        return 0
    fi

    # NixOS sin el módulo de Avahi: habilitar servicios del sistema.
    if [ "$(avahi_service)" = "missing" ] && [ -f /etc/NIXOS ] && has pkexec; then
        notify "Preparando CUPS y Avahi; acepta el diálogo de autenticación."
        pkexec bash "$HOME/.config/quickshell/scripts/setup-system-services.sh" \
            "$HOME/.config/quickshell" || true
    fi

    if ! avahi_running; then
        if [ "$(avahi_service)" = "active" ] || [ "$(avahi_service)" = "inactive" ]; then
            if has pkexec; then
                pkexec systemctl enable --now avahi-daemon.service >/dev/null 2>&1 || true
            fi
        fi
    fi

    avahi_running
}

start_cast() {
    if ! has gnome-network-displays; then
        bash "$HOME/.config/quickshell/scripts/ensure-tools.sh" cast || true
    fi
    if ! has gnome-network-displays; then
        echo "MISSING_GNOME_NETWORK_DISPLAYS"
        notify "No se pudo instalar gnome-network-displays."
        exit 4
    fi

    # Miracast descubre receptores por Wi-Fi Direct; Avahi no debe bloquearlo.
    # Avahi ayuda con el descubrimiento Chromecast en la red local.
    nohup gnome-network-displays >/tmp/gnome-network-displays.log 2>&1 &
    echo "STARTED"
}

stop_cast() {
    pkill -f '[g]nome-network-displays' 2>/dev/null || true
    echo "STOPPED"
}

case "${1:-status}" in
    status)  status ;;
    start)   start_cast ;;
    stop)    stop_cast ;;
    prepare) prepare_system && echo "READY" || { echo "READY_WITHOUT_AVAHI"; exit 0; } ;;
    *)
        echo "uso: $0 {status|start|stop|prepare}" >&2
        exit 2
        ;;
esac
