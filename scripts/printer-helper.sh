#!/usr/bin/env bash
# Detección y configuración de impresoras USB vía CUPS.
#
#   status               Estado de CUPS, impresoras, trabajos, USB y conexiones.
#   identify             Igual que devices (URI|fabricante|modelo).
#   devices              Lista impresoras USB detectadas: URI|fabricante|modelo.
#   enable               Activa/arranca CUPS (pide contraseña si hace falta).
#   support              Instala CUPS y utilidades de impresión del sistema.
#   autosetup            Conecta automáticamente las impresoras USB detectadas.
#   add URI MAKE MODEL   Añade una impresora concreta con el mejor driver posible.
#   default NAME         Marca una cola como predeterminada.
#   remove NAME          Elimina una cola de impresión.
#
# La elevación de privilegios usa sudo con un diálogo zenity/kdialog cuando
# hay sesión gráfica; si no, recurre a pkexec o a sudo en terminal.
set -u

export LC_ALL=C
export LANG=C

AUTH_TIMEOUT="${QS_AUTH_TIMEOUT:-150}"
ASKPASS_FILE=""

cleanup() {
    [ -n "$ASKPASS_FILE" ] && rm -f "$ASKPASS_FILE" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

has() { command -v "$1" >/dev/null 2>&1; }
notify() { has notify-send && notify-send "Impresoras" "$*" >/dev/null 2>&1 || true; }
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
have_gui() { [ -n "${WAYLAND_DISPLAY:-}" ] || [ -n "${DISPLAY:-}" ]; }

safe_name() {
    printf '%s' "${1:-}" | sed -E 's/[^A-Za-z0-9_.-]//g'
}

cups_installed() { has lpstat && has lpadmin; }
cups_running()   { lpstat -r 2>/dev/null | grep -q "scheduler is running"; }

cups_service_state() {
    if ! has systemctl; then echo "unknown"; return; fi
    if systemctl cat cups.service >/dev/null 2>&1; then
        if systemctl is-active --quiet cups.service 2>/dev/null; then
            echo "active"
        else
            echo "inactive"
        fi
    else
        echo "missing"
    fi
}

cups_unit_exists() {
    has systemctl && systemctl cat cups.service >/dev/null 2>&1
}

# ── Elevación de privilegios ────────────────────────────────────────────────
# Crea un helper SUDO_ASKPASS que abre un diálogo gráfico de contraseña.
askpass_setup() {
    [ -n "$ASKPASS_FILE" ] && return 0
    local dir f
    dir="${XDG_RUNTIME_DIR:-/tmp}"
    f="$(mktemp "$dir/qs-askpass.XXXXXX" 2>/dev/null)" \
        || f="$(mktemp /tmp/qs-askpass.XXXXXX 2>/dev/null)" || return 1

    if has zenity; then
        cat >"$f" <<'EOS'
#!/bin/sh
exec zenity --password --title="Permiso de administrador (impresoras)"
EOS
    elif has kdialog; then
        cat >"$f" <<'EOS'
#!/bin/sh
exec kdialog --password "Permiso de administrador (impresoras)"
EOS
    else
        rm -f "$f"
        return 1
    fi

    chmod 700 "$f"
    ASKPASS_FILE="$f"
}

run_root() {
    local -a to=()
    has timeout && to=(timeout "$AUTH_TIMEOUT")

    if [ "$(id -u)" -eq 0 ]; then
        "$@"
        return $?
    fi

    if [ -n "${QS_SUDO_ASKPASS:-}" ] && [ -x "${QS_SUDO_ASKPASS}" ] && has sudo; then
        "${to[@]}" env SUDO_ASKPASS="$QS_SUDO_ASKPASS" sudo -A -p "" "$@"
        return $?
    fi

    if have_gui && has sudo && askpass_setup; then
        "${to[@]}" env SUDO_ASKPASS="$ASKPASS_FILE" sudo -A -p "" "$@"
        return $?
    fi

    if have_gui && has pkexec; then
        "${to[@]}" pkexec "$@"
        return $?
    fi

    if has sudo; then
        "${to[@]}" sudo "$@"
        return $?
    fi

    if has pkexec; then
        "${to[@]}" pkexec "$@"
        return $?
    fi

    echo "No hay sudo ni pkexec para elevar privilegios" >&2
    return 127
}

# ── Detección de impresoras USB ─────────────────────────────────────────────
urldecode() {
    local s="$1"
    s="${s//%20/ }"
    s="${s//%2F//}"
    s="${s//%2f//}"
    printf '%s' "$s"
}

uri_host() {
    local s="${1#*://}"
    s="${s%%/*}"
    s="${s##*@}"
    s="${s%%:*}"
    printf '%s\n' "$s"
}

# Extrae bloques "uri|make-and-model|device-id" de lpinfo -l -v.
lpinfo_blocks() {
    local schemes="${1:-}"
    if [ -n "$schemes" ]; then
        lpinfo --include-schemes "$schemes" -l -v 2>/dev/null
    else
        lpinfo -l -v 2>/dev/null
    fi | awk '
        function emit() {
            if (u != "") print u "|" mm "|" id
        }
        /^Device: uri = / {
            emit()
            u = $0
            sub(/^Device: uri = /, "", u)
            mm = ""; id = ""
            next
        }
        /^[[:space:]]*make-and-model = / {
            mm = $0
            sub(/^[[:space:]]*make-and-model = /, "", mm)
            next
        }
        /^[[:space:]]*device-id = / {
            id = $0
            sub(/^[[:space:]]*device-id = /, "", id)
            next
        }
        END { emit() }
    '
}

# Devuelve "fabricante|modelo" a partir del URI y los datos de CUPS.
describe_device() {
    local uri="$1" mm="${2:-}" id="${3:-}" mfg mdl make model rest
    if [ -n "$id" ]; then
        mfg="$(printf '%s' "$id" | sed -n 's/.*MFG:\([^;]*\).*/\1/p')"
        mdl="$(printf '%s' "$id" | sed -n 's/.*MDL:\([^;]*\).*/\1/p')"
    fi

    make="${mfg:-}"
    model="${mdl:-$mm}"

    if [ -z "$make" ]; then
        case "$uri" in
            usb://*) rest="${uri#usb://}"; make="$(urldecode "${rest%%/*}")" ;;
            *://*)   make="Red" ;;
            *)       make="USB" ;;
        esac
    fi

    if [ -z "$model" ]; then
        case "$uri" in
            usb://*) rest="${uri#usb://}"; model="$(urldecode "${rest#*/}")"; model="${model%%\?*}" ;;
            *://*)   model="$(uri_host "$uri")" ;;
        esac
    fi

    # Si no hubo device-id, separa "MARCA MODELO" de make-and-model.
    if [ -n "$mm" ] && [ -z "$mfg" ] && [ "$model" = "$mm" ]; then
        make="${mm%% *}"
        model="${mm#* }"
        [ "$model" = "$mm" ] && model=""
    fi

    [ -z "$make" ] && make="USB"
    [ -z "$model" ] && model="Impresora"
    printf '%s|%s\n' "$make" "$model"
}

# Salida: URI|fabricante|modelo. Con CUPS apagado el URI queda vacío y solo
# se identifican los dispositivos por sysfs (sin pedir contraseña).
usb_devices() {
    local uri mm id desc
    local -A seen=()

    if cups_running && has lpinfo; then
        while IFS='|' read -r uri mm id; do
            [ -n "$uri" ] || continue
            case "$uri" in usb://*) ;; *) continue ;; esac
            [ -n "${seen[$uri]:-}" ] && continue
            seen["$uri"]=1
            desc="$(describe_device "$uri" "$mm" "$id")"
            printf '%s|%s\n' "$uri" "$desc"
        done < <(lpinfo_blocks usb)
        return 0
    fi

    # CUPS apagado: identificación de solo lectura por sysfs.
    local base f manuf product vid pid found
    for base in /sys/bus/usb/devices/*; do
        [ -r "$base/idVendor" ] || continue
        found=0
        for f in "$base"/bInterfaceClass "$base"/*:*/bInterfaceClass; do
            [ -r "$f" ] || continue
            if [ "$(cat "$f" 2>/dev/null)" = "07" ]; then
                found=1
                break
            fi
        done
        [ "$found" -eq 1 ] || continue
        manuf="$(cat "$base/manufacturer" 2>/dev/null)"
        product="$(cat "$base/product" 2>/dev/null)"
        vid="$(cat "$base/idVendor" 2>/dev/null)"
        pid="$(cat "$base/idProduct" 2>/dev/null)"
        printf '|%s|%s\n' "${manuf:-USB}" "${product:-Impresora ($vid:$pid)}"
    done
}

# Pregunta a una impresora IPP su make-and-model.
ipp_make_model() {
    local uri="$1" out mm info name
    local test="/usr/share/cups/ipptool/get-printer-attributes.test"
    [ -r "$test" ] || return 0
    out="$(timeout 9 ipptool -tv -T 4 -I "$uri" "$test" 2>/dev/null || true)"
    mm="$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*printer-make-and-model[^=]*=[[:space:]]*//p' | head -n 1)"
    info="$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*printer-info[^=]*=[[:space:]]*//p' | head -n 1)"
    name="$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*printer-name[^=]*=[[:space:]]*//p' | head -n 1)"
    [ -z "$mm" ] && mm="$info"
    [ -z "$mm" ] && mm="$name"
    printf '%s\n' "$mm"
}

# Descubre impresoras de red (Wi-Fi/LAN) por mDNS/IPP.
discover_network() {
    local -A seen=()
    local uri mm id desc host found=0

    if has ippfind; then
        while IFS= read -r uri; do
            [ -n "$uri" ] || continue
            case "$uri" in *://*) ;; *) continue ;; esac
            host="$(uri_host "$uri")"
            [ -n "${seen[$host]:-}" ] && continue
            seen["$host"]=1
            found=1
            mm="$(ipp_make_model "$uri")"
            desc="$(describe_device "$uri" "$mm" "")"
            printf '%s|%s\n' "$uri" "$desc"
        done < <(timeout 7 ippfind -T 4 --remote --print 2>/dev/null | sort -u)
        [ "$found" -eq 1 ] && return 0
    fi

    # Fallback: dispositivos de red que CUPS ya conozca.
    if cups_running && has lpinfo; then
        while IFS='|' read -r uri mm id; do
            [ -n "$uri" ] || continue
            case "$uri" in *://*) ;; *) continue ;; esac
            case "$uri" in usb://*) continue ;; esac
            host="$(uri_host "$uri")"
            [ -n "${seen[$host]:-}" ] && continue
            seen["$host"]=1
            desc="$(describe_device "$uri" "$mm" "$id")"
            printf '%s|%s\n' "$uri" "$desc"
        done < <(lpinfo_blocks "")
    fi
}

NET_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/printers-network.cache"

network_devices() {
    local ttl="${QS_NET_TTL:-60}" out now mtime
    if [ -f "$NET_CACHE" ]; then
        now="$(date +%s)"
        mtime="$(stat -c %Y "$NET_CACHE" 2>/dev/null || echo 0)"
        if [ $((now - mtime)) -lt "$ttl" ]; then
            cat "$NET_CACHE"
            return 0
        fi
    fi

    out="$(discover_network)"
    mkdir -p "$(dirname "$NET_CACHE")" 2>/dev/null || true
    printf '%s\n' "$out" >"$NET_CACHE" 2>/dev/null || true
    printf '%s\n' "$out"
}

# ── Estado ──────────────────────────────────────────────────────────────────
status() {
    local srv
    export LC_ALL=C
    srv="$(cups_service_state)"
    echo "CUPS_INSTALLED=$(cups_installed && echo 1 || echo 0)"
    echo "CUPS_RUNNING=$(cups_running && echo 1 || echo 0)"
    echo "CUPS_SERVICE=$srv"

    if ! cups_installed; then
        echo "USB"
        usb_devices || true
        echo "NETWORK"
        network_devices || true
        return 0
    fi

    echo "DEFAULT=$(lpstat -d 2>/dev/null | sed -n 's/^system default destination: //p')"
    echo "USB"
    usb_devices || true
    echo "NETWORK"
    network_devices || true
    echo "PRINTERS"
    lpstat -p 2>/dev/null || true
    echo "JOBS"
    lpstat -o 2>/dev/null || true
    echo "DEVS"
    lpstat -v 2>/dev/null || true
}

# ── Instalación de soporte / drivers ────────────────────────────────────────
install_support() {
    askpass_setup >/dev/null 2>&1 || true
    QS_SUDO_ASKPASS="$ASKPASS_FILE" \
        bash "$HOME/.config/quickshell/scripts/ensure-tools.sh" print
}

enable_cups() {
    if cups_running; then
        echo "CUPS ya está activo"
        return 0
    fi

    if ! cups_installed; then
        echo "Instalando CUPS y utilidades de impresión…"
        install_support || true
    fi

    if ! cups_unit_exists; then
        if [ -f /etc/NIXOS ] && has pkexec; then
            echo "Habilitando CUPS y Avahi en NixOS (puede pedir contraseña)…"
            run_root bash "$HOME/.config/quickshell/scripts/setup-system-services.sh" \
                "$HOME/.config/quickshell" || true
        fi
    fi

    if ! cups_unit_exists; then
        echo "CUPS_SERVICE_MISSING"
        notify "CUPS no está habilitado en el sistema."
        return 3
    fi

    echo "Activando CUPS…"
    run_root systemctl enable --now cups.service cups.socket >/dev/null 2>&1 || \
        run_root systemctl enable --now cups.service >/dev/null 2>&1 || true
    sleep 1

    if cups_running; then
        echo "CUPS activado"
        return 0
    fi

    echo "NO_SE_PUDO_ACTIVAR_CUPS"
    return 4
}

install_aur() {
    local pkg="$1" helper
    if has paru; then
        helper="paru"
    elif has yay; then
        helper="yay"
    else
        return 1
    fi

    # base-devel es necesario para compilar paquetes de AUR.
    if ! has makepkg || ! has fakeroot || ! has gcc; then
        run_root pacman -S --needed --noconfirm base-devel >/dev/null 2>&1 || true
    fi

    askpass_setup >/dev/null 2>&1 || true
    echo "Instalando $pkg desde AUR…"
    if [ "$helper" = "yay" ] && [ -n "$ASKPASS_FILE" ]; then
        SUDO_ASKPASS="$ASKPASS_FILE" \
            yay -S --needed --noconfirm --sudoflags="-A" "$pkg" >/dev/null 2>&1
    else
        SUDO_ASKPASS="${ASKPASS_FILE:-}" \
            "$helper" -S --needed --noconfirm "$pkg" >/dev/null 2>&1
    fi
}

install_driver() {
    local make="$1" model="$2" hay ppd
    hay="$(lower "$make $model")"

    # Epson: el driver oficial ESC/P-R es el que mejor cubre la serie L.
    if printf '%s' "$hay" | grep -q 'epson'; then
        if install_aur epson-inkjet-printer-escpr; then
            ppd="$(find_ppd "$make" "$model" || true)"
            [ -n "$ppd" ] && return 0
        fi
    fi

    local pkgs
    case "$hay" in
        *hp*|*hewlett*) pkgs="hplip" ;;
        *brother*)      pkgs="brlaser gutenprint" ;;
        *samsung*)      pkgs="splix" ;;
        *)              pkgs="gutenprint" ;;
    esac

    # En NixOS se instala en el perfil del usuario (sin root).
    if has nix; then
        local args=() p
        for p in $pkgs; do args+=("nixpkgs#$p"); done
        nix profile add --accept-flake-config "${args[@]}" >/dev/null 2>&1 || return 1
        return 0
    fi

    local distro="unknown"
    [ -r /etc/os-release ] && . /etc/os-release && distro="${ID:-unknown}"

    echo "Instalando controlador ($pkgs)…"
    case "$distro" in
        arch|endeavouros|manjaro|cachyos|garuda)
            run_root pacman -S --needed --noconfirm $pkgs foomatic-db-gutenprint-ppds ;;
        fedora)
            run_root dnf install -y $pkgs ;;
        debian|ubuntu|linuxmint|pop)
            run_root apt-get install -y printer-driver-gutenprint hplip ;;
        opensuse*|suse)
            run_root zypper --non-interactive install $pkgs ;;
        *)
            return 1 ;;
    esac
}

# ── Búsqueda de PPD ─────────────────────────────────────────────────────────
# Genera patrones de búsqueda de más a menos exacto. El último recurso usa el
# prefijo alfanumérico de la serie (L365 → l36) para cubrir variantes
# regionales cuyo PPD lleva otro número (la L365 usa el PPD de la L364).
ppd_patterns() {
    local make="$1" model="$2" mk md plain fam
    mk="$(lower "$make" | sed -E 's/[^a-z0-9]+/.*/g; s/^\.\*//; s/\.\*$//')"
    md="$(lower "$model" | sed -E 's/[^a-z0-9]+/.*/g; s/^\.\*//; s/\.\*$//')"
    plain="$(lower "$model" | tr -cs 'a-z0-9' '\n' | sed '/^$/d' | head -n 1)"

    [ -n "$mk" ] && [ -n "$md" ] && printf '%s\n' "$mk.*$md"
    [ -n "$md" ] && printf '%s\n' "$md"
    case "$md" in
        *series*) printf '%s\n' "${md%series}" ;;
    esac
    if printf '%s' "$plain" | grep -qE '^[a-z]+[0-9]{2,}$'; then
        fam="${plain:0:3}"
        [ -n "$mk" ] && printf '%s\n' "$mk.*$fam"
    fi
}

find_ppd() {
    local make="$1" model="$2" pat line cand dir
    local -a patterns=()
    local dirs=(
        "$HOME/.nix-profile/share/ppd"
        "/run/current-system/sw/share/ppd"
        "/usr/share/ppd"
        "/usr/share/cups/model"
    )

    while IFS= read -r pat; do
        [ -n "$pat" ] && patterns+=("$pat")
    done < <(ppd_patterns "$make" "$model")

    if cups_running && has lpinfo; then
        local listing
        listing="$(lpinfo -m 2>/dev/null)"
        for pat in "${patterns[@]}"; do
            line="$(printf '%s\n' "$listing" | grep -iE -- "$pat" | head -n 1)"
            if [ -n "$line" ]; then
                cand="${line%% *}"
                [ -n "$cand" ] && { printf '%s\n' "$cand"; return 0; }
            fi
        done
    fi

    for pat in "${patterns[@]}"; do
        for dir in "${dirs[@]}"; do
            [ -d "$dir" ] || continue
            cand="$(find "$dir" -type f \( -iname '*.ppd' -o -iname '*.ppd.gz' \) \
                2>/dev/null | grep -iE -- "$pat" | head -n 1)"
            [ -n "$cand" ] || continue
            if [ "${cand%.gz}" != "$cand" ]; then
                local out="/tmp/qs-printer-$(basename "${cand%.gz}")"
                gzip -dc "$cand" >"$out" 2>/dev/null && cand="$out"
            fi
            printf '%s\n' "$cand"
            return 0
        done
    done

    return 1
}

# ── Alta de impresora ───────────────────────────────────────────────────────
add_root() {
    local name="$1" uri="$2" ppd="$3" err="$4"
    run_root bash -c '
        name="$1"; uri="$2"; ppd="$3"
        if [ -z "$ppd" ]; then
            lpadmin -p "$name" -E -v "$uri" -m everywhere || exit 1
        else
            case "$ppd" in
                /*) lpadmin -p "$name" -E -v "$uri" -P "$ppd" || exit 1 ;;
                *)  lpadmin -p "$name" -E -v "$uri" -m "$ppd" || exit 1 ;;
            esac
        fi
        cupsenable "$name" >/dev/null 2>&1 || true
        cupsaccept "$name" >/dev/null 2>&1 || true
        cur="$(lpstat -d 2>/dev/null | sed -n "s/^system default destination: //p")"
        if [ -z "$cur" ]; then
            lpadmin -d "$name" >/dev/null 2>&1 || true
        fi
        exit 0
    ' _ "$name" "$uri" "$ppd" 2>"$err"
}

auth_failed() {
    case "${1:-}" in
        124|126|127) return 0 ;;
    esac
    return 1
}

add_printer() {
    local uri="${1:-}" make="${2:-}" model="${3:-}"
    local name ppd err rv

    [ -n "$uri" ] || { echo "No hay URI de impresora"; return 2; }
    if ! cups_running; then
        echo "CUPS_OFF"
        return 2
    fi

    if lpstat -v 2>/dev/null | sed -n 's/^device for [^:]*: //p' | grep -Fxq "$uri"; then
        echo "Ya estaba conectada"
        return 0
    fi

    name="auto-$(printf '%s-%s' "$make" "$model" | tr '[:upper:]' '[:lower:]' \
        | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-36)"
    [ -z "$name" ] || [ "$name" = "auto-" ] && name="auto-usb-printer"
    if lpstat -v 2>/dev/null | grep -q "^device for ${name}:"; then
        name="${name}-$(date +%s)"
    fi

    err="$(mktemp /tmp/qs-lpadmin.XXXXXX)"
    ppd="$(find_ppd "$make" "$model" || true)"

    if [ -n "$ppd" ]; then
        add_root "$name" "$uri" "$ppd" "$err"
        rv=$?
        if [ "$rv" -eq 0 ]; then
            rm -f "$err"
            echo "Conectada con controlador: $name"
            return 0
        fi
        if auth_failed "$rv"; then
            rm -f "$err"
            echo "Autorización cancelada o no disponible"
            return "$rv"
        fi
    fi

    add_root "$name" "$uri" "" "$err"
    rv=$?
    if [ "$rv" -eq 0 ]; then
        rm -f "$err"
        echo "Conectada (sin controlador): $name"
        return 0
    fi
    if auth_failed "$rv"; then
        rm -f "$err"
        echo "Autorización cancelada o no disponible"
        return "$rv"
    fi

    echo "Buscando controlador para $make $model…"
    install_driver "$make" "$model" >/dev/null 2>&1 || true
    ppd="$(find_ppd "$make" "$model" || true)"

    if [ -n "$ppd" ]; then
        add_root "$name" "$uri" "$ppd" "$err"
        rv=$?
        if [ "$rv" -eq 0 ]; then
            rm -f "$err"
            echo "Conectada con controlador: $name"
            return 0
        fi
        if auth_failed "$rv"; then
            rm -f "$err"
            echo "Autorización cancelada o no disponible"
            return "$rv"
        fi
    fi

    echo "No se pudo conectar $make $model: $(head -n 2 "$err" 2>/dev/null | tr '\n' ' ')"
    rm -f "$err"
    return 1
}

set_default() {
    local name
    name="$(safe_name "${1:-}")"
    [ -n "$name" ] || { echo "Nombre de impresora no válido"; return 2; }
    run_root lpadmin -d "$name" || { echo "No se pudo predeterminar $name"; return 1; }
    echo "Predeterminada: $name"
}

remove_printer() {
    local name
    name="$(safe_name "${1:-}")"
    [ -n "$name" ] || { echo "Nombre de impresora no válido"; return 2; }
    run_root lpadmin -x "$name" || { echo "No se pudo eliminar $name"; return 1; }
    echo "Eliminada: $name"
}

autosetup() {
    if ! cups_running; then
        echo "CUPS_OFF"
        return 2
    fi
    local seen=0 uri make model
    while IFS='|' read -r uri make model; do
        [ -n "$uri" ] || continue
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
    identify|devices) usb_devices ;;
    network)   network_devices ;;
    enable)    enable_cups ;;
    support)   install_support ;;
    autosetup) autosetup ;;
    add)       add_printer "${2:-}" "${3:-}" "${4:-}" ;;
    default)   set_default "${2:-}" ;;
    remove)    remove_printer "${2:-}" ;;
    *)
        echo "uso: $0 {status|identify|devices|network|enable|support|autosetup|add URI MAKE MODEL|default NAME|remove NAME}" >&2
        exit 2
        ;;
esac
