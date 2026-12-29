# Singularity design reference

The design decisions for the shell's UI, element by element. Read this before
changing or adding UI, so new pieces match what is already there. Values come
from `services/Theme.qml`; the colours are the `singularity` look in
`services/Looks.js`, the rest the style's stock in `services/Styles.js`.

The current design is **Channel** (settled 2026-10-01, one thin line
since 2026-12-24): grayscale, rounded, with one indigo accent (`#5555c8`) for marks.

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
under Bar), and **Bar chips** (`Settings.barChips`, picked 2026-10-20): Style's own, or the bar's chips Bare (nothing until hover or
open), Outlined, or one Strip per group, under any style. Whichever it is,
hover, open and level chips still draw the style's way, and a Strip's frame
is the style's (one line, a double stroke or single strokes). Theme reads
the derived values through `Styles.resolve()`; the sections below describe
Channel.

## Styles and settings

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

## Bar

- **Groups:** left, centre and right are each one channel around their visible
  modules (the style's `modules: "grouped"`). The channel is `groupHeight`
  (bar height − 4) tall with radius `groupRadius` (radius + 4) and a surface
  ground. Drawn in `shell.qml` (`groupRect()`).
- A **floating bar** or an island is rounded to its chips (or groups) plus
  the gap round them (`barRadius`), so the two are concentric.
- **Modules** sit flush inside the inner line, with no frame of their own:
  - at rest: nothing
  - hover: overlay fill
  - open (its flyout is showing): overlay fill and a 2px accent ring
- **Level chips** (volume, brightness, battery) fill the chip from the
  left, in the level colour (accent2, green for battery), and are always thinner
  than the bar (`Theme.levelHeight` at most). The fill's width is exactly the
  level's share, with no minimum. The icon is centred on top. Never show a level as an underline or thin rule.
- **Show desktop** ends the right group under every Chips setting: a slim
  slot past a hairline (picked 2026-10-20), whose
  rounded end is the group's own corner. Hover is the overlay fill; while
  the desktop shows it fills with the accent. It hides every window on
  every workspace and screen, and it never animates, neither the windows
  nor its own fill, whatever the animation settings.
- Icon-only, by design; no text readouts beside icons, except under Plain.
- **Open windows** default to 18px app icons with 3px padding each side.
  Appearance > Bar > Open windows has Window icon size and Window icon
  padding controls; icons are capped to the bar's height, and in a frame to what
  leaves room for a mark above and below. Each look adds its own room
  (`strip.room`), so its shape shows round the icon. Ten looks, each with one
  idea and its own sign for an app with several windows (2026-12-25, when
  Pages took Rings' place and Block Viewfinder's):

  | Look | Focused | Several windows |
  |---|---|---|
  | Icons | full colour, accent pip | pips, never wider than the icon |
  | Glide | the lit part of one rail | the rail's lit part in pieces |
  | Lift | larger | a count on the corner |
  | Inset | a sunken well | pips on its rim |
  | Segmented | an accent-tinted cell of a track | pips in the cell |
  | Pages | an accent outline | page edges in the app's colours |
  | Fade | the only one in colour | a column of dots |
  | Block | an accent block | a count after the icon |
  | Tint | a deeper tile of the app's colours | the tile's rim in pieces |
  | Liquid | an accent pill that flows | a row of drops |

  Only Segmented joins a chip's or group's frame: its cells reach the inner
  line, their dividers too, and only outside corners round off. The other
  shapes stand clear of the frame with their own corners, the same in every
  style. Marks sit on whole pixels, and icons dead centre.
- **Plain** (Shape, a switch over any style, from a classic text bar):
  the bar full width whatever Bar shape says, flat, no hairline, chips Bare
  unless Bar chips says otherwise; the levels (volume, brightness, battery)
  read as "icon 100%" text instead of a fill, a low battery's in the alert
  colour. Flyouts sit flush under the bar with their rows unframed; no
  shadows anywhere, windows' too; every stroke a hairline, windows'
  borders too; no shaded grounds or glow. The style still draws frames,
  controls and colours. Turning it on also sets separators to Lines and
  workspaces to Numbers, each changeable after.
- **Edit mode** (right-click the bar's empty space > Edit bar, Bar Widgets >
  Edit on the bar, `qs ipc call bar edit`): the edit shelf hangs under the
  bar's middle and the bar stops taking clicks. Every movable module gets a
  stroke outline (accent on hover); one that's on but has nothing to show
  stands in as its dimmed icon. A dragged module leaves an outlined gap
  filled `selectedFill` and follows the pointer as a live copy with an accent
  ring; off the bar it's a chip over the shelf, whose hidden zone lights up.
  Under it, Save as this style's default keeps the layout (order, hidden
  modules, centre pin) for the style on now; Reset goes back to that, or to
  stock, for this style only; Forget drops the saved one (2026-12-23).
  The centre anchor wears an accent pin.

## Flyouts

- **Grown from the group** (the style's `attach: "grown"`): the flyout hangs straight
  off the bottom of the whole group its module sits in, with one channel
  outline around both. Rounded inside corners join them where the widths
  differ, and the sides are straight where they line up (at the screen edge,
  for instance). It only fades in, since its frame is joined to the bar.
- **Glass tab** (reworked 2026-11-15): a bar module's flyout is one frosted
  surface that grows straight out of the bar like a tab. It sits flush under
  the bar with the panel's radius on every corner, except a top corner at a
  screen edge, which is square so no gap opens. On a full-width bar the open
  module's chip draws nothing and the outline runs up round it (a neck with the
  chip's rounded top, joined to the body on concave rounded connectors, none at
  a screen edge), so chip and body are one frosted shape. It is centred on its
  module, clamped to the screen edge. The outline is stroked everywhere but along the bar. The
  panel scales from the module's edge. Bottom bars mirror the shape upward.
  Fade and None still follow the Motion setting. Plain keeps its flush frame,
  and menus without a bar module keep their usual frame.
- **Frame:** the style's, with a surface ground using the shared panel opacity
  (Glass and See-through), and radius `panelFrameRadius`
  (15px at Roundness 6).
- **Sectioned:** each run of rows between headings and dividers sits in its
  own frame (panel ground, radius + 3, `sectionRadius`), in place of
  divider lines. The panel's corners are the sections' plus the inset
  to them (`panelFrameRadius`), so the two are concentric; a window's
  inner panels take the sections' radius, inside the window's corner. The frame
  is the style's: a double or single stroke, or the ground alone
  (`SectionRuns`); Channel and Ubuntu draw none. Settings pages and the System window
  are sectioned the same way under every style.
  `FlyoutPanel` works out the runs from the column's children. To start a new
  section, put a `FlyoutDivider` (or an item with `isSectionBreak: true`)
  **directly** in the flyout's column; a divider nested inside a sub-Column
  won't split the section.
- **Button regions:** a `FlyoutChipLine` alone in its section (a flyout's
  way out: Settings, System, Keys) isn't chips inside a frame. The frame
  hugs it and its buttons fill the frame in equal parts, split by the
  frame's own line, with the hover fill out to the frame's corners.
- Content clears both frames: `padX` and `padY` in `FlyoutPanel`.
- **Nested corners** are concentric: a rounded shape `d` px inside another
  takes the outer radius minus `d` (`Theme.inside`). In a panel without
  section frames (Control Centre, compact menus) cards and row hovers sit in
  its padding and take `cardRadius`, the panel's corner minus `padX`.
- **Closing:** one flyout open across all screens. It closes on a press
  anywhere off it, with any button and on any monitor (`Backdrop`,
  `DismissGrab`), on Escape, and when its monitor's workspace changes. The
  dismissing press isn't passed through to what's under it, except on the
  bar: the bar stays live under a flyout, so another module opens its own in
  one click and its own module closes it. Overlays (launcher, power menu,
  workspace grid) close the same way. A panel's box takes every press its
  rows don't (`Absorber`).

### Flyout layouts (picked 2026-10-20)

From the redesign mockups, one pick a module; the picks are about content,
and every frame, control and chip still follows the style. Shared pieces:
`FlyoutTile` in a `TileGrid` (a glyph, a value, a caption, lit when on),
and `HeadCard`.

Every bar flyout keeps to these (settled 2026-10-20):

- **A heading first**, always; a count or reading can ride on it.
- **One width:** `Theme.flyoutMenuWidth` (Flyout width scales it).
- **One size for the leading figure:** a flyout that leads with a number
  (volume, temperature, the time, the battery) sets it at `fontHero`;
  cards' titles and tiles' values are `fontTitle`.
- **Where things stand is a `HeadCard`** (Updates, a connection, a
  connected device), its actions at its end.
- **On/off is a switch row** (`FlyoutAction`): mutes, Do Not Disturb,
  radios that aren't on the heading.
- **Scan and Rescan sit on their list's heading** as a turning
  `IconButton`.
- **Clear all takes two clicks** wherever it is.
- **Settings ends every flyout** that has a Settings page, as a chip
  (`FlyoutChipLine`) with any other way-out actions beside it.

- **Control Centre:** card + rows (picked 2026-10-21): see Control Centre
  below.
- **Workspaces** (picked 2026-10-21): the bar's pills (the current one
  long, ones with windows short, empty a stub; the terminal while the
  scratchpad has windows; the grid glyph opens the flyout), the wheel
  stepping through them. The flyout is one frame: a heading per workspace
  with its window count, each window its app's icon and name with the
  title quieter after, the focused one ticked, close on hover; the
  specials after; the empty numbers as chips. Drag a window onto another
  workspace (its heading, its windows, or an empty number) to move it.
  All workspaces and Settings as chips.
- **Windows** (picked 2026-10-21): the strip as icons (pips under an app
  with several windows; the other strip styles stay in Settings). A click
  on an app with several windows opens its flyout: a card for the app
  (its icon, the windows on how many workspaces, New window at its end),
  a row a window with its workspace (popouts indented under their owner),
  Bring all here and Close all (two clicks) as chips. A row's ⌄ opens the
  window's actions under it: Float or Tile, Full, Pin (floating only), a
  popout's Promote, MOVE to a workspace's number, Close and Kill (two
  clicks). There's no separate window menu: a right-click on any icon
  opens the same flyout with that window's actions open.
- **Music** (picked 2026-10-21; Media and the Visualizer as one module,
  under the visualizer's key): the player's icon, then the spectrum of
  the followed player's app only, a browser's by its tab (flat while
  it's silent, whatever else plays) and the track's title, each with its
  own switch (Music visualizer, Music title); with neither, a play/pause
  mark. Shown while a player is open, or only while it sounds with Hide
  when silent. Bar Widgets lists Music with its Visualizer switch
  indented under it. A click opens the flyout, a middle click plays or
  pauses (the player it shows; the media keys skip browsers, see Media's
  keyPlayer). The flyout (reworked 2026-10-23, one page): the art across
  the panel (square to 16:9, as given) with the spectrum in the bar's
  style rising from its foot over a fade while something sounds; the
  title, artist and player under it; the progress (click to seek) and
  the transport as three equal buttons; with several sources the art
  flips between them (round arrows at its sides, a dot per source along
  its top with the shown one long, the wheel), picking which the module
  follows. A browser's tabs are sources of their own (its Pipewire
  stream per tab; the sound settings keep it one app), each tab showing
  the track it played; a tab the browser's player has moved on from
  takes no transport (greyed);
  Options, folded each time it opens: Visualizer, with Style (segments)
  and Bars (a slider) under it while it's on, Title on the bar, Hide
  when silent; Settings.
- **Weather** (picked 2026-10-21): the bar as it was, the sky and the
  temperature. The flyout is three tabs under the heading (Updated on
  it): Now (the sky and the temperature large with the condition, feels
  like and the place beside; the next six 3-hour slots; humidity, wind
  and today's rain as tiles), Hours (the next 24 from Open-Meteo, a row
  each with its chance of rain as a figure and a level; wttr.in's slots
  when that fails) and Week (each day's low and high as a range on the
  week's one scale, rain shown from 20%). Refresh and the other unit as
  chips.
- **Clock** (picked 2026-10-21): the clock stays on the bar while a timer
  runs, a line along its foot running down with the time left (all of it
  for the stopwatch, quiet while paused); pointed at, the time left takes
  the date's place. The flyout as before: the time large with the
  seconds quieter and the whole date, over the Month / Today / Timer
  tabs, then Settings as a chip.
- **Updates** (picked 2026-10-21): always on the bar: the packages
  waiting as a count beside the icon, Singularity's commits as a badge, a
  quiet tick when there's nothing, the icon turning while an update runs.
  The flyout: where things stand as a card with ↻ and Update at its end;
  a row per kind with its count (Repositories, AUR, Singularity, Clean
  up), each opening a page of its own (breadcrumb back) with its list and
  its action (Update N packages, Pull now, Clean up, two clicks); then
  Settings.
- **Failed services** (picked 2026-10-21): the alert sign with the count
  as an alert-coloured badge, only while something has failed. The
  flyout: a row per unit (system or user); a click opens it in place with
  its last three log lines and Full log, Restart and Clear; Clear all
  (two clicks) after them.
- **Drives** (2026-10-24): the USB glyph, only while a removable drive
  (lsblk's hotplug: USB sticks and disks, SD cards) is plugged in, with a
  count badge past one. The flyout: each drive a heading with its name and
  size, its filesystems as rows (label, used of size), Mount (which opens
  it once mounted) or Open at the right, then Eject (unmounts all, powers
  it off). udisksctl does the work.
- **Devices** (picked 2026-10-24, B "one list"): the phone and the
  peripherals with a battery (a wireless mouse or keyboard through UPower,
  a headset through headsetcontrol) in one bar module of its own
  (`devices`, out of the tray since 2026-11-24): a slot per device, its
  glyph (a little under the bar's icon size) and level (green while
  charging, red at 15% or under and not charging), the mouse first, then
  the headset, other peripherals and the phone, its glyph red while USB debugging waits and a
  green dot while it's on screen. A click on a slot opens the flyout under
  it with that device picked (the phone's tray open, a peripheral's row
  marked); a middle click on the phone mirrors it. The
  flyout (2026-10-25): one DEVICES section, a row per device (glyph and
  name, a short level meter and the number, green while charging, red
  when low; Off for a headset that's off). The phone's row comes first,
  with a Mirror (Stop) button at its end; a click on the phone's
  row opens its tray (Screenshot, Ring, Send file, then its
  notifications) as an opened sidebar notification does: the phone's row
  stays put and the tray sits under its label, an accent rail down from
  its icon; shut each time the flyout opens; collapsed, the row's
  note gives the notification count. A click on a notification opens it
  in place as the notification sidebar's do (2026-10-26): the icon stays
  put, an accent rail runs down from it, the title larger, then the app
  and age, the text, the reply field, and Open and its actions as links.
  A paired phone out of reach is a
  dimmed row reading away; a pair request a card. Settings as the other
  flyouts end. A notification at 15% and 5% for a peripheral.
- **Privacy** (bar picked 2026-10-21): only while something captures, a
  chip filled with the alert colour carrying a recording dot and a glyph
  per kind (mic, camera, screen) in the ground colour. The flyout: Mic,
  Camera and Screen as three tiles, lit while in use with the apps using
  them, then Mute microphone.
- **Recording**: only while recording or holding a replay. Recording: a
  red dot and the time, a click stops it. A replay held for a game: the
  replay glyph, a click saves it. No flyout; what each did shows as a toast
  (over a fullscreen game too, where the clock island can't be seen).
- **Tray menus** (picked 2026-10-21): the app's own entries as rows, its
  separators splitting them into sections; submenus drill down behind a
  breadcrumb heading. At the top level its Show/Open and Quit entries come
  out as Show window and Quit chips at the end (Show window raises its
  window, else the tray's showApp).
- **Cooling** (flyout picked 2026-10-21): the last three minutes of CPU
  and GPU as one graph on a °C scale (rules at 40, 60, 80), under a key
  with their readings and the drive's; the GPU's load and draw on the
  time axis; every fan as a row (its name, Auto when the board or card
  drives it rather than CoolerControl, its duty as a level, its speed; the
  card's own last); CoolerControl's modes as a segmented strip while it
  has any (its daemon's API, with the GUI's token); CoolerControl and
  System as chips.
- **Bluetooth** (picked again 2026-10-21): the radio's switch on the
  heading; each connected device under DEVICES (Scan on that heading) as
  a card (its kind, battery, Disconnect), an earbuds' left, right and
  case as tiles under it; the other paired ones as rows (Connect on
  hover); what a scan found; Settings as a chip. The bar icon turns to
  the connected glyph while a device is on.
- **Network** (picked again 2026-10-21): the connection as a card (the cable while it's up, else the
  joined network, with the address); Down and Up as tiles over the last
  minute's graph (SystemStats samples while it's open); the Wi-Fi switch;
  NEARBY with Rescan; Show all N; Settings as a chip.
- **VPN** (2026-10-24): on the bar once a server's imported, the shield
  while it's up, the VPN glyph dimmed while off (the alert colour when the
  server doesn't answer); a middle click turns it on or off. The flyout:
  the on/off switch on the heading; the tunnel as a card (the country and
  server, what goes through it, the forwarded port, Copy port at its end);
  Route everything and, while it's on, Kill switch as switch rows; SERVERS,
  a row each (the country, the server quieter after, ⇅ on those that
  forward a port), a click connecting; Settings as a chip.
- **Volume** (picked 2026-10-21): one panel: the level large with the output beside it (a
  click opens the outputs in place to switch), its slider and Mute, the
  microphone's level and Mute microphone, CHANNELS (Game, Chat and Media,
  each a level shaped like an app's, and while a headset reports one the
  ChatMix dial: a `BalanceMeter` filling from the middle toward Game or
  Chat), then APPS, each app a level of
  its own (a click on its name mutes it). Settings as a chip.
  On the bar the level fills the chip and the icon says where sound
  goes: headphones (Bluetooth or a headset) or speakers.
- **Brightness** (picked again 2026-10-21): a labelled slider per
  display, this screen's first, then Night Light, then Settings as a
  chip. The bar's sun turns to the moon while Night Light is on.
- **Battery** (picked again 2026-10-21): the level large with state, time left and draw beside it;
  the charge since the shell started (a sample every five minutes, a day
  kept) as a graph; the power profile as one strip; Health. Settings as
  a chip.
- **Launcher** (layouts picked 2026-11-02 from B–G of the mockups):
  `launcher/`, one file per layout over one set of modes and results
  (`Launcher.qml`), all with the same rows (`LauncherRow`), tiles
  (`LauncherTile`) and field (`LauncherField`). List, Grid: a
  box with the mode's heading. Preview (picked 2026-12-24, in One line's place, for
  Terminal): a `❯` prompt with the count at its end, one-line rows with the typed
  letters picked out and an accent block on the current one, a pane beside them
  (icon large, what it is, open windows, times opened; pictures shown), the modes
  as tabs along the foot; Launcher details off leaves out the pane. Spotlight: a big field, no heading; apps
  mode searches apps, files, clipboard and sums at once under small
  labels with the top hit large, the most used apps as icons before
  typing; Tab narrows (named at the field's end), Backspace on empty
  widens. Home: the List box, but pinned apps (Ctrl+P), recent files and
  last copies before typing; files shows folder chips. Start menu: hung
  under the Control Centre button; groups down the side (Pinned, All
  apps, Apps.groups with counts, then Files, Clipboard, Calculator), apps
  as a grid, lock and power along the bottom (ending ones two clicks).
  Drawer: full height on the Control Centre's side, modes as tabs, apps A
  to Z under letter headings with a letter strip. In the bar: the field
  over the clock, one-line rows dropping from it numbered Alt 1–9, the
  mode prefixes (/ ; =) in the foot. Mosaic: full screen, apps as tiles
  sized by use; typing fades non-matches in place; pictures as previews.
- **Notifications**: see the notification sidebar below.
- **Notification popups** (picked 2026-10-25): title first, the app's
  icon beside it and the age and close at the right; the text under the
  title. Buttons show while the pointer is on it: Copy for a one-time code
  (lit, else Open is), Open, the app's own, Open link for a link in the
  text, and ··· for Copy text, Silence the app and Notification settings.
  Grouped by app, the older ones are a line each under the newest (title,
  text, age), a click opening that one.

### Module and flyout pass (picked 2026-11-14)

Picked from HTML mockups, one switch per idea. What changed, and what already
existed and stays:

- **Workspaces:** the empty numbers show only while a window is dragged (they
  are its drop targets).
- **Windows:** Kill sits in a section of its own under the other actions.
- **Clock:** a running timer stays on top as a row while another tab is open.
- **Weather:** one page, no tabs (now, the forecast curve, tiles, the week); the
  bar chip stays icon and temperature, about as wide as Updates'.
- **Music:** the art stays full width with the track, the timeline and the
  transport below it; a row per player when there are several; the options
  behind the heading's gear; a thin progress line along the bar chip's foot.
- **Volume:** Output, Input and Apps tabs. The bar chip is unchanged.
- **Network:** Wired (only while the cable is up, then first), Wi-Fi and Details
  tabs; the passphrase is asked under the network picked.
- **VPN:** Connect / Disconnect on the card; Servers and Settings tabs.
- **Battery:** the chart shows the last 24 hours when not discharging; power
  draw and energy readouts beside health (no tiles). The bar chip is unchanged.
- **Brightness:** Night Light is one switch row, its warmth, ramp and schedule
  folded under "Schedule and warmth". The bar chip is unchanged.
- **Cooling:** the tray icon and readings go red from 80 C.
- **Updates:** Repositories, AUR, Singularity and Clean up as count tiles.
- **Failed services:** a row says why a unit failed; Clear all is a danger chip.
- **Drives:** a mounted volume shows how full it is.
- **Devices:** the phone's actions as icons; an accent dot on the bar chip while
  the phone has notifications.
- **Tray:** a dot on the drawer handle while a tucked-away icon asks for
  attention. Right-click keeps the app's own menu, with "Hide from the tray".
- Not done: Privacy's Stop per app (the shell only knows app names, not a stream
  to end) and sensor filter chips.

### Notification sidebar

Built 2026-10-25 (the bell, `sidebar/NotificationSidebar.qml`). The
notification history as a panel down the right edge like the Claude
sidebar (the two take turns): out until the bell, its ×, Escape, a click
off it (the bars excepted) or opening a notification from it. Clear all on
the heading. Newest first under a subhead per day (Today, Yesterday, the
date), each notification a few lines: the app's icon, the title and its
age (× on hover), two lines of
its text. A click opens it in place, the icon staying put: the title
larger, an accent rail down from the icon, and under the title the app and
age, the text, the picture and the buttons as links (Open · the app's own
· More). Do Not Disturb and Settings at the foot. While it's out nothing
pops up; it all arrives in the list.
The AI assistants never pile up: the sidebar's, the terminal CLIs' and
Claude's app share one card, the next replacing it
(`Notifications.isAssistant`).

### Claude sidebar

Built 2026-10-24 (SUPER+I, `sidebar/`, `services/ai/Ai.qml`). Not a flyout: a
panel down the right edge of the focused screen, under the bar, in the
panel's frame with sections. It stays out until SUPER+I, its ×, Escape or
a click off it, the bars included, unless pinned. Pin releases the focus grab
so other windows can be used while it stays open; explicit close still works.
Opening the scratchpad or activating another window hands it keyboard focus,
leaving the sidebar open. Clicking inside the sidebar takes the keyboard back.
It runs in its own Quickshell process
(`AiHost.qml`), so a shell reload leaves a conversation running and the
grab can't take the shell's bars in. It slides in from the edge and fades.

The header's Center button (Ctrl+D) moves the sidebar into a centered window; Dock
returns it to the right edge. The choice is remembered. The centered panel
uses a 1040px base width, stays within the screen's usable area,
and fades with a short vertical motion. Both placements keep the same
conversation, keyboard shortcuts, pin and click-away behavior.

- **Codex** (`services/ai/CodexSession.qml`, `codex app-server`): Chat and
  Code can run on Codex instead, the Claude/Codex heading with its icon
  switching the tab (each engine keeps its own conversation, model and
  past sessions). The same transcript, attachments and prompt cards: its
  command and file-change approvals are Allow / Allow for this session /
  Deny. Code's mode picks its sandbox (Ask first and Plan read-only,
  Accept edits and Auto writing in the folder, its git directory and the
  network, so they can commit and push; Auto never asking); Chat's
  Codex only reads. The heading reads CODEX while it's on.
- **Ollama** runs Claude Code on a local model (`scripts/ollama-claude.py`), with a Claude
  folder of its own and no sign-in there, so it never uses the Claude account or its limits.
  It gets the file and command tools only, to fit the 32768-token context. The model picker
  lists the installed models, gemma4:12b and qwen3.5:9b first (the best measured on a 12 GB
  GPU). Chat and Code keep separate conversations and past sessions, apart from Claude's;
  Code has the same prompt cards, with Ask first and Accept edits: Auto's safety check runs
  only on Anthropic's servers. A model that repeats the same
  command three times is told to stop.
- **Antigravity** (`services/ai/AntigravitySession.qml`, Google's `agy acp` through
  `scripts/antigravity.py`) has the same transcript, attachments, cards, model, reasoning, plan
  mode, usage and past conversations. It runs with settings of its own that ask before every
  edit (`agy` in a terminal keeps the user's); Accept edits and Auto accept the ones inside
  the folder, except files that run or unlock things (`.git`, `.ssh`, shell startup files).
  A plan shows as a reply. `sudo` in its commands asks for the password in a window
  (`scripts/sudo/sudo`, then `sudo-askpass`), except in Auto, whose sandbox rules sudo out.
- **Hermes** (`services/ai/HermesSession.qml`, `hermes acp`): its model menu lists what Hermes offers
  (`scripts/hermes-models.py`), with the provider; the chip shows the model alone.
- **Heading** CLAUDE, CODEX, OLLAMA, HERMES or ANTIGRAVITY, with Reload, Pin, Center/Dock and × as bare glyphs, each with its name and key on hover (`HoverTip`). Chat
  and Code follow as a segmented strip, a ● on a tab with something unread.
  Provider, model and reasoning choices open in floating, styled menus by their controls,
  left edge to left edge (the provider's with the heading's icon).
  New and History sit above the composer. Reload saves state and reloads the
  sidebar when all sessions are idle.
- **Usage** under the tabs: a meter each for the
  five-hour and weekly windows of the tab's engine (Claude's, Codex's or Antigravity's), used % and when it
  resets (the time today, the weekday this week, else the date); alert
  colour from 90%. Read by `ai.py usage` (Claude's usage endpoint with
  Claude Code's token; Codex's app server; `agy usage`) every two minutes while
  the sidebar shows, and after each reply's rate-limit event.
- **Code's folder** as a row (a click lists the folders in its place,
  with a field for any other). Remove, on a listed folder's hover, takes it off the
  list until it's opened again; the folder and its conversations stay.
- **The conversation** takes the rest (redrawn 2026-12-28): what you sent in an accent-tinted
  bubble at the right, its screenshots small under it. A rule with the prompt's time separates
  turns. Reasoning, when the engine provides it, is dim italics under a THINKING caption and
  quiet rail. A turn's notes and tool calls share one box (`services/ai/AiSteps.js`), open while it
  works and folded to "3 steps · the last one" once the reply is in; a stopped turn's stays
  open. The reply sits under its engine's icon and name with a rule, brighter than the notes.
  Replies are markdown you can select
  (`services/Markdown.js`: inline code tinted, tables ruled), each fenced
  block in a darker box of its own with its language and Copy; each
  tool call a quiet line (spinner, tick, ✗; a multi-line command shows
  its first line), a run of them close together, that opens in place to
  its diff or command and its output. Scrolling up reveals a Latest chip to
  return to the end and resume following replies.
  Edit, on the last message sent, puts it and its screenshots back in the box to go out
  as a new message; Copy reply sits under a finished reply.
- **Shortcuts** (`AiKeys.qml`): Ctrl+/ or /keys lists them in the conversation's place.
- **History** (`AiPast.qml`) takes the conversation's place: a search over the latest 100, the
  matches by day, ↑↓ and Enter to open. Delete, on hover, takes two clicks and moves the file to
  the trash: Claude's and Ollama's only, and not one open in a tab.
- **Files dropped** anywhere on the panel (from a file manager) attach to
  the next message: an image scaled like a screenshot, text as text,
  anything else as its path; the panel shows "Drop to attach" while one
  hovers.
- **While it's away**, a finished reply or a prompt waiting is a
  notification ("Claude · Code: done") with Open, which brings it out on
  that tab.
- **A prompt waiting** sits in its own section over the composer:
  what it wants, the command or plan in full, then Allow, the CLI's own
  "don't ask again" and Deny (Approve / Keep planning for a plan), numbered for
  Alt+1 to 3; Alt+Enter is the first. A question's options are boxes with what
  each means, picked by a click or Alt+number, over a field for another answer.
  It names the tab's provider, and reads "1 of 3" when more wait behind it.
- **Composer:** attachments as chips (hover reads Remove), the slash
  commands matching a / typed at the start (↑↓ pick, Tab or Enter take:
  /clear, /new, /model, /mode, /past, /keys and /compact, then the CLI's own),
  the box (Enter sends, Shift+Enter a new line, Ctrl+L, Ctrl+N or /clear
  start over), then 󰐕 (Area, Window, Screen, Paste, Selected), the model
  (the one running when left on Default), reasoning and Code's mode as menus
  (↑↓ move, Enter takes; Shift+Tab steps the mode without its menu), what it's doing (pulsing) or the context used, Send or
  Stop. The controls wrap onto another line when space is tight; Send and
  Stop stay at the right, and long model and attachment names elide.
- **Mockups:** both engines receive the same instruction to return self-contained
  interactive HTML artifacts; the transcript shows a card that opens a standalone
  window, opens the browser or copies the source.
- **Shell commands:** a message starting with `!` runs in the tab's folder
  without an AI turn, for either engine. Its command, output and exit status
  appear in an expanded tool row; a click can collapse it and Stop cancels it. Results accompany the next AI message.
  Typing `!` offers recent and common commands; ↑↓ selects and Tab or a click
  fills the box, while Enter runs the text in it. Recent commands persist across
  sidebar reloads. Attachments stay queued for that message. Commands run as the user, independently
  of the AI's permission mode, and each starts a fresh shell.
- **Bar module** (key `claude`, the old module's, so a saved hide holds): the
  robot glyph, a spinner while it works, accent while a prompt waits or a
  reply is unread.

### Power menu and workspace grid

Appearance > Panels > Switcher blur adds the power menu's dimmed, frosted
backdrop behind ALT+Tab on every monitor. It is off by default.

Picked 2026-10-11. The power menu's list style is large rows: the icon at
title size, the action over a line saying what it does, the key in a
keycap at the end. The workspace grid (SUPER+W, picked 2026-10-21) is a
miniature of every workspace: its monitor's shape over the wallpaper,
each window drawn where it sits with its app's icon, the current one
lit; specials with windows get one too, under them the name and the
window count. Click a miniature to jump, a window to focus it; drag a
window onto another miniature to move it (its icon follows the pointer).

### Welcome

Picked 2026-12-24. Shown once, at a first login (`Settings.fresh`): a centred card in
three steps, LOOK (every look as a tile, and Shade, applied at once), KEYS (four, read
from binds.lua) and NEXT (rows into Settings). Nothing opens it again.

### Brightness flyout

Each bar's brightness module is the monitor under it: over DDC/CI when the
monitor answers (`DdcBrightness`), else the backlight. The flyout's
heading is that monitor's level, then a labelled slider each (the model
name, this bar's monitor first and marked, the built-in panel last), then
Night Light.

### Cooling

Desktops only (`services/Cooling.qml`). Cooling is a fan icon inside the system
tray, with the same ordering, drawer, pin and hide controls as app icons. Left
click opens the cooling flyout; right click opens its tray menu. It turns
the alert colour only when the CPU or GPU reaches 85 °C. The flyout is as
picked above. Fan names come from the machine's `fan-names.json` in the
state directory, never the repo.

### VPN

Once a server's imported, the VPN is an icon in the system tray beside Cooling,
with the same tray controls. Lit while up, dim while off, the alert colour
while the server doesn't answer. Left click opens the VPN flyout, middle
click connects or disconnects, right click opens its tray menu.

### Clock flyout

- The time large (`fontHero`, the seconds quieter) and the whole date sit
  in their own section at the top.
- **Tabs**, one shown at a time, picked from a segmented strip in its own
  section under it: **Month**, **Today** (it reads **Day** once another day
  is picked) and **Timer** (it reads **Timer ●** while one runs).
- Picking a day in the month switches to that day's events.
- The Refresh row sits under the events, in its own section.
- Timer tab: the time large (`fontHero`) with what it is underneath, then the
  minute stepper and the chips.

### Control Centre

Redesigned 2026-11-14 from the interactive mockups: Dashboard for the
Linux styles, Split for Pane, and an Apple-style mosaic for Glass. Device
controls share `ControlCentreDetails`; Appearance, Bar Widgets and Power
remain in `ControlCentre`. Detail content scrolls when it cannot fit below
the bar, resets to the top on page changes, and keeps Pane's navigation visible.

- **Bar button:** left click opens home, right click opens on Power,
  middle click locks. Opening directly on Power retains that initial page.
- **Header (Linux and Pane):** the Arch mark, user@host over the system's
  name and uptime, then Settings, Lock and Power. It remains above the pages.
  Application search belongs to the launcher (Pane also has taskbar search).
- **Quick controls** (`ControlCentreHome`, Pane's Overview and Solid's Home,
  2026-12-23): volume and brightness, the six switches, now playing when there's
  a track, then the screen tools as chips.
- **Pane Split:** the quick controls on Overview, beside persistent
  navigation for Overview, Network, Bluetooth, Sound, Display, Focus, Power,
  Appearance, Bar Widgets and Screen tools. The selected row has the style's
  tick. Category changes replace only the right-hand content.
- **Glass mosaic** (`ControlCentreGlass`): no account banner or search.
  Connectivity has Wi-Fi, Bluetooth and VPN (Airplane when no VPN is imported),
  beside Focus and Night Light. Keep Awake and Capture sit below; Display and
  Sound have capsule sliders and device links. A media card appears with a
  track. Battery, Appearance and Power form a quiet footer. Discs toggle;
  labels open focused detail pages in the same flyout. Game Mode is in Focus,
  profiles are in Power, and Bar Widgets is reachable through Appearance.
- **One frame for the tabbed styles** (2026-12-23, `ControlCentre.tabbed`: every
  style but Pane, Glass and Ubuntu; picked for Terminal over a side rail, details
  opening in place and the crumb, then carried to the rest): a narrow panel with
  the name and uptime on the top line, the pages as icon tabs under it on every
  page (`CcTabs`, Home first, the open one with its name), hairlines in place of
  headings, and Apps, Screenshot, Settings and Lock as an icon strip at the foot
  (`CcFoot`); the top line always shows the uptime, whatever is hovered. Bar Widgets
  finishes Look; looks and long choices go three to a line. Pane has its
  navigation, Glass and Ubuntu their own headers, so they have neither strip.
- **Homes by style** (picked 2026-12-10, `Theme.ccHome`; only Home differs):
  Channel the **Strip** (`ControlCentreStrip`: the switches beside two upright
  levels, then now playing); Terminal the **Console** (`ControlCentreConsole`:
  levels named as on the bar, then the switches, `CcSwitchRow`, with their icon on
  an accent block while on and their state in words); Solid the quick controls;
  Double, Islands, Ruled and Bevel the **Instrument** (`ControlCentreInstrument`:
  CPU, RAM, temperature and battery as full fills, the switches two across, the
  levels, now playing). Pane keeps the Overview, Glass its mosaic, Ubuntu Quick
  Settings. Not built: the Console's j/k/space keyboard navigation.
- **Shared parts:** one `CcLevels` (volume and this display's brightness) and one
  `CcSwitches` for the flyout; `CcSwitchList`, `CcMedia`, `LevelRow`, `SegLevel`,
  `VerticalLevel`. Only the page on show is built (`CcPart`).
- **Power page** (picked 2026-12-23 over smaller two-line boxes, a plain list and two
  columns; not Glass or Ubuntu): the battery, one-line boxed actions (`PowerRow`, the
  caption at the right; Reboot's boot targets are icon buttons at its end, named in
  the caption on hover, two clicks each), then the power profile at the foot.
- **Pages:** where there are no tabs or navigation the breadcrumb reads `CONTROL CENTRE › NETWORK` (or the relevant
  page); its first part returns home. Network includes radio, networks,
  passphrase entry for new secured networks, rescan, disconnect, Ethernet, VPN
  servers and Airplane. The first eight networks show initially; Show all reveals
  the rest. Bluetooth lists paired devices and can scan and pair;
  scans started here stop when leaving the page or closing. Sound has volume,
  mute, output and input selection and microphone mute. Display controls this
  monitor's DDC brightness or the backlight, with Night Light and Warmth.
  Unsupported hardware has an empty state or disabled control. Every
  page's Settings is a gear at the top right, as on a module flyout (picked 2026-12-24,
  `ControlCentre.settingsPage`): on the page's heading, or on the account line under the
  tabs. Device pages' own buttons fill the line (`FlyoutChipLine`). Focus has Quiet, Keep Awake and
  Game Mode. Screen tools lists capture tools and the standalone windows.
- **Taskbar search** (Pane, `BarSearchFlyout`): the taskbar's box opens its
  app and Settings results. Arrows walk it, Enter opens, Escape clears then
  closes. Other styles use the launcher for app search.
- **Appearance** (picked 2026-12-24 over cards, tiles and paired buttons): every look
  as a palette on one line, its name above it (`CcTitle`; the hovered one's while
  pointing); the wallpapers in one line that scrolls sideways, opening at the current
  one, shuffle fixed at its end (`WallpaperStrip`, Settings' Desktop tab too); then one
  list, every control the same width (`controlWidth`): Style, Colours, Intensity (while
  they come from the wallpaper), Bar and Animations step with 󰅁 󰅂, then See-through and
  Font size. Reset is an icon on the title line (two clicks).
- **Bar Widgets:** each group as joined strips that always fill the line, dim while
  hidden (`ModuleStrip`); a click hides or shows a module, hover names it. Arrange on the
  bar (the bar's edit mode, where order and the centre anchor are set) and Reset are
  icons on the title line.
- **Power:** the power menu's actions and Restart Shell as full-width rows with a
  short note each; Log Out, Reboot and Shut Down take a second click
  ("Click again", alert text for 3 s). Reboot's chevron shows the
  one-off reboots (Windows, BIOS) as a chip region under the list.

## Desktop widgets

Clock, weather, now playing and system stats on the desktop. Each card has
its own ground whatever the style: square, a white hairline edge (22%)
round an evenly see-through black (35%), no shadow, no blur
(`desktop/WidgetCard.qml`); what's on it follows the style: the content in the palette's inks (textStrong,
text, subtext, the accent lifted on a dark palette) and bold, with a tight halo in the base colour
round every mark, the shell font (Appearance > Type),
nothing under 13px. A `PanelFrame` in the style's frame and panel tone
was tried and dropped, as were a feathered shade
with no edge and a top-to-bottom fade were tried and dropped. Each is its own
surface on the layer under the windows (`desktop/DesktopWidgets.qml`),
named outside the shell's blur rule. Off until turned on in Appearance >
Panels > Desktop Widgets.

- **Type** (`WidgetCard`): past each widget's one large figure (the time,
  the temperature, the uptime) three sizes, caption 13, body 14, title 16,
  with bold text and figures. A widget leads with a caption (`WidgetCaption`:
  spaced bold capitals in the accent: the day, the place, the player, the
  note, the host); the stats' labels and the groups' heads are captions
  too, dimmed where the accent would be noise.
- **Sizes sit on one grid** so they line up: small is one unit square
  (164px at the base text size), medium two units and the 16px gap wide,
  large two by two. Two smalls and a gap are a medium's width.
- **Where they start:** the clock in the bottom left corner with the
  weather a gap beside it, the stats top right, the music bottom right,
  flush with the screen's edges (no margin, like conky).
  A moved one is stored as fractions of the room the screen leaves it
  (`WidgetPlacement.js`), so one on an edge stays on it.
- **Edit mode** (right-click the desktop > Edit widgets, right-click a
  widget, Placement in Settings, `qs ipc call widgets edit`): the screen
  dims under the bar and the widgets come over everything, outlined. Drag
  one anywhere; it snaps to the other widgets (in line, or a gap beside),
  the middle, the thirds and the margin in from each edge, an accent line
  showing which. The picked one has an accent ring and a toolbar: size
  (S, M, L), Move to another screen, Hide. A sticky note has no S, M, L:
  an accent dot on its corner drags it to any size (at least a unit wide
  and 0.6 high, inside the margin), catching on the grid's widths and
  heights; the size is kept in card units with its place. The shelf under the bar adds
  back hidden ones, Resets places, and is Done (or Escape). The edit chrome
  is the style's, like the bar's edit mode.
- **The desktop's menu** (right-click bare desktop, at the pointer): Edit
  widgets, New sticky note, Next wallpaper, Desktop settings. A full-screen surface under
  the widgets takes the right-click.
- **Clock:** the day in the accent over the time, its seconds small beside it; medium adds the month,
  ISO week and this week as a strip with today lit, large the whole month.
- **Weather:** where, the temperature, the sky and today's high and low;
  medium adds five days as columns, large the next day's temperature as a
  curve (rain as faint bars, the sky every 3 hours) and five days as rows
  with their range against the week's.
- **Music:** the art (dimmed while paused), the player in the accent, the
  track, the shell's `Meter` as the progress (click to seek) and the
  media flyout's transport chips (`FlyoutChip`) with transparent grounds; the Stats bars are `Meter`s too;
  with no player it says Nothing playing and offers the last one.
- **Sidebar** (`desktop/DesktopSidebar.qml`, Appearance > Panels >
  Sidebar): a conky-style column flush with the primary display's right
  edge, from the bar to the foot, on a ground of its own (black at 50%, a white
  hairline on its left); the same inks and halo, the shell's font,
  body 16. An Info section leads with the distro mark, host and OS, then
  kernel, uptime, boot time and Hyprland version when known.
  The following sections use the shell's `FlyoutHeading` (mark, case and
  rule as Appearance sets them): CPU, GPU, RAM, Drives, Network, Fans and
  Battery. Label and value lines follow `InfoRow`, with the shell's `Meter`
  in the level colour beside their labels and the alert colour from 85%.
  CPU has a meter for each core in two columns. Short process lists and sparklines give context to the
  current readings; network rates and totals are paired to save room. A
  section or line the machine can't fill is left out. It always fits the
  height: the sections spread out to fill it, or the whole column scales
  down when they'd run past. It takes no input, and the widgets' room on
  that screen stops short of it. While it's on, the System window's
  sampling runs.
- **Sticky notes:** any number, each a Notes tab (SUPER+N) pinned to the
  desktop; every note lives in the Notes window, where 󰐃 on a tab pins or
  unpins it. On the desktop: the title in the accent, + for a new note
  beside it (under, else over, else to the left), × to unpin it (it stays
  in the window), the text under it to type in (the surface takes the
  keyboard once clicked into and keeps it wherever the pointer goes, until
  a click lands off it or Escape; input.lua's click event lets it hand the
  keys back when Hyprland wouldn't; hovering never takes them, since it asks
  for the keyboard only from the press on). New ones also come from the
  desktop's menu (where the click was) and edit mode's shelf (the middle).
  Their places live in notes.json with the tabs. The first starts a gap
  under the stats. Notes support bold, italic and struck text; the Notes
  window has formatting chips and both editors accept Ctrl+B, Ctrl+I and
  Ctrl+Shift+X. Existing plain notes are converted when edited.
  A note is text or a checklist (`NoteChecklist`: a box to tick, rows to
  type in, Enter for a new row, Backspace on an empty one removes it). The
  window's Text / List chips and the sticky's 󰄬 switch it; the other side's
  content is kept, and a list made from text takes its lines. The window
  keeps Pin and Delete (two clicks when it has text) under the note, and
  tabs only show the title, a 󰄬 for a list and a dot while pinned.
- **System info:** a head of the distro's mark in the accent beside the
  host (bold) and a dimmed line, over a hairline rule. Medium: the system
  and kernel under the host, then uptime, packages and local IP as three
  captioned figures. Large: the user and uptime under the host, then a
  System group (OS, kernel, WM, packages, IP) and a Hardware one (CPU, GPU,
  memory), dimmed labels and their values lined up past the widest.
  Small: the mark, then the host over the uptime and when it booted. What
  doesn't change is read once; packages (pacman's database) and the IP
  once a minute. Starts top left.
- **Stats:** a bar each for CPU, GPU (Cooling, desktops with nvidia-smi),
  memory, temperature and the root disk, label left and value right (over
  the bar when small); large adds the last minute of CPU and the memory and
  disk in use. The bars step each second, unanimated, so the surface draws
  once a second; the disk is read every 30s. CPU and
  temperature are the mean of the last five seconds, GPU of the last two
  readings, like the System window's. A missing
  reading drops its bar.

## Settings pages

Every page sets `sectioned: true` on its `SettingsPage`. The System
window's pages (`SystemPage`) and the Keybinds window (the same page as
Settings') are laid out the same way.

- **The windows' design language** (Settings, and the shared parts System
  and Keybinds use; picked 2026-12-10 from the whole-app "Settings,
  modern" mockup): text in the system font (`uiText` on the window,
  `Theme.textFont(QsWindow.window)`; previews of the shell keep its own
  via `shellFont` / `shellStyle`). Sections are open, unframed
  (`SettingsPage.openSections`), under the style's own headings: its mark,
  case, font and rule, as in the flyouts (2026-12-23; quiet ones before).
  Hairlines run between rows. One
  setting to a line, never two across. Controls sit in one fixed column
  (`fit(300)`) at the right and the label takes the rest; a row with no
  control gives its label the full width. On/off is always a switch, a
  set of on/offs is chips; switches, sliders and System's levels are drawn
  by the style, as in the flyouts (2026-12-23); more than four choices is a dropdown
  (`FlyoutSegmented.asDropdown`). A choice of modes that each want saying
  is radio rows (`SettingsRadio`). Pictures sit on a full-width stage
  above their rows (`SettingsPicture`). A setting that does nothing as
  things are set hides, here and in search (2026-12-24): `Settings.unused`
  (`services/SettingsUse.js`) is the one list of them, by style and by the
  choices that idle them, and a field asks it by its key
  (`SettingsField.useKey`). Each setting has one row in one place, and a
  number is a slider (`SlideControl`); steppers are for times and a number
  beside another control. No status cards: a
  page's on/off is its first row, and buttons for the page as a whole sit
  on the title line (`SettingsPage.actions`).
- **Header:** no description under the page's name.
- **Notes and empty states:** a note under a heading is one line of
  `SettingsNote` (`alert` for a problem); an empty list is a disabled
  `FlyoutRow`, as in the flyouts. No paragraphs.
- **Window frame** (Settings, System, Keybinds; picked 2026-10-11): one
  title bar line (`WindowHeader`): the accent bar, the name with the
  hostname quieter after it, and Close (the style's chip). While a sub-page is open the name
  is a link back to its parent (`linked`).
- **Settings' structure** (picked 2026-10-30, round one A): no Home. One
  flat sidebar of short pages under headings (Connections, Device, Look,
  Apps, System), the search box at its top; it opens on the last page used
  (Network the first time). Appearance is one page with six tabs
  (2026-10-30, below); Window Rules has its own row under Apps
  (2026-12-10; Shape › WINDOWS still links to it); the lid is
  on Battery & Idle. Old page names still open (`aliases`: theme, bar, …
  → appearance and the tab now holding them; `open("appearance/bar")`
  opens a tab).
- **System's Home** (picked 2026-10-18): System opens on Home, one pane
  with no sidebar: every page as a full-width tile (`WindowHome`,
  `HomeRow`) in a centred column (`fit(760)`), under group headings, each
  group one framed block with hairlines between tiles. A tile: the icon in
  the accent, the name over what's inside, what it's reading now on the
  right (CPU, Memory and Network add their minute as a small graph), a
  chevron, under its four headline cards.
- **A page** (Settings and System; picked 2026-10-18): one framed panel
  split by a hairline: the pages on the left (`WindowSidebar`, `fit(260)`),
  the open page on the right. The sidebar groups the pages under
  headings; a row is one line, `fieldHeight` tall: the page's icon,
  its name, and what it's set to or reading now at the right in its
  colour, eliding first (`SettingsSectionRow.oneLine`; only live values,
  no descriptions, short enough to fit). The page on show is drawn as the
  style's chosen segment (`ChoiceFace`, 2026-12-23). System's sidebar starts
  with Home. The page opens under its icon (lightened accent) and name
  at `fontTitle` (`WindowPageTitle`), the page's `actions` at the right.
- **Page layout:** open sections showing every row: nothing folds behind
  More or Advanced, and no status card (2026-12-10).
- **Search** (Settings): the box at the top of the sidebar. Typed into,
  the sidebar lists the hits under a RESULTS count in place of the pages
  (the page beside it stays). With the box focused and nothing typed, the
  arrow keys walk the pages, opening each at once; with a query they walk
  the hits. The hit the arrow keys are on has the hover fill and tick.
- A Repeater's Column that holds its own heading and rows sets
  `isSectionGroup: true` and `sectioned`, so its rows get sections as if
  they sat in the page.
- A heading sharing its line with a control (Copy specs, the CPU / MEM
  sort) sits in an item marked `isSectionBreak` and `sectioned`; the
  control takes the heading's `lift` so the two stay level.

- **Tabs:** one segmented strip at the top, an icon and a name per tab
  (names elide when tight), replacing the page heading and description.
- **Sections:** in the windows, open (above); elsewhere each group of rows
  between headings sits in its own frame (`SectionRuns`) where the style has them.
- **Hints:** one line, eliding if needed. Write them short, at most about 42
  characters ("Frames, chips and dividers"), with no lists of every choice.
- **Appearance's tabs** (picked 2026-10-30: tabs C, strip A, preview A,
  sections B): one page, the tabs grouped by what they change, in the
  segmented strip under the page's name. Colour (SCHEME: look, palette,
  shade; ACCENT; WINDOW BORDERS; WALLPAPER), Shape (STYLE with the finish;
  SPACE: density and the shell's and windows' gaps; GLASS: see-through,
  window opacity, dim, blur; WINDOWS: corners, shadow, the Window Rules
  row), Bar (BAR with the layout zones; MODULES with a subhead per
  module; MUSIC AND TRAY), Panels (POPUPS; LAUNCHER; OVERLAYS; DESKTOP
  WIDGETS), Motion (SPEED; ANIMATIONS: window animation, flyouts open) and
  Type last (SHELL FONT; HEADINGS; APPS: system font, icons, cursor; both
  font lists hold every installed font). No status
  card. Every section shows all its rows. Cut in the 2026-10-31 round: Text on the
  accent (Auto decides), Your mark (a mark set before stays on the Mark
  list), Colours from it (Palette does it). While anything differs from the baseline, the changes
  bar (`ChangesBar`, picked 2026-10-18) floats at the page's foot
  (`SettingsPage.footer`): "N changed from …", Review (the list opening
  above it, with Undo all and Factory reset), Save as default, Reset. A
  changed field's ● names the value it puts back when hovered.
- **Colour tab** (picked 2026-10-31, B "palette workshop" for every
  section): SCHEME is Palette (the look's own or the wallpaper's), Look
  (a dropdown, each look by name with its greys and accent as a strip;
  2026-12-10), Shade and
  Intensity while the wallpaper palette is on, then the palette in use as
  a ramp: the ten greys, a gap, accent, good and alert, each a swatch
  with its name and hex (a dot on one set apart from the look's own). A
  click on a grey, good or alert opens its hex under the ramp. Accent is
  one row of round swatches (the look's own first, the presets, your own,
  None); your own opens Custom accent (hex), Hue and Lightness in place
  under it (2026-12-10). Then Level colour. WINDOW BORDERS:
  Focused border and Unfocused border, each with a swatch of the colour
  it comes to before its choice (the hex row under it on Custom), then
  Border width. WALLPAPER: the image's name and the previous, shuffle and
  next arrows on the heading, the images on one line that scrolls
  sideways with each series' name where it starts, Series, New wallpaper,
  Fit and Folder. Series (picked 2026-12-24, over chips) is picture tiles
  (`SeriesTiles`), All first and wide enough that no row is left part full;
  images outside the picked series are dimmed on the line, in the Control
  Centre too. A series not downloaded isn't shown.
- **Shape tab** (picked 2026-10-31, A "live canvas" for every section):
  the live preview of two windows on top follows every change. Numbers
  are sliders with their value at the end (`SlideControl`, via
  `NumberSlider`, `HyprInt`, `HyprPercent`), written when the
  drag ends. STYLE: the style tiles
  (`StyleArt`, picked 2026-12-24 over modules, a module with its flyout and
  controls: each style's own panel, its frame, heading mark and slider, in
  washes of the text colour and the accent with no ground behind, so they
  read on any page), Roundness, then
  Finish as toggle chips at the row's end (`StyleChips`: the
  style's own options that change how it draws, the shared Shadows, Shaded
  grounds and Heavy lines it can use, Plain last).
  SPACE: Density as four tiles drawing a list at each preset (moving a
  dial off every preset reads Custom), Spacing, Row height, Window gaps,
  Edge gaps. GLASS: See-through, both opacities, Dim unfocused and Blur
  as switches, each followed by its sliders. WINDOWS: Window corners,
  Window rounding, Window shadow, Tab bar, the Window rules row.
- **Panels tab** (picked 2026-10-31, C "preview beside"; the picture
  moved above on 2026-12-10): no pinned preview; each section is its own
  picture (`PanelArt`: the wallpaper, a strip of bar, the section's panels
  drawn small as set) on a stage over its settings (`Beside`). POPUPS: Notification popups, Level popup
  (not while the clock's island shows levels), Flyout width. LAUNCHER: Launcher layout as ten small-screen
  tiles (`LauncherArt`, three across) over the picture, then position (for
  the layouts without their own place), Launcher details, Rows shown. OVERLAYS: Window switcher, Switcher windows, Workspace
  overview, Power menu, Backdrop, Overlay dimming (with Dim).
- **Workspace overview, Spread** (picked 2026-12-25, after macOS's Mission
  Control; no style's stock): the whole screen, over the blurred wallpaper
  whatever Backdrop says. Every workspace is a picture in a row along the
  top, all of them and the scratchpad while it has a window; under it the
  current one's windows, their real pictures, glide from where they sit to
  side by side (`OverviewSpread`, placed by `Spread.js`), and glide back on
  the way out, at Window speed. The pictures are stills from when it opens.
  Names show on hover. A window hidden with SUPER+C or SUPER+D is there too.
  Clicking a workspace spreads it and stays; clicking it again, a window or
  the ground leaves. Grid and One row stay a panel (`OverviewGrid`).
  DESKTOP WIDGETS: each widget as a switch, Sidebar, Placement.
- **Motion tab** (picked 2026-10-31, B "timeline" for both sections):
  SPEED is the Animations dial (Off, Fast, Normal marks). ANIMATIONS is a
  ruler in ms over a track per part (`SpeedTrack`): Window speed,
  Workspace speed and Shell speed, each a lane whose accent bar is as long
  as that part's animations take now (its base ms, times Animations, times
  its own percent), its end dragged to set the percent in 25s, written on
  release; how flyouts open is a dropdown at the end of its track. The window
  animation tiles follow, playing while hovered. With Animations off only
  the dial shows.
- **Live preview (Appearance):** pinned above the rows on every tab, showing
  what that tab changes (`LivePreview.kind`), except Panels, which draws
  its own beside each section: the bar and a flyout
  (Colour, Type), the whole bar a little larger (Bar), the launcher in its
  layout (Panels), two windows with their borders, corners, opacity and
  dimming (Shape, Motion). Built from the real components (`ModuleFrame`, `PanelFrame`,
  `FlyoutHeading`, `Slider`, …) over the wallpaper, so it follows every
  setting and can't drift from the shell.
- **Bar tab** (picked 2026-10-31, A "click the bar" for every section; the
  Layout section dropped, as the bar's own edit mode arranges modules):
  the live preview draws the whole bar with each module as it's set
  (`LivePreview.Pick`, `ModuleArt`), and a click on the Control Centre,
  workspaces, open windows, tray, clock or music picks it
  (`page.barModule`), its chip showing open. BAR: Position, Bar shape,
  Bar chips, Layout (`StyleChips`: the style's options tagged `bar`, such
  as its own module order or a Dock), Height, Icon size and Module padding
  as sliders, Level numbers, App icons, Separators, Centre anchor. Under it a section named after the
  picked module holds all of that module's settings: its style tiles,
  sliders and on/off as switches. A search for one of a
  module's settings picks that module.
- **Lock Screen:** four sections (picked 2026-10-18), Lock now on the
  title line. BACKGROUND has a live preview of the lock screen on a stage
  over Background, Blur and Dim. CLOCK has Clock, Clock size and Clock
  place a row each; under the clock's
  hint is the line as it will read, its parts as chips. FINGERPRINT (picked
  2026-10-20) has the unlock switch, then two drawn hands (`FingerHands`)
  whose fingers are the buttons: lit when enrolled, a dark one enrolls and
  fills from the palm as the touches pass (the Fingers hint counts them,
  Cancel beside it), a lit one removes in two clicks. LOCKING holds the
  grace period, then the lid under a LID subhead.
- **Visual pickers:** a choice judged by eye (Style, Workspaces, Open
  windows, Clock, Control Centre icon, Visualizer, Launcher layout, Power
  menu, Window animation; `ModuleArt` draws the pictures) is a grid of tiles
  (`SettingsTiles`), four across, or three when each tile is a small
  screen; `across` moves to the nearest number that fills every row, so no
  tile is left alone on the last one. Each tile draws what its value does; the current one has an
  accent ring. Numbers are sliders, and on/off is a switch.
- **Spot pickers:** a place on the screen (where notification popups
  appear) is a small screen with a spot per choice, drawing the thing
  where it is (`PopupSpot`), on a stage over its rows.
- **Which pages are tabbed:** only Appearance. Every other page is one
  page with sections; prefer that over tabs.
- **Window Rules** (picked 2026-10-18, 1B 2B 3B 4B 5A): the Apps list
  holds every app with a rule or a remembered size, under two subheads:
  ALWAYS THE SAME (its rule is Float, Full or On top) and REOPEN AS LEFT
  (everything else). Its rows carry the app's icon,
  a good-coloured dot while it has a window open, and how it opens in
  words (Filled, Fullscreen, 21% × 43%, Float 960×540). A row opens in
  place: Name (what it matches as the hint, the pencil, Remove rule),
  Opens (As left · Float · Full · On top), Workspace, for As left
  First time (Own size · Filled) and Last left with Forget, a note on
  what the choice does, and Size for Float and On top. An app with only a
  remembered size gets its rule on its first change. Add a rule… is the
  last row, as Other network… is. Popups and dialogs is its own section:
  Block their window, Open over it and Remember sizes, then the rules
  matched by title. Workspace layouts are segments
  per workspace.
  No reordering: new rules go on top of the file.
  The tab showing has white text on its accent fill, never dark. Two tabs at least, each with more than one row; a page
  whose sections are short stays one page. Tab content is `SettingsTab`.
- **Rows that open in place:** a row whose action needs more input (a
  network's passphrase, a hidden network)
  opens a block under itself, set in by an accent rule down its left side
  (`SettingsIndent`), and takes the accent tick while open. Not a prompt elsewhere on the page.
- **Marks that line up:** icons at a row's end that repeat down a list (a
  network's lock and strength) go in `FlyoutRow.trailingIcons`, one fixed
  cell each, so every row's marks sit in the same columns.
- **Copyable values:** an address worth pasting elsewhere is a
  `SettingsValue` with `copyable`: hover fills it, a click copies it, and it
  reads Copied in the good colour for a moment.
- **Long lists:** the ten most useful rows, then a "Show all N" row.
- **Connection pages** (Network, Bluetooth, VPN): the connection's on/off
  is the page's first row, a switch whose hint says the state
  (2026-12-10). Batteries are bars (`BatteryBars`), never rings; Wi-Fi
  networks and VPN servers are rows, never cards.
- **Network:** LINKS: the cable and Wi-Fi as rows (icon, name, In use on
  the one carrying the traffic, what it's doing; Wi-Fi's switch at
  its row's end), a click picking whose readings show under them as
  copyable `StatChip`s (Interface, IP address, Gateway, MAC, Speed, and
  Signal and Band for Wi-Fi). Then one IN RANGE list with Rescan on its
  heading: the joined network first (tagged Joined), saved ones (Saved),
  each row's strength as a word beside the bars, Other network… last.
  SAVED rows: where it is, security and when it last joined as the hint,
  Auto-join and Forget (two clicks) as chips.
- **Devices:** a section per kind of thing: PHONE (a card with the
  phone's name, how it's joined and its battery, and Mirror, Screenshot,
  Ring and Send file as chips on it; pairing over Wi-Fi under it), PHONE
  LINK, HEADSET (a card, then only the settings headsetcontrol says it
  has; a level reads — until one is picked, as the headset can't say),
  WIRELESS (UPower's batteries), DRIVES (a row per drive with Eject, its
  filesystems set in under it with Open and Mount / Unmount) and USB (a
  row per device, its kind and speed as the hint, its vendor:product id
  copyable).
- **Bluetooth:** the Bluetooth row (Off, or how many are connected) first;
  ADAPTER, last, holds Discoverable (counting down to BlueZ's timeout,
  Visible for 2:59) and Pairable, shown while Bluetooth is on. YOUR DEVICES: a row
  per paired device (type icon, name, kind and state, the battery as a
  level at the end) that opens in place: Connect / Disconnect, the battery
  bars (L, R and Case for earbuds), Name, Reconnect by itself, the address
  (copies) and Remove (two clicks); Pair a new device… is the last row and
  starts a scan (2026-12-10). Scan sits on the IN RANGE heading, its icon
  turning while it runs; devices in range are rows with Pair at the end,
  the unnamed behind a last "Show N unnamed" row.
- **VPN:** the VPN row (connected to which server and for how long, or
  Off and the server it would use) first. WHAT GOES THROUGH IT: Route
  (qBittorrent only · Everything), Kill switch (with
  Everything), Connect at login. SERVERS, Import on the heading: a row per
  server (name, country, 󰓢 when it forwards a port, Remove on hover; a
  click connects). QBITTORRENT: Forwarded port with Copy, then Only over
  the VPN.
- **Display** (picked 2026-10-18, 1B 2B 3B 4B 5A): with one display, THIS
  DISPLAY is a card (type icon, name, connector, what it's running) with
  its settings straight under it, nothing to open: Resolution (a dropdown,
  native marked), Refresh rate (segments, or a readout when there's one),
  Scale (100–200% segments, the hint saying what it looks like) and
  Rotation; an off display shows one Status line. With several, the
  ARRANGEMENT picture comes first (every display to scale, one that's off
  dashed to the left; dragging arranges, a click picks whose settings
  show, the picked one has an accent ring), with Extend / Duplicate,
  Primary and Reset workspaces; the section under it is named after the
  picked display, a segmented strip of names over its settings. Then
  EVERY DISPLAY: Vibrance and Variable refresh. A mode, scale or rotation
  change waits in a bar floating at the page's foot (`SettingsPage.footer`):
  Keep this?, Revert / Keep, and an accent line draining as the 15 s run
  out. Every change writes a rule for that display alone, so nothing on
  the page names hl.monitor() rules.
- **Notifications** (three sections, picked 2026-10-18), Open history on
  the title line: STATUS is Do Not Disturb (why and until when as its
  hint), History (the count, Clear all in two clicks), then Quiet hours
  (the switch; on, a midnight-to-midnight strip with the window filled and
  a marker at now, then Starts and Ends). POPUPS has the spot picker on
  its stage over Position (and Send a test) and Group by app, then a HOW
  LONG THEY STAY subhead: Normal, Low priority and Critical, a dropdown
  each. APPS: each app in the history is a row with its Popups switch; a
  silent app's notifications go straight to the history (critical ones
  still pop up).
- **Audio** (picked 2026-10-18, 1B 2B 3B 4A 5A): OUTPUT and INPUT each
  open on the default device as a card (its icon, plain name, where it is,
  Default) with its Volume under it; the other devices follow as rows
  (type icon, name, where it is as the `note`, its level or Muted), a
  click making one the default. Outputs with nothing plugged in aren't
  listed. Every level is a mute button (red while muted, `IconButton
  .warn`), the slider (grey while muted) and the percent. CHANNELS:
  Game, Chat and Media each a Volume field, then ChatMix (the dial's
  `BalanceMeter` between Game's and Chat's icons). PLAYING and
  RECORDING are a mixer, one row an app however many streams it plays
  (its level the loudest's, its moves all of them): each app's icon (`Audio.appIcon`), name over what it's playing,
  and on the right the channel or output it plays on (a dropdown, the
  channels first, moved with pactl)
  and its level; nothing opens.
- **Startup** (two sections, picked 2026-10-18): WHEN THE PC STARTS, then
  AT LOGIN. Your entries are fields with the app's icon
  (`SettingsField.image`), the command or comment as the hint, the switch
  and Remove (asking Remove Spotify?). Add an app… is the list's last row
  ("nothing of yours yet" after it while the list is empty) and opens a
  search with the matching apps under it, with their icons; a click adds
  one. A FROM PACKAGES subhead lists only the entries that can run here
  and that no user service already runs (unless one is on), its note
  counting the ones left out; ones for other desktops aren't shown at all.
- **File Types** (picked 2026-10-18): the common kinds sit under four
  subheads (WEB AND MAIL, FILES, MEDIA, DOCUMENTS); each is a field whose hint says what it
  covers (Links and web pages), or which of its types have no default,
  with a dropdown of apps and their icons (`SettingsDropdown.iconFor`).
  The dropdown offers the apps that declare the kind's main type; the
  others that could open it sit behind its last entry, Other apps that
  can open it (N)…. Office documents, spreadsheets, presentations and
  calendar invites are common kinds too. Every type is a search with a
  Show all N types row; each type is a row named in words (Markdown
  document, its type small) with its app, opening to the apps that can
  take it, the current one ticked.
- **Terminal** (two sections, picked 2026-10-18): TERMINAL has the app
  first, Alacritty or Ghostty as segments, then a preview of it on the
  left (the wallpaper through the background at the opacity, the prompt
  with the path pill then ❯ in the look's colours at the font size, the
  cursor's shape and blink) with Font size and Cursor beside it. The
  opacity is the panels' (`Theme.panelOpacity`), with no row here; Cursor
  is Block · Beam · Underline with the blink switch beside it. Font size
  and cursor are written to both terminals. BASH ALIASES: each alias is a
  row, its command lined up in a column after the name
  (`FlyoutRow.labelColumn`), that opens to the name and command with
  Save, and Remove alias in two clicks; Add an alias… is the last row.
- **Date & Time:** Network time heads the page (its hint whether it's
  synchronised; 2026-12-10). Time zone is a row (the city and offset as
  its note) that opens to a search by city, country or abbreviation; each
  place shows its time now and offset, and a click sets it. A zone set by
  an old alias (US/Eastern) offers its current name. Hour format's hint
  reads the time as it will look, and a strip of weekday letters in First
  day of the week's hint line (`SettingsField.hintExtras`) shows where the
  calendar's week starts.
- **Software Update** (three sections, picked 2026-10-18: STATUS,
  PACKAGES, UPKEEP), Check now and Update now on the title line: STATUS
  opens on Packages (the count at the right, when it last checked and the
  last upgrade as its hint). Singularity's Repository row follows in it
  says how far the clone is behind its upstream (and local commits, which
  disable Update since update.sh only fast-forwards), then a row naming
  packages the pull would install, then the incoming commits, newest first
  with their time, ten then Show all N. Check for updates' hint says
  when the next check runs, and Include the AUR how many AUR packages there
  are. PACKAGES has a PENDING subhead only while updates wait (the card
  says when there are none); each pending package is one row (package icon, name, the version
  change as its note with the moving part brighter, repo or AUR at the
  end); Ignore takes the end on hover (`FlyoutRow.actionText`, a chip that
  acts on one click, for what's easily undone). Ten, then Show all N.
  Under an IGNORED subhead, ignored packages are rows saying what each holds back, with Stop
  ignoring on hover; Ignore a package… is the last row and opens a search
  of installed packages. Upkeep holds Orphaned packages and Reclaimable
  space, whose Clean up asks with the size first.
- **Input** (picked 2026-10-18, 1A 2A 3A 4B 5B): each keyboard layout is a row (its name in words, the
  variant or code as the note, Main on the first of two or more) that
  opens to its Variant as a dropdown in words, Make it the main one and
  Remove; Add a layout… searches evdev.lst by name or code. kb_layout and
  kb_variant are always written together. The common XKB options are
  named: Caps Lock key and Compose key dropdowns, and Switch layouts with
  (segments) once there are two layouts; the rest of kb_options is Other
  XKB options, whose hint shows the whole string, at the end of the
  keyboard section. Repeat delay and rate,
  Pointer speed (a tick at the device's own speed) and Scroll speed are
  levels written when the drag ends, with a Try it field for the repeat.
  Focus follows mouse is four tiles drawing two windows, the keyboard's in
  accent and the wheel's dashed: Click, Always, Hover scrolls, Apart. The
  touchpad's rows are grouped by `SettingsSubhead` (Clicking, Scrolling
  and typing) inside the one section, a row each, and every hint says what the current setting does.
- **Keybinds:** one page, no tabs: your binds, then SUGGESTED (the
  presets you don't have yet; Show added brings the rest). Each
  bind is one line (keycaps, the description, a lock on the few that
  can't be edited; the command shows once it's opened) and opens in
  place: the editor (Keys with Record, Does as Command or Lua, Description,
  Options, Section, Delete asking first), or for a locked one what it runs,
  why, and Open at line N. Lua actions are editable; one over several
  lines is kept as written. Each group ends with Add a bind…, its section
  chosen. Press keys beside the search looks a combo up by pressing it,
  showing the bind on it or offering Add a bind on it. The search and the
  lookup filter both lists; the ticked-presets bar sits under the list.
  SUGGESTED is one row per pack (picked 2026-10-18: what it's for, how
  many of its binds are left to add) that opens to its tick boxes with
  Tick all; a search or lookup opens them all.
- **Power & Idle** (picked 2026-10-18, 1B 2A 3B 4B 5B): one POWER section:
  the battery card (charge large, then state, time left, the Custom band
  and health) over a full-fill level chip of the charge (in Custom the
  resume-to-stop band sits on it and its ends drag, in steps of 5), then
  the profiles as radio rows (icon, name, what it does; 2026-12-10) and
  Charging. WHEN IDLE: a timeline of the steps (each step's icon at its
  time, muted when off) whose dots drag to set the time, snapping to the
  times on offer; then a row per step with its time as a dropdown (1 min
  to 1 h, then Never, which comments its block out of hypridle.conf with
  `#~ `). Suspend on battery and plugged in share one Suspend row, a
  battery and a plug mark before their two dropdowns.
- **Look tiles** open the Colour tab: each look drawn in its own colours
  (panel, bar, text, hint and accent pill), its description as the hint.
  The changes strip alone shows what's changed.
- **Each style keeps its own saved default** (`userDefaults`, by style),
  holding the style's settings and never the colours: Save as default and
  Reset act on the style in use only, and a style never saved resets to its
  stock (`Styles.stockOf`). Picking a style lands on its default.
- **Changes are counted from `Settings.defaults`**: the style's default for
  its settings, the look as designed for the colours. Undo, Undo all,
  Reset and the fields' ● marks go back to the same values.

## System window

Laid out like the open Settings pages (`SystemPage`, 2026-12-10): no
frames, the style's headings, one fact or row to a line with hairlines between
(`InfoRow`); a page keeps its one-line subtitle, as it holds facts (the
CPU model, RAM installed, drives' free and total). Only the CPU threads
and the sensors stay two across, as levels.

- **Home:** four cards (CPU, Memory, Temp, Battery; `HomeFigures`), each
  with its last minute as a line over its level (`StatCard.history`;
  temperature drawn from 30 °C), then the tiles in four groups: Status
  (Health), Running, Devices, This machine. SystemStats samples only while
  the window is open, so the graphs start empty and fill over the first
  minute. Only the Health tile says something needs a look (its count,
  red for a problem); there's no banner. No Overview page.
- **Processes in a page's summary:** process CPU is a share of the whole
  machine with a small level (`ProcessTable.machineShare`). A row is an
  app: its processes grouped (`ProcessGroups`), ×N after the name. Every
  row has End (two clicks, End <name>? in the row): it ends every process
  in the group, TERM then KILL for any left after 2s; another user's
  (󰒃) goes through pkexec. The row leaves at once and a line under the
  table says Ended <name> or Couldn't end <name>.
- **Health** (picked 2026-10-18): a status card heads it (the count or
  All clear, when the checks ran, Check again; no subtitle over it), then
  TO LOOK AT (problems, worst first, each with its fix) and PASSING, each heading carrying its count and left out when empty. A fix that deletes
  or switches something off (clean, disable) asks first. A row can carry
  more than one fix: Shell log offers View, Dismiss (hides the lines there
  are now until new ones appear) and Fix with Claude (Claude Code in the
  repo, handed those lines).
- **Head cards:** a System page that has one answer opens on it in a
  `HeadCard` (glyph, the answer large, a line or two, the page's actions
  at its end), straight under the page's title.
- **CPU** (picked 2026-10-18): the card (how busy, average and peak
  clock, temperature and profile) with the minute's graph at its right;
  threads as levels two across; DETAILS a fact to a line (load and its
  per-thread figure, the governor, Power profile a row into Settings, then
  the silicon facts); heaviest processes as a share of the machine
  with All processes under them.
- **Memory:** the card (in use, of what, available, swap) with the
  minute at its right; BREAKDOWN: the stacked strip with its parts under
  it, then swap and writeback under a subhead; the largest processes sorted by memory.
- **Processes:** a NOW card (threads, runnable, who it runs as, the
  machine's CPU, memory and load), then the full table with CPU as a share
  of the machine and its level, a search over the apps above it, the
  heaviest 18 with Show all N under them, then the terminal tools, each
  saying what it shows.
- **Storage:** the card (free on /, how full, reading and writing) with
  the minute at its right; the subtitle says the drives' free of total;
  filesystems as levels with free of size, then under a DRIVES subhead
  All drives and each drive as levels with free (of its mounted
  filesystems) of its size; Upkeep as on Software Update (Health's
  orphans and reclaimable space, Clean up asking with the size); tools.
- **Network:** the card (the network's name, rates, signal in words and
  dBm, traffic since the link came up, the minute and Settings at its
  right); the connection a fact to a line, then each interface a row under a
  subhead (In use badge, its address as the note) opening to its
  addresses; tools.
- **Power:** the card (charge and state, draw and time left, capacity
  against new, Settings on it) over the charge as a full-width level;
  BATTERY a fact to a line, then the pack under a subhead with its wear as its
  own level; the profile segments with their one-line point; SESSION with
  Idle and lid into Settings, Suspend asking first and the history.
- **Hardware:** the card (the machine's name, CPU and RAM, GPU, Copy specs
  on it) over the identity; GRAPHICS AND AUDIO: the GPU, the
  displays and (under a subhead) the audio output as rows into their
  Settings pages; the ten hottest sensors as levels two across, then Show
  all N, fans as rows; input devices (named as Hyprland matches
  them); tools.
- **Config:** the repository as the card (its name and branch, what's
  uncommitted, the last commit; git status, Terminal and Editor on it);
  FILES: a search that matches name, purpose or path, then the files in
  one section, a subhead per group, the folders last; logs.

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
| Tab on show | accent fill, no chevron | Settings tabs, `FlyoutSegmented` |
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
  the user pick. When a choice is made, record it here.
