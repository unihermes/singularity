# Bar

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
- **Stacked clock:** its two lines are sized to the bar's height less a margin
  (`Theme.stackLineHeight`), so they line up with the chips beside them.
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
