#!/bin/bash

# Rice screenshot script
# Takes clean + busy desktop screenshots (single monitor)

SCREENSHOT_DIR="$(cd "$(dirname "$0")" && pwd)"
TERMINAL="kitty"
# Must be empty, or its windows end up in both shots: WORKSPACE=5 ./take-rice-screenshot.sh
WORKSPACE="${WORKSPACE:-6}"
# Use the primary output, or the first connected one if none is marked primary
MONITOR="${MONITOR:-$(xrandr --query | grep -m1 " connected primary" | cut -d' ' -f1)}"
MONITOR="${MONITOR:-$(xrandr --query | grep -m1 " connected" | cut -d' ' -f1)}"

# Get monitor geometry (WxH+X+Y)
read -r W H X Y <<< "$(xrandr --query | grep "^$MONITOR " | grep -oP '(\d+)x(\d+)\+(\d+)\+(\d+)' | sed 's/[x+]/ /g')"

echo "=== Rice Screenshot ==="
echo "Monitor: $MONITOR (${W}x${H}+${X}+${Y})"

# Capture the monitor area straight into a named file.
# ImageMagick is used instead of flameshot so no desktop notification
# pops up in the middle of the next shot.
capture() {
    import -window root -crop "${W}x${H}+${X}+${Y}" +repage "$1"
}

# A split applies to the focused window, so on a busy machine a fixed sleep ran
# it before the terminal was there and the layout came out as three rows.
wait_window() {
    for _ in $(seq 50); do
        xdotool getactivewindow getwindowname 2>/dev/null | grep -qx "$1" && break
        sleep 0.1
    done
    sleep 0.2
}

# 1. Clean screenshot — switch to empty workspace
echo "[1/2] Clean desktop..."
i3-msg "focus output $MONITOR"
i3-msg "workspace $WORKSPACE"
sleep 1
capture "$SCREENSHOT_DIR/clean.png"
echo "  -> clean.png saved"

# 2. Busy screenshot — open tiled terminals
echo "[2/2] Busy desktop..."
i3-msg "focus output $MONITOR"
i3-msg "workspace $WORKSPACE"
sleep 0.5

# Left: fastfetch. The default module list minus LocalIp: the address is
# personal data and ended up in two published shots.
$TERMINAL --title "fastfetch" -e bash -c "fastfetch -s Title:Separator:OS:Host:Kernel:Uptime:Packages:Shell:Display:DE:WM:WMTheme:Theme:Icons:Font:Cursor:Terminal:TerminalFont:CPU:GPU:Memory:Swap:Disk:Battery:PowerAdapter:Locale:Break:Colors; read -r" &
wait_window fastfetch

# Split right
i3-msg "split h"

# Right top: htop
$TERMINAL --title "htop" -e bash -c "htop" &
wait_window htop

# Split bottom right
i3-msg "split v"

# Right bottom: cmatrix
$TERMINAL --title "cmatrix" -e bash -c "cmatrix -s -C cyan" &
wait_window cmatrix
sleep 1

# The panel opens on the monitor with the pointer
eval "$(xdotool getmouselocation --shell | sed -n 's/^\([XY]\)=/MOUSE_\1=/p')"
xdotool mousemove $((X + W / 2)) $((Y + H / 2))
"$HOME/.config/polybar/panel.py" &
# its second refresh comes 2 s after opening and corrects the CPU value
sleep 3.5

# Take screenshot
capture "$SCREENSHOT_DIR/busy.png"
pkill -x panel.py
xdotool mousemove "$MOUSE_X" "$MOUSE_Y"
echo "  -> busy.png saved"

# Cleanup — close opened windows. Titles are regexes: unanchored they also
# matched a browser tab that mentions htop.
i3-msg '[class="kitty" title="^fastfetch$"] kill'
i3-msg '[class="kitty" title="^htop$"] kill'
i3-msg '[class="kitty" title="^cmatrix$"] kill'

echo "Done! Screenshots in $SCREENSHOT_DIR/"
