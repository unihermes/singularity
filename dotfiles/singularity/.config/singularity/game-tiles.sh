#!/usr/bin/env bash
# Singularity - Rounded icon tiles for newly installed Steam games
# ~/.config/singularity/game-tiles.sh, run by game-tiles.path
#
# Runs tools/game-tile.py --all from the repo this file lives in.
set -uo pipefail

repo=$(git -C "$(dirname "$(readlink -f "$0")")" rev-parse --show-toplevel) || exit 0
exec python3 "$repo/tools/game-tile.py" --all
