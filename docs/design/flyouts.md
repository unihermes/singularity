# Flyouts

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

## Flyout layouts (picked 2026-10-20)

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

- **Control Centre:** card + rows (picked 2026-10-21): see
  [control-centre.md](control-centre.md).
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
  The flyout: where things stand as a card with ↻ (and Update on Home) at
  its end, over every page; icon tabs with counts (`PageTabs`, picked
  2027-01-01): Home, a tile per kind, then Repositories, AUR, Singularity
  and Clean up, each with its list and its action (Update N packages, Pull
  now, Clean up, two clicks). VPN has the same tabs. Volume, Network and Clock
  have a segmented strip instead (`FlyoutSegmented.tabs`, asked for
  2027-01-01): every tab named, equal widths, the open one's accent filling
  the strip's height, the strip as wide as the section frames; Battery's
  power profiles fill the same way (`flush`). Turned down: the heading and card as one
  line, Home as rows, a foot strip.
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
- **Notifications**: see [sidebars.md](sidebars.md).
- **Notification popups** (picked 2026-10-25): title first, the app's
  icon beside it and the age and close at the right; the text under the
  title. Buttons show while the pointer is on it: Copy for a one-time code
  (lit, else Open is), Open, the app's own, Open link for a link in the
  text, and ··· for Copy text, Silence the app and Notification settings.
  Grouped by app, the older ones are a line each under the newest (title,
  text, age), a click opening that one.

## Module and flyout pass (picked 2026-11-14)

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

## Brightness flyout

Each bar's brightness module is the monitor under it: over DDC/CI when the
monitor answers (`DdcBrightness`), else the backlight. The flyout's
heading is that monitor's level, then a labelled slider each (the model
name, this bar's monitor first and marked, the built-in panel last), then
Night Light.

## Cooling

Desktops only (`services/Cooling.qml`). Cooling is a fan icon inside the system
tray, with the same ordering, drawer, pin and hide controls as app icons. Left
click opens the cooling flyout; right click opens its tray menu. It turns
the alert colour only when the CPU or GPU reaches 85 °C. The flyout is as
picked in the layouts above. Fan names come from the machine's `fan-names.json` in the
state directory, never the repo.

## VPN

Once a server's imported, the VPN is an icon in the system tray beside Cooling,
with the same tray controls. Lit while up, dim while off, the alert colour
while the server doesn't answer. Left click opens the VPN flyout, middle
click connects or disconnects, right click opens its tray menu.

## Clock flyout

- The time large (`fontHero`, the seconds quieter) and the whole date sit
  in their own section at the top.
- **Tabs**, one shown at a time, picked from a segmented strip in its own
  section under it: **Month**, **Today** (it reads **Day** once another day
  is picked) and **Timer** (it reads **Timer ●** while one runs).
- Picking a day in the month switches to that day's events.
- The Refresh row sits under the events, in its own section.
- Timer tab: the time large (`fontHero`) with what it is underneath, then the
  minute stepper and the chips.
