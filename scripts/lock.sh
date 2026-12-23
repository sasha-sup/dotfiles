#!/bin/bash
# The one screen locker, used by both entry points: xss-lock before suspend and
# the $mod+Shift+X binding. They used to be two separate i3lock command lines in
# i3/config and drifted apart — one grew --tiling, the other did not, and the
# suspend lock left a grey band across the laptop panel for weeks.
set -euo pipefail

# Panel-sized, and that is on purpose: i3lock-color anchors the image at each
# RandR output's own origin, so both monitors of the stacked 1920x2280 screen
# get it from their own top-left. Measured, not assumed — screen rows 2160-2259
# match image rows 1080-1179 exactly, and the only brightness step across the
# whole screen is at y=1080, which is the monitor boundary itself.
#
# A taller image made for the whole screen is wrong here: its rows past 1200
# never get drawn on the panel, and the part that repeats shows up as a second
# seam two thirds down the laptop screen.
#
# The desktop picture itself: it is stored at the panel size, so there is no
# separate lock copy. It needs no dark plate behind the text: the middle of
# this wallpaper is already empty black, and the line art starts right of x=1140.
image="$HOME/Pictures/wallpapers/thinkpad-t14-gen4.png"

# The bar panel holds the pointer and the keyboard while it is open, and i3lock
# gives up when it cannot grab them, which would leave the machine unlocked.
if pkill -u "$UID" -x panel.py; then
    for _ in $(seq 20); do
        pgrep -u "$UID" -x panel.py >/dev/null || break
        sleep 0.05
    done
    pkill -KILL -u "$UID" -x panel.py || true
fi

# i3lock-color is built from source (scripts/i3lock-color-install.sh), not
# packaged, so a dist-upgrade that moves a library ABI can leave it unable to
# start. Falling back to the packaged i3lock keeps the screen locked — plain,
# but locked — rather than letting the machine suspend and wake unlocked.
#
# Packaged i3lock 2.15 paints once at the screen origin, not per output, so it
# needs --tiling to reach the bottom of the panel at all; without it the last
# 1080 rows stay unpainted grey. Tiling puts a seam at y=1200. That is the ugly
# half of "plain but locked" and only shows up when the build is broken.
#
# No --ignore-empty-password here either, for the fingerprint reason below.
#
# Run it rather than look it up: a binary with a missing library is still found.
if ! i3lock-color --version >/dev/null 2>&1; then
    echo "i3lock-color does not start, falling back to i3lock" >&2
    exec i3lock --nofork --image "$image" --tiling
fi

# Colours are the polybar palette (ThinkPad): 3a3a3a bar base, d92826 the
# TrackPoint red while typing, e6e6e6 text and while verifying, 9a9a9a dim text,
# ff5c59 wrong, c9a85c yellow for the caps lock warning. i3lock-color wants
# RRGGBBAA.
#
# --bar-indicator replaces the default ring with a bar. One minibar, a base only
# 4px thick, so it reads as a line under the text rather than a widget: the ring
# put a circle in the middle of the wallpaper and boxed the clock inside it.
# --ring-color is what the growing minibar takes, and the ringver/ringwrong pair
# still recolours the base while checking and after a bad password.
#
# --indicator keeps it on screen instead of only from the first keypress, so the
# lock screen always shows something to type into.
#
# --ind-pos pins ix:iy to the image's own centre (y+600), not the output's.
# The default y+h/2 is 540 on the 1080-tall external monitor, which lifts every
# text 60px against the baked-in plate and runs its top edge through the clock.
#
# Every text is placed by hand off ix:iy, the indicator centre. No expression
# uses r any more — there is no radius in bar mode. --bar-pos takes the bar's
# left edge, not its centre, hence the -210 for a 420-wide bar.
#
# Only the clock is outlined. i3lock-color strokes the outline over the fill
# rather than behind it, so on 17-20pt mono it eats the glyph and reads worse
# than no outline at all — tried at 2px, then at 1px, both looked hollow. At
# 56pt the stroke is a small fraction of the stem, so the clock keeps it. The
# black wallpaper is what actually carries legibility here.
#
# --keylayout matters here specifically: the layout is us,ru, and without it a
# password typed in the wrong group just reads as "wrong" with no clue why.
#
# The --pass-*-keys let volume and brightness through while locked. That is a
# deliberate trade: someone at the machine can change the volume without the
# password. Nothing else is passed.
#
# --ignore-empty-password is absent on purpose, and that absence is the whole
# fingerprint story. i3lock has no fingerprint support of its own — it only
# enters the PAM stack when a password is submitted, and pam_fprintd is the
# first auth module in /etc/pam.d/common-auth (i3lock -> login -> common-auth).
# So submitting an empty field is the only way to arm the reader. With the flag,
# an empty Enter was swallowed before pam_authenticate() and the Goodix sensor
# never woke up once. Without it: press Enter, then touch the reader.
#
# Safe because the account has a real password hash (passwd -S sasha reports P),
# so the nullok on pam_unix cannot turn an empty submit into a login.
#
# The cost is a frozen screen: pam_fprintd holds the stack for up to 10s
# (timeout=10 in common-auth) and i3lock blocks on that call, so an empty Enter
# with no finger means ten unresponsive seconds, then the empty password falls
# through to pam_unix and the screen says "wrong" with the failed-attempt count
# bumped. Shortening that wait means a dedicated /etc/pam.d/i3lock that does not
# include login; common-auth is shared with sudo and login and is not the place.
exec i3lock-color \
    --nofork \
    --image "$image" --tiling \
    --clock --indicator --ind-pos "x+w/2:y+600" \
    --bar-indicator --bar-count 1 --bar-orientation horizontal \
    --bar-total-width 420 --bar-base-width 4 --bar-max-height 20 \
    --bar-pos "ix-210:iy+120" --bar-color 3a3a3acc \
    --ring-color d92826ff --ringver-color e6e6e6ff --ringwrong-color ff5c59ff \
    --time-str "%H:%M" --time-size 56 --time-pos "ix:iy-120" \
    --time-color e6e6e6ff --time-font "BlexMono Nerd Font" \
    --timeoutline-color 0a0a0acc --timeoutline-width 2 \
    --date-str "%A, %d %B" --date-size 20 --date-pos "ix:iy-20" \
    --date-color 9a9a9aff --date-font "BlexMono Nerd Font" \
    --greeter-text "$(id -un)" --greeter-size 18 --greeter-pos "ix:iy+22" \
    --greeter-color b8b8b8ff --greeter-font "BlexMono Nerd Font" \
    --keylayout 1 --layout-size 17 --layout-pos "ix:iy+60" \
    --layout-color 9a9a9aff --layout-font "BlexMono Nerd Font" \
    --verif-text "verifying…" --verif-size 16 --verif-pos "ix:iy+170" \
    --verif-color e6e6e6ff --verif-font "BlexMono Nerd Font" \
    --wrong-text "wrong" --wrong-size 16 --wrong-pos "ix:iy+170" \
    --wrong-color ff5c59ff --wrong-font "BlexMono Nerd Font" \
    --noinput-text "no input" \
    --modif-color c9a85cff --modif-size 15 --modif-pos "ix:iy+200" \
    --show-failed-attempts \
    --pass-media-keys --pass-volume-keys --pass-screen-keys
