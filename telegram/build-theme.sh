#!/bin/bash
# Pack dotfiles-dark.tdesktop-palette and the blurred desktop wallpaper into
# dotfiles-dark.tdesktop-theme. A bare palette cannot carry a chat background,
# so without this Telegram keeps its stock wallpaper behind the bubbles.
# Rerun after editing the palette or swapping the wallpaper.
set -e

HERE="$(cd "$(dirname "$0")" && pwd)"
PALETTE="$HERE/dotfiles-dark.tdesktop-palette"
# The same blurred image kitty draws behind its text, so a chat looks like a terminal
WALLPAPER="${1:-$HERE/../wallpapers/thinkpad-t14-gen4-blur.png}"
OUT="$HERE/dotfiles-dark.tdesktop-theme"

[ -f "$WALLPAPER" ] || { echo "No wallpaper at $WALLPAPER: pass a PNG path as the first argument" >&2; exit 1; }
case "$WALLPAPER" in
    *.png) BG=background.png ;;
    *.jpg|*.jpeg) BG=background.jpg ;;
    *) echo "Telegram reads only PNG or JPEG backgrounds: convert $WALLPAPER first" >&2; exit 1 ;;
esac

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Telegram looks the files up by these exact names inside the zip
cp "$PALETTE" "$TMP/colors.tdesktop-theme"
cp "$WALLPAPER" "$TMP/$BG"
# Fixed timestamps keep the zip byte-identical between runs, so git only sees real changes
touch -d '1980-01-01 00:00:00' "$TMP"/*

rm -f "$OUT"
(cd "$TMP" && zip -q -X "$OUT" colors.tdesktop-theme "$BG")
echo "Built $OUT"
