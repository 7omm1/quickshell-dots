#!/usr/bin/env bash
set -euo pipefail

kind="${1:?Expected wallpaper or avatar}"
source_file="${2:?Expected a media file}"
[ -f "$source_file" ] || exit 1

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

case "$kind" in
    wallpaper)
        case "${source_file,,}" in
            *.mp4|*.webm|*.mkv|*.mov|*.avi|*.gif)
                filter="fps=12,scale=w='min(960,iw)':h='min(540,ih)':force_original_aspect_ratio=decrease:flags=lanczos"
                duration=(-t 12)
                ;;
            *)
                ffmpeg -nostdin -v error -i "$source_file" -an -frames:v 1 \
                    -vf "scale=w='min(2560,iw)':h='min(1440,ih)':force_original_aspect_ratio=decrease" \
                    -c:v mjpeg -q:v 3 -f image2 "$work/media"
                filter=""
                ;;
        esac
        ;;
    avatar)
        cp -- "$source_file" "$work/media"
        filter=""
        ;;
    *) exit 2 ;;
esac

if [ -n "$filter" ]; then
    ffmpeg -nostdin -v error -i "$source_file" "${duration[@]}" -an \
        -filter_complex_threads 1 \
        -filter_complex "[0:v]$filter,setsar=1,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer" \
        -loop 0 -f gif "$work/media"
fi

install_cmd=("$(command -v install)" -D -m 0644 "$work/media" "/var/lib/quickshell-sddm/$kind")
if command -v kitty >/dev/null && command -v sudo >/dev/null && [ -n "${WAYLAND_DISPLAY:-${DISPLAY:-}}" ]; then
    kitty --title "Autorizar cambio en SDDM" bash -c '
        marker="$1"
        shift
        if sudo -- "$@"; then
            touch "$marker"
        fi
    ' bash "$work/installed" "${install_cmd[@]}"
    [ -f "$work/installed" ]
else
    pkexec "${install_cmd[@]}"
fi
