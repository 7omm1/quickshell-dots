#!/usr/bin/env bash
# Habilita CUPS y Avahi en NixOS. Debe ejecutarse como root (pkexec/sudo).
# No toca configuration.nix si ya contiene el módulo; hace copia de seguridad.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Se requiere root. Ejecuta: pkexec $0" >&2
    exit 1
fi

if [ ! -f /etc/NIXOS ]; then
    echo "Este script solo aplica a NixOS." >&2
    exit 2
fi

SRC_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
MODULE_SRC="$SRC_DIR/nixos/quickshell-services.nix"
CONF="/etc/nixos/configuration.nix"
MODULE_DST="/etc/nixos/quickshell-services.nix"

if [ ! -f "$MODULE_SRC" ]; then
    echo "No se encontró el módulo: $MODULE_SRC" >&2
    exit 3
fi

cp "$MODULE_SRC" "$MODULE_DST"

if ! grep -q "quickshell-services.nix" "$CONF"; then
    backup="$CONF.bak.quickshell.$(date +%Y%m%d_%H%M%S)"
    cp "$CONF" "$backup"
    tmp="$(mktemp /tmp/qs-config.XXXXXX)"
    if awk '
        BEGIN { done=0 }
        /\.\/hardware-configuration\.nix/ && !done {
            print
            print "      ./quickshell-services.nix"
            done=1
            next
        }
        { print }
        END { if (!done) exit 3 }
    ' "$CONF" > "$tmp"; then
        cat "$tmp" > "$CONF"
        rm -f "$tmp"
        echo "Módulo añadido a $CONF (copia: $backup)"
    else
        rm -f "$tmp"
        echo "No se pudo insertar el import automáticamente. Añade a mano: ./quickshell-services.nix" >&2
        exit 4
    fi
fi

echo "Reconstruyendo NixOS…"
if [ -f /etc/nixos/flake.nix ]; then
    host="$(hostname)"
    if nixos-rebuild switch --flake "/etc/nixos#${host}"; then
        :
    else
        echo "Falló --flake #${host}; probando sin atributo de host…"
        nixos-rebuild switch --flake /etc/nixos
    fi
else
    nixos-rebuild switch
fi

systemctl start cups.service 2>/dev/null || true
systemctl start avahi-daemon.service 2>/dev/null || true

echo "Servicios preparados: CUPS y Avahi"
