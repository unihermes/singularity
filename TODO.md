# TODO

1. Add an optional X11 fallback session alongside Hyprland using Xfce and xfwm4, selectable at login, and allow the default session to be selected in Settings. Make session startup and environment settings aware of the selected desktop, and reuse existing applications and services where practical. The full xfce4 group plus xorg-server and xorg-xinit would add 27 packages on the current machine, including dependencies; the count will vary by installation. Initially use Xfce's panel and settings, and evaluate porting Singularity's Quickshell features to X11 separately.

2. CommandProbe: zenity is probed twice (`SettingsPageRecording`, `PhoneLink`), and `SettingsPageShell.qml` checks for ghostty inline instead of using CommandProbe.

3. Window hooks: `windows.lua` now runs one hook per event, but the handlers still each fetch the active window or scan `hl.get_windows()` (about 25 scans; `holdPopup` and `popoutOwnerOf` the most). Fetch once per event where no earlier handler changes what the next reads (`window.active`'s `onFocus` can fullscreen the window `yieldFullscreen` reads next).

4. AI sessions: `CodexSession.qml` and `HermesSession.qml` duplicate the JSON-RPC plumbing (`write`, `call`, pending/waiting/killing, the stdout parser, reply matching in `handle`, most of `onExited`). Move it into a shared component.

5. Theme helpers: `Qt.rgba(Theme.x.r, Theme.x.g, Theme.x.b, a)` appears 25 times and `Theme.isLight ? Qt.rgba(0,0,0,a) : Qt.rgba(1,1,1,b)` 14 times. Add `Theme.alpha(c, a)` and `Theme.ink(lightA, darkA)` and use them; replace the raw knob/fill hex colours in `GlassSlider`, `Switch` and `Slider`.

6. Shell scripts: settle on one shebang (`/bin/bash` under `system/`, `/usr/bin/env bash` elsewhere) and one strict mode (`set -uo pipefail` at least); 12 bash scripts have none.

7. Launcher layouts: six `Launcher*.qml` declare an empty `chord(name)`; have the caller check for it instead.

8. `viz-capture.py` runs `pw-dump` synchronously every two seconds while capturing, so a slow dump can delay the audio. Changing it needs stream switching, reconnect and shutdown covered.
