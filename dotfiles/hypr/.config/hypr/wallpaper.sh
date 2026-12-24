#!/usr/bin/env bash
# Singularity - wallpaper
# ~/.config/hypr/wallpaper.sh
#
#   wallpaper.sh            at login: the saved wallpaper, or a random one from
#                           the saved series when shuffle is on or nothing is
#                           saved yet
#   wallpaper.sh set PATH [MODE]  show PATH now, fitted by MODE (swaybg's
#                           fill, fit, center or tile; the saved one if left out)
#   wallpaper.sh list       every image in wallpapers/, one per line, as
#                           SERIES<tab>TITLE<tab>PATH. A series is a folder in
#                           there, titled by series.tsv or its own name; an
#                           image beside them has neither.
#   wallpaper.sh current    the image swaybg is showing
#
# The choice is in wallpaper.state (key=value, no jq needed), written by
# Wallpaper.qml.
set -euo pipefail

# relative to this script's real location, so the repo can live anywhere
wallpaper_dir="$(realpath -m "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../../../../wallpapers")"
state="${XDG_STATE_HOME:-$HOME/.local/state}/singularity/wallpaper.state"
# the image on screen, for hyprlock.conf's background
current_link="${XDG_STATE_HOME:-$HOME/.local/state}/singularity/current-wallpaper"

list() {
  local path key title
  local -A titles=()
  while IFS=$'\t' read -r key title _; do titles[$key]=$title; done \
    < <(grep -v '^#' "$wallpaper_dir/series.tsv" 2>/dev/null || true)
  while IFS= read -r path; do
    key=${path#"$wallpaper_dir"/}
    if [[ $key == */* ]]; then key=${key%%/*}; else key=''; fi
    title=''
    if [[ -n $key ]]; then title=${titles[$key]:-${key//[-_]/ }}; fi
    printf '%s\t%s\t%s\n' "$key" "${title^}" "$path"
  done < <(find "$wallpaper_dir" -maxdepth 2 -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort)
}

# locate PATH -- PATH, or the image of that name in wallpapers/ when it has moved
locate() {
  if [[ -z $1 || -f $1 ]]; then echo "$1"; return; fi
  list | cut -f3 | awk -v name="/${1##*/}" 'substr($0, length($0) - length(name) + 1) == name && !n++'
}

# saved KEY -- its value in wallpaper.state, empty when there is none
saved() { sed -n "s/^$1=//p" "$state" 2>/dev/null | tail -n 1 || true; }

# drawn PID -- true once that swaybg's surface is up on every monitor
drawn() {
  python3 - "$1" <(hyprctl -j monitors) <(hyprctl -j layers) 2>/dev/null <<'PY'
import json, sys
pid = int(sys.argv[1])
monitors, layers = (json.load(open(path)) for path in sys.argv[2:])
names = [m['name'] for m in monitors if not m.get('disabled', False)]
sys.exit(0 if names and all(
    any(layer.get('pid') == pid and layer.get('namespace') == 'wallpaper' and layer.get('alpha', 0) >= 0.99
        for level in layers.get(name, {}).get('levels', {}).values() for layer in level)
    for name in names) else 1)
PY
}

# Keep the old surface until the new one is mapped on
# every monitor. Image decoding can take longer than a fixed delay, especially
# when several wallpaper changes arrive together. The swap itself is instant
# (looks.lua); Wallpaper.qml fades the old image out over it.
show() {
  local old pid mode=${2:-$(saved mode)} ready=0
  case $mode in fill|fit|center|tile) ;; *) mode=fill ;; esac
  mkdir -p "${current_link%/*}"
  exec 9>"${XDG_RUNTIME_DIR:-/tmp}/singularity-wallpaper-${UID}.lock"
  flock 9
  old=$(pgrep -x swaybg || true)
  swaybg -i "$1" -m "$mode" 9>&- &>/dev/null &
  pid=$!
  disown
  for ((attempt = 0; attempt < 100; attempt++)); do
    kill -0 "$pid" 2>/dev/null || break
    if drawn "$pid"; then ready=1; break; fi
    sleep 0.1
  done
  if (( ! ready )); then
    kill "$pid" 2>/dev/null || true
    echo "wallpaper failed to appear on every monitor: $1" >&2
    return 1
  fi
  ln -sfn "$1" "$current_link"
  if [[ -n $old ]]; then
    kill $old 2>/dev/null || true
  fi
}

case "${1:-login}" in
  list) list ;;
  current)
    pid=$(pgrep -xn swaybg) || exit 0
    image=$(tr '\0' '\n' < "/proc/$pid/cmdline" | sed -n '/^-i$/{n;p;q}')
    found=$(locate "$image")
    # hyprlock's link follows an image that has moved
    if [[ -n $found && $found != "$image" ]]; then ln -sfn "$found" "$current_link"; fi
    echo "${found:-$image}"
    ;;
  set)
    [[ -f ${2:-} ]] || { echo "no such image: ${2:-}" >&2; exit 1; }
    show "$2" "${3:-}"
    ;;
  login)
    image=$(locate "$(saved wallpaper)")
    if [[ $(saved shuffle) == 0 && -f $image ]]; then
      show "$image"
    else
      mapfile -t images < <(list | awk -F'\t' -v series="$(saved series)" '
        BEGIN { n = split(series, keys, ","); for (i = 1; i <= n; i++) want[keys[i]] = 1 }
        { all[++a] = $3 } $1 != "" && $1 in want { some[++s] = $3 }
        END { if (s) for (i = 1; i <= s; i++) print some[i]; else for (i = 1; i <= a; i++) print all[i] }')
      (( ${#images[@]} > 0 )) || exit 0
      show "${images[RANDOM % ${#images[@]}]}"
    fi
    ;;
  *) echo "usage: wallpaper.sh [login | set PATH [MODE] | list | current]" >&2; exit 2 ;;
esac
