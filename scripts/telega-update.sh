#!/usr/bin/env bash
set -euo pipefail

BIN_PATH=/usr/local/bin
# Telegram has no --version flag, so remember what this script installed last.
VERSION_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/telega-update.version"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

step() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m==>\033[0m %s\n' "$*" >&2; exit 1; }

# telegram.org/dl/desktop/linux lags GitHub releases by days, so ask GitHub directly.
# Not releases/latest: a release can be published with no files (v7.5.3), so take the
# newest stable one that has the Linux archive.
URL=$(curl -fsSL "https://api.github.com/repos/telegramdesktop/tdesktop/releases?per_page=30" \
    | jq -r 'first(.[] | select(.prerelease | not) | .assets[].browser_download_url
        | select(test("/td-setup-linux-x64-[^/]*\\.tar\\.xz$")))') || true
if [ -z "$URL" ]; then
    fail "Could not find a linux tarball in recent GitHub releases; check the network and https://github.com/telegramdesktop/tdesktop/releases"
fi

VERSION=$(basename "$URL" .tar.xz); VERSION=${VERSION##*-}

# `update` runs this every time; do not download and restart Telegram for nothing.
if [ "${1:-}" != "--force" ] && [ "$(cat "$VERSION_FILE" 2>/dev/null)" = "$VERSION" ] \
    && [ -x "$BIN_PATH/Telegram" ]; then
    step "Telegram Desktop $VERSION is up to date (reinstall: telega-update --force)"
    exit 0
fi

step "Downloading Telegram Desktop $VERSION"
curl -fL -# "$URL" -o "$TMP/telegram.tar.xz" || fail "Download failed: $URL"
# Unpack before touching the installed copy: a broken archive must not leave no Telegram at all
tar -xJf "$TMP/telegram.tar.xz" -C "$TMP" || fail "Broken archive, nothing installed: $URL"

# exact process name: a substring match also hits browser tabs with "telegram" in the URL
WAS_RUNNING=false
if pgrep -x Telegram >/dev/null; then WAS_RUNNING=true; fi
pkill -x Telegram || true
step "Installing to $BIN_PATH"
# -a keeps the files owned by the user, so Telegram's own updater can rewrite them
sudo cp -a --remove-destination "$TMP"/Telegram/* "$BIN_PATH/"
mkdir -p "$(dirname "$VERSION_FILE")"
printf '%s\n' "$VERSION" > "$VERSION_FILE"
# Restart only what was open: a full `update` run must not pop Telegram up uninvited.
if $WAS_RUNNING; then
    step "Restarting Telegram on workspace 9"
    i3-msg -q 'workspace 9; exec Telegram'
fi
