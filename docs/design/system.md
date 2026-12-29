# System window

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
