# Dotfiles

i3wm rice on Debian Trixie (ThinkPad T14)

![clean](screenshots/clean.png)
![busy](screenshots/busy.png)

## Stack

- **WM:** i3
- **Bar:** Polybar
- **Compositor:** Picom (shadows, fading, square corners, no blur)
- **Terminal:** Kitty
- **Launcher:** Rofi
- **Shell:** Zsh + Oh My Zsh + Powerlevel10k + fzf
- **Fonts:** Inter for apps, IBM Plex Mono (`BlexMono Nerd Font`) for the terminal, bar, i3, Rofi,
  notifications and the lock screen
- **Emoji:** Noto Color Emoji via fontconfig fallback
- **Wallpaper:** Exploded line drawing of the ThinkPad T14 Gen 4 on black (`wallpapers/thinkpad-t14-gen4.png`)
- **Palette:** black and neutral greys, with the TrackPoint red (`#d92826`) used only for what is focused,
  selected or urgent. Terminal ANSI colours are muted so code stays readable.

## Polybar Modules

| Module | Description |
|--------|-------------|
| Network | Wi-Fi SSID via nmcli; left-click opens rofi network picker (`wifi-menu.sh`), right-click opens nm-connection-editor |
| Bluetooth | Status via bluetoothctl, click opens blueman-manager |
| CPU | Usage % |
| Temperature | Thermal zone with warning threshold |
| Fan | RPM from ThinkPad hwmon |
| Memory | RAM usage % |
| Battery | Charge %, state icon, time remaining |
| Volume | PulseAudio, click opens pavucontrol |
| Weather | wttr.in, city + temp + wind |

## Scripts

Distributed into `~/.local/bin/` by `install.sh`. Referenced from i3 and zshrc by that path.

| Script | Description |
|--------|-------------|
| `bat-lifetime.sh` | Battery status with dynamic Nerd Font icons |
| `bat-low-alert.sh` | Low battery notification |
| `bat-low-alert-keyboard.sh` | Bluetooth keyboard battery alert |
| `bat-low-alert-mouse.sh` | Bluetooth mouse battery alert |
| `fan-speed.sh` | ThinkPad fan RPM monitor |
| `get-my-weather.sh` | Weather via wttr.in |
| `hdmi-output.sh` | HDMI display auto-config + workspace migration |
| `connect-to-wifi.sh` | Interactive CLI wifi connect (alternative to polybar picker) |
| `vpn.sh` | Launch VPN client |
| `mount-external-hdd.sh` | Toggle LUKS-encrypted external drive (UUID from env) |
| `start-vms.sh` | Toggle libvirt VMs on one tabbed i3 workspace (names/workspace from env) |
| `apt-update.sh` | System update (`update` alias): apt, oh-my-zsh, npm globals, Claude Code, uv, rustup; reports firmware and pending reboot |
| `telega-update.sh` | Update Telegram Desktop |
| `ledger-install.sh` | Install/update Ledger Live Desktop AppImage into `~/.local/bin/` (sha512-verified against the official feed) |
| `qunleashed.sh` | Launch qUnleashed (Flipper Zero companion, in rofi as qUnleashed); first updates `~/.local/opt/qunleashed/` to the latest stable GitHub release (sha256-verified). `--update` updates only |
| `nvim-install.sh` | Install/update Neovim and the tree-sitter CLI from GitHub releases into `~/.local/` (sha256-verified); apt versions are too old for LazyVim |
| `py-venv.sh` | Create a Python venv in a given project dir |
| `kube-context.sh` / `kube-exec.sh` | Pick kube context / exec into a pod by prefix |
| `ssh-me.sh` | Pick from personal SSH-connection scripts (dir from env) |
| `ssh-proxy.sh` | Toggle SOCKS proxy over SSH (host/port from env) |
| `ssh-port-forward.sh` | Local port-forward `<user> <ip> <port>` |
| `back-me-up.sh` | Nightly config + encrypted-secrets backup |
| `ext-hhd-loca-bup.sh` | Full rsync snapshot of $HOME to external drive |
| `push-my-dir.sh` | Auto-commit + push a list of repos (from env) |
| `ssd-healthchecker.sh` | NVMe SMART watchdog with Telegram alerts |
| `pipewire-startup-recover.sh` | Restarts PipeWire after login only if startup left audio on `Dummy Output` |
| `dotfiles-version.sh` | Switch the rice between tagged versions and reload the desktop (see [Versions](#versions)) |

Plus `polybar/wifi-menu.sh` — rofi-based wifi picker launched from the polybar Network module.

## Dependencies

```bash
sudo apt install git curl zsh i3 polybar picom kitty rofi feh flameshot dunst \
    xss-lock i3lock autorandr blueman network-manager brightnessctl \
    pulseaudio-utils fonts-noto-color-emoji fonts-inter fzf
```

JetBrainsMono and BlexMono Nerd Font are not packages: `install.sh` fetches them from the nerd-fonts release.

## Install

```bash
git clone https://github.com/sasha-sup/dotfiles.git ~/Code/private/dotfiles
cd ~/Code/private/dotfiles
./install.sh
```

`install.sh` symlinks configs into `~/.config/...`, scripts into `~/.local/bin/`, user services into `~/.config/systemd/user/`, fontconfig emoji fallback into `~/.config/fontconfig/conf.d/`, fonts into `~/.local/share/fonts/`, desktop entries into `~/.local/share/applications/` with icons into `~/.local/share/icons/hicolor/`, and sets up Oh My Zsh + Powerlevel10k. Zed comes from its official installer into `~/.local/zed.app` and updates itself afterwards. On a T14 Gen 4 it also copies `etc/` into `/etc` with `sudo` to set up fan control — see below.

### Symlinks, not copies

Every tracked file is symlinked into place, so the live config and the repo are always the same file — editing either one edits both, and `git status` shows every local change. Four deliberate exceptions:

- `applications/*.desktop` is generated with `sed`, because `Exec=` needs an absolute path that cannot be hardcoded in the repo.
- Files holding personal data are never tracked and never symlinked: `~/.config/dotfiles.env` and `~/.zshrc.local` are seeded once from a template and then left alone.
- `scripts/dotfiles-version.sh` is copied, with `@DOTFILES_DIR@` expanded to the repo path. It has to survive `switch` onto a version older than itself, where a symlink would dangle and leave no way to run `back`. Because it is a copy, rerun `./install.sh` after editing it.
- `etc/` is copied into `/etc` with `sudo`, because root should not follow a symlink into a tree the user can rewrite, and `/etc` must keep working if this repo is moved or unmounted. These are copies too, so rerun `./install.sh` after editing them.

Firefox and Thunderbird get their theme only in a profile that already exists, so on a fresh system
open each once, close it, and rerun `./install.sh`. Two apps cannot be themed from a file on disk:
load `chrome-theme/` in Chrome via `chrome://extensions` → Developer mode → Load unpacked, and open
`telegram/cyberdeck.tdesktop-theme` from any Telegram chat and press Apply (it is the palette plus the
blurred wallpaper; rerun `telegram/build-theme.sh` after editing the palette). Log out and back in
once so `~/.xprofile` sets the Qt theme for Dolphin.

If a real file already exists where a symlink should go, `install.sh` moves it to `<file>.bak-<timestamp>` instead of deleting it, then links. Rerunning the script is safe and idempotent.

The PipeWire startup recovery user service is enabled by `install.sh`; if user systemd is unavailable during install, rerun `systemctl --user enable pipewire-startup-recover.service` after login.

### Fan control

On a ThinkPad T14 Gen 4 — and only there, the check is on `product_version` — `install.sh` also installs thinkfan and takes the fan away from the embedded controller. The stock EC curve latches: once a load raises the fan it never lowers it again, so the machine idles at ~3500 RPM and 45 C long after the load is gone. Cycling the platform profile (`powerprofilesctl set power-saver`, wait, set it back) is what forces the EC to re-evaluate, and that is the workaround if thinkfan is not running.

The curve in `etc/thinkfan.yaml` reads the CPU package, the NVMe composite and one chassis sensor, idles at level 1 (~2360 RPM), and ends in `level disengaged` so a runaway temperature always gets maximum airflow.

Measured, all three on the same `stress --cpu 12` from a settled idle:

|               | idle    | idle fan  | turbo peak | sustained | load fan  |
|---------------|---------|-----------|------------|-----------|-----------|
| EC auto       | 47-50 C | 3460 RPM  | 82 C       | 62-63 C   | 3460 RPM  |
| fan-off curve | 58-62 C | 0 RPM     | 94-98 C    | 69-73 C   | ~2655 RPM |
| this curve    | 53-57 C | ~2360 RPM | 90 C       | 66-69 C   | ~2657 RPM |

The EC wins on every temperature, and buys that with 3460 RPM around the clock — at 47 C idle as readily as under load, before during and after. This curve gives up 8 C of burst headroom and 6 C of idle to run 1100 RPM slower when nothing is happening.

The middle row is a revision that let the fan stop entirely. It is in the table because it is the reason the floor is level 1 and not level 0: with no air moving the heatsink stays saturated, so idle settles ~10 C higher and every burst starts from that hotter baseline. Silence at idle costs 8 C of burst headroom, not the 2 C an early measurement suggested.

`etc/modules-load.d/thinkfan.conf` is not decoration. Nothing was loading `thinkpad_acpi` deterministically — udev autoloads it from ACPI enumeration at about 4.3 s, while `thinkfan.service` starts after `basic.target` at about 1.9 s. On a cold boot the daemon died with `ERROR: /proc/acpi/ibm/thermal: No such file or directory` and the fan quietly stayed on the EC curve for the whole session. Listing the module makes `systemd-modules-load.service` load it in early sysinit, which gives the unit's existing `After=systemd-modules-load.service` something real to order against. The drop-in in `etc/systemd/system/thinkfan.service.d/` adds `Restart=on-failure`, which the packaged unit does not set; a killed daemon now comes back in about 9 s instead of leaving the fan on the EC curve until someone notices.

The fan also has to stop during suspend, and thinkfan does not do that on its own. This machine only offers `s2idle`, where the EC stays powered and keeps the last manual level, so the fan ran at level 1 through the whole suspend, in a backpack too. `thinkfan-suspend-fan-off.service` runs before `sleep.target`: it freezes thinkfan, writes `level 0` and then `level auto`. `auto` alone is not reliable: in one of two runs the latching EC curve held ~2370 RPM for two minutes at 33 C, while `level 0` first left the fan at 0 RPM in three of three. From the stopped state the EC still restarts the fan when it heats up (measured: at 62 C under full load), so a laptop that fails to sleep in a bag is still cooled. After resume the unit continues thinkfan and sends it `USR2`, which is what makes it take the fan back.

Three things about this setup are easy to get wrong and all of them fail quietly:

- **`-b-5` in `etc/default/thinkfan` is load-bearing.** The package sensor spikes +9 to +11 C in a single second on background turbo, and thinkfan's default positive bias amplifies those into fan commands — 16 level changes in five idle minutes, including jumps to level 5 and 7 while the CPU was really at 58-62 C. With the negative bias, zero. Do not drop it while tuning thresholds. Note the attached syntax, `-b-5`: `getopt` rejects the spaced form.
- **`tpacpi` sensor indices are 0-based, `hwmon` indices are 1-based.** A wrong `tpacpi` index reads `-128`, which is below every limit, so the sensor never votes and nothing complains.

After editing sensors, stop the service and run `thinkfan -c /etc/thinkfan.yaml -n`, then check that every number on its `Temperatures(bias):` line is plausible.

If thinkfan dies, the `thinkpad_acpi` watchdog hands the fan back to the EC — measured at about 125 s, which is thinkfan's hardcoded 120 s timeout plus a poll. That timeout is not configurable. Underneath it sit the CPU's own protections, which do not involve the fan at all: TM1 throttling and thermal shutdown at Tjmax 100 C.

Verify a change to the curve under real load rather than by reading it:

```bash
sudo systemctl restart thinkfan
stress --cpu "$(nproc)" --timeout 90 &
watch -n2 'sensors coretemp-isa-0000 | grep Package; cat /proc/acpi/ibm/fan | sed -n 2,3p'
```

## Versions

Each look is a git tag, described in [CHANGELOG.md](CHANGELOG.md). Because every tracked file is
symlinked, checking out a tag rewrites the live config in place — nothing is reinstalled, only the
running programs are reloaded. `dotfiles-version.sh` does both:

```bash
dotfiles-version.sh list                 # every version, * marks the checked-out one
dotfiles-version.sh switch v1.0.0        # roll the whole rice back and reload the desktop
dotfiles-version.sh back                 # return to master
dotfiles-version.sh release v2.1.0 "..." # write the changelog section and tag this commit
```

`switch` leaves the repo in detached HEAD, so it refuses to run while anything is uncommitted —
commit or `git stash` first, and use `back` when you are done looking.

`release` collects the commit subjects since the previous tag into a new `CHANGELOG.md` section,
commits it, and creates the annotated tag. Push it afterwards:

```bash
git push origin master && git push origin v2.1.0
```

Numbering: bump the major for a new look (different wallpaper, palette or bar layout), the minor for
added config or scripts, the patch for fixes.

## Personal values (`~/.config/dotfiles.env`)

Anything host-, hardware-, or identity-specific (VPS host/port, LUKS UUID, VM names, GPG email, private repo paths, device names for the SSD watchdog, Telegram notify env file) lives in `~/.config/dotfiles.env`. That file is `chmod 600`, **not** tracked by git, and included in the GPG-encrypted backup produced by `back-me-up.sh`.

Scripts load it via:

```bash
. "${DOTFILES_ENV:-$HOME/.config/dotfiles.env}" 2>/dev/null || true
```

and require vars with `:?` so missing values fail loudly:

```bash
SSH_HOST="${SSH_PROXY_HOST:?SSH_PROXY_HOST not set (see ~/.config/dotfiles.env)}"
```

`install.sh` seeds `~/.config/dotfiles.env` from `scripts/dotfiles.env.example` on first run and never overwrites it afterwards — uncomment only the blocks you need.

## Machine-local shell config (`~/.zshrc.local`)

`zsh/zshrc` is shared across machines, so anything personal — internal IPs, host aliases, per-machine paths — goes into `~/.zshrc.local`, which is sourced at the end of `zshrc` and is neither tracked nor symlinked. `install.sh` creates an empty one if it is missing.

## Extending

### Adding a new script

1. Drop the file in `scripts/`, `chmod +x`.
2. Run `./install.sh` to symlink it into `~/.local/bin/`.
3. (Optional) add an `exec_always $HOME/.local/bin/<name>.sh` line to `i3/config`, or an alias to `zsh/zshrc` using `$SCRIPTS_BASE`.
4. If it needs personal data:
   - Source the env as shown above.
   - Add a commented template block to `scripts/dotfiles.env.example`.
   - Set the real value in `~/.config/dotfiles.env`.

### Adding an AppImage app to the rofi launcher

`Alt+D` runs `rofi -show drun`, which only lists `.desktop` entries — an executable in `PATH` is not enough.

1. Extract the bundled entry and icons from the AppImage:
   ```bash
   ./TheApp.AppImage --appimage-extract '*.desktop'
   ./TheApp.AppImage --appimage-extract 'usr/share/icons/*'
   ```
2. Put the entry in `applications/<name>.desktop.in`, with `Exec=@HOME@/.local/bin/<name> ... %U`.
   Never hardcode `/home/<user>` — `install.sh` expands `@HOME@`.
3. Copy the PNGs to `icons/hicolor/<size>/apps/`.
4. Add the `link` loop and, if the binary should be auto-installed, an installer call to the
   "Desktop entries + icons" section of `install.sh`.

Install the AppImage into `~/.local/bin/`, **not** `/usr/local/bin/`. Electron's built-in updater
replaces the AppImage in place, which needs write access to the containing directory; a root-owned
directory makes every self-update fail with `EACCES: permission denied, unlink`.

### Adding a file/directory to backup

Edit `scripts/back-me-up.sh`:

- **Plaintext** (rotated 3 days) → add to the `CONFIG_FILES` associative array:
  ```bash
  ["/path/to/thing"]="thing_name"
  ```
- **GPG-encrypted** (rotated 14 days, to `aleksandrsuprun862@gmail.com`) → add an `encrypt_dir` call:
  ```bash
  encrypt_dir "$HOME/path/to/secret" "short_name"
  ```

Cron runs the backup daily at 11:12. After it finishes, `push-my-dir.sh` pushes the repos listed in `PUSH_TARGET_DIRS` (env), so the encrypted bundle lands on private GitHub.

## Repo hygiene

- `~/.config/dotfiles.env` — private, never commit.
- `~/.zshrc.local` — private, never commit.
- `scripts/dotfiles.env.example` — public template, safe to commit.
- Do not hardcode: IPs, hostnames, usernames, emails, UUIDs, VM names, port numbers for personal servers, private repo paths. Put them in the env file.

## Structure

```
dotfiles/
├── i3/config
├── polybar/
│   ├── config.ini
│   ├── launch.sh
│   └── wifi-menu.sh        # rofi wifi picker (polybar click-left)
├── picom/picom.conf
├── kitty/kitty.conf
├── zsh/
│   ├── zshrc
│   └── p10k.zsh
├── fontconfig/
│   └── conf.d/
│       └── 01-prefer-color-emoji.conf
├── scripts/
│   ├── dotfiles.env.example  # template for ~/.config/dotfiles.env
│   ├── *.sh                  # symlinked into ~/.local/bin/
├── applications/
│   └── *.desktop.in         # @HOME@ expanded into ~/.local/share/applications/
├── icons/hicolor/           # app icons, symlinked into ~/.local/share/icons/hicolor/
├── fonts/                   # Powerlevel10k MesloLGS, symlinked into ~/.local/share/fonts/
├── etc/                     # copied into /etc with sudo, T14 Gen 4 only
│   ├── thinkfan.yaml        # fan curve
│   ├── default/thinkfan     # -s and -b; the bias is part of the curve
│   ├── modprobe.d/          # fan_control=1
│   ├── modules-load.d/      # load thinkpad_acpi before thinkfan starts
│   └── systemd/system/
│       ├── thinkfan.service.d/                 # Restart=on-failure
│       └── thinkfan-suspend-fan-off.service    # fan off while suspended
├── gtk/                     # GTK3/GTK4 colour overrides (Nautilus and other GTK apps)
├── firefox/                 # userChrome.css + user.js, linked into the default profile
├── chrome-theme/            # Chrome theme; load once via chrome://extensions > Load unpacked
├── vscode-theme/            # "Cyberdeck" VS Code theme, linked into ~/.vscode/extensions/
├── zed/themes/              # "Cyberdeck" Zed theme, linked into ~/.config/zed/themes/
├── nvim/                    # LazyVim starter, Cyberdeck colorscheme; linked to ~/.config/nvim
├── dunst/dunstrc            # notifications
├── thunderbird/             # userChrome.css + user.js, linked into the default profile
├── telegram/                # palette + wallpaper theme; send to Saved Messages, open it, Apply
├── kde/                     # KDE colour scheme for Dolphin (needs plasma-integration)
├── x11/xprofile             # session env (QT_QPA_PLATFORMTHEME=kde), linked to ~/.xprofile
├── xdg-desktop-portal/      # pins the GTK portal backend for the i3 session
├── wallpapers/
├── screenshots/
│   └── take-rice-screenshot.sh  # regenerates clean.png and busy.png
├── install.sh
├── CHANGELOG.md             # one section per tagged version
├── AGENTS.md                # working notes for coding agents
└── README.md
```
