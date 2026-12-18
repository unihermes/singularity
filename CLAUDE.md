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
  `Looks.js` / `Styles.js` (looks and styles).
- `qs/bar/`: `Bar.qml` (window, `widgetItem(key)`, `editing`), `BarModules.qml` (every module; the
  big ones in `WorkspacesModule`, `WindowsModule`, `TrayModule`). App menus: `AppMenuModule` +
  `flyouts/AppMenuFlyout.qml`, fed by `services/AppMenus.qml` (D-Bus via `scripts/appmenu.py`,
  else `AppMenuTables.js`).
- `qs/flyouts/`: `FlyoutPanel.qml` (shared flyout shell), `PanelFrame.qml`, `SectionRuns.qml`,
  shared rows/controls (`FlyoutRow`, `FlyoutHeading`, `FlyoutSegmented`, ...), one `*Flyout.qml`
  per module, `ControlCentre.qml`.
- `qs/launcher/`: `Launcher.qml` and one `Launcher*.qml` per layout; Mosaic packing in `services/Mosaic.js`.
- `qs/settings/`: `SettingsPage*.qml`, `appearance/` tabs. Keep `services/SettingsIndex.js` (search)
  in step with the pages. Keybinds: `services/KeybindGroups.js`, editor `KeybindsBody.qml`.
- `qs/desktop/`: desktop widgets, their edit mode and right-click menu; placement in
  `services/WidgetPlacement.js`.
- `qs/AiHost.qml`: separate sidebar process (`scripts/ai_host.py`), no file watching, so
  restart it to apply sidebar changes (after its active turns finish).
- `qs/sidebar/`: the Claude sidebar (SUPER+I): `services/Ai.qml`, `ClaudeSession.qml` /
  `CodexSession.qml` / `HermesSession.qml` (ACP) on `AiSession.qml`; helpers in `scripts/ai.py`.
- `dotfiles/hypr/.config/hypr/`: `hyprland.lua` requires one module per concern; `windows`
  runs the `window-*.lua` modules (`window-core` shares state and helpers; `-layout`, `-popouts`,
  `-dialogs`, `-focus`, `-hide`, `-sizes`, `-apps`, `-tabs`, `-keys`, plus `-rules` and `-geometry`)
  and lists each Hyprland event's handlers in order. Tests run them on `tools/window-harness.lua`.
- `dotfiles/singularity/.config/singularity/*.defaults.*`: templates `link.sh` copies to the
  user's real files (Settings edits the copies). New binds in `binds.defaults.lua` reach
  existing `binds.lua` via `tools/merge-binds.mjs`.
- `system/`: root-owned files that install.sh's `put` copies to the same path under `/`.
- `qs/DESIGN.md`: UI design reference; grep its `##` headings and read only the section needed.
- `TODO.md`: "add to the to-do" = a new numbered item; remove done items, keep the file when empty.

## Reference docs (read only when relevant)

- `docs/CHECKS.md`: check/test commands. Run `python3 tools/check-syntax.py` plus the check for what you touched.
- `docs/HARDWARE.md`: device profiles and `has`/`feature`/`Platform.has()` gating; before device or policy code.
- `docs/MOCKUPS.md`: before proposing UI changes.
- `docs/STATE-MIGRATION.md`: before changing `Paths.qml` or state locations.

## Running and testing

- `qs log` for errors (keeps old ones from earlier reloads; check order). `qs ipc show` lists IPC targets.
- To screenshot a flyout, add a temp `IpcHandler` in `screenScope` (`shell.qml`) calling
  `screenScope.toggleFlyout(name, screenScope.barWindow.widgetItem(name))`, then `grim`. Remove before committing.
- `tools/test-sidebar-focus.py` is live (moves the real pointer on DP-2); restart the AI host first.

## Conventions

- Sizes and colours come from `Theme`; reuse the shared components.
- Comments describe the code as it is, briefly. History and reasons go in commit messages.
- Commit messages: `Area: what changed, in plain words`.

## Shipped defaults

Change a shipped default only when the user asks for that default to change ("make X the
default"); a change to their own setup is not such a request. Shipped defaults: stock values in
`services/Styles.js`, initial values in `services/Settings.qml`, `services/Looks.js`, the
`*.defaults.*` templates and other tracked configs under `dotfiles/`. The user's values live in
`~/.local/state/singularity/` (`appearance.json`, `style-defaults.json`) and link.sh's gitignored
copies: edit those (or use `qs ipc`) for their setup, never copy them into the repo. Check staged
diffs for default changes nobody asked for.
