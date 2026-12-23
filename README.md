# Singularity

Arch + Hyprland (Lua config) + a Quickshell (QML) shell, themed as one system.
Turns a fresh Arch **Minimal** install into a finished desktop.

![The Singularity desktop](.github/assets/desktop.jpg)

## Install

Needs Arch with `sudo`, systemd-boot or GRUB, and a network connection. Run it as
your user, not root. On a desktop it adds CachyOS's repository and boots the
`linux-cachyos` kernel by default, keeping the stock `linux` as a fallback (Settings ›
Login & Startup switches between them); a laptop stays on the stock kernel. The
checklist's Preset row switches between the laptop and desktop profiles.

```bash
sudo pacman -S --needed git
git clone --recurse-submodules https://github.com/unihermes/singularity.git ~/singularity
cd ~/singularity && ./install.sh
```

Keep the clone: the configs are symlinked from it. Reboot and pick **Hyprland** in the
greeter. Every step is idempotent, so rerunning is safe.

- `./install.sh desktop|laptop|auto` picks the profile (first interactive run asks).
  It is saved in `~/.local/state/singularity/machine`. Profiles are in
  `dotfiles/singularity/.config/singularity/profiles/`; hardware-specific packages and
  fixes install only where the hardware is found (`scripts/hardware.sh`).
- `./install.sh --plan [profile]` previews the selection without changing anything.
- On a terminal, `./install.sh` opens a menu first: kernels, apps (optional extras from
  `packages/extras.txt` included), shell extras, fonts and boot/system steps. Choices are
  saved in `~/.local/state/singularity/install-choices`, which `update.sh` follows too.
  `./install.sh --dry-run` shows the menu and what would be installed, changing nothing.
- `./setup.sh` sets up a system that already has its packages: dotfiles, helpers, DKMS modules,
  boot images, caches and services, with the saved choices. Nothing is installed or upgraded.
- `./link.sh` links the dotfiles only (no packages, services or sudo).
- `./update.sh` pulls (keeping local commits and uncommitted changes), relinks and installs newly listed packages.
- Packages: `packages/pacman.txt`, `aur.txt`, `desktop.txt`, `laptop.txt`, `extras.txt`,
  `hardware/<capability>.txt`. Root-owned files: `system/`.

## Use

| Keys | Opens |
|---|---|
| `SUPER + ,` | Settings |
| `CTRL + SPACE` | Launcher |
| `SUPER + Return` | Terminal |
| `SUPER + K` | Keybinds (editable) |
| `SUPER + L` | Lock |
| `SUPER + SHIFT + E` | Power menu |
| `Print` | Screenshot |

The Arch logo on the bar opens the Control Centre; each module opens a flyout.

## Your settings

The repo is the stock setup; changes made on a machine never show up in `git status`.

- Shell state lives in `~/.local/state/singularity/` (delete it to reset).
- Files Settings rewrites (`binds.lua`, `hypridle.conf`, `hyprlock.conf`, terminal
  configs, `.bash_aliases`) are local copies `link.sh` seeds from
  `dotfiles/singularity/.config/singularity/*.defaults.*`. Delete one and run
  `./link.sh` to go back to stock.
- Your own Hyprland overrides go in `~/.local/state/singularity/custom.lua` (run last),
  shell additions in `~/.bashrc.local`.
- Per-monitor fixes go in `~/.local/state/singularity/display-fixes.lua`.
- The greeter shows only on the largest monitor; smaller ones join at login. To also
  keep it off a same-size monitor, add `video=<connector>:d` to the kernel command line.
- Codex notifications: set `notify = ["python3", "<home>/.config/singularity/codex-notify.py"]`
  in `~/.codex/config.toml`.

## Development

Start with `CLAUDE.md` (architecture, checks, conventions) and
`python3 tools/context.py [path]` for a compact source map. Configs are symlinks into
the repo, and saving a QML file reloads the shell. `link.sh` installs the pre-commit
hook that runs the checks in `tools/`.

## Troubleshooting

- **No greeter:** check `ly@tty2.service` is enabled, nothing else owns
  `display-manager.service`, and the default target is `graphical.target`.
- **Back at the greeter after login:** Hyprland exited. From a TTY (`CTRL+ALT+F3`) run
  `Hyprland`, then `hyprctl configerrors`.
- **No bar:** run `quickshell` in a terminal to see the QML error.
- **Boot menu:** hidden; hold `Space` at the firmware logo. `BOOT_VERBOSE=1 ./install.sh`
  shows boot messages.
- **Anything else:** run `~/.config/singularity/diagnose.sh`, or open System → Health.
