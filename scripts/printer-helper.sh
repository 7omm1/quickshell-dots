#!/usr/bin/env bash
# Detección y configuración automática de impresoras.
#   status     Informa del estado de CUPS, impresoras, trabajos y USB.
#   enable     Intenta activar/arrancar CUPS (puede pedir autenticación).
#   autosetup  Añade automáticamente las impresoras USB detectadas.
#   add URI MAKE MODEL  Añade una impresora USB concreta.
set -u

export LC_ALL=C
export LANG=C

has() { command -v "$1" >/dev/null 2>&1; }

notify() {
    has notify-send && notify-send "Impresoras" "$*" >/dev/null 2>&1 || true
}

cups_installed() { has lpstat && has lpadmin; }
cups_running()   { lpstat -r 2>/dev/null | grep -q "scheduler is running"; }

cups_service_state() {
    if ! has systemctl; then echo "unknown"; return; fi
    if systemctl cat cups.service >/dev/null 2>&1; then
        if systemctl is-active --quiet cups.service 2>/dev/null; then echo "active"; else echo "inactive"; fi
    else
        echo "missing"
    fi
}

cups_unit_exists() {
    has systemctl && systemctl cat cups.service >/dev/null 2>&1
}

# Localiza el backend USB de CUPS (sirve incluso sin demonio encendido).
usb_backend() {
    local p
    for p in \
        "$HOME/.nix-profile/lib/cups/backend/usb" \
        "/run/current-system/sw/lib/cups/backend/usb" \
        "/usr/lib/cups/backend/usb" \
        "/usr/libexec/cups/backend/usb"; do
        [ -x "$p" ] && { echo "$p"; return 0; }
    done
    if has lpinfo; then
        p="$(dirname "$(dirname "$(command -v lpinfo)")")/lib/cups/backend/usb"
        [ -x "$p" ] && { echo "$p"; return 0; }
    fi
    return 1
}

# Salida: uri|fabricante|modelo
usb_devices() {
    local backend line parsed
    backend="$(usb_backend)" || return 0
    "$backend" 2>/dev/null | while IFS= read -r line; do
        case "$line" in
            "direct usb://"*) ;;
            *) continue ;;
        esac
        parsed="$(printf '%s\n' "$line" \
            | sed -E 's/^[^ ]+ ([^ ]+) "(.*)" "(.*)"$/\1|\2|\3/')"
        printf '%s\n' "$parsed"
    done
}

status() {
    local srv
    srv="$(cups_service_state)"
    echo "CUPS_INSTALLED=$(cups_installed && echo 1 || echo 0)"
    echo "CUPS_RUNNING=$(cups_running && echo 1 || echo 0)"
    echo "CUPS_SERVICE=$srv"
    if ! cups_installed; then
        echo "USB"
        usb_devices || true
        return 0
    fi

    echo "DEFAULT=$(lpstat -d 2>/dev/null | sed -n 's/^system default destination: //p')"
    echo "USB"
    usb_devices || true
    echo "PRINTERS"
    lpstat -p 2>/dev/null || true
    echo "JOBS"
    lpstat -o 2>/dev/null || true
    echo "DEVS"
    lpstat -v 2>/dev/null || true
    echo "CONNS"
    if cups_running; then
        timeout 5 lpinfo -v 2>/dev/null | head -n 24 || true
    fi
}

enable_cups() {
    if cups_running; then
        echo "CUPS ya está activo"
        exit 0
    fi
    if ! cups_installed; then
        bash "$HOME/.config/quickshell/scripts/ensure-tools.sh" print || true
    fi
    if ! cups_unit_exists; then
        if [ -f /etc/NIXOS ] && has pkexec; then
            echo "Habilitando CUPS y Avahi en NixOS (puede pedir contraseña)…"
            pkexec bash "$HOME/.config/quickshell/scripts/setup-system-services.sh" \
                "$HOME/.config/quickshell" || true
        fi
    fi
    if ! cups_unit_exists; then
        echo "CUPS_SERVICE_MISSING"
        notify "CUPS no está habilitado en el sistema. Añade services.printing.enable = true; a configuration.nix."
        exit 3
    fi

    local runner=""
    if [ "$(id -u)" -ne 0 ]; then
        if has pkexec; then runner="pkexec"
        elif has sudo; then runner="sudo"
        fi
    fi
    $runner systemctl enable --now cups.service >/dev/null 2>&1
    sleep 1
    if cups_running; then
        echo "CUPS activado"
    else
        echo "NO_SE_PUDO_ACTIVAR_CUPS"
        exit 4
    fi
}

# Elige un PPD instalado que coincida con la impresora.
find_ppd() {
    local make="$1" model="$2" q line cand
    q="$(printf '%s %s' "$make" "$model" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/.*/g; s/^\.\*//; s/\.\*$//')"

    if cups_running; then
        line="$(lpinfo -m 2>/dev/null | grep -iE "$q" | head -n 1)"
        if [ -n "$line" ]; then
            cand="${line%% *}"
            [ -n "$cand" ] && { echo "$cand"; return 0; }
        fi
    fi

    local dirs=(
        "$HOME/.nix-profile/share/ppd"
        "/run/current-system/sw/share/ppd"
        "/usr/share/ppd"
        "/usr/share/cups/model"
    )
    for dir in "${dirs[@]}"; do
        [ -d "$dir" ] || continue
        cand="$(find "$dir" -type f \( -iname '*.ppd' -o -iname '*.ppd.gz' \) 2>/dev/null \
            | grep -iE "$q" | head -n 1)"
        if [ -n "$cand" ]; then
            if [ "${cand%.gz}" != "$cand" ]; then
                local out="/tmp/qs-printer-$(basename "${cand%.gz}")"
                gzip -dc "$cand" > "$out" 2>/dev/null && cand="$out"
            fi
            echo "$cand"
            return 0
        fi
    done
    return 1
}

install_driver() {
    local make="$1" model="$2" hay pkgs
    hay="$(printf '%s %s' "$make" "$model" | tr '[:upper:]' '[:lower:]')"
    case "$hay" in
        *hp*|*hewlett*) pkgs="hplip" ;;
        *brother*)      pkgs="brlaser gutenprint" ;;
        *samsung*)      pkgs="splix" ;;
        *)              pkgs="gutenprint" ;;
    esac

    # Se instala en el perfil del usuario: los PPD quedan accesibles aunque
    # CUPS se ejecute como servicio del sistema.
    if has nix; then
        local args=()
        for p in $pkgs; do args+=("nixpkgs#$p"); done
        nix profile add --accept-flake-config "${args[@]}" >/dev/null 2>&1 || return 1
        return 0
    fi

    local runner=""
    if [ "$(id -u)" -ne 0 ]; then
        if has pkexec; then runner="pkexec"
        elif has sudo; then runner="sudo"
        fi
    fi
    local distro="unknown"
    [ -r /etc/os-release ] && . /etc/os-release && distro="${ID:-unknown}"
    case "$distro" in
        arch|endeavouros|manjaro|cachyos|garuda)
            $runner pacman -S --needed --noconfirm $pkgs ;;
        fedora)
            $runner dnf install -y $pkgs ;;
        debian|ubuntu|linuxmint|pop)
            $runner apt-get install -y printer-driver-gutenprint hplip ;;
        opensuse*|suse)
            $runner zypper --non-interactive install $pkgs ;;
        *) return 1 ;;
    esac
}

# Añade una impresora. URI puede ser usb://...
add_printer() {
    local uri="$1" make="$2" model="$3" name existing err ppd
    [ -z "$uri" ] && return 2

    existing="$(lpstat -v 2>/dev/null | sed -n 's/^device for [^:]*: //p')"
    printf '%s\n' "$existing" | grep -Fxq "$uri" && return 0

    name="auto-$(printf '%s-%s' "$make" "$model" | tr '[:upper:]' '[:lower:]' \
        | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-36)"
    [ -z "$name" ] || [ "$name" = "auto-" ] && name="auto-usb-printer"

    err="$(mktemp /tmp/qs-lpadmin.XXXXXX)"
    if lpadmin -p "$name" -E -v "$uri" -m everywhere >"$err" 2>&1; then
        cupsenable "$name" >/dev/null 2>&1 || true
        cupsaccept "$name" >/dev/null 2>&1 || true
        [ -z "$(lpstat -d 2>/dev/null | sed -n 's/^system default destination: //p')" ] \
            && lpadmin -d "$name" >/dev/null 2>&1 || true
        rm -f "$err"
        echo "Añadida: $name"
        return 0
    fi

    ppd="$(find_ppd "$make" "$model" || true)"
    if [ -z "$ppd" ]; then
        install_driver "$make" "$model" >/dev/null 2>&1 || true
        ppd="$(find_ppd "$make" "$model" || true)"
    fi

    if [ -n "$ppd" ] && lpadmin -p "$name" -E -v "$uri" -P "$ppd" >"$err" 2>&1; then
        cupsenable "$name" >/dev/null 2>&1 || true
        cupsaccept "$name" >/dev/null 2>&1 || true
        [ -z "$(lpstat -d 2>/dev/null | sed -n 's/^system default destination: //p')" ] \
            && lpadmin -d "$name" >/dev/null 2>&1 || true
        rm -f "$err"
        echo "Añadida con controlador: $name"
        return 0
    fi

    echo "No se pudo añadir $uri: $(head -n 2 "$err" | tr '\n' ' ')"
    rm -f "$err"
    return 1
}

autosetup() {
    if ! cups_running; then
        echo "CUPS_OFF"
        exit 2
    fi
    local seen=0 uri make model rv
    while IFS='|' read -r uri make model; do
        [ -z "$uri" ] && continue
        seen=$((seen + 1))
        add_printer "$uri" "$make" "$model" || true
    done < <(usb_devices)

    if [ "$seen" -eq 0 ]; then
        echo "No hay impresoras USB conectadas"
    else
        echo "Búsqueda USB terminada"
    fi
}

case "${1:-status}" in
    status)    status ;;
    enable)    enable_cups ;;
    autosetup) autosetup ;;
    add)       add_printer "${2:-}" "${3:-}" "${4:-}" ;;
    devices)   usb_devices ;;
    *)
        echo "uso: $0 {status|enable|autosetup|add URI MAKE MODEL|devices}" >&2
        exit 2
        ;;
esac
