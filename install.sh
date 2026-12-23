#!/bin/bash
set -e

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP_SUFFIX="bak-$(date +%Y%m%d%H%M%S)"

echo "=== Dotfiles Installer ==="

# link SRC DEST — symlink DEST to SRC.
# Everything tracked in this repo is symlinked, never copied, so editing the
# repo is the same as editing the live config. A pre-existing real file at DEST
# is moved aside to DEST.bak-<timestamp> instead of being silently destroyed.
link() {
    local src="$1" dest="$2"
    mkdir -p "$(dirname "$dest")"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        mv "$dest" "$dest.$BACKUP_SUFFIX"
        echo "  backed up existing $dest -> $dest.$BACKUP_SUFFIX"
    fi
    ln -sfn "$src" "$dest"
}

# system_file SRC DEST — install a repo file into a root-owned location.
# Copied rather than symlinked, unlike everything under $HOME: /etc must not
# depend on this repo staying checked out at this path, and root should not
# follow a link into a tree the user can rewrite. Only touches DEST when the
# content actually differs, so rerunning the script is quiet and asks for sudo
# no more than it has to. Sets SYSTEM_FILES_CHANGED so callers can decide
# whether a service needs restarting.
system_file() {
    local src="$1" dest="$2"
    if sudo cmp -s "$src" "$dest" 2>/dev/null; then
        return 0
    fi
    sudo mkdir -p "$(dirname "$dest")"
    if sudo test -e "$dest"; then
        sudo cp -a "$dest" "$dest.$BACKUP_SUFFIX"
        echo "  backed up existing $dest -> $dest.$BACKUP_SUFFIX"
    fi
    sudo install -m 0644 -o root -g root "$src" "$dest"
    echo "  installed $dest"
    SYSTEM_FILES_CHANGED=1
}

# --- Configs ---
link "$DOTFILES_DIR/i3/config"            "$HOME/.config/i3/config"
link "$DOTFILES_DIR/polybar/config.ini"   "$HOME/.config/polybar/config.ini"
link "$DOTFILES_DIR/polybar/launch.sh"    "$HOME/.config/polybar/launch.sh"
link "$DOTFILES_DIR/polybar/wifi-menu.sh" "$HOME/.config/polybar/wifi-menu.sh"
link "$DOTFILES_DIR/polybar/nub.sh"       "$HOME/.config/polybar/nub.sh"
link "$DOTFILES_DIR/polybar/panel.py"     "$HOME/.config/polybar/panel.py"
link "$DOTFILES_DIR/picom/picom.conf"     "$HOME/.config/picom/picom.conf"
link "$DOTFILES_DIR/kitty/kitty.conf"     "$HOME/.config/kitty/kitty.conf"
link "$DOTFILES_DIR/rofi/config.rasi"     "$HOME/.config/rofi/config.rasi"
link "$DOTFILES_DIR/fontconfig/conf.d/01-prefer-color-emoji.conf" \
     "$HOME/.config/fontconfig/conf.d/01-prefer-color-emoji.conf"
link "$DOTFILES_DIR/fontconfig/conf.d/50-default-families.conf" \
     "$HOME/.config/fontconfig/conf.d/50-default-families.conf"
# Saved autorandr profiles are EDID-specific and stay machine-local, but the
# hook that re-asserts the single-external-output rule is shared.
link "$DOTFILES_DIR/autorandr/postswitch.d/10-single-external-output" \
     "$HOME/.config/autorandr/postswitch.d/10-single-external-output"
# The bar panel (polybar/panel.py) holds every indicator, so without these the
# bar shows none.
panel_deps="python3-gi python3-gi-cairo gir1.2-gtk-3.0 wireplumber"
if ! dpkg -s $panel_deps >/dev/null 2>&1; then
    echo "Installing panel dependencies..."
    sudo apt install -y $panel_deps || \
        echo "WARNING: panel dependencies failed. Run manually: sudo apt install $panel_deps"
fi
# hdmi-output.sh switches the touchpad off while the external monitor is in.
if ! dpkg -s xinput >/dev/null 2>&1; then
    echo "Installing xinput..."
    sudo apt install -y xinput || \
        echo "WARNING: xinput install failed. Run manually: sudo apt install xinput"
fi

# --- App colours ---
# The same palette for apps that do not read the bar's config. The GTK overrides
# only look right on a dark base, so the colour scheme is switched to dark too.
link "$DOTFILES_DIR/gtk/gtk-3.0/gtk.css" "$HOME/.config/gtk-3.0/gtk.css"
link "$DOTFILES_DIR/gtk/gtk-4.0/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' || true
# The UI font: settings.ini reaches plain GTK apps, gsettings the ones that ask
# the desktop portal.
link "$DOTFILES_DIR/gtk/gtk-3.0/settings.ini" "$HOME/.config/gtk-3.0/settings.ini"
link "$DOTFILES_DIR/gtk/gtk-4.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"
gsettings set org.gnome.desktop.interface font-name 'Inter 10' || true
# Dolphin reads this only through the plasma-integration Qt theme, which
# x11/xprofile selects for the session; without both the scheme has no effect.
if ! dpkg -s plasma-integration >/dev/null 2>&1; then
    echo "Installing plasma-integration..."
    sudo apt install -y plasma-integration || \
        echo "WARNING: plasma-integration install failed. Run manually: sudo apt install plasma-integration"
fi
link "$DOTFILES_DIR/x11/xprofile"         "$HOME/.xprofile"
link "$DOTFILES_DIR/xdg-desktop-portal/i3-portals.conf" \
     "$HOME/.config/xdg-desktop-portal/i3-portals.conf"
link "$DOTFILES_DIR/kde/DotfilesDark.colors" "$HOME/.local/share/color-schemes/DotfilesDark.colors"
# The Qt theme reads the colours from kdeglobals itself, not from the scheme
# file, so every key is copied in, the way Plasma applies a scheme. kdeglobals
# is not linked: KDE apps rewrite it with their own state.
if command -v kwriteconfig6 >/dev/null 2>&1; then
    # The Qt theme has its own built-in font and ignores fontconfig's default
    for key in font menuFont toolBarFont; do
        kwriteconfig6 --file kdeglobals --group General --key "$key" "Inter,10,-1,5,400,0,0,0,0,0"
    done
    group=
    while IFS= read -r line; do
        case "$line" in
            ''|'#'*) ;;
            '['*) group=${line#\[}; group=${group%\]} ;;
            *=*)
                key=${line%%=*}
                if [[ "$group" == *']['* ]]; then
                    kwriteconfig6 --file kdeglobals --group "${group%%]*}" --group "${group#*[}" \
                        --key "$key" "${line#*=}"
                else
                    kwriteconfig6 --file kdeglobals --group "$group" --key "$key" "${line#*=}"
                fi ;;
        esac
    done < "$DOTFILES_DIR/kde/DotfilesDark.colors"
    kwriteconfig6 --file kdeglobals --group UI --key ColorScheme DotfilesDark
fi
# Firefox reads userChrome.css only from the profile it starts with, and
# installs.ini names that profile, so it is looked up rather than hardcoded.
# Chrome has no such file: load chrome-theme/ once via chrome://extensions.
# Only the Zed theme is linked, because Zed rewrites its settings.json from the
# UI. Select "Dotfiles Dark" there once.
link "$DOTFILES_DIR/zed/themes/dotfiles-dark.json" "$HOME/.config/zed/themes/dotfiles-dark.json"
link "$DOTFILES_DIR/dunst/dunstrc" "$HOME/.config/dunst/dunstrc"
# flameshot rewrites its own ini, so the colours and filename are set through its CLI
# instead of linking the file
if command -v flameshot >/dev/null 2>&1; then
    flameshot config --maincolor '#d92826' --contrastcolor '#0a0a0a' || true
    flameshot config --filename 'screenshot-%Y-%m-%d-%H-%M-%S' || true
fi
tb_profile=$(awk -F= '/^Default=/{print $2; exit}' "$HOME/.thunderbird/installs.ini" 2>/dev/null || true)
if [ -n "$tb_profile" ]; then
    link "$DOTFILES_DIR/thunderbird/userChrome.css" "$HOME/.thunderbird/$tb_profile/chrome/userChrome.css"
    link "$DOTFILES_DIR/thunderbird/user.js"        "$HOME/.thunderbird/$tb_profile/user.js"
fi
# Telegram has no config file for this: apply telegram/dotfiles-dark.tdesktop-theme
# (palette + wallpaper, rebuilt by telegram/build-theme.sh) once by opening it from any chat.
ff_profile=$(awk -F= '/^Default=/{print $2; exit}' "$HOME/.mozilla/firefox/installs.ini" 2>/dev/null || true)
if [ -n "$ff_profile" ]; then
    link "$DOTFILES_DIR/firefox/userChrome.css" "$HOME/.mozilla/firefox/$ff_profile/chrome/userChrome.css"
    link "$DOTFILES_DIR/firefox/user.js"        "$HOME/.mozilla/firefox/$ff_profile/user.js"
fi

# --- Keyboard layout (system-wide) ---
# Xorg re-reads this on every keyboard device add, so it overrides the setxkbmap
# that i3 runs at startup: a Bluetooth keyboard reconnect was enough to bring the
# old group toggle back. Keep the two in sync — i3/config runs the same options.
SYSTEM_FILES_CHANGED=0
system_file "$DOTFILES_DIR/etc/X11/xorg.conf.d/00-keyboard.conf" \
            /etc/X11/xorg.conf.d/00-keyboard.conf

# --- Private data ---
# dotfiles.env holds hosts, UUIDs and recipients, so it is never committed and
# never symlinked: the repo only ships a template to seed it once.
if [ ! -e "$HOME/.config/dotfiles.env" ]; then
    mkdir -p "$HOME/.config"
    cp "$DOTFILES_DIR/scripts/dotfiles.env.example" "$HOME/.config/dotfiles.env"
    chmod 600 "$HOME/.config/dotfiles.env"
    echo "Created ~/.config/dotfiles.env from the template — fill it in."
fi
# Same for machine-local zsh aliases sourced at the end of zsh/zshrc.
if [ ! -e "$HOME/.zshrc.local" ]; then
    printf '%s\n' \
        '# Machine-local zsh config. Not committed to dotfiles.' \
        '# Personal hosts, internal IPs and per-machine aliases live here.' \
        > "$HOME/.zshrc.local"
fi

# --- Wallpapers ---
link "$DOTFILES_DIR/wallpapers/win-xp-linux.png"      "$HOME/Pictures/wallpapers/win-xp-linux.png"
link "$DOTFILES_DIR/wallpapers/win-xp-linux-blur.png" "$HOME/Pictures/wallpapers/win-xp-linux-blur.png"
# The lock copy is pre-rendered to the panel size because i3lock cannot scale.
# One panel-sized copy is enough for every layout: i3lock-color draws it from
# each output's own origin, so it never has to span the whole X screen. It is
# blurred and dimmed. -blur is what -blur-1920x1200.png already is; that file is
# kept as the source and is not linked anywhere itself. Regenerate the lock copy
# with:
#   magick 914670-blur-1920x1200.png -brightness-contrast -35x-10 \
#          914670-lock-1920x1200.png
# The blur source itself came 16:9, so it was fill-cropped to the panel first:
#   magick 914670-blur.png -resize 1920x1200^ -gravity center -extent 1920x1200 \
#          914670-blur-1920x1200.png
# The dim is not cosmetic — see the comment in scripts/lock.sh.
# Scaled down from the 3840x2160 original to keep the repo small. 2560x1440
# rather than 1920x1080, because fill-cropping to the 16:10 panel upscales it.
link "$DOTFILES_DIR/wallpapers/914670.jpg"                "$HOME/Pictures/wallpapers/914670.jpg"
link "$DOTFILES_DIR/wallpapers/914670-lock-1920x1200.png" "$HOME/Pictures/wallpapers/914670-lock-1920x1200.png"
link "$DOTFILES_DIR/wallpapers/1zvHQuC4.png"                "$HOME/Pictures/wallpapers/1zvHQuC4.png"
link "$DOTFILES_DIR/wallpapers/1zvHQuC4-lock-1920x1200.png" "$HOME/Pictures/wallpapers/1zvHQuC4-lock-1920x1200.png"
# 3440x1440 ultrawide; the lock copy is the same crop feh --bg-fill shows, plus
# a dark plate where lock.sh draws its text (see the comment there):
#   magick koi-lanterns.jpg -resize 1920x1200^ -gravity center -extent 1920x1200 \
#          -fill '#0e0e17e0' -stroke '#ae3b36' -strokewidth 2 \
#          -draw 'rectangle 660,390 1260,830' koi-lanterns-lock-1920x1200.png
link "$DOTFILES_DIR/wallpapers/koi-lanterns.jpg"                "$HOME/Pictures/wallpapers/koi-lanterns.jpg"
link "$DOTFILES_DIR/wallpapers/koi-lanterns-lock-1920x1200.png" "$HOME/Pictures/wallpapers/koi-lanterns-lock-1920x1200.png"
# Scaled down from the 3840x2400 original (Padgriffin) to exactly the panel
# size, so lock.sh uses this file as is and needs no lock copy:
#   magick "T14 Gen 4 Padgriffin.png" -filter Lanczos -resize 1920x1200! \
#          thinkpad-t14-gen4.png
link "$DOTFILES_DIR/wallpapers/thinkpad-t14-gen4.png" "$HOME/Pictures/wallpapers/thinkpad-t14-gen4.png"
# kitty's background (kitty/kitty.conf); kitty cannot blur, so it is baked in:
#   magick thinkpad-t14-gen4.png -blur 0x6 thinkpad-t14-gen4-blur.png
link "$DOTFILES_DIR/wallpapers/thinkpad-t14-gen4-blur.png" "$HOME/Pictures/wallpapers/thinkpad-t14-gen4-blur.png"

# --- Scripts ---
SCRIPTS_DIR="$HOME/.local/bin"
for script in "$DOTFILES_DIR"/scripts/*.sh; do
    # dotfiles-version.sh is generated, not symlinked. It has to keep working
    # while HEAD sits on a version older than itself — a symlink would dangle in
    # that checkout and leave no way to run 'back'. The copy also has to be told
    # where the repo is, since it can no longer derive that from its own path.
    if [ "$(basename "$script")" = "dotfiles-version.sh" ]; then
        mkdir -p "$SCRIPTS_DIR"
        sed "s|@DOTFILES_DIR@|$DOTFILES_DIR|g" "$script" > "$SCRIPTS_DIR/dotfiles-version.sh"
        chmod +x "$SCRIPTS_DIR/dotfiles-version.sh"
        continue
    fi
    link "$script" "$SCRIPTS_DIR/$(basename "$script")"
done

# --- Desktop entries + icons (AppImage apps) ---
APPS_DIR="$HOME/.local/share/applications"
ICONS_DIR="$HOME/.local/share/icons/hicolor"
mkdir -p "$APPS_DIR"

# Generated, not symlinked: Exec= must be an absolute path, so @HOME@ is
# expanded for the current user instead of being hardcoded in the repo.
sed "s|@HOME@|$HOME|g" "$DOTFILES_DIR/applications/ledger-live-desktop.desktop.in" \
    > "$APPS_DIR/ledger-live-desktop.desktop"

for size in 128x128 256x256 512x512 1024x1024; do
    link "$DOTFILES_DIR/icons/hicolor/$size/apps/ledger-live-desktop.png" \
         "$ICONS_DIR/$size/apps/ledger-live-desktop.png"
done

sed "s|@HOME@|$HOME|g" "$DOTFILES_DIR/applications/qunleashed.desktop.in" \
    > "$APPS_DIR/qunleashed.desktop"
link "$DOTFILES_DIR/icons/hicolor/512x512/apps/com.darkflippers.qunleashed.png" \
     "$ICONS_DIR/512x512/apps/com.darkflippers.qunleashed.png"

# --- Lock screen ---
# scripts/lock.sh degrades to the packaged i3lock without this, so a failure
# here is cosmetic, not a machine that suspends unlocked.
if [ ! -x /usr/local/bin/i3lock-color ]; then
    echo "Building i3lock-color..."
    "$DOTFILES_DIR/scripts/i3lock-color-install.sh" || \
        echo "WARNING: i3lock-color build failed. lock.sh falls back to plain i3lock. Run manually: $DOTFILES_DIR/scripts/i3lock-color-install.sh"
fi

if [ ! -x "$HOME/.local/bin/ledger" ]; then
    echo "Installing Ledger Live Desktop AppImage..."
    "$DOTFILES_DIR/scripts/ledger-install.sh" || \
        echo "WARNING: Ledger install failed. Run manually: $DOTFILES_DIR/scripts/ledger-install.sh"
fi

# qunleashed.sh also updates on every launch; this only makes the first start fast.
if [ ! -x "$HOME/.local/opt/qunleashed/qunleashed" ]; then
    echo "Installing qUnleashed..."
    # The release is a .pkg.tar.zst; tar needs zstd to unpack it.
    command -v zstd >/dev/null || sudo apt install -y zstd || \
        echo "WARNING: zstd install failed. Run manually: sudo apt install zstd"
    "$DOTFILES_DIR/scripts/qunleashed.sh" --update || \
        echo "WARNING: qUnleashed install failed. Run manually: $DOTFILES_DIR/scripts/qunleashed.sh --update"
fi

# --- Command-line tools ---
# Debian names the fd binary fdfind, and cc stands in for build-essential.
if ! command -v rg >/dev/null || ! command -v fdfind >/dev/null || ! command -v cc >/dev/null; then
    echo "Installing ripgrep, fd-find and build-essential..."
    sudo apt install -y ripgrep fd-find build-essential || \
        echo "WARNING: tools failed to install. Run manually: sudo apt install ripgrep fd-find build-essential"
fi

# --- Zed ---
# Not packaged in Debian. The official installer unpacks into ~/.local without
# sudo, and Zed updates itself from then on, so this runs only once. The script
# is fetched first because "curl | sh" hides a failed download.
if [ ! -x "$HOME/.local/bin/zed" ]; then
    echo "Installing Zed..."
    if ! { zed_installer="$(curl -fsSL https://zed.dev/install.sh)" && sh -c "$zed_installer"; }; then
        echo "WARNING: Zed install failed. Run manually: curl -fsSL https://zed.dev/install.sh | sh"
    fi
fi

update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
gtk-update-icon-cache -f -t "$ICONS_DIR" >/dev/null 2>&1 || true

# --- User services ---
link "$DOTFILES_DIR/systemd/user/pipewire-startup-recover.service" \
     "$HOME/.config/systemd/user/pipewire-startup-recover.service"
systemctl --user daemon-reload >/dev/null 2>&1 || \
    echo "WARNING: systemctl --user daemon-reload failed. Run it after login."
systemctl --user enable pipewire-startup-recover.service >/dev/null 2>&1 || \
    echo "WARNING: pipewire-startup-recover.service was not enabled. Run: systemctl --user enable pipewire-startup-recover.service"

# --- Fan control (ThinkPad T14 Gen 4 only) ---
# The stock EC fan curve latches: once a load raises the fan it never walks it
# back down, so the machine sits at ~3500 RPM and 45 C long after the load is
# gone. thinkfan takes the fan instead and stops it entirely through the idle
# range. The curve in etc/thinkfan.yaml is written against this model's sensor
# names and its 50-53 C idle, so it is gated on the exact machine rather than
# applied to whatever hardware happens to run this script.
if [ "$(cat /sys/class/dmi/id/product_version 2>/dev/null)" = "ThinkPad T14 Gen 4" ]; then
    if [ ! -x /usr/sbin/thinkfan ]; then
        echo "Installing thinkfan..."
        sudo apt install -y thinkfan || \
            echo "WARNING: thinkfan install failed. Run manually: sudo apt install thinkfan"
    fi

    if [ -x /usr/sbin/thinkfan ]; then
        SYSTEM_FILES_CHANGED=0
        system_file "$DOTFILES_DIR/etc/thinkfan.yaml"                 /etc/thinkfan.yaml
        system_file "$DOTFILES_DIR/etc/default/thinkfan"              /etc/default/thinkfan
        system_file "$DOTFILES_DIR/etc/modprobe.d/thinkfan.conf"      /etc/modprobe.d/thinkfan.conf
        system_file "$DOTFILES_DIR/etc/modules-load.d/thinkfan.conf"  /etc/modules-load.d/thinkfan.conf
        system_file "$DOTFILES_DIR/etc/systemd/system/thinkfan.service.d/10-restart.conf" \
                    /etc/systemd/system/thinkfan.service.d/10-restart.conf
        system_file "$DOTFILES_DIR/etc/systemd/system/thinkfan-suspend-fan-off.service" \
                    /etc/systemd/system/thinkfan-suspend-fan-off.service

        # thinkpad_acpi refuses to hand the fan to userspace unless it was
        # loaded with fan_control=1, and it reads that only at load time. The
        # reload fails if something holds the module; a reboot covers that.
        if [ "$(cat /sys/module/thinkpad_acpi/parameters/fan_control 2>/dev/null)" != "Y" ]; then
            sudo modprobe -r thinkpad_acpi && sudo modprobe thinkpad_acpi || \
                echo "WARNING: could not reload thinkpad_acpi. Fan control starts after the next reboot."
        fi

        if [ "$SYSTEM_FILES_CHANGED" = 1 ]; then
            sudo systemctl daemon-reload
        fi
        sudo systemctl enable thinkfan.service >/dev/null 2>&1 || \
            echo "WARNING: could not enable thinkfan.service."
        sudo systemctl enable thinkfan-suspend-fan-off.service >/dev/null 2>&1 || \
            echo "WARNING: could not enable thinkfan-suspend-fan-off.service. Run: sudo systemctl enable thinkfan-suspend-fan-off.service"
        if [ "$SYSTEM_FILES_CHANGED" = 1 ] || ! systemctl is-active --quiet thinkfan.service; then
            sudo systemctl restart thinkfan.service || \
                echo "WARNING: thinkfan.service did not start. Check with: systemctl status thinkfan"
        fi
    fi
fi

# --- Fonts (MesloLGS NF for Powerlevel10k) ---
FONT_DIR="$HOME/.local/share/fonts"
for font in "$DOTFILES_DIR"/fonts/*.ttf; do
    [ -e "$font" ] || continue
    link "$font" "$FONT_DIR/$(basename "$font")"
done
# BlexMono (IBM Plex Mono) is the font of the terminal, bar and desktop, with the
# bar's icons. JetBrainsMono was that font before; it stays so that
# "dotfiles-version.sh switch" to an older look still finds it. The Debian
# packages of either have no icon glyphs. Too many files to track, so they come from the nerd-fonts
# release, checked against its SHA-256.txt.
# nerd_font FAMILY ARCHIVE — the archive name does not always match the family.
nerd_font() {
    local family="$1" archive="$2.tar.xz" nf_tmp
    local nf_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download"
    if fc-list | grep "$family" >/dev/null; then return 0; fi
    echo "Installing $family..."
    nf_tmp="$(mktemp -d)"
    if curl -fsSL -o "$nf_tmp/$archive" "$nf_url/$archive" &&
       curl -fsSL -o "$nf_tmp/SHA-256.txt" "$nf_url/SHA-256.txt" &&
       (cd "$nf_tmp" && grep " ${archive//./\\.}\$" SHA-256.txt | sha256sum -c --quiet -); then
        mkdir -p "$FONT_DIR"
        tar -xJf "$nf_tmp/$archive" -C "$FONT_DIR" --wildcards '*.ttf'
    else
        echo "WARNING: $family download or checksum failed. Get it by hand from $nf_url/$archive into $FONT_DIR"
    fi
    rm -rf "$nf_tmp"
}
nerd_font "JetBrainsMono Nerd Font" JetBrainsMono
nerd_font "BlexMono Nerd Font" IBMPlexMono
if ! dpkg -s fonts-inter >/dev/null 2>&1; then
    echo "Installing fonts-inter..."
    sudo apt install -y fonts-inter || \
        echo "WARNING: fonts-inter install failed. Run manually: sudo apt install fonts-inter"
fi
fc-cache -f "$FONT_DIR" >/dev/null

# --- Zsh + Oh My Zsh ---
if ! command -v zsh >/dev/null 2>&1; then
    echo "WARNING: zsh is not installed. Install it first: sudo apt install zsh"
fi

# --- fzf (fuzzy finder for Ctrl-R / Ctrl-T / Alt-C in zsh) ---
if ! command -v fzf >/dev/null 2>&1; then
    echo "Installing fzf..."
    sudo apt install -y fzf || echo "WARNING: fzf install failed. Run manually: sudo apt install fzf"
fi

if [ ! -d "$HOME/.oh-my-zsh" ]; then
    echo "Installing Oh My Zsh..."
    # Fetched first and fatal: going on after a failed download lets the clones
    # below create ~/.oh-my-zsh, and no rerun would ever install it again.
    omz_installer="$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" || {
        echo "ERROR: Oh My Zsh download failed. Check the network and rerun ./install.sh" >&2
        exit 1
    }
    RUNZSH=no KEEP_ZSHRC=yes sh -c "$omz_installer" "" --unattended
fi

ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"

# Powerlevel10k
[ -d "$ZSH_CUSTOM/themes/powerlevel10k" ] || \
    git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
        "$ZSH_CUSTOM/themes/powerlevel10k"

# Plugins
[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ] || \
    git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions \
        "$ZSH_CUSTOM/plugins/zsh-autosuggestions"

[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ] || \
    git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git \
        "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"

# Zsh configs
link "$DOTFILES_DIR/zsh/zshrc"    "$HOME/.zshrc"
link "$DOTFILES_DIR/zsh/p10k.zsh" "$HOME/.p10k.zsh"

# Default shell
ZSH_BIN="$(command -v zsh || true)"
if [ -n "$ZSH_BIN" ] && [ "$SHELL" != "$ZSH_BIN" ]; then
    echo "Switching default shell to zsh (may prompt for password)..."
    chsh -s "$ZSH_BIN" || echo "WARNING: chsh failed. Run it manually: chsh -s $ZSH_BIN"
fi

echo "Done! Restart i3 with Alt+Shift+r, or open a new terminal for zsh."
