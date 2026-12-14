#!/bin/bash
# i3 runs this on every restart: replace the old copy, but not an editor that has the file open.
for pid in $(pgrep -f '^(/bin/)?bash [^ ]*fan-speed\.sh$'); do [ "$pid" = $$ ] || kill "$pid"; done

get_fan_speed() {
    fan_path=$(find /sys/devices/platform/thinkpad_hwmon/hwmon/ -name 'fan1_input' 2>/dev/null)
    if [ -n "$fan_path" ]; then
        cat "$fan_path"
    else
        echo "Error: can't find fan device"
    fi
}

output_file="/tmp/fan_speed"

while true; do
    fan_speed=$(get_fan_speed)
    echo "$fan_speed" > "$output_file"
    sleep 5
done
