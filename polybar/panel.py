#!/usr/bin/python3
"""Slide-out panel behind the Debian logo in polybar: every indicator in one place.

Run it to open the panel, run it again to close it. System python on purpose:
python3-gi is an apt package and a venv would not see it.
"""
import itertools
import math
import re
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

import gi

gi.require_version("Gdk", "3.0")
gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk  # noqa: E402

WIDTH = 400
MARGIN = 12  # from the screen edge, same as the bar pills
BAR = 42  # bottom edge of the pills: bar offset 8 + height 34
TOP = BAR + 8
REFRESH = 60  # seconds; opening the panel always reads everything anew
PANEL_KEYS = {"Tab", "ISO_Left_Tab", "Shift_L", "Shift_R", "Return", "KP_Enter", "space",
              "Left", "Right", "Up", "Down", "Home", "End", "Page_Up", "Page_Down"}
FAN_MAX = 5000  # shortcut: ring scale for the T14 fan, change for other hardware
RED = "#ff5c59"
GREEN, AMBER, PURPLE, CYAN, BLUE = "#a0d488", "#dec07a", "#bc97b6", "#8fc0bc", "#8faacb"

CSS = """
* { font-family: "BlexMono Nerd Font"; font-size: 14px; color: #e6e6e6; }
window { background: transparent; }
#card { background: #0f0f0f; border: 1px solid #2a2a2a; border-radius: 20px; padding: 16px; }
.icon { font-family: "BlexMono Nerd Font Propo"; font-size: 21px; }
.dim { color: #9a9a9a; font-size: 12px; }
button { background: #1c1c1c; border: 1px solid transparent; border-radius: 14px;
         padding: 10px 12px; box-shadow: none; text-shadow: none; }
button:hover { background: #2a2a2a; }
button:focus { border-color: #5a5a5a; }
button.flat { background: transparent; padding: 0; }
scale { padding: 6px 0; }
scale trough, progressbar trough { min-height: 10px; background: #2a2a2a; border: none;
                                   border-radius: 5px; }
scale highlight, progressbar progress { min-height: 10px; border: none; border-radius: 5px; }
scale slider { min-width: 10px; min-height: 10px; margin: 0; background: #e6e6e6;
               border: none; border-radius: 5px; box-shadow: none; }
.green highlight, .green progress { background: #a0d488; }
.amber highlight { background: #dec07a; }
.red progress { background: #ff5c59; }
"""


def run(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=2).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def run_all(*cmds):
    """Stdout of every command, in the order given. They run at the same time."""
    out = [""] * len(cmds)

    def work(i):
        out[i] = run(*cmds[i])

    # Daemon threads, not ThreadPoolExecutor: Python joins a pool at exit, so a hung
    # bluetoothctl would hold a closing panel for 2 s and lock.sh waits only 1 s
    threads = [threading.Thread(target=work, args=(i,), daemon=True) for i in range(len(cmds))]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    return out


def read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ""


def cpu_times():
    fields = [int(x) for x in read("/proc/stat").splitlines()[0].split()[1:9]]
    return sum(fields), fields[3] + fields[4]


def parse_ssid(out):
    """SSID of the active network in `nmcli -t -f active,ssid`, or None."""
    for line in out.splitlines():
        if line.startswith("yes:"):
            return re.sub(r"\\(.)", r"\1", line[4:])
    return None


def parse_volume(out):
    """`wpctl get-volume` output -> (percent, muted), or None without a sink."""
    m = re.search(r"Volume: ([\d.]+)", out)
    return (round(float(m[1]) * 100), "MUTED" in out) if m else None


def time_left(energy, power):
    """H:MM until empty from sysfs µWh and µW, or "" when it is unknown."""
    if not (energy.isdigit() and power.isdigit() and int(power)):
        return ""
    minutes = int(energy) * 60 // int(power)
    return f"{minutes // 60}:{minutes % 60:02d}"


def collect(prev_cpu):
    total, idle = cpu_times()
    span = total - prev_cpu[0]
    mem = dict(re.findall(r"(\w+):\s+(\d+)", read("/proc/meminfo")))
    bright, bt_show, wifi, bt_dev, volume = run_all(
        ("brightnessctl", "-m"),
        ("bluetoothctl", "show"),
        ("nmcli", "-t", "-f", "active,ssid", "dev", "wifi", "list", "--rescan", "no"),
        # Asked for even with Bluetooth off: waiting for `show` first would put the
        # two slowest commands back in a row
        ("bluetoothctl", "devices", "Connected"),
        ("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"))
    bright = bright.split(",")
    fan = "".join(read(p) for p in Path("/sys/devices/platform/thinkpad_hwmon").glob("hwmon/*/fan1_input"))
    bt = "Powered: yes" in bt_show
    bat = Path("/sys/class/power_supply/BAT0")
    data = {
        "wifi": parse_ssid(wifi),
        "bt": bt,
        "bt_dev": [line.split(" ", 2)[2] for line in bt_dev.splitlines()
                   if line.startswith("Device ") and line.count(" ") >= 2] if bt else [],
        "volume": parse_volume(volume),
        "bright": int(bright[3].rstrip("%")) if len(bright) > 3 else None,
        "cpu": round(100 * (1 - (idle - prev_cpu[1]) / span)) if span else 0,
        "ram": round(100 * (1 - int(mem["MemAvailable"]) / int(mem["MemTotal"]))),
        "temp": int(read("/sys/class/thermal/thermal_zone0/temp") or 0) // 1000,
        "fan": int(fan) if fan.isdigit() else None,
        "bat": int(read(bat / "capacity") or 0),
        "bat_state": read(bat / "status"),
        "bat_left": time_left(read(bat / "energy_now"), read(bat / "power_now")),
    }
    return data, (total, idle)


def label(text="", *classes, **props):
    w = Gtk.Label(label=text, **props)
    for c in classes:
        w.get_style_context().add_class(c)
    return w


def paint(w, icon, color):
    w.set_markup(f'<span foreground="{color}">{icon}</span>')


class Tile(Gtk.Button):
    def __init__(self, title):
        super().__init__(hexpand=True)
        self.icon = label("", "icon")
        self.state = label("…", "dim", xalign=0, ellipsize=3, max_width_chars=1, hexpand=True)
        text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        text.add(label(title, xalign=0))
        text.add(self.state)
        box = Gtk.Box(spacing=12)
        box.add(self.icon)
        box.pack_start(text, True, True, 0)
        self.add(box)

    def update(self, icon, color, state):
        paint(self.icon, icon, color)
        self.state.set_text(state)


class Ring(Gtk.Box):
    def __init__(self, icon, name, color):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.color, self.icon, self.part, self.hot = color, icon, 0.0, False
        self.area = Gtk.DrawingArea(width_request=84, height_request=84)
        self.area.connect("draw", self.draw_ring)
        self.glyph = label("", "icon")
        paint(self.glyph, icon, color)
        self.value = label("–")
        inner = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER)
        inner.add(self.glyph)
        inner.add(self.value)
        overlay = Gtk.Overlay()
        overlay.add(self.area)
        overlay.add_overlay(inner)
        self.add(overlay)
        self.add(label(name, "dim"))

    def update(self, text, part, hot=False):
        self.value.set_text(text)
        self.part, self.hot = min(max(part, 0), 1), hot
        paint(self.glyph, self.icon, RED if hot else self.color)
        self.area.queue_draw()

    def draw_ring(self, _area, cr):
        cr.set_line_width(6)
        cr.set_line_cap(1)  # round
        for color, part in (("#2a2a2a", 1), (RED if self.hot else self.color, self.part)):
            if part:
                rgba = Gdk.RGBA()
                rgba.parse(color)
                Gdk.cairo_set_source_rgba(cr, rgba)
                cr.arc(42, 42, 36, -math.pi / 2, -math.pi / 2 + 2 * math.pi * part)
                cr.stroke()


class Slider(Gtk.Box):
    """Icon, scale and percentage. `apply` gets the value the user picked."""

    def __init__(self, name, css, apply, low=0):
        super().__init__(spacing=12)
        self.apply, self.pending, self.touched = apply, 0, 0.0
        self.icon = label("", "icon", width_request=24)
        self.button = Gtk.Button()
        self.button.add(self.icon)
        self.button.get_style_context().add_class("flat")
        self.scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, low, 100, 5)
        self.scale.set_draw_value(False)
        self.scale.get_style_context().add_class(css)
        self.scale.get_accessible().set_name(name)
        self.handler = self.scale.connect("value-changed", self.changed)
        self.text = label("–", width_chars=5, xalign=1)
        self.pack_start(self.button, False, False, 0)
        self.pack_start(self.scale, True, True, 0)
        self.pack_start(self.text, False, False, 0)

    def changed(self, scale):
        self.touched = time.monotonic()
        self.text.set_text(f"{scale.get_value():.0f}%")
        # One command per 50 ms at most, or a drag floods wpctl with processes
        if not self.pending:
            self.pending = GLib.timeout_add(50, self.flush)

    def flush(self):
        if self.pending:
            GLib.source_remove(self.pending)
            self.pending = 0
            self.apply(round(self.scale.get_value()))
        return False

    def update(self, percent):
        # A poll that started before the drag would throw the knob back
        if time.monotonic() - self.touched < 3:
            return
        self.set_sensitive(percent is not None)
        if percent is not None:
            with self.scale.handler_block(self.handler):
                self.scale.set_value(percent)
            self.text.set_text(f"{percent}%")


class Panel(Gtk.Window):
    def __init__(self, app):
        # POPUP keeps i3 out of it: no tiling, no border, no focus change
        super().__init__(type=Gtk.WindowType.POPUP, application=app, title="Panel")
        self.closing = self.grabbed = False
        self.seat = Gdk.Display.get_default().get_default_seat()
        self.set_visual(self.get_screen().get_rgba_visual() or self.get_visual())
        self.set_app_paintable(True)

        self.wifi, self.bt = Tile("Wi-Fi"), Tile("Bluetooth")
        self.wifi.connect("clicked", self.launch, str(Path(__file__).with_name("wifi-menu.sh")))
        self.wifi.connect("button-press-event", self.wifi_right_click)
        self.bt.connect("clicked", self.launch, "blueman-manager")
        tiles = Gtk.Box(spacing=10, homogeneous=True)
        tiles.add(self.wifi)
        tiles.add(self.bt)

        self.volume = Slider("Volume", "green", self.set_volume)
        self.volume.button.set_tooltip_text("Mute")
        self.volume.button.connect("clicked", self.toggle_mute)
        # From 1: at 0 the backlight is off and the panel cannot be seen
        self.bright = Slider("Brightness", "amber", lambda v: run("brightnessctl", "-q", "set", f"{v}%"), 1)
        self.bright.button.set_can_focus(False)
        paint(self.volume.icon, "󰕾", GREEN)
        paint(self.bright.icon, "󰃠", AMBER)

        self.cpu, self.ram = Ring("󰻠", "CPU", AMBER), Ring("󰍛", "RAM", PURPLE)
        self.temp, self.fan = Ring("󰔏", "TEMP", CYAN), Ring("󰈐", "RPM", BLUE)
        rings = Gtk.Box(homogeneous=True)
        for ring in (self.cpu, self.ram, self.temp, self.fan):
            rings.add(ring)

        self.bat_icon = label("", "icon", width_request=24)
        self.bat_bar = Gtk.ProgressBar(valign=Gtk.Align.CENTER)
        self.bat_text, self.bat_left = label("–"), label("", "dim")
        self.battery = battery = Gtk.Box(spacing=12)
        battery.pack_start(self.bat_icon, False, False, 0)
        battery.pack_start(self.bat_bar, True, True, 0)
        battery.pack_start(self.bat_text, False, False, 0)
        battery.pack_start(self.bat_left, False, False, 0)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14, name="card",
                       width_request=WIDTH)
        for row in (tiles, self.volume, self.bright, rings, battery):
            card.add(row)
        card.show_all()
        self.revealer = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_DOWN,
                                     transition_duration=220, valign=Gtk.Align.START)
        self.revealer.add(card)
        self.revealer.connect("notify::child-revealed", self.revealed)
        self.add(self.revealer)
        # Full size from the start: resizing the X window on every frame flickers
        self.set_size_request(WIDTH, card.get_preferred_height()[1])

        display = Gdk.Display.get_default()
        _, x, y = display.get_default_seat().get_pointer().get_position()
        geo = display.get_monitor_at_point(x, y).get_geometry()
        self.move(geo.x + geo.width - WIDTH - MARGIN, geo.y + TOP)

        self.connect("button-press-event", self.clicked)
        self.connect("key-press-event", self.key)
        self.show_all()
        self.revealer.set_reveal_child(True)
        self.track()
        GLib.timeout_add(50, self.track)
        threading.Thread(target=self.poll, daemon=True).start()
        self.tray("show")

    def track(self):
        """Hold the input so a click anywhere else closes the panel, but let go
        over the bar, or the tray icons never see a click. A failed grab (the
        opening click, an open tray menu) is simply tried again next time."""
        if self.closing:
            return False
        _, x, y = self.seat.get_pointer().get_position()
        geo = Gdk.Display.get_default().get_monitor_at_point(x, y).get_geometry()
        if y < geo.y + BAR:
            self.release()
        elif not self.grabbed:
            status = self.seat.grab(self.get_window(), Gdk.SeatCapabilities.ALL,
                                    True, None, None, None)
            self.grabbed = status == Gdk.GrabStatus.SUCCESS
        return True

    def release(self):
        if self.grabbed:
            self.seat.ungrab()
            Gdk.Display.get_default().flush()
            self.grabbed = False

    def tray(self, state):
        # Only the primary bar has the module; the other one reports an error
        subprocess.Popen(["polybar-msg", "action", f"#tray.module_{state}"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def poll(self):
        cpu = cpu_times()
        time.sleep(0.1)
        # The first CPU value covers 0.1 s and mostly shows this panel starting,
        # so replace it after 2 s instead of leaving it there for a minute
        for pause in itertools.chain([2], itertools.repeat(REFRESH)):
            try:
                data, cpu = collect(cpu)
                GLib.idle_add(self.refresh, data)
            except (ValueError, KeyError, IndexError) as err:
                # Odd output from one tool must not stop the updates for good
                print(f"panel: {err!r}", file=sys.stderr)
            time.sleep(pause)

    def refresh(self, d):
        if d["wifi"]:
            self.wifi.update("󰖩", CYAN, d["wifi"])
        else:
            self.wifi.update("󰖪", "#9a9a9a", "not connected")
        if d["bt"]:
            self.bt.update("󰂯", BLUE, ", ".join(d["bt_dev"]) or "on")
        else:
            self.bt.update("󰂲", "#9a9a9a", "off")
        percent, muted = d["volume"] or (None, False)
        paint(self.volume.icon, "󰝟" if muted else "󰕾", RED if muted else GREEN)
        self.volume.update(percent)
        self.bright.update(d["bright"])
        self.cpu.update(f'{d["cpu"]}%', d["cpu"] / 100)
        self.ram.update(f'{d["ram"]}%', d["ram"] / 100)
        self.temp.update(f'{d["temp"]}°', d["temp"] / 100, d["temp"] >= 75)
        self.fan.update("–" if d["fan"] is None else str(d["fan"]), (d["fan"] or 0) / FAN_MAX)
        self.battery.set_visible(bool(d["bat_state"]))
        low = d["bat_state"] == "Discharging" and d["bat"] < 20
        paint(self.bat_icon, "󰂄" if d["bat_state"] == "Charging" else "󰁹", RED if low else GREEN)
        style = self.bat_bar.get_style_context()
        style.remove_class("green" if low else "red")
        style.add_class("red" if low else "green")
        self.bat_bar.set_fraction(d["bat"] / 100)
        self.bat_text.set_text(f'{d["bat"]}%')
        self.bat_left.set_text(f'{d["bat_left"]} left' if d["bat_left"] and d["bat_state"] == "Discharging"
                               else d["bat_state"].lower())
        return False

    def set_volume(self, value):
        run("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{value}%")

    def toggle_mute(self, _button):
        run("wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle")
        _, muted = parse_volume(run("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@")) or (0, False)
        paint(self.volume.icon, "󰝟" if muted else "󰕾", RED if muted else GREEN)

    def wifi_right_click(self, _button, event):
        if event.button == 3:
            self.launch(None, "nm-connection-editor")
            return True
        return False

    def launch(self, _button, command):
        # Let go of the input first: rofi cannot open while we hold the keyboard
        self.release()
        try:
            subprocess.Popen([command], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError as err:
            print(f"panel: {err}", file=sys.stderr)
        self.slide_out()

    def clicked(self, _window, event):
        _, x, y = self.get_window().get_origin()
        inside = (0 <= event.x_root - x < self.get_allocated_width()
                  and 0 <= event.y_root - y < self.get_allocated_height())
        if not inside:
            self.slide_out()
        return not inside

    def key(self, _window, event):
        # Any key the panel has no use for closes it, Escape included: i3 gets no
        # shortcuts (lock, volume) while we hold the keyboard
        if Gdk.keyval_name(event.keyval) in PANEL_KEYS:
            return False
        self.slide_out()
        return True

    def slide_out(self):
        if self.closing:
            return
        self.closing = True
        self.volume.flush()
        self.bright.flush()
        self.release()
        self.tray("hide")
        self.revealer.set_reveal_child(False)

    def revealed(self, revealer, _prop):
        if self.closing and not revealer.get_child_revealed():
            self.destroy()  # the last window, so the application exits


class App(Gtk.Application):
    """Single instance over D-Bus: a second run activates the first one."""

    def __init__(self):
        super().__init__(application_id="local.dotfiles.Panel",
                         flags=Gio.ApplicationFlags.FLAGS_NONE)
        self.panel = None

    def do_activate(self):
        if self.panel:
            self.panel.slide_out()
            return
        css = Gtk.CssProvider()
        css.load_from_data(CSS.encode())
        # Above USER, or ~/.config/gtk-3.0/gtk.css from this repo wins
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1)
        self.panel = Panel(self)
        GLib.unix_signal_add(GLib.PRIORITY_HIGH, signal.SIGTERM, self.terminate)

    def terminate(self):
        """lock.sh sends SIGTERM: i3lock cannot start while we hold the input."""
        self.panel.slide_out()
        self.quit()
        return False


def self_check():
    assert parse_ssid("no:Other\nyes:My\\:Net\n") == "My:Net"
    assert parse_ssid("no:Other\n") is None
    assert parse_volume("Volume: 0.65 [MUTED]\n") == (65, True)
    assert parse_volume("Volume: 1.00\n") == (100, False)
    assert parse_volume("") is None
    assert time_left("42000000", "10000000") == "4:12"
    assert time_left("42000000", "0") == time_left("", "") == ""
    assert run_all(("echo", "a"), ("no-such-command",), ("echo", "b")) == ["a\n", "", "b\n"]


if __name__ == "__main__":
    if sys.argv[1:] == ["--check"]:
        self_check()
        print(collect((0, 0))[0].keys())
    else:
        GLib.set_prgname("dotfiles-panel")  # WM_CLASS, matched in picom.conf
        Gdk.set_program_class("dotfiles-panel")
        App().run()
