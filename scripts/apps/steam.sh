# Steam: rounded icon tiles for games as they install (tools/game-tile.py).
applies() { command -v steam >/dev/null; }
apply() { systemctl --user enable --now game-tiles.path; }
