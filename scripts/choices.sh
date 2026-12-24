# Singularity - install.sh's choices: a menu of the optional packages and
# installer steps, saved to $choices_file (lib.sh).
#
# In a package list, `pkg  #? Section: Label` is on unless turned off,
# `pkg  #+ Section: Label` is off unless turned on, and `pkg  #= Section:
# Label` is always installed, listed first in its section so it's clear what
# the section already has. Packages sharing a label are one choice, and each
# section is a submenu. Plain bash, so it runs on a
# fresh install before anything else is there.

choice_keys=() choice_sections=() choice_labels=() choice_details=()
declare -A choice_state=() choice_pkgs=() choice_kind=()
# what pacman has already
declare -A choice_installed=()
# sections in this order first, any others after
choice_order=()
# the profile, when the menu should offer switching it (laptop or desktop)
choice_preset=

# choice_reset -- forgets every choice, to register them again for another profile
choice_reset() {
  local p
  choice_installed=()
  while read -r p; do choice_installed[$p]=1; done < <(pacman -Qq 2>/dev/null)
  choice_keys=() choice_sections=() choice_labels=() choice_details=()
  choice_state=() choice_pkgs=() choice_kind=()
}

# choice_add SECTION KEY LABEL DETAIL [PACKAGES] [optin|fixed] -- a choice.
# Opt-out ones are on unless the choices file has -NAME for the step or any
# package; opt-in ones off unless it has +NAME, or their packages are all
# installed already; fixed ones are always on.
choice_add() {
  local section=$1 key=$2 label=$3 detail=$4 pkgs=${5:-} kind=${6:-} p state=1 names
  names=${pkgs:-$key}
  if [[ $kind == fixed ]]; then
    :
  elif [[ $kind == optin ]]; then
    state=0
    if choice_present "$pkgs"; then state=1; fi
    for p in $names; do picked "$p" && state=1; done
  else
    for p in $names; do skipping "$p" && state=0; done
  fi
  choice_keys+=("$key") choice_sections+=("$section") choice_labels+=("$label")
  choice_details+=("$detail")
  choice_state[$key]=$state
  choice_pkgs[$key]=$pkgs
  choice_kind[$key]=$kind
}

# choice_present PACKAGES -- true when there are any and all are installed
choice_present() {
  local p
  [[ -n $1 ]] || return 1
  for p in $1; do [[ -n ${choice_installed[$p]:-} ]] || return 1; done
}

# true when the choices have installer step $1 on; one not offered here is off
step_on() { (( ${choice_state[step:$1]:-0} )); }

# choice_packages FILE... -- one choice per `#?`/`#+`/`#=` label in the lists
choice_packages() {
  local mark section label pkg
  local -A pkgs=() sect=() kind=()
  local -a order=()
  while IFS=$'\t' read -r mark section label pkg; do
    [[ -n ${pkgs[$label]:-} ]] || { order+=("$label"); sect[$label]=$section; }
    pkgs[$label]+="${pkgs[$label]:+ }$pkg"
    case $mark in +) kind[$label]=optin ;; =) kind[$label]=fixed ;; esac
  done < <(sed -nE 's/^[[:space:]]*([^#[:space:]]+)[[:space:]]*#([?+=])[[:space:]]*([^:]+):[[:space:]]*(.*[^[:space:]])[[:space:]]*$/\2\t\3\t\4\t\1/p' "$@")
  for label in "${order[@]}"; do
    choice_add "${sect[$label]}" "pkg:$label" "$label" "${pkgs[$label]}" "${pkgs[$label]}" "${kind[$label]:-}"
  done
}

# choice_save FROM TO -- writes TO as FROM's lines that belong to no choice
# offered here (another profile's), plus every choice that differs from its
# default
choice_save() {
  local from=$1 to=$2 key p line names
  local -A offered=()
  for key in "${choice_keys[@]}"; do
    for p in ${choice_pkgs[$key]:-$key}; do offered[-$p]=1 offered[+$p]=1; done
  done
  mkdir -p "${to%/*}"
  {
    if [[ -f $from ]]; then
      while IFS= read -r line; do
        [[ -n $line && -z ${offered[$line]:-} ]] && printf '%s\n' "$line"
      done < "$from"
    fi
    for key in "${choice_keys[@]}"; do
      names=${choice_pkgs[$key]:-$key}
      if [[ ${choice_kind[$key]} == fixed ]]; then
        continue
      elif [[ ${choice_kind[$key]} == optin ]]; then
        (( choice_state[$key] )) && printf '+%s\n' $names
      else
        (( choice_state[$key] )) || printf -- '-%s\n' $names
      fi
    done
  } > "$to.new"
  mv "$to.new" "$to"
}

# --- the menu ------------------------------------------------------------

_choice_restore() {
  printf '\e[?25h\e[?1049l' > /dev/tty
  stty echo icanon < /dev/tty 2>/dev/null || true
}

# _choice_count SECTION -- "on total fixed" for a section
_choice_count() {
  local i on=0 all=0 fixed=0
  for i in "${!choice_keys[@]}"; do
    [[ ${choice_sections[i]} == "$1" ]] || continue
    [[ ${choice_kind[${choice_keys[i]}]} == fixed ]] && { fixed=$(( fixed + 1 )); continue; }
    all=$(( all + 1 ))
    (( choice_state[${choice_keys[i]}] )) && on=$(( on + 1 ))
  done
  echo "$on $all $fixed"
}

# _choice_total -- what is on in all sections, in words
_choice_total() {
  local key apps=0 steps=0
  for key in "${choice_keys[@]}"; do
    [[ ${choice_kind[$key]} != fixed ]] && (( choice_state[$key] )) || continue
    if [[ $key == step:* ]]; then steps=$(( steps + 1 )); else apps=$(( apps + 1 )); fi
  done
  echo "$apps optional packages and $steps setup steps"
}

# _choice_flip SECTION -- all of a section on, or all off when it already is
_choice_flip() {
  local i key on=0
  for i in "${!choice_keys[@]}"; do
    key=${choice_keys[i]}
    [[ ${choice_sections[i]} == "$1" ]] && (( ! choice_state[$key] )) && on=1
  done
  for i in "${!choice_keys[@]}"; do
    key=${choice_keys[i]}
    [[ ${choice_sections[i]} == "$1" && ${choice_kind[$key]} != fixed ]] && choice_state[$key]=$on
  done
  return 0
}

# choose SUBTITLE DONE -- the menu on the terminal, DONE naming its last
# row; returns 1 when quit, 3 after the preset row switched choice_preset
# (laptop <-> desktop), so the caller can offer that profile's choices
choose() {
  local subtitle=$1 done_label=$2 section i
  local -a sections=() items=()
  local -A offered=() seen=()
  for section in "${choice_sections[@]}"; do offered[$section]=1; done
  for section in "${choice_order[@]}" "${choice_sections[@]}"; do
    [[ -n ${offered[$section]:-} && -z ${seen[$section]:-} ]] || continue
    seen[$section]=1
    sections+=("$section")
  done
  (( ${#sections[@]} )) || return 0

  # menu: "" is the top level, else the open section; items holds its rows
  # (section names and "" for DONE, or choice indexes)
  local menu="" cur=0 top=0 back=0 lines cols height r key rest on all fixed mark line rule result=0
  trap '_choice_restore; exit 130' INT TERM
  printf '\e[?1049h\e[?25l' > /dev/tty
  stty -echo -icanon < /dev/tty

  while true; do
    items=()
    if [[ -z $menu ]]; then
      items=("${sections[@]}" "")
      [[ -n $choice_preset ]] && items=("@preset" "${items[@]}")
    else
      # what is always installed first, then the choices
      for i in "${!choice_keys[@]}"; do
        [[ ${choice_sections[i]} == "$menu" && ${choice_kind[${choice_keys[i]}]} == fixed ]] && items+=("$i")
      done
      for i in "${!choice_keys[@]}"; do
        [[ ${choice_sections[i]} == "$menu" && ${choice_kind[${choice_keys[i]}]} != fixed ]] && items+=("$i")
      done
    fi
    read -r lines cols < <(stty size < /dev/tty)
    height=$(( lines - 7 ))
    (( height < 3 )) && height=3
    (( cur < top )) && top=$cur
    (( cur >= top + height )) && top=$(( cur - height + 1 ))

    {
      printf '\e[H\e[1;34m Singularity\e[0m  \e[2m%s\e[0m\e[K\n' "$subtitle"
      if [[ -z $menu ]]; then
        printf '\e[2m ↑↓ move · enter open · space all on/off · q quit\e[0m\e[K\n\e[K\n'
      else
        printf '\e[2m ↑↓ move · space toggle · a all · enter or ← back · q quit\e[0m\e[K\n'
        printf ' \e[1m%s\e[0m\e[K\n' "$menu"
      fi
      for (( r = top; r < top + height; r++ )); do
        if (( r >= ${#items[@]} )); then printf '\e[K\n'; continue; fi
        if [[ -z $menu ]]; then
          mark=''
          if [[ -z ${items[r]} ]]; then
            line=$done_label
          elif [[ ${items[r]} == @preset ]]; then
            line="Preset: ‹ $choice_preset ›"
          else
            read -r on all fixed < <(_choice_count "${items[r]}")
            printf -v line '%-26s\e[2m%2d of %-2d' "${items[r]} ›" "$on" "$all"
            (( fixed )) && line+="  + $fixed always installed"
            line+=$'\e[0m'
          fi
        else
          i=${items[r]}
          line=${choice_labels[i]}
          if [[ ${choice_kind[${choice_keys[i]}]} == fixed ]]; then
            mark=$'\e[2m[•]\e[0m' line+=$'  \e[2m· always installed\e[0m'
          elif (( choice_state[${choice_keys[i]}] )); then
            mark=$'\e[32m[x]\e[0m'
          else
            mark=$'\e[2m[ ]\e[0m'
          fi
          if [[ ${choice_kind[${choice_keys[i]}]} != fixed ]] && choice_present "${choice_pkgs[${choice_keys[i]}]}"; then
            line+=$'  \e[2m· installed\e[0m'
          fi
        fi
        if (( r == cur )); then
          printf ' \e[1;34m›\e[0m %s \e[7m %s \e[0m\e[K\n' "$mark" "$line"
        else
          printf '   %s  %s\e[K\n' "$mark" "$line"
        fi
      done
      if [[ -z $menu ]]; then
        if [[ -z ${items[cur]} ]]; then line="the base desktop, plus $(_choice_total)"
        elif [[ ${items[cur]} == @preset ]]; then line="space or enter switches between laptop and desktop; each has its own packages, kernel and setup"
        else line="enter opens it to pick what it installs"; fi
      else
        line=${choice_details[${items[cur]}]}
      fi
      (( ${#line} > cols - 4 )) && line="${line:0:cols-5}…"
      printf -v rule '%*s' "$(( cols - 1 ))" ''
      printf '\e[2m%s\e[0m\e[K\n' "${rule// /─}"
      printf ' \e[2m%s\e[0m\e[K\e[J' "$line"
    } > /dev/tty

    IFS= read -rsn1 key < /dev/tty || { result=1; break; }
    if [[ $key == $'\e' ]]; then
      rest=
      IFS= read -rsn2 -t 0.05 rest < /dev/tty || true
      key+=$rest
    fi
    case $key in
      $'\e[A'|k) (( cur > 0 )) && cur=$(( cur - 1 )) ;;
      $'\e[B'|j) (( cur < ${#items[@]} - 1 )) && cur=$(( cur + 1 )) ;;
      ' '|x)
        if [[ -z $menu ]]; then
          if [[ ${items[cur]} == @preset ]]; then
            choice_preset=$([[ $choice_preset == laptop ]] && echo desktop || echo laptop)
            result=3; break
          fi
          [[ -n ${items[cur]} ]] && _choice_flip "${items[cur]}"
        else
          key=${choice_keys[${items[cur]}]}
          [[ ${choice_kind[$key]} == fixed ]] || choice_state[$key]=$(( 1 - choice_state[$key] ))
        fi ;;
      a) [[ -n $menu ]] && _choice_flip "$menu" ;;
      ''|$'\e[C'|l)
        if [[ -n $menu ]]; then
          [[ $key == '' ]] && menu="" cur=$back top=0
        elif [[ -z ${items[cur]} ]]; then
          [[ $key == '' ]] && break
        elif [[ ${items[cur]} == @preset ]]; then
          choice_preset=$([[ $choice_preset == laptop ]] && echo desktop || echo laptop)
          result=3; break
        else
          menu=${items[cur]} back=$cur cur=0 top=0
        fi ;;
      $'\e[D'|h|$'\x7f')
        [[ -n $menu ]] && menu="" cur=$back top=0 ;;
      $'\e')
        if [[ -n $menu ]]; then menu="" cur=$back top=0; else result=1; break; fi ;;
      q) result=1; break ;;
    esac
  done

  _choice_restore
  trap - INT TERM
  return "$result"
}
