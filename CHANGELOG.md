# Changelog

Versions are git tags. `dotfiles-version.sh switch <tag>` checks one out and reloads
the desktop; `dotfiles-version.sh back` returns to `master`.

## v6.1.0 — 2026-12-24

_Faster terminal start and bar panel, lighter logo script_

- perf(zsh): load nvm on first use
- perf(polybar): query the panel tools in parallel
- perf(polybar): stop starting sleep from the logo script

## v6.0.1 — 2026-12-23

_Flat tab strip with centered titles_

- fix(screenshots): wait for the windows and show the bar panel
- chore(screenshots): retake for the v6.0.0 look
- fix(i3,picom): stop rounding the tab strip and center its titles

## v6.0.0 — 2026-12-23

_Floating pills, a slide-out panel behind the Debian logo, borderless rounded windows, matching notifications_

- fix(flameshot): use minutes instead of month in screenshot names
- feat(polybar): floating pills and a slide-out panel for the indicators
- fix(lock): close the bar panel before locking
- fix(wifi): send notifications with dunstify
- style(i3,picom): replace window borders with rounded corners and a dim
- style(dunst): match notifications to the bar panel

## v5.1.5 — 2026-12-20

_hardened Telegram and qUnleashed update steps_

- fix(scripts): harden the Telegram and qUnleashed update steps

## v5.1.4 — 2026-12-20

_update alias also refreshes Telegram and qUnleashed; qUnleashed 0.19 package format_

- fix(scripts): install qUnleashed from the .pkg.tar.zst release
- feat(scripts): update Telegram and qUnleashed from the update alias

## v5.1.3 — 2026-12-14

_Telegram updater skips releases published without files_

- fix(scripts): skip Telegram releases without files

## v5.1.2 — 2026-12-14

_Fixes from a full audit: lock fallback, backup pushes, battery alerts; weather and i3status removed_

- fix(lock): fall back when i3lock-color cannot start
- fix(scripts): report failed backups and push from cron
- fix(scripts): find keyboard and mouse batteries by device
- chore(i3): drop i3status and the weather poller
- fix(scripts): keep Telegram when an update fails
- fix(wifi): keep saved networks and literal passwords
- fix(scripts): repair small helper bugs
- fix(install): stop when the Oh My Zsh download fails
- refactor(kitty): use ~ in the wallpaper path
- refactor(zsh): move private aliases to zshrc.local
- feat(zsh): set the ponytail role matcher
- docs(readme): match the scripts and drop personal data

## v5.1.1 — 2026-12-13

_The theme is now called Dotfiles Dark in every app_

- refactor(theme): rename Cyberdeck to Dotfiles Dark

## v5.1.0 — 2026-12-13

_Zed with the Cyberdeck theme replaces VS Code and LazyVim_

- fix(scripts): update oh-my-codex through omx update again
- feat(zed): install Zed with the Cyberdeck theme
- chore(nvim): drop LazyVim and Neovim
- chore(vscode): drop the VS Code theme and backup rules

## v5.0.2 — 2026-12-12

_Inter for apps, IBM Plex Mono for the terminal and desktop, red Debian logo_

- feat(telegram): ship a full theme with the desktop wallpaper
- docs(readme): point Telegram setup at the theme file
- feat(scripts): launch qUnleashed from rofi and keep it on the latest stable release
- feat(i3): start the laptop panel on workspace 10 when docked
- style(polybar): show the Debian logo in its brand red
- feat(theme): use Inter for apps and IBM Plex Mono everywhere else

## v5.0.1 — 2026-12-08

_Colour-coded bar icons, prompt and battery; see-through bar again_

- feat(polybar): give each module icon its own hue
- feat(scripts): colour the battery icon by charge level
- feat(zsh): colour the prompt segments
- style(polybar): make the bar 70% opaque again

## v5.0.0 — 2026-12-07

_ThinkPad T14 Gen 4 line-art wallpaper, black and grey palette with one TrackPoint red_

- fix(etc): stop the fan while suspended
- feat(theme): retint the desktop to a ThinkPad palette
- feat(theme): carry the ThinkPad palette into GTK, Qt, browsers and apps
- chore(screenshots): regenerate for the ThinkPad theme

## v4.2.2 — 2026-11-30

_Home backup keeps project files and the /etc copy_

- fix(scripts): stop the home backup dropping source and wiping itself

## v4.2.1 — 2026-11-23

_Thunderbird replies keep the signature under the reply_

- fix(thunderbird): put the signature above the quote in replies

## v4.2.0 — 2026-11-16

_LazyVim with the Cyberdeck colorscheme and inline images; Neovim from GitHub releases_

- feat(nvim): add LazyVim starter with Cyberdeck colorscheme
- feat(scripts): install Neovim and tree-sitter from GitHub releases
- feat(nvim): render images inline with snacks.image
- fix(scripts): leave oh-my-claudecode to omc update

## v4.1.10 — 2026-11-07

_Shell history stays out of the daily backup_

- fix(scripts): stop backing up zsh history

## v4.1.9 — 2026-11-04

_Audio recovers from a busy card at boot, apt-update installs new kernels_

- fix(scripts): install new kernel packages in apt-update
- style(scripts): quiet the oh-my-zsh upgrade output
- fix(scripts): recover audio when startup leaves no default sink

## v4.1.8 — 2026-11-03

_Debian logo replaces the kanji mark on the bar_

- style(polybar): swap the kanji mark for the Debian logo

## v4.1.7 — 2026-10-27

_Touchpad off while docked, no stray workspace 11 on HDMI replug_

- feat(scripts): turn the touchpad off while the external monitor is in
- fix(i3): stop a replugged monitor from getting workspace 11

## v4.1.6 — 2026-10-26

_Skip oh-my-codex in updates, shutdown accepts arguments_

- fix(scripts): stop updating oh-my-codex in apt-update
- fix(zsh): let shutdown take arguments

## v4.1.5 — 2026-10-26

_Lock screen text sits on its plate on the external monitor too_

- fix(lock): keep the lock text on its plate on the external monitor

## v4.1.4 — 2026-10-26

_Notifications appear on the external monitor when one is connected_

- feat(dunst): show notifications on the external monitor

## v4.1.3 — 2026-10-26

_Laptop panel sits to the right of the external monitor_

- fix(display): put the laptop panel to the right of the external monitor

## v4.1.2 — 2026-10-20

_Every window gets a border, so the focused one is always visible_

- fix(i3): force a border on windows that ask for none

## v4.1.1 — 2026-10-18

_Fresh installs get the Nerd Font and full dependency list; screenshots of the current look_

- fix(install): fetch JetBrainsMono Nerd Font and list every dependency
- fix(screenshots): keep the local IP out of the fastfetch shot
- chore(screenshots): retake on the Cyberpunk HUD rice

## v4.1.0 — 2026-10-18

_One-command system update script behind the update alias_

- feat(scripts): add apt-update.sh for a one-command system update
- feat(zsh): point the update alias at apt-update.sh

## v4.0.0 — 2026-10-18

_Cyberpunk 2077 HUD palette across the desktop and apps, koi lanterns wallpaper_

- fix(scripts): install the actual latest Telegram release
- feat(theme): retint the desktop to the Cyberpunk 2077 HUD palette
- feat(theme): carry the palette into GTK, Qt, browsers and apps

## v3.0.1 — 2026-09-27

_translucent bar and matching terminal colour_

- style(polybar): let more of the wallpaper through the bar
- style(kitty): tint the terminal with the bar background colour

## v3.0.0 — 2026-09-27

_neon Hong Kong street at night_

- fix(polybar): stop duplicate bars after an i3 restart
- feat(wallpapers): switch desktop, lock screen and kitty to neon street shot

## v2.4.1 — 2026-09-20

_fingerprint unlock on the lock screen_

- fix(lock): let the fingerprint reader actually run

## v2.4.0 — 2026-09-18

_window borders you can actually see_

- feat(i3): make window borders visible
- feat(scripts): open Telegram on workspace 9 after an update

## v2.3.0 — 2026-09-10

_a real lock screen: clock, date and the active keyboard layout_

- docs(changelog): describe what v2.1.1 actually changed
- fix(scripts): reject the placeholder release description
- docs(agents): mark the release description as a placeholder
- perf(picom): composite on the iGPU instead of the X server
- feat(etc): install thinkfan from the repo on the T14 Gen 4
- fix(etc): read the chassis sensor thinkfan was silently missing
- fix(etc): stop the fan from stopping, and damp the sensor spikes
- fix(etc): make thinkfan actually survive a boot
- perf(picom): dial the bar blur back to a readable radius
- feat(display): make the laptop panel the primary output
- fix(i3): put suspend back on Fn+F7
- feat(lock): themed lock screen on i3lock-color
- feat(zsh): add gov and kaz work directory aliases

## v2.2.0 — 2026-09-07

_external monitor primary, laptop panel stacked below it_

- fix(display): stop polybar from holding the layout lock
- feat(display): put the laptop panel below the external monitor
- fix(polybar): keep the systray on the primary monitor

## v2.1.1 — 2026-09-07

_the lock screen behaves again: suspend locks, the bar comes back_

- fix(i3): lock the screen on suspend again
- fix(i3): keep the left Win layout toggle after a keyboard hotplug
- fix(i3): move suspend off the left Win key
- fix(polybar): bring the bar back after the lock screen

## v2.1.0 — 2026-09-06

_external monitor is the only output_

- docs(agents): add working notes for coding agents
- feat(i3): switch keyboard layout with left Win key
- fix(display): make the external monitor the only active output
- fix(display): stop re-applying a layout that is already correct

## v2.0.0 — 2026-09-01

_Neon purple rice: new wallpaper, translucent bar, uniform gaps_

- feat(theme): retint kitty, rofi, polybar and i3 to the purple palette
- fix(kitty): lift color0 and color8 so dim text stays visible
- feat(i3): switch desktop and lock images to the neon shot
- feat(polybar): make the bar translucent and blur only behind it
- feat(kitty): show the desktop picture behind the terminal
- style(kitty): raise the background tint so the picture sits further back
- style(kitty): dim the background picture further
- feat(wallpapers): ship the neon pictures with the repo
- style(i3,polybar): use a uniform 10px gap around every window
- fix(screenshots): detect the monitor and capture without a notification
- chore(screenshots): retake the desktop shots on the neon rice
- feat(scripts): version the rice with git tags
- fix(scripts): install dotfiles-version.sh as a copy, not a symlink
- docs(readme): note that dotfiles-version.sh is copied, not symlinked

## v1.0.0 — 2026-08-19

_Win XP / synthwave rice_

Everything up to the purple retint, summarised rather than listed commit by commit:

- i3 + polybar + picom + rofi + kitty rice on Debian Trixie, Win XP / Linux mashup wallpaper.
- Zsh with Oh My Zsh, Powerlevel10k, fzf key bindings and MesloLGS NF fonts.
- Polybar modules: network, bluetooth, CPU, temperature, fan, memory, battery with time
  remaining, volume, weather. Rofi wifi picker on left-click.
- Personal scripts moved into the repo and installed to `~/.local/bin/`, with hosts, UUIDs
  and device names externalised to `~/.config/dotfiles.env`.
- Backups: 3-day plaintext rotation, GPG-encrypted secrets, NVMe SMART watchdog.
- libvirt VM toggle on its own tabbed workspace; Ledger Live desktop entry and installer.
- `install.sh` switched from copying to symlinking every tracked file.
