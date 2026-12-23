#!/usr/bin/env bash
# The Debian swirl (U+F306) that opens panel.py. The panel hides the temperature and
# the battery, so the swirl blinks when one of them needs attention.
set -e

alert() {
    local bat=/sys/class/power_supply/BAT0
    local temp=0 status="" capacity=100
    # read, not cat: this runs all day and a builtin starts no process
    { read -r temp </sys/class/thermal/thermal_zone0/temp; } 2>/dev/null || true
    [ "$temp" -ge 75000 ] && return 0
    { read -r status <$bat/status && read -r capacity <$bat/capacity; } 2>/dev/null || true
    [ "$status" = Discharging ] && [ "$capacity" -lt 20 ]
}

while true; do
    if alert; then
        for _ in 1 2 3 4; do
            echo "%{F#ff5c59}%{F-}"; sleep 0.6
            echo "%{F#5a5a5a}%{F-}"; sleep 0.6
        done
    else
        echo "%{F#d70a53}%{F-}"
        sleep 5
    fi
done
