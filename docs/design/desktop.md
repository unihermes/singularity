# Desktop widgets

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
