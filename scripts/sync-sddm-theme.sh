#!/usr/bin/env bash
# Install or stage the Quickshell SDDM theme.
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
src="$script_dir/../sddm-theme-quickshell"
system_dest="/usr/share/sddm/themes/quickshell"
dest="$system_dest"
conf_only=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dest) dest="${2:?Expected destination}"; shift ;;
        --print) cat "$src/theme.conf"; exit 0 ;;
        --conf-only) conf_only=1 ;;
        --cache|--theme) shift ;; # Retain compatibility with existing invocations.
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

run_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

if [ "$dest" = "$system_dest" ]; then
    source "$script_dir/system-backup.sh"
    system_backup "$dest"
    if [[ -d $dest ]] && run_root find "$dest" -type l -print -quit | grep -q .; then
        echo "Refusing theme containing symlinks: $dest" >&2
        exit 1
    fi
    copy=(run_root)
else
    copy=()
fi

"${copy[@]}" mkdir -p "$dest"
if [ "$conf_only" -eq 0 ]; then
    "${copy[@]}" cp -r "$src"/. "$dest"/
else
    "${copy[@]}" install -m 0644 "$src/theme.conf" "$dest/theme.conf"
fi

if [ "$dest" = "$system_dest" ] && [ "$conf_only" -eq 0 ]; then
    for unit in quickshell-sddm-status.service quickshell-sddm-status.timer; do
        system_backup "/etc/systemd/system/$unit"
        run_root install -D -m 0644 "$src/$unit" "/etc/systemd/system/$unit"
    done
    run_root mkdir -p /etc/sddm.conf.d
    system_backup /etc/sddm.conf.d/91-quickshell-status.conf
    printf '[General]\nGreeterEnvironment=QML_XHR_ALLOW_FILE_READ=1\n' |
        run_root tee /etc/sddm.conf.d/91-quickshell-status.conf >/dev/null
    run_root systemctl daemon-reload
    run_root systemctl enable --now quickshell-sddm-status.timer
    run_root systemctl start quickshell-sddm-status.service

    profile_file="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/avatar-path"
    profile=""
    if [ -r "$profile_file" ]; then
        profile="$(cat -- "$profile_file")"
    fi
    install_avatar() {
        system_backup /var/lib/quickshell-sddm/avatar
        run_root install -D -m 0644 /dev/stdin /var/lib/quickshell-sddm/avatar < "$1"
    }
    if [ -f "$profile" ]; then
        install_avatar "$profile"
    elif [ ! -e /var/lib/quickshell-sddm/avatar ]; then
        for avatar in "$HOME/.face" "$HOME/.config/quickshell/avatar.gif" "$HOME/.config/quickshell/avatar.png"; do
            if [ -f "$avatar" ]; then
                install_avatar "$avatar"
                break
            fi
        done
    fi
fi
