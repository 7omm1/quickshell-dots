#!/usr/bin/env bash
# Construye el entorno aislado de alineación de letras (WhisperX + yt-dlp +
# ffmpeg) en ~/.local/share/quickshell-lyrics/profile. No toca el perfil de
# usuario ni los paquetes del sistema.
set -euo pipefail

PROFILE="${HOME}/.local/share/quickshell-lyrics/profile"
mkdir -p "$(dirname "$PROFILE")"

if ! command -v nix >/dev/null; then
    command -v uv >/dev/null
    command -v ffmpeg >/dev/null
    command -v ffprobe >/dev/null
    if [[ ! -x "$PROFILE/bin/python" ]]; then
        uv venv --python 3.11 "$PROFILE"
    fi
    uv pip install --python "$PROFILE/bin/python" --torch-backend cpu whisperx yt-dlp
    echo "Entorno listo: $PROFILE/bin/python"
    exit 0
fi

# Nix deja un symlink 'result' en el directorio actual; se construye desde
# un temporal para no ensuciar ~/.config/quickshell.
TMPDIR_BUILD="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_BUILD"' EXIT
cd "$TMPDIR_BUILD"

nix build --no-link --impure --profile "$PROFILE" --expr '
let
  f = builtins.getFlake "nixpkgs";
  pkgs = f.legacyPackages.${builtins.currentSystem};
in pkgs.buildEnv {
  name = "quickshell-lyrics-tools";
  paths = [
    (pkgs.python3.withPackages (ps: [ ps.whisperx ]))
    pkgs.yt-dlp
    pkgs.ffmpeg
  ];
  pathsToLink = [ "/bin" ];
}'

echo "Entorno listo: $PROFILE/bin/python"
