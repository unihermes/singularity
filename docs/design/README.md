# Design reference

The design decisions for the shell's UI, one file per area. Read the area's file before
changing or adding UI, so new pieces match what is already there. Paths are relative to
`dotfiles/quickshell/.config/quickshell`.

| File | Covers |
|---|---|
| [styles.md](styles.md) | the styles, what each sets, their settings, the channel |
| [elements.md](elements.md) | headings, rows, chevrons, controls, type, colour, wording, adding UI |
| [bar.md](bar.md) | the bar, its chips, open windows, edit mode |
| [flyouts.md](flyouts.md) | the flyout frame, and each module's layout |
| [control-centre.md](control-centre.md) | the Control Centre's homes and pages |
| [sidebars.md](sidebars.md) | the notification and Claude sidebars |
| [overlays.md](overlays.md) | power menu, workspace grid, welcome |
| [desktop.md](desktop.md) | desktop widgets |
| [settings.md](settings.md) | the Settings window and its pages |
| [system.md](system.md) | the System window |

Values come from `services/Theme.qml`; the colours are the `singularity` look in
`services/Looks.js`, the rest the style's stock in `services/Styles.js`.

The current design is **Channel** (settled 2026-10-01, one thin line
since 2026-12-24): grayscale, rounded, with one indigo accent (`#5555c8`) for marks.
What was weighed and turned down is in [DECISIONS.md](../DECISIONS.md).
