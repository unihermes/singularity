# Styles

## Styles

How the chrome is drawn is one setting, `style` (`services/Styles.js`):
Channel, Double, Solid, Glass (settled 2026-10-08 from two rounds of
mockups), Rail, Pane, Capsule and Bevel (2026-11-01, from the interactive
style studies), Ubuntu and Terminal (2026-12-05). This file calls them by
their ids; Settings shows `name` (one word), in `Styles.order`: Channel,
Double, macOS (`glass`), Windows (`pane`), Ubuntu, Terminal, Solid, Islands
(`capsule`), Ruled (`rail`), Bevel. A style sets the frame,
bar modules, hover, level chips, focused window mark and where flyouts sit,
all at once, and starts the Finish switches and the heading mark off its
own way. Beside it are dials that move everything together (Roundness, Bar
shape, Density's Spacing and Row height, See-through), Finish switches that
are safe with any style (separators, shadows, shaded grounds, heavy lines),
and sizes and colours that don't touch a frame: the palette's roles, the
status colours, the headings, the bar's height, icons and padding, and the
windows' borders, corners and shadow.

**Each style has options of its own** (`options` in Styles.js), shown
first under Finish in Shape › Style, or as Layout on the Bar tab when it
arranges the bar (`bar: true`). An option never repeats a row that is
elsewhere on the pages (a heading mark, the bar's position). It either stands for one of the
shared Finish settings (`key`), or is an id in `Settings.styleOptions`, read
with `Theme.opt(id)`. Picking a style sets them all (`Styles.finish`) as
part of its default (see Styles and settings).

**Each style draws its own controls**, keyed on `Theme.style`:

| Style | Switch | Slider | Segments | Chip/button | Current row |
|---|---|---|---|---|---|
| Channel | no knob; fills with the accent | level chip with a marker | strip in one line | one line | tick |
| Double | stroked box, square knob turns accent | stroked well, fill inside | stroked strip, chosen ringed in accent | double-stroked chip | tick |
| Solid | fat pill, white knob | thick bar | sunken track, raised accent pill | filled block | accent-tinted ground |
| Glass | frosted track, knob glows | thin line, glowing round thumb | frosted strip | glass chip | tick |
| Ubuntu | Solid's (`controls`): fat pill, white knob | thick bar | sunken track, raised accent pill | filled block | accent-tinted ground |
| Rail | a rule with an upright marker, accent when on | slim track, upright marker | choices on one rule | underlined action | tick |
| Terminal | Pane's (`controls`): box with a check, its corners rounded | segmented bar, each cell rounded | ruled strip | ruled action | tick |
| Pane | square box with a check | segmented bar | ruled strip | ruled action | tick |
| Capsule | pill with a white knob | rounded thick bar, round thumb | pill track and chosen pill | rounded filled action | accent-tinted ground |
| Bevel | recessed well, accent when on | recessed filled track | recessed strip, pressed choice | raised, pressed when selected | tick |

The additional styles use the same palette roles and shared components.
`StyleFrame.qml` draws the ruled frame's rules and the directional
bevels; `PanelFrame`, `SectionRuns`, `ControlEdge` and the bar reuse it.
Capsule shares Solid's control family through `Theme.controlStyle`, with its own
roundness and slider thumb. Plain suppresses the custom frame treatment.

| Additional style | Frame / sections | Bar | Headings | Motion | Stock differences |
|---|---|---|---|---|---|
| Rail | typeset rules, no sides: heavy above and below a panel and under the bar, a hairline above each section; flyouts flush under a full bar | underlined chips; masthead order (date and weather left, workspaces centred, windows right) | title case, `§`, rule | fade | square corners; Space Mono 17, menu button, Roman workspaces, Glide windows, long clock, Drawer launcher, number level popup, fade windows |
| Pane | the Windows 10 take: hairline panels, flush on a bottom taskbar | taskbar slots, 44px | sentence case, no mark or rule | drop | square corners; Noto Sans, Windows button, stacked time over date, 28px task icons |
| Terminal | single hairline, no shadow | bare modules, 30px, no frames; the volume, brightness, battery levels in words over a fill up to the level (`VOL 21%`, `LUX 50%`, `BAT 53%`); the current workspace and an open module on an accent block; every filled background 20px tall, short of the bar's edges (`Theme.textBar`, `Theme.blockHeight`); a status line's order (session left, ISO date and time last) | UPPER, `[brackets]`, rule | none | Roundness 4, the same corner on every part (`evenCorners`); Terminus 20 (18 in the bar), compact spacing, flyouts 115% wide, terminal button, numbered workspaces, Block windows, dots visualizer, Preview launcher, number level popup, no window animation |
| Capsule | rounded grounds, soft shadow | independent islands, chips bare on them, 36px; music and weather left, workspaces and windows centred, clock right | title case, no mark or rule | scale | Roundness 14, roomy spacing; Cascadia Code 17, Dots, Liquid windows, day clock, Mosaic launcher, banner notifications |
| Bevel | raised outer edge / recessed sections, hard offset shadow | raised chips, 32px; task buttons by the menu, workspaces centred, clock in the status at the right | upper, `::`, rule | drop | Roundness 2, tighter spacing; IBM Plex Mono 17, menu button, Blocks, Inset windows, Rising visualizer, In-the-bar launcher |

Double (Iosevka 19, 34px, readouts left and the open windows centred in
Segmented, seconds on the clock, Home launcher) and Solid (Geist
Mono 17, 38px, roomy, App workspaces, the time alone in the centre, banner
notifications) differ from the stock the same way. Every style but Channel,
macOS, Windows and Ubuntu has an `order` option: its `bar` arrangement
(Settings.layoutKind "order"), kept per style once rearranged; Channel uses
Bar Widgets' own order.

These inherit the shared stock unless listed above. Pane and Rail keep
their angular corners regardless of Roundness. Bevel's shell shadows are hard offsets;
its application-window shadow uses the compositor's Small preset. The stock
comparison tables below describe the original five styles.

- **Bar chips:** Double outlines every module with an inner stroke 2px in,
  faint at rest (lit with `lit`); Solid and Glass fill the open chip with
  the accent, and their open level chips keep the level and take an accent
  ring instead.
- **Ubuntu** is the GNOME take: a top bar of bare chips (the `topbar`
  option: Activities with the Ubuntu logo and the workspace dots at the
  left, the clock and notifications in the middle, from the style's
  `bar.centre`, the status at the right), Solid's pill controls, no frames
  round the runs of rows in panels (`Theme.sectionFramed`), sentence-case
  headings, Ubuntu Nerd Font at 15px. The open windows move to the Dock
  (`bar/Dock.qml`), which under Ubuntu runs down the left (`dockPosition`:
  left, bottom or right, on the Bar tab and in the Dock's own menu). In
  Panel mode (`panel`) it spans the whole edge, square to it; off, it floats
  in the middle. Each running app gets an accent dot per window (up to
  four) on the edge side, the focused app's tile is lit, and Show Apps (the
  full-screen Activities launcher, `launcher/LauncherActivities.qml`: workspace
  miniatures with their windows, a round search field, a Frequent/All switch
  (Frequent: two rows of icons over recent files and last copies; All: paged
  icons with dots), and typed search laid out as GNOME's: the matching apps
  as a row of icons, then a card each for sums, Files and Clipboard with the
  kind's glyph and name at its left; the field stays put)
  ends it. Desktop widgets and the desktop
  sidebar keep clear of the Dock's strip.
- Glass is the macOS take (`menubar` and `dock` options): a 28px frosted menu
  bar with bare chips, the Apple button, the focused app's name (the
  `activeapp` module, menu bar only) and its menus (`appmenu`, below) and the
  status icons and clock packed at the right; the open windows move to the Dock (`bar/Dock.qml`), a frosted
  pill along the bottom of pinned and open apps,
  a dot under each running one. The focused app name opens the workspace overview,
  so the workspace marks omit its grid button. The Dock reserves its own strip. Liberation
  Sans, 12px corners, Spotlight launcher a fifth down.
- Pane's `taskbar` and Glass's `menubar` options (Styles' `layout`) arrange the
  bar: Pane as the Windows taskbar (Start, which opens the Start-menu launcher
  layout with the Control Centre on its right-click, a light search box, Task View,
  open windows; tray, stacked clock, Action Centre, Show Desktop), Glass as the
  menu bar (logo, app name, app menus, workspaces; status items, search, clock
  last). Their `bar` orders are in Styles.js, each module named. Search, Task
  View, Focused App and App Menus (`Settings.styleOnlyWidgets`) exist only under
  an arrangement that names them. Each style keeps its own rearranging in `styleLayouts`.
- App Menus (2026-11-15, built without a mockup round on the user's "hybrid"
  ask): the focused app's File, Edit, View… as plain bare-chip titles after its
  name, then the shell's Window menu (before the app's Help). A click opens the
  menu as a compact flyout like the tray's (shortcuts as values, checked
  entries lit, submenus drill down); while one is open, pointing at another
  title switches to it. The menus are the app's own when it exports them over
  D-Bus (`scripts/appmenu.py` is the registrar; only XWayland apps do under
  Hyprland, matched to windows by pid), else per-class tables in
  `AppMenuTables.js` whose entries send the app its shortcuts, else a common
  Edit menu. Window entries that can't apply (pin on a tiled window, a second
  display) are left out, not greyed.
- Hover and open states of bare chips (Glass, the taskbar) are washes of the
  foreground (`Theme.washHover`, `washActive`), never the opaque overlay grey,
  and level fills are opaque for Glass and softened to 45% for taskbars; the open
  Glass chip has no accent ring. Glass level chips (picked 2026-11-15) are
  wider than the status icons: a centred icon and the percent over a well sunk
  2px inside the chip (dark wash, faint 1px rim), filled with the level colour
  as tinted glass (62%, 70% for charging and low battery) with a light top and
  dark bottom sheen. The fill's width follows the level even near zero. While
  the chip's flyout is open the well and fill fade out and the tab is plain
  frost; the flyout carries the level. Open chips never change width. Glass meters and sliders
  use the same outlined track and preserve its rounded end as the fill changes.
  A display scaled under 1 can't blur (looks.lua), so the bar and Dock there use
  an `unblurred-` namespace and lift their ground (`Theme.unfrosted`).
- Glass's Control Centre home (`controlcentre/ControlCentreGlass.qml`) is a compact
  Apple-style mosaic: connectivity, Focus and Night Light, Keep Awake and Capture,
  capsule Display and Sound sliders, and a media card. Disc buttons toggle;
  labels open focused pages in the same flyout. No profile banner or app search.
- Glass blurs harder (Hyprland blur 22 px, 3 passes, vibrancy 0.25, via the
  `blur` state file) so text behind a panel can't ghost through. In Spotlight a
  pin on each app row (or right-click, Ctrl+P) keeps it in the Dock.
- Glass's `autohide` slides the Dock away over the windows (it reserves no
  strip); pointing at the screen's bottom edge brings it back.
- Glass's `blur` and `tint` change its frost.
- Glass flyouts and other shared panel frames use the same tinted frost as the
  Dock, with a soft top highlight. Their inner sections and row hovers are
  translucent washes, keeping the frost visible behind the content.

Across every style, a chosen segment, tab or chip fills with the accent
(text in `Theme.textOnAccent`) unless its row in the table says otherwise.
`ChoiceFace` draws it, for segments, the Control Centre's tabs, page tabs,
a window's sidebar and Notes' tabs alike (2026-12-23); in a sidebar Pane
keeps its tick.
Pane and Rail keep every corner square whatever Roundness says (the style's
`square`). Terminal has one corner for everything, chips, rows, sections,
panels and windows alike (`evenCorners`), where the others round a panel more
than what's in it. The shell's layers blur what's behind them (a Hyprland layer rule), so
Glass and see-through grounds stay readable. Level chips fill the whole chip
in every style.

Don't add a setting that changes one piece's frame on its own: that's what
made combinations clash. A new look of a piece belongs in a style. The
exceptions sit under Style in Shape and act across the shell: **Plain**
(`Settings.plain`, 2026-10-30) flattens any style (see the Plain bullet
in [bar.md](bar.md)), and **Bar chips** (`Settings.barChips`, picked 2026-10-20): Style's own, or the bar's chips Bare (nothing until hover or
open), Outlined, or one Strip per group, under any style. Whichever it is,
hover, open and level chips still draw the style's way, and a Strip's frame
is the style's (one line, a double stroke or single strokes). Theme reads
the derived values through `Styles.resolve()`; the other files here describe
Channel.

## Styles and settings

A setting that changes others with it (Plain, Bar shape, Colours from the wallpaper,
Shade, a Density) sets aside what they were and puts it back when it's left; one changed
meanwhile stays (`Settings.setAside`). A style or a look is a whole of its own: picking one
lands on its default.

Appearance is two halves (2026-10-30). **The look is the colours**:
`Looks.colourKeys` (the ten palette roles, Good and Alert, Text on the
accent, the accent, Overlay dimming, Level colour, the heading mark's
colour and the windows' border colours). **The style is everything else**:
`Settings.styleKeys`, every key `Styles.stockOf` returns (shape, space,
type, bar, panels, motion, window opacity and corners, the finish).
Colour mode, its scheme and variant, the system font, cursor and icon
theme belong to neither, so no look, style or Reset moves
them.

- **Picking a look** writes its colours only; the style and every setting
  it holds stay.
- **Picking a style** lands on its default: its stock (`Styles.stock`, then
  what `Styles.finish` and `Styles.windows` set, then the style's own
  `settings`), then this machine's own stock (`style-defaults.json` in the
  state folder: `all` for every style, or a style's name), with its saved
  default laid over. Unsaved changes to the old
  style's settings go.
- **Save as default** stores the current style's settings, not the colours,
  as that style's default (`userDefaults[style]`); it's on only while a
  style setting differs. Each style keeps its own.
- **Changes, ● marks, Undo, Reset** count from `Settings.defaults`: the
  style's default for its settings, the look as designed for colours.
  Reset puts both back; Factory reset forgets the style's saved default.
  See-through is left out in Wallpaper mode (wallpaper mode's own 85%).

What each style is (Styles.js) and its stock:

| | Channel | Double | Solid | Glass | Ubuntu |
|---|---|---|---|---|---|
| Frame | one thin line round group and flyout | double stroke | none, grounds mark edges | one light hairline | single hairline |
| Bar chips | one strip per group | outlined | filled | bare, a frosted wash when open | bare, a light pill when open |
| Focused window | pill | pill | ground | ground | ground |
| Shadow | none | none | soft | soft | soft |
| Strokes (Heavy lines) | yes | yes | no | no | no |
| Flyouts sit | grown from the group | flush on a full bar, else floating | floating | floating | floating |
| Flyouts open | fade | drop | scale | scale | scale |
| Corners | Roundness (stock 6) | Roundness (6) | Roundness (10) | Roundness (12) | Roundness (12) |
| Row frames in panels | no | yes | yes | yes | no |
| Current row | tick | tick | tinted ground | tick | tinted ground |
| Headings | UPPER, rule, `//` | UPPER, rule, `//` (option) | UPPER, accent bar | Sentence case | Sentence case |
| Clock island | on | on | on | off | off |
| Windows' opacity (focused / unfocused) | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 |
| Own options (stock) | none | Inner stroke always lit (off), Heavy lines (off), `//` before headings (on) | Shadows (on), Accent-tinted chips (off), Shaded grounds (off) | Heavy blur (on), Accent-tinted glass (off), Glow on accents (on) | Top bar layout (on), Dock (on), Panel mode (on), Auto-hide dock (off), Shadows (on) |

Each style also starts the Bar, Panels and Motion tabs its own way (its
`settings`; a blank is `Styles.stock`'s, Channel's column):

| | Channel | Double | Solid | Glass | Ubuntu |
|---|---|---|---|---|---|
| Workspaces | Pills | Blocks | | Dots | Dots |
| Open windows | Pages | Segmented | Lift | Icons | Icons |
| Clock | Time + date | Day + time | Time | Time | Day + time |
| Visualizer | Mirrored | Rising | Rising | | One line |
| Launcher | List | | Grid | Grid | Grid, full screen |
| Notification popups | Full | Compact | | Compact | Compact |
| Window switcher | Previews, all workspaces | | | | |
| Workspace overview | Grid | | | Strip | |
| Backdrop (overview, ALT+Tab, full launcher, power menu) | Dimmed | | | Clear | |
| Power menu | Row | List | Full | Full | List |
| Level popup | Pill | Screen edge | | | |
| Window animation | Pop | Fold | | Zoom | Zoom |
| Shell and window speed | 100% | | | | |

The rest of the stock is the same for all five (bar the fonts Glass and
Ubuntu set): Ubuntu Mono at 16px,
Normal density (Spacing 100%, Row height 100%, bar 32px), icons 17px,
padding 6px, a full bar at the top with no edge gap, See-through 100%,
Shadows on, Heavy lines off, flyouts 100% wide.

How each setting meets the style:

- **Colour tab.** The look, accent and palette roles draw the same in every
  style; Glass alone swaps the Border role for its hairline, and Channel's
  line is mostly Muted over Border. Level colour fills meters, sliders and
  level chips in every style. Border width "Style" is 1px, 2px with Heavy
  lines on a style with strokes.
- **Shape tab.** Roundness does nothing under Pane and Rail. Shadows does nothing
  under Channel and Double (they have none); under Solid, Pane and Ubuntu it's
  one of the style's own options. Heavy lines does nothing under Solid and
  Glass; under Double it's an option. Shaded grounds works everywhere and is
  Solid's option. See-through works everywhere, the terminal
  and Thunar included (they take the panels' opacity and blur); Glass multiplies it by 0.7,
  0.6 with Heavy blur. Window shadow "Style" follows the style's shadow and
  Shadows. Density, Spacing and Row height work everywhere; Spacing is the
  gap between bar chips except in taskbar slots, which touch.
- **Type tab.** Font, size, heading size and mark colour are style-free.
  Case, rule and mark start at the style's (the Headings row above) and can
  be changed under any style.
- **Plain (Shape tab) and Bar chips (Bar tab).** Bar chips other than Style's own
  replace the bar chips under any style; hover, open and level chips still
  draw the style's way, and a Strip's frame is the style's. Channel's
  flyouts only grow from the group while the chips are a Strip. Plain
  overrides the style's shadow, Heavy lines, Shaded grounds, glow, row
  frames, where flyouts sit and Bar shape (its rows hide).
- **Bar tab.** Bar shape decides where Double's and Pane's flyouts sit, and
  is fixed at full width under Plain. Height
  sizes the chips (taskbar slots take the bar's full height and 4px more
  padding). Workspaces, Clock, Open windows and Visualizer start at the
  style's (table above) and any choice works under any style; the
  open-windows strip marks its focused window the style's way and widens
  its slots under taskbar chips.
  Pane's Taskbar, Glass's Menu bar and Ubuntu's Top bar layouts rearrange
  the modules while they're on. Dock position (shown while a Dock is on)
  puts it on the left, bottom or right edge.
- **Panels tab.** Launcher, notification, switcher, overview, power and
  level popup styles start at the style's and any works under any style;
  their frames, controls and grounds are always the style's. The number
  level popup's box fills behind its figure up to the level. Terminal draws
  it as twenty 5% blocks beside the figure (`LevelBlocks`, picked
  2026-12-25): this run's change as `+10` and in lighter blocks, or dim ones
  going down; muted keeps the level in grey.
- **Motion tab.** Window animation and the speeds start at the style's.
  Flyouts open "Style" uses the style's (first table); any other choice
  holds under every style.

## The channel

The signature shape: one 1px line that runs on round a bar group and the
flyout grown from it, with a single ground inside. Picked 2026-12-24 from five
mockups (Carved, Slab, Signal, Hairline, Band) as Hairline, in place of a line,
groove and line, so Channel no longer reads as Double.

| Part | Colour | Theme token |
|---|---|---|
| Line round a panel or bar group | border blended 80% toward muted | `frameLine` |
| Line round a control | border blended 30% toward muted | `channelEdge` |
| Ground | `flyoutFill` for the group and its flyout | |

- Never a second line inside the first: a fill (slider, switch, segment)
  runs up to the line.
- Rows in a panel have no frame (`Theme.sectionFramed` is off); headings
  divide them, and a `FlyoutDivider` draws its rule.
- `channelWidth` (3px) is the room every style keeps inside a frame's edge.
- Corners are rounded and concentric with what sits inside.
- Draw it with `PanelFrame`. A frame joined across shapes (a flyout
  grown from its bar group) uses `controls/GrownFrame.qml`, which builds the
  path with `services/ChannelPath.js`. Where widths change, inside corners get
  a fillet of `channelFillet` (7px). A flyout keeps its own width unless it's
  within a fillet and corner of its group's; that close it takes the
  group's width, so both sides run straight instead of making a jog too
  short to read as a step. Flyouts from the centre group stay
  centred on their module (the calendar on the clock) and never snap.

Style: `channel` (frame `channel` in `Styles.js`).
