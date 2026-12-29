# Decisions

What was weighed and settled, so it isn't proposed or "fixed" again. How the UI looks is
in [design/](design/README.md). Add an entry when an idea is turned down for a reason the
code doesn't show.

## Settings and state

- **No TOML (or other) config layer.** The Settings window, the JSON state behind
  `Settings.qml` and the generated Hyprland config are the one source of truth; a config
  file would be a second.
- **Styles, not a setting per piece.** Independent frame and shape settings clashed with
  each other. A style sets frames, modules, hover, levels and marks together; the dials
  that remain act across the whole shell. The removed settings don't come back, under
  "Advanced" or anywhere else.
- **Shipped defaults are fixed.** The user's own choices stay in
  `~/.local/state/singularity/` and in `link.sh`'s gitignored copies, never in the repo.
- **No compatibility for old names or formats.** Code reads the current ones only.
- **Night Light isn't in Settings.** It is in the Control Centre and the Brightness flyout.
  On and off last for the session; its warmth, ramp and schedule persist.
- **Weather units stay in the weather flyout**, beside what they change.
- **Settings pages are one page of sections, not tabs.** Only Appearance has tabs.
- **`SettingsIndex.js` is written by hand**; `tools/check-settings-index.py` guards it
  against drift.

## Shell

- **The bar is icon-only.** A level is the chip's fill, which keeps widths stable, and the
  detail is in the flyout. Plain is the exception.
- **Keybinds is both a window and a Settings page.** They share the page's code; neither
  replaces the other. Two ways in are merged only when the user asks.
- **Privacy has no Stop per app**: the shell knows an app's name, not a stream to end.

## Other apps

- **GTK and Qt apps get one flat look** in the look's colours, whatever the shell's style.
  Its shadows, see-through and gradients stay in the shell.
- **No Kvantum or theme engine**: a GTK sheet over adw-gtk3 and libadwaita, and a qt6ct
  stylesheet over Fusion.
