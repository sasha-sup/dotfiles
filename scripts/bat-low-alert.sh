#!/bin/bash
# Warn when the laptop, or a connected Bluetooth keyboard or mouse, is under 30 %.

# i3 runs this on every restart: replace the old copy, but not an editor that has the file open.
for pid in $(pgrep -f '^(/bin/)?bash [^ ]*bat-low-alert\.sh$'); do [ "$pid" = $$ ] || kill "$pid"; done

alert_if_low() {
    local name="$1" level="$2"
    if [ -n "$level" ] && [ "$level" -lt 30 ]; then
        dunstify "🚨 $name battery Low 🚨" "Battery level is ${level}%"
    fi
}

while true; do
    if [ "$(cat /sys/class/power_supply/BAT0/status)" = "Discharging" ]; then
        alert_if_low "Laptop" "$(cat /sys/class/power_supply/BAT0/capacity)"
    fi
    # Devices are discovered, not listed by address: a multi-host mouse changes its
    # address when it is paired again.
    for dev in $(upower -e | grep -E '/(keyboard|mouse)_dev_'); do
        mac=${dev##*_dev_}
        bluetoothctl info "${mac//_/:}" 2>/dev/null | grep -q "Connected: yes" || continue
        name=${dev##*/}; name=${name%%_*}
        alert_if_low "${name^}" \
            "$(upower -i "$dev" | awk '$1 == "percentage:" && !/should be ignored/ { print int($2) }')"
    done
    sleep 60
done
