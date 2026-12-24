#!/usr/bin/env bash
# Singularity - icon tiles for newly installed Steam games and apps
# ~/.config/singularity/game-tiles.sh, run by game-tiles.path
#
# From the repo this file lives in: tools/game-tile.py --all tiles the games for
# Rounded, then tools/icon-sets.py tiles fills the gaps in the installed icon sets.
set -uo pipefail

repo=$(git -C "$(dirname "$(readlink -f "$0")")" rev-parse --show-toplevel) || exit 0
python3 "$repo/tools/game-tile.py" --all
exec python3 "$repo/tools/icon-sets.py" tiles
