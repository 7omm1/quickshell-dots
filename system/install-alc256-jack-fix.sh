#!/usr/bin/env bash
# Instala el servicio NixOS que re-sondea el códec ALC256 al arrancar.
# Uso:  sudo bash ~/.config/quickshell/system/install-alc256-jack-fix.sh
#       (o la ruta donde hayas clonado el repo)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Ejecuta este script con sudo." >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$SCRIPT_DIR/alc256-jack-fix.nix"
DST="/etc/nixos/alc256-jack-fix.nix"
FLAKE="/etc/nixos/flake.nix"

install -m 0644 "$SRC" "$DST"

if ! grep -q 'alc256-jack-fix\.nix' "$FLAKE"; then
    cp -a "$FLAKE" "$FLAKE.bak.$(date +%Y%m%d-%H%M%S)"
    # Inserta la importación justo después de ./configuration.nix
    sed -i 's#^\([[:space:]]*\)\./configuration\.nix$#&\n\1./alc256-jack-fix.nix#' "$FLAKE"
fi

echo "Módulo instalado en $DST"
echo "Importación en $FLAKE:"
grep -n 'alc256-jack-fix\|configuration.nix\|sddm-theme-quickshell' "$FLAKE" || true

echo
echo "Reconstruyendo NixOS..."
nixos-rebuild switch --flake /etc/nixos#nixos

echo
echo "Listo. Reinicia con los auriculares conectados y NO los desconectes."
echo "Después revisa: /var/lib/alc256-jack-fix/last-run.log"
