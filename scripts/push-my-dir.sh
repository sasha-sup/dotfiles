#!/bin/bash
# Auto-commit + push a list of repos. Target directories come from
# ~/.config/dotfiles.env (PUSH_TARGET_DIRS array).

. "${DOTFILES_ENV:-$HOME/.config/dotfiles.env}" 2>/dev/null || true

# Cron has no agent in its environment, and GitHub refuses the push without one.
export SSH_AUTH_SOCK="${SSH_AUTH_SOCK:-/run/user/$(id -u)/gcr/ssh}"

if [ -z "${PUSH_TARGET_DIRS+x}" ] || [ "${#PUSH_TARGET_DIRS[@]}" -eq 0 ]; then
    echo "PUSH_TARGET_DIRS not set (see ~/.config/dotfiles.env)" >&2
    exit 1
fi

rc=0
for TARGET_DIR in "${PUSH_TARGET_DIRS[@]}"; do
    cd "$TARGET_DIR" || { rc=1; continue; }
    if [ -n "$(git status --porcelain)" ]; then
        git add . && git commit -m "Auto commit" || rc=1
    fi
    # Push even with a clean tree: an earlier push may have failed after its commit.
    if git push; then
        echo "$TARGET_DIR is pushed."
    else
        echo "Push failed in $TARGET_DIR. Retry by hand: git -C $TARGET_DIR push" >&2
        rc=1
    fi
done
exit "$rc"
