# Singularity

A complete Arch Linux desktop: [Hyprland](https://hypr.land), a shell built with
[Quickshell](https://quickshell.org), and one theme across all of it.

![The Singularity desktop](.github/assets/desktop.jpg)

- **One shell.** Bar, launcher, Control Centre, notifications, lock screen, greeter,
  desktop widgets and an AI sidebar that belong together.
- **Settings for everything.** Displays, sound, network, power, keybinds, window rules and
  startup apps, with no config files to edit.
- **Ten styles.** From a plain text bar to a floating dock, each with its own shape, font and
  layout, in any colours or the wallpaper's.
- **Themed apps.** GTK and Qt apps, terminals, Neovim and the browser follow the shell's colours.
- **Fits the machine.** Laptop or desktop; drivers and fixes are installed only where the
  hardware is found.

## Install

You need a fresh Arch **Minimal** install with `sudo`, a network connection, and systemd-boot
or GRUB. Run it as your user, not root:

```bash
sudo pacman -S --needed git
git clone --filter=blob:none --sparse https://github.com/unihermes/singularity.git ~/singularity
cd ~/singularity && ./install.sh
```

A menu opens first. The base desktop is always installed; beyond it only Floorp, a few tools
the shell uses, its fonts and the wallpapers are picked for you, and everything else is yours
to add. The wallpapers come in series, and only the ones you keep are downloaded. When it is
done, reboot and pick **Hyprland** in the greeter.

Keep the clone: the configs are links into it. To see what would happen without changing
anything, run `./install.sh --dry-run`. [docs/INSTALL.md](docs/INSTALL.md) has every option,
what the installer changes on your system, and how to undo it.

## Use

| Keys | Opens |
|---|---|
| `CTRL + SPACE` | Launcher |
| `SUPER + Return` | Terminal |
| `SUPER + ,` | Settings |
| `SUPER + K` | Keybinds (editable) |
| `SUPER + I` | AI sidebar |
| `SUPER + L` | Lock |
| `SUPER + SHIFT + E` | Power menu |
| `Print` | Screenshot |

The logo on the bar opens the Control Centre, and each part of the bar opens its own panel.

![Settings, on the Appearance page](.github/assets/settings.jpg)

## Update

`./update.sh`, or Settings › Software Update, pulls the latest version, relinks the configs and
installs packages that were added. It says when
`./install.sh` should run again too. Your settings and local changes are kept. In a clone with
changes of its own it also commits them and pushes what is ahead; `git config
singularity.autoCommit false` and `git config singularity.autoPush false` turn that off.

Versions are major.minor.bugfix: [what each one brought](docs/VERSIONS.md).

## Your settings

The repo holds the stock setup. What you change is kept apart from it:

| What | Where |
|---|---|
| Everything set in the shell | `~/.local/state/singularity/` (delete it to start over) |
| Your own Hyprland config | `~/.local/state/singularity/custom.lua`, run last |
| Per-monitor fixes | `~/.local/state/singularity/display-fixes.lua` |
| Shell additions | `~/.bashrc.local` |

Settings also edits local copies of `binds.lua`, `hypridle.conf`, `hyprlock.conf`, the terminal
configs and `.bash_aliases`. Delete one and run `./link.sh` to go back to stock.

## Troubleshooting

- **No greeter:** check that `ly@tty2.service` is enabled, that nothing else owns
  `display-manager.service`, and that the default target is `graphical.target`.
- **Back at the greeter after login:** Hyprland exited. On a TTY (`CTRL+ALT+F3`) run
  `Hyprland`, then `hyprctl configerrors`.
- **No bar:** run `quickshell` in a terminal to see the error.
- **The install stopped:** the details are in `~/.local/state/singularity/install.log`.
  Rerunning is safe.
- **Anything else:** run `~/.config/singularity/diagnose.sh`, or open System › Health.

## Development

Start with [CLAUDE.md](CLAUDE.md) (layout, conventions, testing) and
[docs/CHECKS.md](docs/CHECKS.md). Saving a QML file reloads the running shell.
