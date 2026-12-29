# Versions

`X.YY.ZZ`: major, minor, bug fix. `scripts/version.sh` prints the current one, and
`scripts/version.sh COMMIT` any since 3.01.

- **Major**: a redesign, or a change to how the whole shell is set up or used.
- **Minor**: a new feature, such as a page, module, style or layout.
- **Bug fix**: everything else. It counts itself, a commit at a time; commits that only touch
  docs or tools don't count.

`VERSION` holds the major and minor. `scripts/version.sh minor` (or `major`) moves it on; commit it
with the feature, along with a row here.

Versions before 3.01 were worked out afterwards from the commit history. "Last" is the final bug-fix
number each reached.

| Version | Last | Date | Commit | What's new |
|---|---|---|---|---|
| 3.04.00 | | 2026-12-28 | | Sidebar: conversation redrawn, with steps that fold and a searchable History |
| 3.03.00 | 3.03.22 | 2026-12-25 | `8a097c29` | Sidebar: Google Antigravity |
| 3.02.00 | 3.02.01 | 2026-12-25 | `d43d10a7` | Workspace overview: Spread, every window side by side |
| 3.01.00 | 3.01.02 | 2026-12-25 | `0f587974` | Version numbers, at the top of Settings |
| 3.00.00 | 3.00.16 | 2026-12-24 | `905236d9` | Welcome card on first login |
| 2.15.00 | 2.15.22 | 2026-12-24 | `2fbbd5cf` | Wallpaper series, picked in the installer |
| 2.14.00 | 2.14.03 | 2026-12-24 | `8fe4deb7` | A light half for every look |
| 2.13.00 | 2.13.84 | 2026-12-23 | `111cb413` | Control Centre: Terminal's layout for other styles |
| 2.12.00 | 2.12.23 | 2026-12-23 | `4dde2003` | Terminal style redrawn as a plain status bar |
| 2.11.00 | 2.11.21 | 2026-12-12 | `7ffbbcff` | Sidebar: Hermes, and tools for every engine in Chat |
| 2.10.00 | 2.10.69 | 2026-12-09 | `bc0d9b5c` | Launcher: Activities layout |
| 2.09.00 | 2.09.17 | 2026-12-05 | `3779a9b0` | Ubuntu style |
| 2.08.00 | 2.08.01 | 2026-12-05 | `ee812b75` | Installer menu with optional apps and kernels |
| 2.07.00 | 2.07.71 | 2026-11-16 | `63a4f46f` | Claude: notification sounds |
| 2.06.00 | 2.06.32 | 2026-11-15 | `efe53830` | App menus on the bar |
| 2.05.00 | 2.05.30 | 2026-11-14 | `279042ea` | Flyouts redesigned module by module |
| 2.04.00 | 2.04.83 | 2026-11-07 | `0cc4439c` | Notes: checklists and a window layout |
| 2.03.00 | 2.03.89 | 2026-11-06 | `0abad6fe` | Glass takes a macOS look with a Dock, Pane (then Ledger) a Windows one |
| 2.02.00 | 2.02.29 | 2026-11-03 | `09d72c8f` | Sidebar: Ollama |
| 2.01.00 | 2.01.78 | 2026-11-01 | `0692bc69` | Control Centre redesigned as tiles |
| 2.00.00 | 2.00.88 | 2026-10-30 | `9c94088d` | Styles carry their own defaults; a look is only its colours |
| 1.16.00 | 1.16.11 | 2026-10-30 | `7090a63b` | Settings pages in cards |
| 1.15.00 | 1.15.77 | 2026-10-24 | `5841e4b8` | Devices module: phone, mouse and headset |
| 1.14.00 | 1.14.30 | 2026-10-24 | `9f662e9f` | Drives module for USB drives and SD cards |
| 1.13.00 | 1.13.07 | 2026-10-24 | `d410815e` | Desktop widgets and right-click menu |
| 1.12.00 | 1.12.06 | 2026-10-24 | `ccf29651` | Claude sidebar |
| 1.11.00 | 1.11.06 | 2026-10-23 | `c997f025` | Screen recording and instant replay |
| 1.10.00 | 1.10.62 | 2026-10-21 | `f21dd44e` | Audio: Game, Chat and Media channels |
| 1.09.00 | 1.09.27 | 2026-10-20 | `bc29dd55` | Flyouts redesigned to one set of rules |
| 1.08.00 | 1.08.65 | 2026-10-18 | `2f0c3ac6` | Settings and System pages redesigned |
| 1.07.00 | 1.07.65 | 2026-10-16 | `8573fd6d` | Flat style, with a taskbar |
| 1.06.00 | 1.06.31 | 2026-10-11 | `bb49b4c8` | Window Rules: one Apps list, remembered sizes |
| 1.05.00 | 1.05.53 | 2026-10-09 | `adac984e` | Separate laptop and desktop installs |
| 1.04.00 | 1.04.78 | 2026-10-05 | `c00692d5` | Software Update pulls Singularity itself |
| 1.03.00 | 1.03.56 | 2026-10-03 | `dee0ee6c` | Keybinds: one page, binds edited in place |
| 1.02.00 | 1.02.59 | 2026-10-02 | `f428b33d` | One Style in place of thirty shape settings |
| 1.01.00 | 1.01.08 | 2026-10-01 | `4738d9f4` | Appearance page redesigned |
| 1.00.00 | 1.00.16 | 2026-10-01 | `47fd1ec3` | Singularity becomes the one shipped look |
| 0.10.00 | 0.10.17 | 2026-09-30 | `356afe68` | Tray: a drawer with pinned icons |
| 0.09.00 | 0.09.26 | 2026-09-30 | `c5a95c68` | Night Light and Do Not Disturb on a schedule |
| 0.08.00 | 0.08.67 | 2026-09-27 | `ee306b28` | Zoom, Fold, Rise and Drop window animations |
| 0.07.00 | 0.07.20 | 2026-09-26 | `546bb01c` | Settings can be carried to a new machine |
| 0.06.00 | 0.06.77 | 2026-09-24 | `54808c9a` | Settings: Software Update page |
| 0.05.00 | 0.05.01 | 2026-09-24 | `6b037207` | Settings: Lock Screen page |
| 0.04.00 | 0.04.48 | 2026-09-22 | `2895adb6` | Settings: Network and Bluetooth pages |
| 0.03.00 | 0.03.05 | 2026-09-22 | `fead3270` | Launcher: file search and a calculator |
| 0.02.00 | 0.02.05 | 2026-09-18 | `3800235f` | Quickshell launcher in place of wofi |
| 0.01.00 | 0.01.41 | 2026-09-10 | `7c04cc67` | First install scripts and Hyprland setup, as Neutrino |
