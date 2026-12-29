#!/usr/bin/env python3
"""A second copy of the shell on a virtual screen, away from the user's.

    tools/test-shell.py start [STYLE]       copy qs/ as it is now and run it (again: restart)
    tools/test-shell.py fresh               as start, with no saved settings: a first login
    tools/test-shell.py ipc t go NAME [PAGE]    toggle a flyout (controlcentre, network, ...)
    tools/test-shell.py ipc t win NAME [PAGE]   a window: settings, system, notes, keybinds
    tools/test-shell.py ipc t shut          close them
    tools/test-shell.py ipc keys press Down     a key (Qt.Key_*) in the open one; prints where the ring is
    tools/test-shell.py ipc style set NAME  any IPC target of the shell works
    tools/test-shell.py shot OUT.png [X,Y WxH]  the screen, or part of it
    tools/test-shell.py screen              only the virtual screen, for testing apps; prints its workspace
    tools/test-shell.py nested CONFIG       a Hyprland of its own on that screen; prints how to reach it
    tools/test-shell.py log                 errors so far
    tools/test-shell.py stop                always finish with this

It has a home of its own holding copies of the settings, so nothing it saves
reaches the real ones (XDG_STATE_HOME alone isn't enough: state-paths.py would
move the real state there). Commands that act on the session are stubbed, but
sound, Bluetooth, media and power go straight to the real services: don't press or
step those controls.
"""
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parent.parent
DOTS = ROOT / "dotfiles"
BASE = Path(tempfile.gettempdir()) / f"singularity-test-shell-{os.getuid()}"
NESTED = "SINGULARITY_TEST_NESTED"
HOME, BIN, LOG = BASE / "home", BASE / "bin", BASE / "qs.log"
QS = HOME / ".config/quickshell"
SCREEN, AT = "SGTEST", (10000, 0)     # far off, so the real pointer can't slide onto it

STUBS = {
    "hyprctl": 'case "$*" in *-j*) exec /usr/bin/hyprctl "$@";; esac',
    "brightnessctl": 'case "$*" in *set*) exit 0;; esac\nexec /usr/bin/brightnessctl "$@"',
    "iwctl": 'case "$*" in *set-property*|*connect*|*scan*|*forget*) exit 1;; esac\nexec /usr/bin/iwctl "$@"',
    "rfkill": 'case "$*" in *block*|*toggle*) exit 1;; esac\nexec /usr/bin/rfkill "$@"',
    "busctl": 'case "$*" in *set-property*|*call*) exit 1;; esac\nexec /usr/bin/busctl "$@"',
    **{name: "exit 1" for name in ("adb", "ddcutil", "gsettings", "headsetcontrol", "hyprsunset",
                                   "notify-send", "pkill", "zenity")},
}
# helpers that would talk to the phone, the apps or the sidebar's host
IDLE_SCRIPTS = ("ai_host.py", "phone-link.py", "appmenu.py")

IPC = '''
            IpcHandler {
                target: "t"
                function go(name: string, page: string): void {
                    screenScope.controlPage = page
                    screenScope.toggleFlyout(name, screenScope.barWindow.widgetItem(name) || screenScope.barWindow.widgetItem("controlcentre"))
                }
                function win(name: string, page: string): void {
                    ({ settings: settingsWindow, system: system, notes: notesWindow, keybinds: keybindsWindow })[name].open(page)
                }
                function shut(): void {
                    screenScope.openFlyout = ""
                    for (const w of [settingsWindow, system, notesWindow, keybindsWindow]) if (w.item) w.item.close()
                }
            }
'''


KEYS = '''
    IpcHandler {
        target: "keys"
        enabled: root.live
        function press(name: string): string {
            root.handle({ key: Qt["Key_" + name], modifiers: 0 })
            return root.current ? JSON.stringify(root.rectOf(root.current)) : "none"
        }
    }

'''


def patch(name, *edits):
    path = QS / name
    text = path.read_text()
    for old, new in edits:
        if text.count(old) != 1:
            sys.exit(f"test-shell: {name} changed, update the patch for: {old.strip()[:70]}")
        text = text.replace(old, new)
    path.write_text(text)


def build(fresh):
    BASE.mkdir(mode=0o700, exist_ok=True)
    for part in (HOME, BIN):
        shutil.rmtree(part, ignore_errors=True)
    BIN.mkdir()
    for name, body in STUBS.items():
        (BIN / name).write_text("#!/bin/sh\n" + body + "\n")
        (BIN / name).chmod(0o755)
    (HOME / ".local/state").mkdir(parents=True)
    (HOME / ".local/share").mkdir()
    real = Path.home()
    for name in ("quickshell", "hypr", "singularity"):
        # followed one level: the links inside are the user's own files; the
        # shell is this checkout's, which may be a worktree
        shutil.copytree(DOTS / "quickshell/.config/quickshell" if name == "quickshell" else real / ".config" / name, HOME / ".config" / name, ignore_dangling_symlinks=True)
    state = real / ".local/state/singularity"
    if state.exists() and not fresh:
        shutil.copytree(state, HOME / ".local/state/singularity", symlinks=True)
    for name in ("icons", "fonts", "applications"):
        if (real / ".local/share" / name).exists():
            (HOME / ".local/share" / name).symlink_to(real / ".local/share" / name)
    for name in IDLE_SCRIPTS:
        (QS / "scripts" / name).write_text("import time\ntime.sleep(1e9)\n")
    # the real images, but never put up
    (HOME / ".config/hypr/wallpaper.sh").write_text(
        f'#!/bin/sh\ncase "$1" in list|current) exec {DOTS}/hypr/.config/hypr/wallpaper.sh "$1";; esac\n')

    patch("shell.qml",
          ("    AppearanceSync {}\n", ""),
          ("        model: Quickshell.screens\n\n        Scope {",
           f'        model: Quickshell.screens.filter(s => s.name === "{SCREEN}")\n\n        Scope {{'),
          ("        active: Notifications.used\n", "        active: false\n"),
          ("            // every bar; a press on any isn't a click off a flyout",
           IPC + "            // every bar; a press on any isn't a click off a flyout"))
    patch("bar/Bar.qml", ("    screen: bar.screenScope.modelData",
                          "    screen: bar.screenScope.modelData\n    exclusionMode: ExclusionMode.Ignore"))
    # keys by IPC, as the open flyout or window would get them
    patch("controls/KeyNav.qml", ("import Quickshell\n", "import Quickshell\nimport Quickshell.Io\n"),
          ("    // --- moving", KEYS + "    // --- moving"))
    # it would take the user's keyboard
    patch("overlays/Welcome.qml", ("focusMode: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None",
                                  "focusMode: WlrKeyboardFocus.None"))
    # its focus grab would take the user's clicks
    patch("controls/DismissGrab.qml", ("active: panel.open", "active: false"))
    # the windows as layers on the virtual screen: a toplevel opens on the user's
    for name in ("System", "SettingsWindow", "KeybindsWindow", "NotesWindow"):
        path = QS / "windows" / f"{name}.qml"
        text = re.sub(r"^    title: ", "    property string title: ", path.read_text(), count=1, flags=re.M)
        path.write_text(text)
        patch(f"windows/{name}.qml", ("FloatingWindow {",
              f'PanelWindow {{\n    screen: Quickshell.screens.find(s => s.name === "{SCREEN}") || null\n'
              "    exclusionMode: ExclusionMode.Ignore\n    function startSystemMove() {}"))


def hyprctl(*args):
    return subprocess.run(["hyprctl", *args], capture_output=True, text=True).stdout


def has_screen():
    return any(m["name"] == SCREEN for m in json.loads(hyprctl("monitors", "-j")))


def ours():
    """The processes started here, by their environment: the copy's home, or the nested Hyprland's mark."""
    found = []
    for proc in Path("/proc").iterdir():
        if proc.name.isdigit():
            try:
                env = (proc / "environ").read_bytes()
                if f"HOME={HOME}\0".encode() in env or f"{NESTED}=1\0".encode() in env:
                    found.append(int(proc.name))
            except OSError:
                pass
    return found


def kill():
    for sig in (signal.SIGTERM, signal.SIGKILL):
        pids = ours()
        for pid in pids:
            try:
                os.kill(pid, sig)
            except ProcessLookupError:
                pass
        for _ in range(20):
            if not ours():
                return
            time.sleep(.1)


def ipc(*args):
    return subprocess.run(["qs", "-p", str(QS), "ipc", "call", *args], capture_output=True, text=True)


def open_screen():
    if not has_screen():
        hyprctl("eval", f"hl.monitor({{ output = '{SCREEN}', mode = '1920x1080@60', "
                        f"position = '{AT[0]}x{AT[1]}', scale = 1 }})")
        hyprctl("output", "create", "headless", SCREEN)
        time.sleep(1)


def screen():
    open_screen()
    print(next(m["activeWorkspace"]["id"] for m in json.loads(hyprctl("monitors", "-j")) if m["name"] == SCREEN))


def nested(config):
    """LIBSEAT_BACKEND names no real backend: a nested Hyprland also asks for the seat, and one that
    gets it takes the screen and keyboard from the user's session. The other two keep it off the
    user's systemd session."""
    kill()
    open_screen()
    workspace = next(m["activeWorkspace"]["id"] for m in json.loads(hyprctl("monitors", "-j")) if m["name"] == SCREEN)
    hyprctl("eval", "hl.window_rule({ match = { class = 'aquamarine' }, "
                    f"workspace = '{workspace} silent', no_initial_focus = true }})")
    BASE.mkdir(mode=0o700, exist_ok=True)
    env = {k: v for k, v in os.environ.items() if k not in ("HYPRLAND_INSTANCE_SIGNATURE", "DISPLAY")}
    env.update({"LIBSEAT_BACKEND": "none", "HYPRLAND_NO_SD_VARS": "1", "HYPRLAND_NO_SD_TARGET": "1", NESTED: "1"})
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    before = set((runtime / "hypr").iterdir())
    with (BASE / "nested.log").open("w") as log:
        proc = subprocess.Popen(["Hyprland", "-c", str(Path(config).resolve())], env=env, stdout=log, stderr=log,
                                start_new_session=True)
    for _ in range(40):
        time.sleep(.25)
        lock = next((d / "hyprland.lock" for d in set((runtime / "hypr").iterdir()) - before
                     if (d / ".socket.sock").exists() and (d / "hyprland.lock").exists()), None)
        if proc.poll() is not None:
            break
        if lock:
            print(f"HYPRLAND_INSTANCE_SIGNATURE={lock.parent.name} WAYLAND_DISPLAY={lock.read_text().split()[1]}")
            return
    print((BASE / "nested.log").read_text(errors="replace")[-2000:])
    stop()
    sys.exit("test-shell: the nested Hyprland didn't start")


def start(style="", fresh=False):
    kill()
    build(fresh)
    open_screen()
    env = {k: v for k, v in os.environ.items() if k not in ("XDG_STATE_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME")}
    env.update(HOME=str(HOME), PATH=f"{BIN}:{env['PATH']}")
    with LOG.open("w") as log:
        subprocess.Popen(["qs", "-p", str(QS)], env=env, stdout=log, stderr=log, start_new_session=True)
    said = ""
    for _ in range(60):
        time.sleep(.25)
        said = LOG.read_text(errors="replace")
        if "Configuration Loaded" in said or "Failed to load" in said:
            break
    if "Configuration Loaded" not in said:
        print(errors())
        stop()
        sys.exit("test-shell: it didn't load")
    time.sleep(1.5)
    if style:
        ipc("style", "set", style)
        time.sleep(1)
    print(errors() or f"running on {SCREEN}")


def errors():
    lines = LOG.read_text(errors="replace").splitlines() if LOG.exists() else []
    return "\n".join(dict.fromkeys(l for l in lines if re.search(r"ERROR|TypeError|ReferenceError|Unable to assign", l)))


def stop():
    had_nested = (BASE / "nested.log").exists()
    kill()
    if has_screen():
        hyprctl("output", "remove", SCREEN)
    if had_nested:
        hyprctl("reload")       # drops its window rule
    shutil.rmtree(BASE, ignore_errors=True)


def shot(out, area=""):
    if not has_screen():
        sys.exit("test-shell: not running")
    args = ["grim", "-o", SCREEN]
    if area:
        at, size = area.split()
        x, y = map(int, at.split(","))
        m = next(m for m in json.loads(hyprctl("monitors", "-j")) if m["name"] == SCREEN)
        args = ["grim", "-g", f"{m['x'] + x},{m['y'] + y} {size}"]
    sys.exit(subprocess.run([*args, out]).returncode)


def main():
    command, *args = sys.argv[1:] or ["help"]
    if command == "ipc":
        if args[:2] in (["t", "go"], ["t", "win"]) and len(args) == 3:
            args.append("")
        done = ipc(*args)
        print((done.stdout + done.stderr).strip())
        sys.exit(done.returncode)
    actions = {"start": start, "fresh": lambda: start(fresh=True), "stop": stop, "screen": screen, "nested": nested, "shot": shot, "log": lambda: print(errors() or "no errors")}
    if command not in actions:
        sys.exit(__doc__)
    actions[command](*args)


if __name__ == "__main__":
    main()
