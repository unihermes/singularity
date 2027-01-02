# Control Centre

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
  the heading (2027-01-01; a card for the name was turned down), the name and uptime on the line under it, the pages as icon tabs under it on every
  page (`CcTabs` on the shared `PageTabs`, Home first, the open one with its name), hairlines in place of
  headings, and Apps, Screenshot, Settings and Lock as an icon strip at the foot
  (`CcFoot`); the name's line always shows the uptime, whatever is hovered. Bar Widgets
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
  monitor's DDC brightness or the backlight, with Night Light and Warmth,
  and turns the touchscreen off (`Touchscreen`; only where there is one).
  Unsupported hardware has an empty state or disabled control. Every
  page's Settings is a gear at the top right, as on a module flyout (picked 2026-12-24,
  `ControlCentre.settingsPage`): on the page's heading, or on the CONTROL CENTRE heading over the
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
