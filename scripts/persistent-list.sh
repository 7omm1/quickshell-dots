#!/usr/bin/env bash
# Private one-record protocol used by PersistentList.qml.
set -euo pipefail
dir="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell"
name=${2:?missing filename}
[[ $name != */* && $name == *.json ]] || exit 2
mkdir -p -- "$dir"
file="$dir/$name"
[[ -x $dir && ! -L $file && ( ! -e $file || -f $file ) ]] || exit 1

case "${1:-}" in
    read)
        if [[ -f $file ]]; then cat -- "$file"; else printf '[]'; fi
        ;;
    write)
        # A short read (e.g. shell shutdown) must never replace a good file.
        IFS= read -r data
        tmp=$(mktemp "$dir/.save.XXXXXXXX")
        trap 'rm -f -- "$tmp"' EXIT
        printf '%s' "$data" > "$tmp"
        mv -fT -- "$tmp" "$file"
        ;;
    *) exit 2 ;;
esac
