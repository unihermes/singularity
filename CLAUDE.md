# Singularity

Arch + Hyprland (Lua config) + a Quickshell (QML) shell. `dotfiles/<pkg>/` mirrors `$HOME`
and is symlinked in, so `~/.config/quickshell` *is* `dotfiles/quickshell/.config/quickshell`
(called `qs/` below). Saving a QML file hot-reloads the running shell.

`python3 tools/context.py [path]` gives a compact outline (dirs: counts/sizes; files:
imports and declarations with line numbers; `qs/`, `hypr/` aliases). Read only the ranges
you need. `--match <regex>` filters names (also Markdown headings); `--largest` ranks files.

## Where things are

- `qs/shell.qml`: entry point, IPC handlers, one `screenScope` per screen holding the
  open flyout (`toggleFlyout`, `openFlyout`).
- `qs/services/`: `Theme.qml` (every size/colour token), `Settings.qml` (persisted settings),
  `Looks.js` / `Styles.js` (looks and styles), `AppearanceSync.qml` (when other apps' themes are written; the
  text of each is in `themes/`). State: `DiskCache.qml` (a cache file), `SessionCache.qml` (kept until the next
  login), `KeptProcess.qml` (a command a shell reload mustn't cut short).
- `qs/bar/`: `Bar.qml` (window, `widgetItem(key)`, `editing`), `BarModules.qml` (every module; the
  big ones in `WorkspacesModule`, `WindowsModule`, `TrayModule`). App menus: `AppMenuModule` +
  `flyouts/AppMenuFlyout.qml`, fed by `services/AppMenus.qml` (D-Bus via `scripts/appmenu.py`,
  else `AppMenuTables.js`).
- `qs/controls/`: what the rest is built from: `FlyoutPanel.qml` (shared flyout shell), `PanelFrame.qml`,
  `SectionRuns.qml`, `KeyNav.qml` (arrow keys and their ring), rows and controls (`FlyoutRow`,
  `FlyoutHeading`, `PageTabs`, `FlyoutSegmented`, `Switch`, `Slider`, ...). Imports only `services/`.
- `qs/flyouts/`: one `*Flyout.qml` per bar module. `qs/controlcentre/`: `ControlCentre.qml`, a home per layout
  and its parts. `qs/overlays/`: power menu, ALT+Tab, workspace overview, toasts, popups, Welcome.
- `qs/launcher/`: `Launcher.qml` and one `Launcher*.qml` per layout; Mosaic packing in `services/Mosaic.js`.
- `qs/settings/`: `SettingsPage*.qml`, `appearance/` tabs. Keep `services/SettingsIndex.js` (search)
  in step with the pages, and list settings that do nothing under a style or choice in `services/SettingsUse.js`
  (they hide). Keybinds: `services/KeybindGroups.js`, the page `KeybindsBody.qml`, its editor and
  presets in `keybinds/`.
- `qs/windows/`: the Settings, System, Notes and Keybinds windows and their shared parts (`Window*.qml`);
  System's pages in `system/`.
- `qs/desktop/`: desktop widgets, their edit mode and right-click menu; placement in
  `services/WidgetPlacement.js`.
- `qs/AiHost.qml`: separate sidebar process (`scripts/ai_host.py`), no file watching, so
  restart it to apply sidebar changes (after its active turns finish).
- `qs/sidebar/`: the Claude sidebar (SUPER+I), run by `services/ai/`: `Ai.qml`, `ClaudeSession.qml` (Ollama too) on
  `AiSession.qml`; `CodexSession.qml` on `RpcSession.qml`, which is on it too;
  `HermesSession.qml` / `AntigravitySession.qml` on `AcpSession.qml`, on `RpcSession.qml`; helpers in `scripts/ai.py`, `scripts/antigravity.py`.
- `dotfiles/hypr/.config/hypr/`: `hyprland.lua` requires one module per concern; `windows`
  runs the `window-*.lua` modules (`window-core` shares state and helpers; `-layout`, `-popouts`,
  `-dialogs`, `-focus`, `-hide`, `-sizes`, `-apps`, `-tabs`, `-keys`, plus `-rules` and `-geometry`)
  and lists each Hyprland event's handlers in order. Tests run them on `tools/window-harness.lua`.
- `dotfiles/singularity/.config/singularity/*.defaults.*`: templates `link.sh` copies to the
  user's real files (Settings edits the copies). New binds in `binds.defaults.lua` reach
  existing `binds.lua` via `tools/merge-binds.mjs`.
- `install.sh`: the menu's steps (`choice_add`, `step_on`) and the order of the run; its parts are in
  `scripts/install/`, per-app fixes in `scripts/apps/` (one file each, `applies` and `apply`). `log` shows a
  line, `note` and `quiet` only log it (`scripts/lib.sh`). New apps and steps are opt-in (`#+`, `optin`).
- Tessera icons: a separate repo, `unihermes/singularity-icons`, cloned to `~/.local/share/icons/tessera` by
  `sync_icons` (`scripts/lib.sh`); commit icon changes there. The kora additions stay in `dotfiles/singularity/`.
- Fastfetch logos: `services/FastfetchLogos.js`; `tools/contour-logo.mjs` and `tools/cherenkov-logo.mjs` draw two of them.
- `wallpapers/<series>/`: the images; `series.tsv` titles the series for install.sh's menu
  (`scripts/install/wallpapers.sh`) and the shell. File names are unique across series (Looks.js uses them).
- `system/`: root-owned files that install.sh's `put` copies to the same path under `/` (`put_new`: only
  when they differ); after an update, `scripts/pending.sh` says when install.sh is due. It `backup`s a file of the system's own before editing it.
- `docs/design/`: UI design reference, one file per area (`README.md` lists them); read only the area's file.
- `TODO.md`: "add to the to-do" = a new numbered item; remove done items, keep the file when empty.

## Reference docs (read only when relevant)

- `docs/DECISIONS.md`: what was turned down and why; before proposing a setting, a config format or a merge of parts.
- `docs/CHECKS.md`: running and adding checks.
- `docs/INSTALL.md`: installer options, defaults and what it changes; keep it in step with `install.sh`.
- `docs/HARDWARE.md`: device profiles and `has`/`feature`/`Platform.has()` gating; before device or policy code.
- `docs/MOCKUPS.md`: before proposing UI changes or making a mockup.
- `docs/STATE-MIGRATION.md`: before changing `Paths.qml` or state locations.

## Testing: always on a virtual screen

Never open, move or focus test windows, flyouts or the pointer on the user's screens: they
are using them. Anything shown while testing goes on a virtual output, and is removed after.
Keep it up briefly: a workspace the user switches to meanwhile can open on it.

- **The shell:** `python3 tools/test-shell.py start [style]` runs a copy of `qs/` as it is on
  disk, on a virtual screen with its own home and settings. `ipc t go <flyout> [page]`,
  `ipc t win <settings|system|notes|keybinds> [page]`, `shot out.png ["x,y WxH"]`, `log`, then
  always `stop`. Restart it after edits. Switch styles and settings only there.
- **Never** start a second shell or AI host by hand: `state-paths.py` would move the user's
  real settings into its state folder.
- **Apps and window behaviour:** `python3 tools/test-shell.py screen` makes just the virtual
  screen and prints its workspace N. Send the app there with a temporary
  `hyprctl eval 'hl.window_rule({ ..., workspace = "N silent", no_initial_focus = true })'`, use
  `shot`, then close the app, `stop` and `hyprctl reload`. Window logic on its own: `tools/window-harness.lua`. Clicks, or
  Hyprland config: `test-shell.py nested CONFIG`, a Hyprland of its own there, with a virtual pointer,
  not the real one. Never start `Hyprland` by hand: it can take the seat, which freezes the user's
  screen and keyboard. Never restart `seatd` or `systemd-logind` in their session either.
- Saving a file under `dotfiles/quickshell` reloads the user's live shell. For a change that breaks
  between saves, write new files first, and edit in place: `git checkout` of a file can fail
  the reload, and rewriting one unchanged doesn't trigger it. Then `qs log` for errors (it keeps old ones from
  earlier reloads; check order). `qs ipc show` lists IPC targets.
- `tools/test-sidebar-focus.py` and `tools/test-scratchpad-focus.py` move the real pointer on
  the user's screens: ask before running either.
- Before committing: `python3 tools/check.py` runs the checks your changes call for (the
  pre-commit hook runs them too).

## Conventions

- Sizes and colours come from `Theme`; reuse the shared components.
- Comments describe the code as it is, briefly. History and reasons go in commit messages.
- Commit messages: `Area: what changed, in plain words`.
- Versions are `X.YY.ZZ` (`docs/VERSIONS.md`). Bug fixes and small changes count themselves: do nothing.
  A commit that adds a feature (a page, module, style, layout) also runs `scripts/version.sh minor` and
  adds a row to `docs/VERSIONS.md`; related commits of one feature share one bump. Run `major`
  instead, on your own judgement, for a redesign or a change to how the whole shell is set up or used,
  and tell the user.

## Shipped defaults

Change a shipped default only when the user asks for that default to change ("make X the
default"); a change to their own setup is not such a request. Shipped defaults: stock values in
`services/Styles.js`, initial values in `services/Settings.qml`, `services/Looks.js`, the
`*.defaults.*` templates and other tracked configs under `dotfiles/`. The user's values live in
`~/.local/state/singularity/` (`appearance.json`, `style-defaults.json`) and link.sh's gitignored
copies: edit those (or use `qs ipc`) for their setup, never copy them into the repo. Check staged
diffs for default changes nobody asked for.
