# Report utilization and temperature from a single adapter, preserving missing fields.
if result=$(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null); then
    first=${result%%$'\n'*}
    if [[ $first =~ [0-9] ]]; then
        printf '%s\n' "$first"
        exit 0
    fi
fi

fallback=""
for card in /sys/class/drm/card[0-9]*; do
    [[ $card =~ /card[0-9]+$ ]] || continue
    busy=""
    temp=""
    if [[ -r $card/device/gpu_busy_percent ]]; then
        read -r busy < "$card/device/gpu_busy_percent"
    fi
    for sensor in "$card"/device/hwmon/hwmon*/temp1_input; do
        [[ -r $sensor ]] || continue
        temp=$(awk 'NR==1 && /^-?[0-9]+$/{print $1/1000}' "$sensor")
        break
    done
    if [[ $busy =~ ^[0-9]+$ ]]; then
        printf '%s,%s\n' "$busy" "$temp"
        exit 0
    fi
    if [[ -z $fallback && -n $temp ]]; then fallback=",$temp"; fi
done
printf '%s\n' "$fallback"
