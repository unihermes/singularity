# Installing in detail

## Commands

| Command | Does |
|---|---|
| `./install.sh` | the whole install; on a terminal it opens the menu first |
| `./install.sh laptop\|desktop\|auto` | the same, with that profile (`auto` detects it again) |
| `./install.sh --plan` | shows the profile, the hardware found and the package lists |
| `./install.sh --dry-run` | opens the menu, then shows what would be installed |
| `./install.sh --verbose` | shows every detail instead of only logging it |
| `./setup.sh` | everything but installing packages, with the saved choices |
| `./link.sh` | links the dotfiles only (no packages, services or `sudo`) |
| `./update.sh` | pulls, relinks and installs newly listed packages, then says what is left to do |

All of them are safe to rerun. An install is logged in `~/.local/state/singularity/install.log`,
with the files it copied to `/`.

`update.sh` doesn't run the installer's steps. When an update changes one, or a file it copies to
`/`, it ends by asking for `./install.sh --setup` (or `./install.sh`, when the package step
changed), and so do System › Health and Settings › Software Update until that has run. They also
say when the chat sidebar needs a new login to pick up its changes. What each run finished with is
in `~/.local/state/singularity/installed`.

## The menu

The first row, Preset, switches between the laptop and desktop profiles (saved in
`~/.local/state/singularity/machine`). Choices are saved in `install-choices` beside it, and
`update.sh` follows them. Optional packages that are already installed show as picked; clearing
one doesn't remove it.

Picked from the start:

- **Apps:** Floorp, Xarchiver, fastfetch, Neovim's IDE extras.
- **Shell:** screenshot annotation, audio visualizer, external monitor brightness, firmware
  updates, the styles' fonts, and support for a fingerprint reader, gaming mouse or SteelSeries
  headset where there is one.
- **Wallpapers:** every series (water lilies, sea and coast, sunsets, countryside, snow and fog,
  cities).
- **Steps:** quiet boot, network through iwd and systemd-networkd, greeter, default apps, app
  integration, zram, weekly package cache cleanup and SSD TRIM.

Everything else is off until you pick it: other apps, gaming, the CachyOS kernel (which adds
CachyOS's repository), Ollama, VPN, screen recording, phone link, and the steps that change more
of the system (hibernation, hidden boot menu, boot order next to Windows, TPM setup).

`SUPER + F`, `SUPER + Z` and `SUPER + V` open Floorp, Zen and VSCodium, and do nothing until
those are installed; change them in Keybinds (`SUPER + K`).

## Wallpapers

Each folder in `wallpapers/` is a series. The README's clone command (`--filter=blob:none
--sparse`) fetches the top folder's files only; `install.sh` then downloads the rest and the series picked. A
series that is cleared is left out of the checkout (`git sparse-checkout`); pick it and rerun
`./install.sh` to get it back. In a full clone, clearing one only hides its files. A look whose
wallpaper isn't here keeps the current one.

Images of your own go in `wallpapers/`, or in a folder there to make a series of them.

## Tessera icons

The shell's default icon theme is Kora. Tessera, under Shell extras, is another: rounded-square
tiles, in [a repo of its own](https://github.com/unihermes/singularity-icons) (a 15 MB
download).
`link.sh` clones it to `~/.local/share/icons/tessera` when it is picked, or when it is the icon
theme set in Settings, and pulls it from then on (so `update.sh` does too). Clearing the choice
doesn't remove it: delete that folder.

## App integration

One step in the menu's System section covers these, each only where the app is installed. They
live in `scripts/apps/`, one file per app:

| App | What it does |
|---|---|
| Claude Code | uses the shell's theme and the fullscreen renderer, unless you chose others |
| Discord with Equicord | puts Equicord back after Discord updates itself |
| Floorp | opens new windows at full size (a config in `/usr/lib/floorp`) |
| Steam | gives new games rounded tiles in the Tessera icon theme, where that is installed |
| Thunar | shortens the names of places in its sidebar (English only), and cuts long file names in the middle in the list view, with a checkbox before each to select it; keeps the colours of selected icons; open windows follow the look and See-through as they change (four plugins in `/usr/lib/thunarx-3`) |

## What it changes on the system

Files it edits are first copied to `<file>.singularity.bak`; the ones it adds are in `system/`.

- **Boot:** options on the kernel command line, a boot entry for each extra kernel, and
  modules in `mkinitcpio.conf` where the hardware needs them. `BOOT_VERBOSE=1 ./install.sh`
  shows boot messages again.
- **Network:** NetworkManager and wpa_supplicant are disabled in favour of iwd and
  systemd-networkd, so Wi-Fi has to be joined again. Turn the step off to keep yours.
- **Greeter:** ly on tty2, and a sudo rule that lets it turn on the monitors it held off. It
  shows on the largest monitor only; to keep it off one of the same size, add
  `video=<connector>:d` to the kernel command line.
- **Groups:** you join `seat`, and `gamemode`, `docker` or `libvirt` with those packages.
- **Settings' helpers:** small root-owned programs in `/usr/local/lib/singularity`, run through
  polkit to change the default boot entry, autologin, VPN and battery charging, and to remove
  packages.
- **Hardware fixes:** each only on the hardware it is for, listed in
  `scripts/install/devices.sh`. The most noticeable is panel self refresh, off on laptops with
  Intel graphics because some panels stay black after sleep.

## Extras

Codex notifications in the shell: set
`notify = ["python3", "<home>/.config/singularity/codex-notify.py"]` in `~/.codex/config.toml`.

## Adding to it

- **A package:** a line in `packages/`. `pacman.txt` and `aur.txt` are for every machine,
  `desktop.txt` and `laptop.txt` for a profile, `hardware/<capability>.txt` for a device, and
  `extras.txt` for optional ones. A tag puts it in the menu: `#+ Section: Label` is off until
  picked, `#? Section: Label` on until cleared, `#= Section: Label` always installed.
- **A fix for an app:** a file in `scripts/apps/` with `applies` (is there anything to do?) and
  `apply`.
- **A wallpaper series:** a folder in `wallpapers/` and its line in `series.tsv`.
- **A setup step:** a `choice_add` line in `install.sh`, and `step_on NAME` where it runs.
