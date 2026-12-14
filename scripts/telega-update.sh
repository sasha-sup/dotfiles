#!/usr/bin/env bash
set -euo pipefail

BIN_PATH=/usr/local/bin
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

step() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m==>\033[0m %s\n' "$*" >&2; exit 1; }

# telegram.org/dl/desktop/linux lags GitHub releases by days, so ask GitHub directly
URL=$(curl -fsSL https://api.github.com/repos/telegramdesktop/tdesktop/releases/latest \
    | grep -o 'https://[^"]*/td-setup-linux-x64-[^"]*\.tar\.xz' | head -n1) || true
if [ -z "$URL" ]; then
    fail "Could not find linux tarball in latest GitHub release; check https://github.com/telegramdesktop/tdesktop/releases"
fi

VERSION=$(basename "$URL" .tar.xz); VERSION=${VERSION##*-}

step "Downloading Telegram Desktop $VERSION"
curl -fL -# "$URL" -o "$TMP/telegram.tar.xz" || fail "Download failed: $URL"
# Unpack before touching the installed copy: a broken archive must not leave no Telegram at all
tar -xJf "$TMP/telegram.tar.xz" -C "$TMP" || fail "Broken archive, nothing installed: $URL"

# exact process name: a substring match also hits browser tabs with "telegram" in the URL
pkill -x Telegram || true
step "Installing to $BIN_PATH"
# -a keeps the files owned by the user, so Telegram's own updater can rewrite them
sudo cp -a --remove-destination "$TMP"/Telegram/* "$BIN_PATH/"
step "Starting Telegram on workspace 9"
i3-msg -q 'workspace 9; exec Telegram'
