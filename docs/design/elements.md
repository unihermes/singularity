# Shared elements

## Headings

- Small spaced caps in the subtext colour, value in white (`VOLUME  45%`); the mark and rule are dimmed (2026-12-18 sleeker pass).
- An accent `//` before each one, drawn a little lighter than the accent
  (`Settings.headingMark`). Appearance › Type › Mark offers `//`, `::`, `»`,
  `❯`, `>_`, `├─`, `▸`, `•`, none (or one set before), and four shapes in place of a
  mark (`shape-*`, `Theme.headingShape`): an accent bar, the label in
  brackets, the label in a notch of the rule, the label on an accent pill.
  The accent bar (`AccentBar`, the windows' title too) is a little taller than the
  capitals and centred on them. The Mark dropdown draws every choice wearing its
  mark (`MarkSample`).
- A line from the end of the heading to the right edge (`headingRule`).
- A heading that folds its section shows its chevron only while the
  pointer is on it, or while the section is folded (picked 2026-10-11).
- In sectioned flyouts they get room above and below so the section frames
  clear them.
- The Settings, System and Keybinds windows use the same headings
  (2026-12-23), in the shell font, as are the window's and page's titles.

## Rows and selection

- **Hover:** overlay fill, with the text going white.
  On a see-through panel the hover and selected fills are washes that let as much
  through as the panel (`Theme.washOf`); `hoverSolid` and `selectedSolid` are for
  fields, cards straight over the wallpaper, and other apps' themes.
- **Selected or current:** a short 2px accent tick on the left edge and a soft
  accent tint (18%), with the text going white; hover stays the overlay fill.
- Readout rows (`trailingIsValue`, `enabled: false`): grey label and white
  value.

## Chevrons

One meaning per glyph: right goes somewhere, down opens here, left goes
back. Always the Nerd glyphs (`Theme.fontIcon`), never a typed `>`.

| Meaning | Glyph | Where |
|---|---|---|
| A page from a window's Home | 󰅂, muted until hovered | `HomeRow` |
| Page on show in a window's sidebar | the chosen fill, no chevron | `WindowSidebar` |
| Row the arrow keys are on | fill + tick + grey 󰅂 | Launcher, Settings search hits |
| Tab on show | accent fill, no chevron | Settings tabs, `PageTabs` (a flyout's pages), `FlyoutSegmented` |
| Goes deeper in the same flyout or window | 󰅂 | submenus, tray submenus, other System pages, Open Health |
| Leaves for another window | 󰁔 | More in Settings, System's "Settings" |
| Opens in place | 󰅂 → 󰅀 | expandable rows, "12 more" |
| Dropdown | 󰅀 → 󰅃 | `DropdownMenu`, `SettingsDropdown` |
| Back | breadcrumb heading (`crumb`), no Back row | Control Centre, tray menu |
| Breadcrumb separator | 󰅂 | `FlyoutHeading` |
| Stepper | 󰅁 󰅂 | `FlyoutStepper` (wrap), calendar months |

## Controls (level-chip style)

As Channel draws them: one line round each, which lights or fills with the
accent when active.

- **Switch:** no knob. When off it is a dark well; when on it fills
  with the accent.
- **Slider:** a 16px level chip. A dark well holds an accent fill up to the
  value, with a thin white marker at the level.
- **Segmented:** a strip, `rowHeight` tall (taller than chips). The chosen segment fills with the accent,
  with white text.
- **Stepper:** one control, not three: a field frame holding −, the value and +, the buttons bare inside it and
  filled on hover (`FlyoutStepper`, which every flyout and Settings
  stepper uses). A ring of names (a style) shows ‹ › and wraps.
- **Chip/button:** surface ground with one line. Hover
  brightens the outer line, and selected fills with the accent. Armed
  (confirm-twice) is the alert fill.
- **Input:** surface ground with one line; when focused, the
  line turns accent.
- Read-only meters (`Meter.qml`) stay thin bars.

## Type

- UbuntuMono Nerd Font for everything: text and icons.
- **All text is bold** (`textWeight: "bold"`): UbuntuMono has no medium
  weight. Every Text takes `Theme.weightBody`; emphasis and headings use
  `Theme.weightStrong`. A new Text sets `font.weight: Theme.weightBody`, and
  a conditional emphasis is `font.weight: cond ? Theme.weightStrong :
  Theme.weightBody`, never `font.bold: cond`, which would drop the off state
  to regular.
- Sizes: body 16, headings 14, captions 12, and the bar's own size
  (`barFontSize`).

## Colour

- Grayscale ramp: base `#0b0b0b`, bar `#121212`, panel `#141414`, surface
  `#1a1a1a`, overlay `#242424`, border `#303030`, muted `#4d4d4d`, subtext
  `#7a7a7a`, text `#d0e2fa`, bright `#ebebeb`.
- Accent `#5555c8`, for marks only: selection, open and lit states, `//`.
- Good `#7d9b7d` and alert `#a87676`, desaturated on purpose.
- **Contrast:** dim text (`subtext`) and the status hues read at 4.5:1 on the bar
  and panels in every look: `Theme.readable()` lifts one that falls short, unless it
  was picked in Appearance. `muted` is for lines, marks and what's switched off,
  never for words that say something.

## Wording and behaviour

These are carried over from the 2026-09-27 consistency sweep:

- **Case:** feature and page names in Title Case; action labels in sentence
  case.
- **Punctuation:** use "…" and "—".
- **Destructive actions** take two clicks (`confirm`, `confirmText`).
- **Booleans** are switches.
- Every flyout has an **empty state**.
- Device flyouts end with a Settings chip.

## Adding UI

- Reach for the shared components (`FlyoutRow`, `FlyoutHeading`,
  `FlyoutDivider`, `Switch`, `Slider`, `FlyoutSegmented`, `FlyoutChip`,
  `FlyoutInput`, `PanelFrame`) before drawing your own.
- **No hand-picked colours or sizes:** take every colour, size and duration from
  `Theme`. A control frames itself through `Theme.controlBorder()`,
  `Theme.controlStroke()` and `ControlEdge`, so it follows the frame style. For a
  box that's drawn by hand (a tile, card, keycap or well) use `ControlBox`, which
  does all three; mark a list's current row with `RowMark` (tick or tint).
  Never `border.width: Theme.borderWidth` on one: that boxes it under Rail and
  Bevel and strokes it under Solid and Islands (2026-12-24).
- **Keyboard** (`KeyNav`, in every flyout and window): arrows go to the next
  control that way, Tab through them all, Enter or Space press, Left and Right step
  a slider, stepper or segmented strip. A 2px ring in the heading mark's colour shows
  where, from the first key until the pointer moves. It walks every hand-cursor
  MouseArea, so a button needs nothing; a control set by dragging needs
  `keyStep(delta)`, and a picture of the shell `keySkip`.
- **Key hints** beside a heading or in a field follow the headings' case.
- **Mock first:** before building UI, make HTML mockups in the real look and let
  the user pick. When a choice is made, record it in that
  area's file.
