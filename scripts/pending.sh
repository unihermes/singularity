#!/usr/bin/env bash
# What an update leaves for you to do, one "KIND<TAB>TEXT" a line; nothing when
# this machine is fully up to date. update.sh ends with it, and System › Health
# and Settings › Software Update show it (health-scan.sh).
#
#   setup    system/ has files that are new or changed since install.sh last
#            finished: only it copies them to /, as root
#   sidebar  the chat sidebar's process started before its files last changed
#
# --record, from install.sh once it has finished: system/ as it is now is done.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

record=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/system-files
sums() { [[ ! -d system ]] || find system -type f -exec sha256sum {} + | sort -k 2; }

if [[ ${1:-} == --record ]]; then
  mkdir -p "${record%/*}"
  sums > "$record"
  exit 0
fi

changed=()
while read -r sum file; do
  target=/${file#system/}
  if cmp -s "$file" "$target"; then continue; fi
  if [[ -f $record ]]; then
    if grep -qxF -- "$sum  $file" "$record"; then continue; fi
    # one this machine did without before is left out again; a new one may be for it
    if [[ ! -e $target ]] && grep -qF -- "  $file" "$record"; then continue; fi
  elif [[ ! -e $target ]]; then
    continue
  fi
  changed+=("${file##*/}")
done < <(sums)
if (( ${#changed[@]} )); then
  names=$(printf '%s\n' "${changed[@]}" | sort -u | head -n 3 | paste -sd, | sed 's/,/, /g')
  if (( ${#changed[@]} > 3 )); then names+=", …"; fi
  printf 'setup\trun ./setup.sh to install changed system files (%s)\n' "$names"
fi

qs=dotfiles/quickshell/.config/quickshell
if [[ -d $qs/sidebar ]] && pid=$(pgrep -u "$UID" -of '^qs .*/AiHost\.qml$'); then
  started=$(stat -c %Y "/proc/$pid" 2>/dev/null || date +%s)
  if [[ -n $(find "$qs/AiHost.qml" "$qs/sidebar" "$qs"/services/{Ai,*Session}.qml "$qs/scripts/ai.py" \
      -type f -newermt "@$started" -print -quit) ]]; then
    printf 'sidebar\tlog out and back in for the new version of the chat sidebar\n'
  fi
fi
