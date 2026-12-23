# Singularity - helpers the scripts share
#
# Sourced by install.sh, link.sh, update.sh and tools/check-hardware.sh.

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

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

# Brings each git submodule to the commit this checkout records: a missing
# one is cloned, one behind it moves up (staying on its branch when it is on
# one). One with uncommitted changes, or commits the record doesn't have yet,
# is left as it is, with a warning. A checkout that isn't a git repo is skipped.
sync_submodules() {
  [[ -f .gitmodules ]] || return 0
  git rev-parse --git-dir &>/dev/null || return 0
  local path want cur
  git submodule sync --quiet
  while read -r _ path; do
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
  done < <(git config -f .gitmodules --get-regexp '^submodule\..*\.path$')
}
