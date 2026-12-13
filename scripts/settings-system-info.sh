#!/bin/sh

export LC_ALL=C

if [ -r /etc/os-release ]; then
    . /etc/os-release
elif [ -r /usr/lib/os-release ]; then
    . /usr/lib/os-release
fi

field() {
    [ -n "$2" ] && printf '%s|%s\n' "$1" "$2"
}

field distro "${PRETTY_NAME:-Linux}"
field release "${VERSION:-$VERSION_ID}"
field logo "$LOGO"
case "${LOGO:-$ID}" in
    ""|*[!a-zA-Z0-9_.-]*) ;;
    *)
        for image in "/usr/share/icons/${LOGO:-$ID}.svg" "/usr/share/pixmaps/$ID-logo.svg"; do
            if [ -r "$image" ]; then
                field logoFile "$image"
                break
            fi
        done
        ;;
esac
field arch "$(uname -m)"
field desktop "$XDG_CURRENT_DESKTOP"
field session "$XDG_SESSION_TYPE"
field vendor "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)"
field model "$(cat /sys/class/dmi/id/product_name 2>/dev/null)"
field firmware "$(cat /sys/class/dmi/id/bios_version 2>/dev/null)"
field firmwareDate "$(cat /sys/class/dmi/id/bios_date 2>/dev/null)"
if [ -d /sys/firmware/efi ]; then
    field boot UEFI
fi
field cpu "$(lscpu 2>/dev/null | sed -n 's/^Model name:[[:space:]]*//p' | head -n1)"
field threads "$(getconf _NPROCESSORS_ONLN 2>/dev/null)"
field ram "$(awk '/^MemTotal:/ {printf "%.1f GiB", $2 / 1048576}' /proc/meminfo)"
field swap "$(awk '/^SwapTotal:/ {printf "%.1f GiB", $2 / 1048576}' /proc/meminfo)"
field rootFs "$(findmnt -n -o FSTYPE --target / 2>/dev/null)"
df -hP / 2>/dev/null | awk 'NR == 2 {print "rootTotal|" $2 "\nrootFree|" $4}'
lspci 2>/dev/null | awk -F ': ' '
    /VGA compatible controller|3D controller|Display controller/ {
        printf "%s%s", sep, $2
        sep = " · "
    }
    END {if (sep != "") print ""}
' | sed 's/^/gpu|/'

exit 0
