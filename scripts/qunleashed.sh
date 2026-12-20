#!/usr/bin/env bash
set -euo pipefail

# Launches qUnleashed (Flipper Zero companion) and keeps it on the latest
# stable GitHub release.
#
#   qunleashed.sh            update if a new stable release exists, then launch
#   qunleashed.sh --update   update only; fails loudly (for install.sh / terminal).
#                            Exits 75 when an update waits for the running app to close.
#
# Uses the Arch package (.pkg.tar.zst): a plain zstd tarball, so the app unpacks
# into $APP_DIR without sudo and without running anything from the download.
# (Up to 0.18.x upstream shipped a self-extracting script; 0.19.0 dropped it.)
# "latest" in the GitHub API skips prereleases, so dev builds never land here.

REPO=DarkFlippers/qUnleashed
APP_DIR="$HOME/.local/opt/qunleashed"
VERSION_FILE="$APP_DIR/VERSION"
PKG_PREFIX=opt/qunleashed

MODE=launch
UPDATE_TMP=""
cleanup_tmp() { [ -n "$UPDATE_TMP" ] && rm -rf -- "$UPDATE_TMP"; UPDATE_TMP=""; }
trap cleanup_tmp EXIT
[ "${1:-}" = "--update" ] && MODE=update

LAST_ERROR=""
log() { printf '%s\n' "$*" >&2; }
err() { LAST_ERROR=$*; log "ERROR: $*"; }
notify() {
    if [ "$MODE" = launch ] && command -v notify-send >/dev/null; then
        notify-send -a qUnleashed "$@" || true
    fi
}

# Every step checks its own status: set -e is off when update runs inside "if".
update() {
    local api tag name url digest current tmp
    api=$(curl -fsSL --connect-timeout 5 --max-time 15 "https://api.github.com/repos/$REPO/releases/latest") || {
        err "GitHub API request failed. Check network, or rate limit: curl -sI https://api.github.com/rate_limit"
        return 1
    }
    # One line: tag, asset name, download URL, sha256 digest.
    read -r tag name url digest < <(printf '%s' "$api" | python3 -I -c '
import json, re, sys
r = json.load(sys.stdin)
for a in r.get("assets", []):
    if re.fullmatch(r"qunleashed_[^_]+_linux_x64\.pkg\.tar\.zst", a["name"]):
        print(r["tag_name"], a["name"], a["browser_download_url"], (a.get("digest") or "").removeprefix("sha256:"))
        break
') || true
    if [ -z "${url:-}" ] || [ -z "${digest:-}" ]; then
        err "no qunleashed_<ver>_linux_x64.pkg.tar.zst asset with sha256 digest in latest release. See https://github.com/$REPO/releases"
        return 1
    fi

    current=$(cat "$VERSION_FILE" 2>/dev/null || true)
    if [ "$current" = "$tag" ] && [ -x "$APP_DIR/qunleashed" ]; then
        log "qUnleashed $tag is up to date."
        return 0
    fi

    # Swapping the directory would delete assets a running instance still
    # opens by path (flutter_assets, dlopen'ed plugins). Update next launch.
    if [ -x "$APP_DIR/qunleashed" ] && pgrep -x qunleashed >/dev/null; then
        log "qUnleashed $tag is available; close the running app and relaunch to update."
        notify "Update $tag available" "Close qUnleashed and start it again to install."
        # 75 = EX_TEMPFAIL, so `update` does not report this as installed; launch mode goes on.
        if [ "$MODE" = update ]; then return 75; fi
        return 0
    fi

    log "Updating qUnleashed ${current:-<none>} -> $tag"
    notify "Updating to $tag" "Downloading $name..."

    # Stage next to APP_DIR, not in /tmp (tmpfs): the final mv must be a
    # same-filesystem rename, or a failed copy leaves a half-built APP_DIR.
    mkdir -p "$(dirname "$APP_DIR")" || return 1
    tmp=$(mktemp -d "$(dirname "$APP_DIR")/.qunleashed-update-XXXXXX") || return 1
    UPDATE_TMP=$tmp
    curl -fL --connect-timeout 5 --max-time 600 -o "$tmp/$name" "$url" || { err "download failed: $url"; return 1; }
    if [ "$(sha256sum "$tmp/$name" | cut -d' ' -f1)" != "$digest" ]; then
        err "sha256 mismatch for $name; nothing installed. Retry, or check the release page."
        return 1
    fi

    mkdir -p "$tmp/app" || return 1
    tar --zstd -xf "$tmp/$name" -C "$tmp/app" --strip-components=2 "$PKG_PREFIX" \
        || { err "extract of $PKG_PREFIX from $name failed (needs zstd: sudo apt install zstd); nothing installed."; return 1; }
    [ -f "$tmp/app/qunleashed" ] || { err "payload has no qunleashed binary; nothing installed."; return 1; }
    chmod +x "$tmp/app/qunleashed" || return 1
    printf '%s\n' "$tag" > "$tmp/app/VERSION" || return 1

    # Swap directories by rename: a running instance keeps its mapped files.
    if [ -d "$APP_DIR" ]; then
        rm -rf -- "$APP_DIR.old"
        mv -- "$APP_DIR" "$APP_DIR.old" || return 1
    fi
    mv -- "$tmp/app" "$APP_DIR" || {
        [ -d "$APP_DIR.old" ] && mv -- "$APP_DIR.old" "$APP_DIR"
        err "could not move new build into $APP_DIR; previous build restored"
        return 1
    }
    rm -rf -- "$APP_DIR.old"
    cleanup_tmp
    log "Installed qUnleashed $tag to $APP_DIR"
}

# Two launches at once must not swap the directory under each other.
mkdir -p "$(dirname "$APP_DIR")"
exec 9>"$APP_DIR.lock"
if ! flock -w 60 9; then
    err "another qunleashed.sh holds $APP_DIR.lock for 60 s; check: pgrep -af qunleashed.sh"
    notify -u critical "qUnleashed busy" "$LAST_ERROR"
    exit 1
fi

# A run killed mid-swap leaves only .old; put it back before anything else.
if [ ! -d "$APP_DIR" ] && [ -d "$APP_DIR.old" ]; then
    mv -- "$APP_DIR.old" "$APP_DIR"
fi

if [ "$MODE" = update ]; then
    update
    exit
fi

if ! update; then
    if [ -x "$APP_DIR/qunleashed" ]; then
        notify "Update failed, starting $(cat "$VERSION_FILE" 2>/dev/null)" "$LAST_ERROR"
    else
        notify -u critical "Install failed" "$LAST_ERROR. Details: run qunleashed.sh --update in a terminal"
        exit 1
    fi
fi
cleanup_tmp
exec 9>&-
exec "$APP_DIR/qunleashed" "$@"
