# Settings pages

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
- **Terminal** (three sections, two picked 2026-10-18): TERMINAL has the app
  first, Alacritty or Ghostty as segments, then a preview of it on the
  left (the wallpaper through the background at the opacity, the prompt
  with the path pill then ❯ in the look's colours at the font size, the
  cursor's shape and blink) with Font size and Cursor beside it. The
  opacity is the panels' (`Theme.panelOpacity`), with no row here; Cursor
  is Block · Beam · Underline with the blink switch beside it. Font size
  and cursor are written to both terminals. FASTFETCH: its logos as tiles,
  each drawn in the look's colours. BASH ALIASES: each alias is a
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
