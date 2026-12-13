# TODO

1. Add an optional X11 fallback session alongside Hyprland using Xfce and xfwm4, selectable at login, and allow the default session to be selected in Settings. Make session startup and environment settings aware of the selected desktop, and reuse existing applications and services where practical. The full xfce4 group plus xorg-server and xorg-xinit would add 27 packages on the current machine, including dependencies; the count will vary by installation. Initially use Xfce's panel and settings, and evaluate porting Singularity's Quickshell features to X11 separately.

2. CommandProbe: each probe for a missing command keeps its own `tail -F /var/log/pacman.log` running. Use one shared watcher that tells every waiting probe when a pacman transaction completes; zenity is probed twice, and `SettingsPageShell.qml` checks for ghostty inline instead of using CommandProbe.

3. Headset ChatMix: `Channels.qml` runs `headsetcontrol` every 350 ms (120 ms after a turn) while the headset is on, about 40 ms of CPU each. Listen for the dial instead where the headset reports it, and only poll for power and battery.

4. Super+I: `scripts/ai_host.py` runs `state-paths.py` and a `qs ipc show` probe on every toggle. Run `state-paths.py` only when starting the host, and try the IPC call before probing.

5. Hyprland hooks: `windows.lua` registers 11 `window.active`, 14 `window.open` and 13 `window.close` hooks, many fetching the active window or scanning `hl.get_windows()` themselves (25 scans; the splash handler nests two). Use one dispatcher per event that fetches once and passes the result on.

6. SystemStats: run `ps` without `sh -c`, and fold the `light` 1 s timer into the `sampling` one, which already reads CPU, memory and temperature.

7. AI sessions: `CodexSession.qml` and `HermesSession.qml` duplicate the JSON-RPC plumbing (`write`, `call`, pending/waiting/killing, the stdout parser, reply matching in `handle`, most of `onExited`). Move it into a shared component.

8. Theme helpers: `Qt.rgba(Theme.x.r, Theme.x.g, Theme.x.b, a)` appears 25 times and `Theme.isLight ? Qt.rgba(0,0,0,a) : Qt.rgba(1,1,1,b)` 14 times. Add `Theme.alpha(c, a)` and `Theme.ink(lightA, darkA)` and use them; replace the raw knob/fill hex colours in `GlassSlider`, `Switch` and `Slider`.

9. Split `windows.lua` (2,357 lines) into modules for monocle, popouts, the scratchpad, tabs and fullscreen, the way `window-rules`/`window-keys`/`window-geometry` already are. Pairs with 5.

10. Shell scripts: settle on one shebang (`/bin/bash` under `system/`, `/usr/bin/env bash` elsewhere) and one strict mode (`set -uo pipefail` at least); 12 bash scripts have none.

11. Launcher layouts: six `Launcher*.qml` declare an empty `chord(name)`; have the caller check for it instead.
