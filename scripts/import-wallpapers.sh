#!/bin/bash

destination=$1
shift
mkdir -p -- "$destination" || exit 1

temp=
trap 'if [[ -n $temp ]]; then unlink -- "$temp"; fi' EXIT
failed=0
for source in "$@"; do
    name=${source##*/}
    extension=${name##*.}
    case ${extension,,} in
        jpg|jpeg|png|webp|gif|bmp|mp4|mkv|webm|mov|avi) ;;
        *) failed=1; continue ;;
    esac
    if [[ ! -f $source || $name == *$'\n'* || $name == *$'\r'* ]]; then
        failed=1
        continue
    fi

    if [[ $source -ef $destination/$name ]]; then
        printf '%s\n' "$destination/$name"
        continue
    fi

    temp=$(mktemp -- "$destination/.wallpaper-XXXXXXXX") || exit 1
    if cp -- "$source" "$temp"; then
        target=$destination/$name
        suffix=1
        until ln -T -- "$temp" "$target" 2>/dev/null; do
            if [[ ! -e $target && ! -L $target ]]; then
                target=
                break
            fi
            target="$destination/${name%.*} ($suffix).$extension"
            ((suffix++))
        done
        if [[ -n $target ]]; then
            printf '%s\n' "$target"
        else
            failed=1
        fi
    else
        failed=1
    fi
    unlink -- "$temp" || exit 1
    temp=
done
exit "$failed"
