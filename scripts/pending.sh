#!/usr/bin/env bash
# What an update leaves for you to do, one "KIND<TAB>TEXT" a line; nothing when
# this machine is fully up to date. update.sh ends with it, and System › Health
# and Settings › Software Update show it (health-scan.sh).
#
#   install  the installer's package step changed since install.sh last ran
#   setup    any other step of it did, or a file it puts in / or builds:
#            install.sh --setup does those, without the packages
#   sidebar  the chat sidebar's process started before its files last changed
#
# New packages in packages/*.txt aren't here: update.sh installs them.
# --record [setup], from install.sh once a run (with --setup) has finished: the
# installer as it is now is done.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

record=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/installed
packages=scripts/install/packages.sh

# "SUM  FILE" for all that a run does; scripts without comments and blank
# lines, so only a change to what they do counts
sums() {
  local file
  for file in install.sh scripts/install/*.sh scripts/apps/*.sh; do
    if [[ -f $file ]]; then
      printf '%s  %s\n' "$(sed -E '/^[[:space:]]*(#|$)/d' "$file" | sha256sum | cut -d' ' -f1)" "$file"
    fi
  done
  for file in system scripts/apps/*.c dotfiles/hypr/.config/hypr/{alttab-relay.cpp,display-curve.c}; do
    if [[ -e $file ]]; then find "$file" -type f -exec sha256sum {} +; fi
  done
}

if [[ ${1:-} == --record ]]; then
  mkdir -p "${record%/*}"
  now=$(sums)
  # setup leaves the packages alone, so a change to their step stays due
  if [[ ${2:-} == setup ]] && old=$(grep -F "  $packages" "$record" 2>/dev/null); then
    now=$(grep -vF "  $packages" <<<"$now"; echo "$old")
  fi
  printf '%s\n' "$now" > "$record"
  exit 0
fi

kind='' changed=()
if [[ -f $record ]]; then
  while read -r sum file; do
    if grep -qxF -- "$sum  $file" "$record"; then continue; fi
    if [[ $file == system/* ]]; then
      # there already, or one this machine did without before
      if cmp -s "$file" "/${file#system/}"; then continue; fi
      if [[ ! -e /${file#system/} ]] && grep -qF -- "  $file" "$record"; then continue; fi
    fi
    if [[ $file == "$packages" ]]; then kind=install; else kind=${kind:-setup}; fi
    changed+=("${file##*/}")
  done < <(sums)
else
  kind=setup
fi
if [[ -n $kind ]]; then
  command=./install.sh
  if [[ $kind == setup ]]; then command+=' --setup'; fi
  if (( ${#changed[@]} )); then
    names=$(printf '%s\n' "${changed[@]}" | sort -u | head -n 3 | paste -sd, | sed 's/,/, /g')
    if (( ${#changed[@]} > 3 )); then names+=", …"; fi
    printf '%s\trun %s: the update changed %s\n' "$kind" "$command" "$names"
  else
    printf '%s\trun %s once, to be sure all of it is set up\n' "$kind" "$command"
  fi
fi

qs=dotfiles/quickshell/.config/quickshell
if [[ -d $qs/sidebar ]] && pid=$(pgrep -u "$UID" -of '^qs .*/AiHost\.qml$'); then
  started=$(stat -c %Y "/proc/$pid" 2>/dev/null || date +%s)
  if [[ -n $(find "$qs/AiHost.qml" "$qs/sidebar" "$qs"/services/{Ai,*Session}.qml "$qs/scripts/ai.py" \
      -type f -newermt "@$started" -print -quit) ]]; then
    printf 'sidebar\tlog out and back in for the new version of the chat sidebar\n'
  fi
fi
