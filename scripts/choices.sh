# Singularity - install.sh's choices: a checklist of the optional packages and
# installer steps, saved to $skip_file (lib.sh) as what was turned off.
#
# A package is optional when its line in a list carries `#? Section: Label`;
# packages sharing a label are one choice. Plain bash, so it runs on a fresh
# install before anything else is there.

choice_keys=() choice_sections=() choice_labels=() choice_details=()
declare -A choice_state=() choice_pkgs=()

# choice_add SECTION KEY LABEL DETAIL [PACKAGES] -- a choice, on unless the
# skip file has its step or any of its packages
choice_add() {
  local section=$1 key=$2 label=$3 detail=$4 pkgs=${5:-} p state=1
  if [[ -n $pkgs ]]; then
    for p in $pkgs; do skipping "$p" && state=0; done
  else
    skipping "$key" && state=0
  fi
  choice_keys+=("$key") choice_sections+=("$section") choice_labels+=("$label")
  choice_details+=("$detail")
  choice_state[$key]=$state
  choice_pkgs[$key]=$pkgs
}

# choice_packages FILE... -- one choice per `#? Section: Label` in the lists
choice_packages() {
  local section label pkg
  local -A pkgs=() sect=()
  local -a order=()
  while IFS=$'\t' read -r section label pkg; do
    [[ -n ${pkgs[$label]:-} ]] || { order+=("$label"); sect[$label]=$section; }
    pkgs[$label]+="${pkgs[$label]:+ }$pkg"
  done < <(sed -nE 's/^[[:space:]]*([^#[:space:]]+)[[:space:]]*#\?[[:space:]]*([^:]+):[[:space:]]*(.*[^[:space:]])[[:space:]]*$/\2\t\3\t\1/p' "$@")
  for label in "${order[@]}"; do
    choice_add "${sect[$label]}" "pkg:$label" "$label" "${pkgs[$label]}" "${pkgs[$label]}"
  done
}

# choice_save FROM TO -- writes TO as FROM's lines that belong to no choice
# offered here (another profile's), plus what is off now
choice_save() {
  local from=$1 to=$2 key p line
  local -A offered=()
  for key in "${choice_keys[@]}"; do
    offered[$key]=1
    for p in ${choice_pkgs[$key]}; do offered[$p]=1; done
  done
  mkdir -p "${to%/*}"
  {
    if [[ -f $from ]]; then
      while IFS= read -r line; do
        [[ -n $line && -z ${offered[$line]:-} ]] && printf '%s\n' "$line"
      done < "$from"
    fi
    for key in "${choice_keys[@]}"; do
      (( choice_state[$key] )) && continue
      if [[ -n ${choice_pkgs[$key]} ]]; then printf '%s\n' ${choice_pkgs[$key]}; else printf '%s\n' "$key"; fi
    done
  } > "$to.new"
  mv "$to.new" "$to"
}

# --- the checklist -------------------------------------------------------

_choice_restore() {
  printf '\e[?25h\e[?1049l' > /dev/tty
  stty echo icanon < /dev/tty 2>/dev/null || true
}

# choose SUBTITLE -- the checklist on the terminal; returns 1 when quit
choose() {
  local subtitle=$1 section key i
  local -a rows=() sections=()
  # rows: "h<TAB>section" headings, then the index of each choice under it
  for i in "${!choice_keys[@]}"; do
    [[ " ${sections[*]} " == *" ${choice_sections[i]} "* ]] || sections+=("${choice_sections[i]}")
  done
  for section in "${sections[@]}"; do
    rows+=("h	$section")
    for i in "${!choice_keys[@]}"; do
      [[ ${choice_sections[i]} == "$section" ]] && rows+=("$i")
    done
  done
  (( ${#rows[@]} )) || return 0

  local cur=1 top=0 lines cols height r n key rest on mark line rule result=0
  trap '_choice_restore; exit 130' INT TERM
  printf '\e[?1049h\e[?25l' > /dev/tty
  stty -echo -icanon < /dev/tty

  while true; do
    read -r lines cols < <(stty size < /dev/tty)
    height=$(( lines - 6 ))
    (( height < 3 )) && height=3
    (( cur < top )) && top=$cur
    (( cur >= top + height )) && top=$(( cur - height + 1 ))
    # a heading just above the top row comes into view with it
    (( top > 0 )) && [[ ${rows[top-1]} == h* ]] && (( cur - top + 1 < height )) && top=$(( top - 1 ))

    {
      printf '\e[H\e[1;34m Singularity install\e[0m  \e[2m%s\e[0m\e[K\n' "$subtitle"
      printf '\e[2m ↑↓ move · space toggle · a all in section · enter continue · q quit\e[0m\e[K\n\e[K\n'
      for (( r = top; r < top + height; r++ )); do
        if (( r >= ${#rows[@]} )); then printf '\e[K\n'; continue; fi
        if [[ ${rows[r]} == h* ]]; then
          printf ' \e[1m%s\e[0m\e[K\n' "${rows[r]#h	}"
          continue
        fi
        i=${rows[r]}
        on=${choice_state[${choice_keys[i]}]}
        if (( on )); then mark=$'\e[32m[x]\e[0m'; else mark=$'\e[2m[ ]\e[0m'; fi
        line=${choice_labels[i]}
        if (( r == cur )); then
          printf ' \e[1;34m›\e[0m %s \e[7m %s \e[0m\e[K\n' "$mark" "$line"
        else
          printf '   %s  %s\e[K\n' "$mark" "$line"
        fi
      done
      i=${rows[cur]}
      line=${choice_details[i]}
      (( ${#line} > cols - 4 )) && line="${line:0:cols-5}…"
      printf -v rule '%*s' "$(( cols - 1 ))" ''
      printf '\e[2m%s\e[0m\e[K\n' "${rule// /─}"
      printf ' \e[2m%s\e[0m\e[K\n' "$line"
      local off=0
      for key in "${choice_keys[@]}"; do (( choice_state[$key] )) || off=$(( off + 1 )); done
      printf ' \e[2m%d of %d on\e[0m\e[K\e[J' "$(( ${#choice_keys[@]} - off ))" "${#choice_keys[@]}"
    } > /dev/tty

    IFS= read -rsn1 key < /dev/tty || { result=1; break; }
    if [[ $key == $'\e' ]]; then
      rest=
      IFS= read -rsn2 -t 0.05 rest < /dev/tty || true
      key+=$rest
    fi
    case $key in
      $'\e[A'|k)
        for (( n = cur - 1; n >= 0; n-- )); do [[ ${rows[n]} == h* ]] || { cur=$n; break; }; done ;;
      $'\e[B'|j)
        for (( n = cur + 1; n < ${#rows[@]}; n++ )); do [[ ${rows[n]} == h* ]] || { cur=$n; break; }; done ;;
      ' '|x)
        key=${choice_keys[${rows[cur]}]}
        choice_state[$key]=$(( 1 - choice_state[$key] )) ;;
      a)
        # all of the section on, or all off when they already are
        section=${choice_sections[${rows[cur]}]} on=0
        for i in "${!choice_keys[@]}"; do
          [[ ${choice_sections[i]} == "$section" ]] && (( ! choice_state[${choice_keys[i]}] )) && on=1
        done
        for i in "${!choice_keys[@]}"; do
          [[ ${choice_sections[i]} == "$section" ]] && choice_state[${choice_keys[i]}]=$on
        done ;;
      '') break ;;
      q|$'\e') result=1; break ;;
    esac
  done

  _choice_restore
  trap - INT TERM
  return "$result"
}
