#!/usr/bin/env bash
# The tools the shell needs that aren't installed, one "TOOL PACKAGE" a line,
# for diagnose.sh and the System window's Health page (health-scan.sh).
set -uo pipefail

source "$(dirname "$(readlink -f "$0")")/platform.sh" || exit 1

# whether install.sh's choices left a package out
declined() { grep -qsxF -- "-$1" "${XDG_STATE_HOME:-$HOME/.local/state}/singularity/install-choices"; }

need() { command -v "$1" &>/dev/null || printf '%s %s\n' "$1" "${2:-$1}"; }

need hyprctl hyprland
need quickshell aur/quickshell-git
need grim
need slurp
need wl-copy wl-clipboard
need wpctl wireplumber
need notify-send libnotify
need stow
need matugen
need fd
declined cava || need cava
if has wifi; then need iwctl iwd; need iw; fi
if has backlight; then need brightnessctl; fi
