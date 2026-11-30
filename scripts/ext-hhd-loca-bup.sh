#!/bin/bash
set -e

# Backup Script v3.0
# Full snapshot of $HOME to external drive
#
# Usage: ext-hhd-loca-bup.sh [--clean]
#   --clean  also delete from the drive whatever the filters exclude now
#            (one-off, after changing the filters; never in routine runs)

# Under sudo HOME is /root, and --delete would mirror /root over the whole
# snapshot. sudo is only used inside, after $HOME has already expanded.
if [ "$(id -u)" -eq 0 ]; then
    echo "Error: run as your user, not root (the script calls sudo itself)"; exit 1
fi

# shellcheck source=/dev/null
. "${DOTFILES_ENV:-$HOME/.config/dotfiles.env}" 2>/dev/null || true
MOUNT_POINT="${EXT_HDD_MOUNT_POINT:?EXT_HDD_MOUNT_POINT not set (see ~/.config/dotfiles.env)}"

SOURCE_DIR="$HOME"
TARGET_DIR="$MOUNT_POINT/pesos"
# -x: never descend into other mounts, including the target drive itself
RSYNC_OPTS=(-rlpthx --partial '--info=progress2,stats2' --chown="$(id -un):$(id -gn)" --omit-dir-times --delete)

case "${1:-}" in
    "") ;;
    --clean) RSYNC_OPTS+=(--delete-excluded) ;;
    *) echo "Error: unknown argument '$1' (only --clean is supported)"; exit 1 ;;
esac

# rsync filter rules, first match wins. A leading / anchors the rule at
# $SOURCE_DIR; without it the rule matches at any depth, including inside
# projects under Code/. "+" rules must come before the "-" that covers them.
FILTERS=(
    # /etc is synced into the same target by the second pass; without this the
    # home pass sees no ~/etc and deletes it every run.
    'P /etc/'

    # Regenerable junk anywhere, including inside the include blocks below
    '- __pycache__/'
    '- .pytest_cache/'
    '- .mypy_cache/'
    '- .ruff_cache/'
    '- *.pyc'
    '- .venv/'
    '- venv/'
    '- *-venv/'
    '- node_modules/'
    '- .tox/'
    # Vendored Go packages can be named target/ and are source, not build output
    '+ vendor/**/target/'
    '- target/'
    '- .next/'
    '- build/intermediates/'
    '- tmp_pack_*'
    '- playwright-chrome-profile/'

    # AI tools: keep the hand-written config and memory, drop the state
    '+ /.claude/'
    '+ /.claude/CLAUDE.md'
    '+ /.claude/settings.json'
    '+ /.claude/settings.local.json'
    '+ /.claude/.omc-config.json'
    '+ /.claude/skills/***'
    '+ /.claude/hooks/***'
    '+ /.claude/scheduled-tasks/***'
    '+ /.claude/plugins/'
    '+ /.claude/plugins/installed_plugins.json'
    '+ /.claude/plugins/known_marketplaces.json'
    '+ /.claude/projects/'
    '+ /.claude/projects/*/'
    '+ /.claude/projects/*/memory/***'
    '- /.claude/**'
    '- /.claude-deepseek/backups/'
    '- /.claude-deepseek/file-history/'
    '- /.claude-deepseek/paste-cache/'
    '- /.claude-deepseek/projects/'
    '- /.claude-deepseek/session-env/'
    '- /.claude-deepseek/sessions/'
    '- /.claude-deepseek/shell-snapshots/'
    '- /.claude-deepseek/tasks/'
    '- /.claude-deepseek/teams/'
    '- /.claude-deepseek/history.jsonl'
    '+ /.codex/'
    '+ /.codex/config.toml'
    '+ /.codex/AGENTS.md'
    '- /.codex/skills/.system/'
    '+ /.codex/skills/***'
    '+ /.codex/memories/***'
    '+ /.codex/rules/***'
    '+ /.codex/agents/***'
    '- /.codex/**'
    '+ .omc/'
    '+ .omc/handoffs/***'
    '+ .omc/plans/***'
    '+ .omc/skills/***'
    '+ .omc/project-memory.json'
    '- .omc/**'
    '- .omx/'
    '- /.local/share/claude/'
    '- /.config/Claude/claude-code/'

    # Docker: registry logins only
    '+ /.docker/'
    '+ /.docker/config.json'
    '- /.docker/**'

    # Editors and Freelens: settings and kubeconfigs, not runtime state
    '+ /.config/Code/'
    '+ /.config/Code/User/'
    '+ /.config/Code/User/*.json'
    '+ /.config/Code/User/snippets/***'
    '- /.config/Code/**'
    '+ /.config/Freelens/'
    '+ /.config/Freelens/kubeconfigs/***'
    '+ /.config/Freelens/*.json'
    '- /.config/Freelens/**'
    '- /.vscode/'
    '- /.vscode-shared/'
    '- /.idea/'

    # Caches. Only under .config and .local/share is every *cache* dir junk
    # (Electron, Chromium, Telegram); in Code/ the same names are source.
    '- .cache/'
    '- /.config/**/*[Cc]ache*/'
    '- /.local/share/**/*[Cc]ache*/'
    '- /.kube/cache/'
    '- /.ansible/galaxy_cache/'

    # Trash and temp
    '- /.local/share/Trash/'
    '- /.thumbnails/'
    '- .Trash*/'

    # Package manager stores / toolchains (regenerable)
    '- /.cargo/'
    '- /.m2/repository/'
    '- /.nuget/'
    '- /.npm/'
    '- /.nvm/'
    '- /.rustup/'
    '- .gradle/'
    '- /.dotnet/'
    '- /.java/'
    '- /.swt/'
    '- /.gem/'
    '- /.oh-my-zsh/'
    '- /.local/share/pnpm/'
    '- /.local/share/uv/'
    '- /.local/share/nvim/lazy/'
    # Mason has cache-named dirs inside its packages; half a copy is useless
    '- /.local/share/nvim/mason/'
    '- /.local/bin/ledger'

    # Runtime / state
    '- /.local/share/Steam/'
    '- /.steam/'
    '- /snap/'

    # Shell init artifacts
    '- /.zcompdump*'
    '- /.wget-hsts'
    '- /.bash_logout'

    # Browser profiles (incl. automation ones)
    '- /.mozilla/'
    '- /.config/google-chrome/'
    '- /.config/google-chrome-headless/'
    '- /.config/chromium/'
    '- /.config/BraveSoftware/'
    '- /.local/share/threads-browser/'

    # Go SDK (the external drive is skipped by -x and the rule added below)
    '- /go/'

    # Music
    '- /Music/'

    # Large re-downloadable files in Downloads
    '- /Downloads/*.iso'
    '- /Downloads/Factorio_Linux/'
    '- /Downloads/GTA3VC_Linux/'
    '- /Downloads/HOMM3/'
    '- chrome-linux*.zip'
)

echo "=== Starting Full HOME Backup ==="

mountpoint -q "$MOUNT_POINT" || { echo "Error: External drive not mounted at $MOUNT_POINT (run hdd-mount)"; exit 1; }
# Guards against a wrong source path wiping the snapshot through --delete
[ -d "$SOURCE_DIR/Code" ] || { echo "Error: $SOURCE_DIR/Code missing, check SOURCE_DIR"; exit 1; }
mkdir -p "$TARGET_DIR"

FILTER_ARGS=()
for rule in "${FILTERS[@]}"; do
    FILTER_ARGS+=(--filter="$rule")
done
# -x skips the drive's contents but still creates its empty mount point dir
case "$MOUNT_POINT" in
    "$HOME"/*) FILTER_ARGS+=(--filter="- /${MOUNT_POINT#"$HOME"/}/") ;;
esac

# Ask for the password once; the home pass can outlast sudo's 15 min timeout
# and the /etc pass would then sit waiting for it.
sudo -v
while kill -0 $$ 2>/dev/null; do sudo -n true; sleep 60; done 2>/dev/null &
SUDO_KEEPALIVE=$!
trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null || true' EXIT

echo "[*] Syncing $SOURCE_DIR -> $TARGET_DIR ..."
# rc 24 = files vanished mid-transfer; normal while browsers and Telegram run.
# Any other failure is reported at the end so /etc is still backed up.
home_rc=0
sudo rsync "${RSYNC_OPTS[@]}" "${FILTER_ARGS[@]}" "$SOURCE_DIR/" "$TARGET_DIR/" || home_rc=$?
if [ "$home_rc" -eq 24 ]; then home_rc=0; fi

echo "[*] Backing up /etc..."
etc_rc=0
sudo rsync -aHAX --info=stats1 --delete /etc "$TARGET_DIR/" || etc_rc=$?
if [ "$etc_rc" -eq 24 ]; then etc_rc=0; fi

echo "[*] Syncing disk..."
sync

if [ "$home_rc" -ne 0 ] || [ "$etc_rc" -ne 0 ]; then
    echo "Error: rsync failed (home rc=$home_rc, /etc rc=$etc_rc); see rsync's errors above"
    exit 1
fi
echo "=== Backup Completed Successfully ==="
