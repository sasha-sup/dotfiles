#!/bin/bash
set -o pipefail
# Snapshot backup for files NOT managed by dotfiles repo.
# Dotfiles (i3, kitty, picom, polybar, zshrc, p10k.zsh) live in ~/Code/private/dotfiles.
# This script captures system files and user state that dotfiles does not cover.

. "${DOTFILES_ENV:-$HOME/.config/dotfiles.env}" 2>/dev/null || true

BASE_DIR="${BACKUP_BASE_DIR:-$HOME/backups}"
CONF_DIR="$HOME/.config"
DATE=$(date +"%Y-%m-%d")

mkdir -p "$BASE_DIR"
failed=()

declare -A CONFIG_FILES=(
    # --- System files (not in dotfiles) ---
    ["/etc/i3status.conf"]="i3status_conf"
    ["/etc/hosts"]="etc_hosts"
    ["/etc/rkhunter.conf"]="rkhunter_conf"
    ["/etc/sudoers.d/$(id -un)"]="user_sudoers"

    # --- User configs NOT in dotfiles ---
    ["$HOME/.bashrc"]="bashrc"
    ["$CONF_DIR/mc"]="mc"
    ["$CONF_DIR/flameshot/flameshot.ini"]="flameshot_ini"
)

# Copy tracked files
for config_file in "${!CONFIG_FILES[@]}"; do
    [ -e "$config_file" ] || { echo "skip (missing): $config_file"; continue; }
    backup_name="${CONFIG_FILES[$config_file]}_backup_$DATE"
    cp -rT "$config_file" "$BASE_DIR/$backup_name" || failed+=("$config_file")
done

# Crontab snapshot
crontab -l > "$BASE_DIR/crontab_$DATE.txt" 2>/dev/null || \
    echo "(no crontab)" > "$BASE_DIR/crontab_$DATE.txt"

# Installed apt packages (so a fresh machine can be restored quickly)
dpkg --get-selections > "$BASE_DIR/dpkg_selections_$DATE.txt"
apt-mark showmanual   > "$BASE_DIR/apt_manual_$DATE.txt"

# Zsh history is not backed up: commands carry tokens and passwords typed
# inline, and push-my-dir.sh pushes this directory to a git remote in plain
# text, where every snapshot stays in the history.

# --- Encrypted secrets (GPG) ---
GPG_RECIPIENT="${GPG_RECIPIENT:?GPG_RECIPIENT not set (see ~/.config/dotfiles.env)}"
SECRETS_DIR="$BASE_DIR/secrets"
mkdir -p "$SECRETS_DIR"

encrypt_dir() {
    local src="$1" name="$2"
    [ -e "$src" ] || { echo "skip secret (missing): $src"; return; }
    # tar exits 1 when a file changed while it was read; that archive is still usable
    { tar -czf - -C "$(dirname "$src")" "$(basename "$src")"; [ $? -le 1 ]; } | \
        gpg --yes --batch --trust-model always \
            --encrypt --recipient "$GPG_RECIPIENT" \
            --output "$SECRETS_DIR/${name}_$DATE.tar.gz.gpg" || failed+=("$name")
}

encrypt_dir "$HOME/.ssh"                "ssh"
encrypt_dir "$HOME/.gnupg"              "gnupg"
encrypt_dir "$HOME/.kube"               "kube"
encrypt_dir "$HOME/.config/gh"          "gh"
encrypt_dir "$HOME/.aws"                "aws"
encrypt_dir "$HOME/.config/dotfiles.env" "dotfiles_env"
encrypt_dir "$HOME/.config/rclone"      "rclone"

# Snapshots rotate after 3 days, but only once today's are all written:
# otherwise a broken gpg key would delete the last good copies.
# Directory snapshots (mc) are matched by the stricter *_backup_* name.
if [ "${#failed[@]}" -eq 0 ]; then
    find "$SECRETS_DIR/" -type f -name "*.gpg" -mtime +3 -delete
    find "$BASE_DIR/" -maxdepth 1 -type f -name "*_*" -mtime +3 -delete
    find "$BASE_DIR/" -mindepth 1 -maxdepth 1 -type d -name "*_backup_*" -mtime +3 -exec rm -rf {} +
fi

# Push backup repo
bash "$HOME/.local/bin/push-my-dir.sh" || failed+=("git push")

# Telegram notification (optional)
send_telegram_message() {
    local message="$1"
    curl -s -X POST "https://api.telegram.org/bot$BOT_TOKEN/sendMessage" \
        -d "chat_id=$CHAT_ID" \
        -d "text=$message"
}

if [ -n "${NOTIFY_ENV_FILE:-}" ] && [ -f "$NOTIFY_ENV_FILE" ]; then
    # shellcheck disable=SC1090
    source "$NOTIFY_ENV_FILE"
    if [ "${#failed[@]}" -eq 0 ]; then
        send_telegram_message "Local config files backuped ($DATE)"
    else
        send_telegram_message "Local backup FAILED ($DATE): $(printf '%s; ' "${failed[@]}")see cron mail"
    fi
fi
[ "${#failed[@]}" -eq 0 ]
