#!/usr/bin/env bash
set -euo pipefail

BIN_PATH=/usr/local/bin
# Telegram has no --version flag, so remember what this script installed last.
VERSION_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/telega-update.version"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

step() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m==>\033[0m %s\n' "$*" >&2; exit 1; }

command -v jq >/dev/null || fail "jq is missing; install it: sudo apt install jq"

# telegram.org/dl/desktop/linux lags GitHub releases by days, so ask GitHub directly.
# Not releases/latest: a release can be published with no files (v7.5.3), so take the
# newest stable one that has the Linux archive.
URL='' DIGEST=''
read -r URL DIGEST < <(curl -fsSL --connect-timeout 5 --max-time 15 "https://api.github.com/repos/telegramdesktop/tdesktop/releases?per_page=30" \
    | jq -r 'first(.[] | select(.prerelease | not) | .assets[]
        | select(.browser_download_url | test("/td-setup-linux-x64-[^/]*\\.tar\\.xz$"))
        | "\(.browser_download_url) \(.digest // "" | ltrimstr("sha256:"))")') || true
if [ -z "$URL" ]; then
    fail "Could not find a linux tarball in recent GitHub releases; check the network and https://github.com/telegramdesktop/tdesktop/releases"
fi

VERSION=$(basename "$URL" .tar.xz); VERSION=${VERSION##*-}

# `update` runs this every time; do not download and restart Telegram for nothing.
if [ "${1:-}" != "--force" ] && [ -x "$BIN_PATH/Telegram" ]; then
    SAVED=$(cat "$VERSION_FILE" 2>/dev/null || true)
    # Telegram's own updater rewrites the binary with a fresh mtime; cp -a below keeps the
    # archive's older one. So a binary newer than the state file means it updated itself.
    # shortcut: assumes the self-update reached the current GitHub release; a release published
    # in between is picked up with the next one.
    if [ -n "$SAVED" ] && [ "$BIN_PATH/Telegram" -nt "$VERSION_FILE" ]; then
        printf '%s\n' "$VERSION" > "$VERSION_FILE"
        SAVED=$VERSION
    fi
    if [ "$SAVED" = "$VERSION" ]; then
        step "Telegram Desktop $VERSION is up to date (reinstall: telega-update --force)"
        exit 0
    fi
fi

# Files land in /usr/local/bin as root: refuse anything GitHub's sha256 does not vouch for.
[ -n "$DIGEST" ] || fail "no sha256 digest for $URL in the GitHub release; retry later: telega-update"
step "Downloading Telegram Desktop $VERSION"
curl -fL -# --connect-timeout 5 --max-time 600 "$URL" -o "$TMP/telegram.tar.xz" || fail "Download failed: $URL"
if [ "$(sha256sum "$TMP/telegram.tar.xz" | cut -d' ' -f1)" != "$DIGEST" ]; then
    fail "sha256 mismatch, nothing installed; retry: telega-update"
fi
# Unpack before touching the installed copy: a broken archive must not leave no Telegram at all
tar -xJf "$TMP/telegram.tar.xz" -C "$TMP" || fail "Broken archive, nothing installed: $URL"

# Ask for the password before closing Telegram: a cancelled prompt must not leave it closed.
sudo -v || fail "sudo is needed to install to $BIN_PATH; rerun: telega-update"

# exact process name: a substring match also hits browser tabs with "telegram" in the URL
WAS_RUNNING=false
if pgrep -x Telegram >/dev/null; then WAS_RUNNING=true; fi
pkill -x Telegram || true
# pkill does not wait: a new Telegram started while the old one is closing hands off to it and
# exits, then the old one exits too and none is left.
for _ in $(seq 50); do
    pgrep -x Telegram >/dev/null || break
    sleep 0.2
done
if pgrep -x Telegram >/dev/null; then
    fail "Telegram did not exit within 10 s; close it and rerun: telega-update"
fi
step "Installing to $BIN_PATH"
# -a keeps the files owned by the user, so Telegram's own updater can rewrite them
sudo cp -a --remove-destination "$TMP"/Telegram/* "$BIN_PATH/"
mkdir -p "$(dirname "$VERSION_FILE")"
printf '%s\n' "$VERSION" > "$VERSION_FILE"
# Restart only what was open: a full `update` run must not pop Telegram up uninvited.
if $WAS_RUNNING; then
    step "Restarting Telegram on workspace 9"
    # Return to the focused workspace: `update` may run this while you type in another window.
    # i3's startup notification is what keeps Telegram on 9 (not verified for Telegram).
    CURRENT_WS=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused).name')
    i3-msg -q "workspace 9; exec Telegram; workspace --no-auto-back-and-forth \"${CURRENT_WS:-9}\""
fi
