# Singularity

Arch + Hyprland (Lua config) + a Quickshell (QML) shell. `dotfiles/<pkg>/` mirrors `$HOME` and is
symlinked in, so `~/.config/quickshell` *is* `dotfiles/quickshell/.config/quickshell` (`qs/` below).
Saving a QML file hot-reloads the running shell.

Find things with `python3 tools/context.py [path]` (dirs: sizes; files: declarations with line numbers;
`qs/` and `hypr/` work as paths; `--match <regex>` filters names and Markdown headings; `--largest`
ranks files), then read only the ranges you need.

## Where things are

In `qs/`:
- `shell.qml`: entry point, IPC handlers, a `screenScope` per screen holding the open flyout.
- `services/`: `Theme.qml` (every size/colour token), `Settings.qml` (persisted settings), `Looks.js`,
  `Styles.js`, `AppearanceSync.qml` (writes other apps' themes, their text in `themes/`),
  `WidgetPlacement.js` (desktop widgets), `Mosaic.js` (launcher packing), `FastfetchLogos.js` (two drawn by
  `tools/*-logo.mjs`). State: `DiskCache` (a cache file), `SessionCache` (until the next login),
  `KeptProcess` (a command a reload mustn't cut short).
- `controls/`: shared parts (`FlyoutPanel`, `PanelFrame`, `SectionRuns`, rows, tabs, `Switch`, `Slider`;
  `KeyNav` for arrow keys). Imports only `services/`.
- `bar/`: `Bar.qml` (the window), `BarModules.qml` (every module; big ones in `*Module.qml`). App menus:
  `AppMenuModule`, fed by `services/AppMenus.qml` (D-Bus via `scripts/appmenu.py`, else `AppMenuTables.js`).
- `flyouts/`: a `*Flyout.qml` per bar module. `controlcentre/`: a home per layout, and its parts.
  `launcher/`: a `Launcher*.qml` per layout. `desktop/`: widgets, their edit mode, right-click menu.
- `overlays/`: power menu, ALT+Tab, workspace overview, toasts, popups, Welcome.
- `windows/`: the Settings, System, Notes and Keybinds windows; System's pages in `system/`.
- `settings/`: `SettingsPage*.qml`; Appearance's tabs in `appearance/`; `KeybindsBody.qml` and `keybinds/`
  (groups in `services/KeybindGroups.js`). Keep `services/SettingsIndex.js` (search) in step with the pages,
  and list settings that do nothing under a style or choice in `services/SettingsUse.js` (they hide).
- `sidebar/`: the Claude sidebar (SUPER+I) and the notification one. Engines in `services/ai/`: `Ai.qml`,
  `ClaudeSession` (Ollama too) and `RpcSession` on `AiSession`; `CodexSession` and `AcpSession` on
  `RpcSession`; `HermesSession` and `AntigravitySession` on `AcpSession`. Helpers: `scripts/ai.py`,
  `scripts/antigravity.py`.
- `AiHost.qml`: the sidebar's separate process (`scripts/ai_host.py`). It doesn't watch files: restart it
  to apply sidebar changes, after its active turns finish.

Elsewhere:
- `dotfiles/hypr/.config/hypr/` (`hypr/`): `hyprland.lua` requires one module per concern; `windows.lua`
  runs the `window-*.lua` modules (`window-core` has shared state) and lists each event's handlers in order.
- `dotfiles/singularity/.config/singularity/*.defaults.*`: templates `link.sh` copies to the user's real
  files (Settings edits the copies). New binds reach an existing `binds.lua` via `tools/merge-binds.mjs`.
- `install.sh`: the menu's steps (`choice_add`, `step_on`) and their order; parts in `scripts/install/`,
  per-app fixes in `scripts/apps/` (`applies` and `apply` each). `log` shows a line, `note` and `quiet` only
  log it (`scripts/lib.sh`). New apps and steps are opt-in (`#+`, `optin`).
- `system/`: root-owned files that install.sh's `put` copies under `/` (`put_new`: only when they differ).
  It `backup`s a file of the system's own before editing it. `scripts/pending.sh` says when install.sh is due.
- `wallpapers/<series>/`: titled by `series.tsv`; file names are unique across series (Looks.js uses them).
- Tessera icons: a separate repo, `unihermes/singularity-icons`, cloned to `~/.local/share/icons/tessera`;
  commit icon changes there. The kora additions stay in `dotfiles/singularity/`.
- `TODO.md`: "add to the to-do" = a new numbered item; remove done items, keep the file when empty.

## Docs: read before

- changing or adding UI: that area's file in `docs/design/` (`README.md` lists them)
- proposing UI changes or making a mockup: `docs/MOCKUPS.md`
- proposing a setting, a config format or a merge of parts: `docs/DECISIONS.md` (what was turned down)
- device or policy code: `docs/HARDWARE.md` (profiles, `has`/`feature`/`Platform.has()`)
- changing `Paths.qml` or state locations: `docs/STATE-MIGRATION.md`
- changing `install.sh`: `docs/INSTALL.md`; keep it in step
- adding a check: `docs/CHECKS.md`

## Testing: always on a virtual screen

Never open, move or focus test windows, flyouts or the pointer on the user's screens: they are using
them. Test on a virtual output, briefly (a workspace the user switches to can open on it), then remove it.

- **The shell:** `python3 tools/test-shell.py start [style]` runs a copy of `qs/` as on disk, with its own
  home and settings. `ipc t go <flyout> [page]`, `ipc t win <settings|system|notes|keybinds> [page]`,
  `shot out.png ["x,y WxH"]`, `log`, then always `stop`. Restart it after edits. Switch styles and
  settings only there.
- **Never** start a second shell or AI host by hand: `state-paths.py` would move the user's real settings.
- **Apps and window behaviour:** `test-shell.py screen` makes just the screen and prints its workspace N.
  Send the app there with a temporary `hyprctl eval 'hl.window_rule({ ..., workspace = "N silent",
  no_initial_focus = true })'`, `shot`, then close the app, `stop` and `hyprctl reload`. Window logic alone:
  `tools/window-harness.lua`.
- **Clicks or Hyprland config:** `test-shell.py nested CONFIG`, a Hyprland there with its own pointer. Never
  start `Hyprland` by hand (it can take the seat, freezing the user's screen and keyboard), nor restart
  `seatd` or `systemd-logind`.
- **Live reload:** saving under `dotfiles/quickshell` reloads the user's shell. If a change breaks between
  saves, write new files first and edit in place: `git checkout` of a file can fail the reload, and
  rewriting one unchanged doesn't trigger it. Then check `qs log` (it keeps errors from earlier reloads; check
  the order). `qs ipc show` lists IPC targets.
- `tools/test-sidebar-focus.py` and `tools/test-scratchpad-focus.py` move the user's real pointer: ask first.
- Before committing: `python3 tools/check.py` runs the checks your changes call for (so does the hook).

## Conventions

- Sizes and colours come from `Theme`; reuse the shared components.
- Comments describe the code as it is, briefly. History and reasons go in commit messages.
- Commit messages: `Area: what changed, in plain words`.
- Versions are `X.YY.ZZ` (`docs/VERSIONS.md`). Fixes and small changes count themselves: do nothing. A commit
  that adds a feature (a page, module, style, layout) also runs `scripts/version.sh minor` and adds a row to
  `docs/VERSIONS.md`; related commits share one bump. For a redesign, or a change to how the whole shell is
  set up or used, run `major` on your own judgement and tell the user.

## Shipped defaults

Change one only when the user asks for that default to change ("make X the default"); a change to their own
setup is not such a request. They are the stock values in `services/Styles.js`, initial values in
`services/Settings.qml`, `services/Looks.js`, the `*.defaults.*` templates and other tracked configs under
`dotfiles/`. The user's values live in `~/.local/state/singularity/` (`appearance.json`,
`style-defaults.json`) and link.sh's gitignored copies: edit those (or use `qs ipc`) for their setup, never
copy them into the repo. Check staged diffs for default changes nobody asked for.
