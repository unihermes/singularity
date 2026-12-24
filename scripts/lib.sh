# Singularity - helpers the scripts share
#
# Sourced by install.sh, link.sh, update.sh, scripts/apps' fixes and
# tools/check-hardware.sh.

# colours only on a terminal, and not when NO_COLOR asks for none
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  c_blue=$'\e[1;34m' c_yellow=$'\e[1;33m' c_red=$'\e[1;31m' c_bold=$'\e[1m' c_dim=$'\e[2m' c_off=$'\e[0m'
else
  c_blue='' c_yellow='' c_red='' c_bold='' c_dim='' c_off=''
fi

# install.sh's log file for this run ($run_log, else nowhere); what `note` and
# `quiet` keep off the screen goes there. $verbose=true shows it as well.
export run_log=${run_log:-} verbose=${verbose:-false}
to_log() { [[ -z $run_log ]] || printf '%s\n' "$*" >> "$run_log"; }

warnings=()
log()  { to_log ":: $*"; printf '%s::%s %s\n' "$c_blue" "$c_off" "$*"; }
warn() { to_log "!! $*"; warnings+=("$*"); printf '%s!!%s %s\n' "$c_yellow" "$c_off" "$*" >&2; }
die()  { to_log "xx $*"; printf '%sxx%s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }
# a detail
note() {
  to_log "   $*"
  if $verbose; then printf '   %s%s%s\n' "$c_dim" "$*" "$c_off"; fi
}
# stage TITLE -- the next of $stage_count parts of a run
stage_number=0 stage_count=0
stage() {
  stage_number=$(( stage_number + 1 ))
  to_log "" "== $1"
  printf '\n%s%d/%d  %s%s\n' "$c_bold" "$stage_number" "$stage_count" "$1" "$c_off"
}
# quiet COMMAND... -- runs it with its output in the log; when it fails, the
# end of that output is shown, and its status returned
quiet() {
  local out rc=0
  if $verbose; then
    "$@" 2>&1 | { if [[ -n $run_log ]]; then tee -a "$run_log"; else cat; fi; }
    return "${PIPESTATUS[0]}"
  fi
  out=$(mktemp)
  "$@" > "$out" 2>&1 || rc=$?
  [[ -z $run_log ]] || cat "$out" >> "$run_log"
  (( rc == 0 )) || tail -n 20 "$out" >&2
  rm -f "$out"
  return "$rc"
}

# put PATH... -- installs system/PATH (the repo's root-owned files) at PATH,
# executable where the repo's copy is; systemd rereads its files after
put() {
  local path mode reload=false
  for path; do
    mode=644
    if [[ -x system$path ]]; then mode=755; fi
    note "writing $path"
    sudo install -D -m "$mode" "system$path" "$path" || return
    if [[ $path == /etc/systemd/* ]]; then reload=true; fi
  done
  if $reload; then sudo systemctl daemon-reload; fi
}

# put_new PATH -- put, only when PATH differs; false when it was already there
put_new() {
  if cmp -s "system$1" "$1"; then return 1; fi
  put "$1"
}

# backup PATH -- a root-owned file's original, copied to PATH.singularity.bak
# before the first change to it
backup() { sudo test -e "$1.singularity.bak" || sudo cp "$1" "$1.singularity.bak"; }

# a unit is installed if `systemctl cat` finds it, or its file exists
# (templates)
have_unit() {
  systemctl cat "$1" &>/dev/null || [[ -f /usr/lib/systemd/system/$1 || -f /etc/systemd/system/$1 ]]
}

# a package list without its comments and blank lines
list() { sed -E -e 's/#.*//' -e 's/^[[:space:]]+|[[:space:]]+$//g' -e '/^$/d' "$1"; }

# Noctalia's fork of Quickshell conflicts with quickshell-git, while claiming to
# provide it, so `pacman -T` never reports it missing. It is removed along with
# what depends on it (Noctalia's shell); pacman lists all of that and asks.
remove_noctalia_qs() {
  local -a found
  mapfile -t found < <(pacman -Qq 2>/dev/null | grep -xE 'noctalia-qs(-git)?')
  (( ${#found[@]} > 0 )) || return 0
  warn "${found[*]} conflicts with quickshell-git, which Singularity runs on"
  [[ -t 0 ]] || die "run this in a terminal, or first: sudo pacman -Rc ${found[*]}"
  log "removing it, and what depends on it"
  sudo pacman -Rc "${found[@]}" && ! pacman -Qq "${found[@]}" &>/dev/null \
    || die "${found[*]} is still installed: Singularity can't go on alongside it"
}

# Package names as yay should get them: -git ones by repository, since a bare
# name matches a repo package that provides it (noctalia-qs for quickshell-git).
aur_names() {
  local p
  for p in "$@"; do
    case $p in *-git) echo "aur/$p" ;; *) echo "$p" ;; esac
  done
}

# install.sh's choices, one per line: -NAME for a package or step:NAME turned
# off, +NAME for an opt-in one (tagged `#+` in its list) turned on.
choices_file=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/install-choices
# true when the choices turned package or step $1 off
skipping() { [[ -s $choices_file ]] && grep -qxF -- "-$1" "$choices_file"; }
# true when the choices turned opt-in package or step $1 on
picked() { [[ -s $choices_file ]] && grep -qxF -- "+$1" "$choices_file"; }
# a package list as the choices have it (scripts/wanted.awk)
wanted() { awk -v choices="$choices_file" -f "$(dirname "${BASH_SOURCE[0]}")/wanted.awk" "$1"; }

# each git submodule's path, one per line
submodules() {
  [[ ! -f .gitmodules ]] || git config -f .gitmodules --get-regexp '^submodule\..*\.path$' | cut -d' ' -f2-
}

# Brings each git submodule to the commit this checkout records: a missing
# one is cloned, one behind it moves up (staying on its branch when it is on
# one). One with uncommitted changes, or commits the record doesn't have yet,
# is left as it is, with a warning. A checkout that isn't a git repo is skipped.
sync_submodules() {
  [[ -f .gitmodules ]] || return 0
  git rev-parse --git-dir &>/dev/null || return 0
  local path want cur
  git submodule sync --quiet
  while read -r path; do
    if [[ ! -e $path/.git ]]; then
      log "fetching $path"
      git submodule update --init --quiet -- "$path" || warn "couldn't fetch $path"
      continue
    fi
    want=$(git rev-parse "HEAD:$path") || continue
    cur=$(git -C "$path" rev-parse HEAD) || continue
    [[ $cur != "$want" ]] || continue
    if [[ -n $(git -C "$path" status --porcelain) ]]; then
      warn "$path has uncommitted changes: left at ${cur:0:7}"
      continue
    fi
    git -C "$path" cat-file -e "$want^{commit}" 2>/dev/null || git -C "$path" fetch --quiet 2>/dev/null || true
    if ! git -C "$path" merge-base --is-ancestor "$cur" "$want" 2>/dev/null; then
      warn "$path has commits not in this checkout's record: left at ${cur:0:7}"
      continue
    fi
    log "updating $path"
    if git -C "$path" symbolic-ref -q HEAD &>/dev/null; then
      git -C "$path" merge --ff-only --quiet "$want" || warn "couldn't update $path"
    else
      git submodule update --quiet -- "$path" || warn "couldn't update $path"
    fi
  done < <(submodules)
}

# The tessera icon theme is a repo of its own, cloned to where apps look for it.
icons_url=https://github.com/unihermes/singularity-icons.git
icons_dir=$HOME/.local/share/icons/tessera
# Clones it when the choices have it on or Settings has it as the icon theme,
# and pulls it where it is already cloned (local commits and changes are kept).
sync_icons() {
  local settings=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/appearance.json
  if [[ -e $icons_dir/.git ]]; then
    if ! git -C "$icons_dir" pull --quiet --rebase --autostash; then
      git -C "$icons_dir" rebase --abort 2>/dev/null || true
      warn "couldn't update the tessera icons"
    fi
    return 0
  fi
  picked step:tessera || grep -qsE '"iconTheme": *"tessera"' "$settings" || return 0
  # a link left by something else, or by a checkout that had the icons in it
  if [[ -L $icons_dir ]]; then rm "$icons_dir"; fi
  log "downloading the tessera icons"
  mkdir -p "${icons_dir%/*}"
  quiet git clone --quiet --depth 1 "$icons_url" "$icons_dir" \
    || warn "couldn't download the tessera icons: rerun ./link.sh"
}
