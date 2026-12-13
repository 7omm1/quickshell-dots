#!/usr/bin/env bash
# Abre el selector de receptores y gestiona su sesión desde Quickshell.
set -u

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
app_id=org.gnome.NetworkDisplays
unit=quickshell-cast.service
audio_unit=quickshell-cast-audio.service
smooth_launcher=${XDG_DATA_HOME:-$HOME/.local/share}/quickshell-cast/launch

flatpak_installed() {
    command -v flatpak >/dev/null && flatpak info "$app_id" >/dev/null 2>&1
}

available() {
    [[ -x "$smooth_launcher" ]] || command -v gnome-network-displays >/dev/null || flatpak_installed
}

avahi_running() {
    systemctl is-active --quiet avahi-daemon.service
}

running() {
    systemctl --user is-active --quiet "$unit"
}

status() {
    printf 'AVAILABLE=%s\n' "$(available && echo 1 || echo 0)"
    printf 'RUNNING=%s\n' "$(running && echo 1 || echo 0)"
    printf 'AVAHI=%s\n' "$(avahi_running && echo 1 || echo 0)"
    printf 'P2P=%s\n' "$(LC_ALL=C nmcli -t -f TYPE device status 2>/dev/null | grep -qx 'wifi-p2p' && echo 1 || echo 0)"
}

prepare() {
    if ! available && ! bash "$script_dir/ensure-tools.sh" cast >&2; then
        echo "Falló la instalación de GNOME Network Displays. Revisa la autenticación y la conexión a Internet."
        return 1
    fi
    if ! available; then
        echo "GNOME Network Displays no aparece instalado."
        return 1
    fi
    if ! avahi_running && command -v pkexec >/dev/null &&
        systemctl cat avahi-daemon.service >/dev/null 2>&1; then
        pkexec systemctl enable --now avahi-daemon.service >&2
    fi
    if avahi_running; then
        echo "READY"
    else
        echo "READY_WITHOUT_AVAHI"
    fi
}

start_cast() {
    local fps=${1:-60} audio=${2:-tv}
    if ! available; then
        prepare >&2 || {
            echo "No se pudo instalar la aplicación de transmisión."
            return 1
        }
    fi

    local -a launcher session_env=()
    local name
    if [[ "$fps" == 60 && -x "$smooth_launcher" ]]; then
        launcher=("$smooth_launcher" "$fps")
    elif command -v gnome-network-displays >/dev/null; then
        launcher=("$(command -v gnome-network-displays)")
    elif flatpak_installed; then
        launcher=("$(command -v flatpak)" run "$app_id")
    else
        launcher=("$smooth_launcher" "$fps")
    fi
    for name in DISPLAY WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE; do
        if [[ -v $name ]]; then
            session_env+=("--setenv=$name=${!name}")
        fi
    done

    if ! running && ! systemd-run --user --quiet --collect --unit="$unit" \
        --property=Type=exec "${session_env[@]}" -- "${launcher[@]}" >&2; then
        echo "No se pudo abrir GNOME Network Displays desde la sesión gráfica."
        return 1
    fi

    sleep 1
    if ! running; then
        echo "El buscador se cerró al iniciar. Consulta journalctl --user -u $unit."
        return 1
    fi
    set_audio "$audio" >&2
    if avahi_running; then
        echo "STARTED"
    else
        echo "STARTED_WITHOUT_AVAHI"
    fi
}

set_audio() {
    case "$1" in
        tv)
            running || return 0
            systemctl --user is-active --quiet "$audio_unit" && return 0
            systemd-run --user --quiet --collect --unit="$audio_unit" \
                --property="BindsTo=$unit" --property="After=$unit" \
                -- /usr/bin/env bash "$script_dir/cast-audio.sh"
            ;;
        local)
            if systemctl --user is-active --quiet "$audio_unit"; then
                systemctl --user stop "$audio_unit"
            fi
            ;;
    esac
}

stop_cast() {
    set_audio local >&2
    if running; then
        if ! systemctl --user stop "$unit"; then
            echo "No se pudo cerrar GNOME Network Displays."
            return 1
        fi
        # Flatpak puede mantener la aplicación en un scope separado.
        if ! command -v gnome-network-displays >/dev/null &&
            flatpak ps --columns=application | grep -Fxq "$app_id"; then
            flatpak kill "$app_id" || {
                echo "No se pudo cerrar GNOME Network Displays."
                return 1
            }
        fi
    fi
    echo "STOPPED"
}

case "${1:-status}" in
    status)  status ;;
    start)   start_cast "${2:-60}" "${3:-tv}" ;;
    stop)    stop_cast ;;
    audio)   set_audio "${2:-local}" ;;
    prepare) prepare ;;
    *)
        echo "uso: $0 {status|start|stop|prepare|audio}" >&2
        exit 2
        ;;
esac
