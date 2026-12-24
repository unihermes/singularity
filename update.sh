#!/usr/bin/env bash
# Brings this clone up to date and applies it: commits local edits, pulls,
# pushes what is ahead, relinks, then installs what packages/*.txt lists and
# install.sh's choices want that isn't there yet. Local commits and changes are
# kept. The bar's Updates and Settings > Software Update run it.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# log, warn, die, list
source ./scripts/lib.sh

scratch=
drop_scratch() {
  [[ -z $scratch ]] || git worktree remove --force "$scratch" 2>/dev/null || rm -rf "$scratch"
  scratch=
}

# conflict WHAT FILES -- stops before anything has changed
conflict() {
  warn "$1 conflict with the new commits in:"
  sed 's/^/   /' <<< "$2" >&2
  die "nothing changed: to resolve by hand, run git pull --rebase --autostash"
}

# Rebases onto commit $1, local commits on top and uncommitted changes put back
# afterwards. Both are tried off to the side first, so a conflict never reaches
# the working tree, which is the running config.
rebase_onto() {
  local target=$1 result stash out
  [[ -z $(git ls-files --unmerged) ]] || die "there are unresolved conflicts: resolve them first"

  scratch=$(mktemp -d)
  trap drop_scratch EXIT
  git worktree add --quiet --detach "$scratch" HEAD
  if ! out=$(git -C "$scratch" rebase --no-update-refs "$target" 2>&1); then
    local files
    files=$(git -C "$scratch" diff --name-only --diff-filter=U)
    [[ -n $files ]] || die "can't rebase: $out"
    conflict "local commits" "$files"
  fi
  result=$(git -C "$scratch" rev-parse HEAD)
  drop_scratch

  stash=$(git stash create)
  if [[ -n $stash ]]; then
    # prints the merged tree's id, then the conflicting files
    out=$(git merge-tree --write-tree --name-only --no-messages \
      --merge-base="$stash^1" "$result" "$stash") \
      || conflict "uncommitted changes" "$(tail -n +2 <<< "$out")"
  fi

  # git itself refuses, changing nothing, if an untracked file is in the way
  if ! git rebase --quiet --autostash --no-update-refs "$target"; then
    git rebase --abort 2>/dev/null || true
    die "couldn't pull -- see above"
  fi
}

# Commits what is uncommitted before the pull, so the rebase and the push
# carry it: tracked changes in each submodule, then in this repo, plus a
# submodule's pointer when it has moved ahead of the recorded commit (one
# that lags it, after a pull, is left for link.sh to bring up). Untracked
# files are never added. Off with `git config singularity.autoCommit false`.
commit_local_edits() {
  [[ $(git config --type=bool singularity.autoCommit || echo true) == true ]] || return 0
  local path want cur
  local -a behind=()
  if [[ -f .gitmodules ]]; then
    while read -r _ path; do
      [[ -e $path/.git ]] || continue
      if [[ -n $(git -C "$path" status --porcelain --untracked-files=no) ]]; then
        log "committing local edits in $path"
        git -C "$path" commit --quiet -a -m "Local edits, committed by update.sh" \
          || warn "couldn't commit in $path"
      fi
      want=$(git rev-parse "HEAD:$path") && cur=$(git -C "$path" rev-parse HEAD) || continue
      [[ $cur == "$want" ]] || git -C "$path" merge-base --is-ancestor "$want" "$cur" 2>/dev/null \
        || behind+=("$path")
    done < <(git config -f .gitmodules --get-regexp '^submodule\..*\.path$')
  fi
  git add --update
  (( ${#behind[@]} == 0 )) || git reset --quiet -- "${behind[@]}"
  if ! git diff --cached --quiet; then
    log "committing local edits"
    git commit --quiet -m "Local edits, committed by update.sh" || warn "couldn't commit local edits"
  fi
  return 0
}

# Pushes the commits ahead of each upstream: the submodules first, so a
# recorded pointer never names a commit the remote lacks, then this repo. A
# push that fails only warns and leaves the commits where they are. Off with
# `git config singularity.autoPush false`.
push_ahead() {
  [[ $(git config --type=bool singularity.autoPush || echo true) == true ]] || return 0
  local path
  if [[ -f .gitmodules ]]; then
    while read -r _ path; do
      [[ -e $path/.git ]] && push_repo "$path"
    done < <(git config -f .gitmodules --get-regexp '^submodule\..*\.path$')
  fi
  push_repo .
  return 0
}
push_repo() {
  local dir=$1 ahead
  ahead=$(git -C "$dir" rev-list --count '@{u}..HEAD' 2>/dev/null) || return 0
  (( ahead > 0 )) || return 0
  log "pushing $ahead commit(s) from $dir"
  git -C "$dir" push --quiet || warn "couldn't push $dir: push it by hand"
}

# Everything sits in main so bash has read the whole script before the pull
# can rewrite it.
main() {
  local upstream before target
  upstream=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) \
    || die "this branch tracks no remote branch"
  before=$(git rev-parse HEAD)

  commit_local_edits

  log "pulling $upstream"
  git fetch --quiet || die "couldn't reach the remote"
  target=$(git rev-parse '@{u}')
  if git merge-base --is-ancestor "$target" HEAD; then
    log "already up to date"
  else
    rebase_onto "$target"
    git -P log --format='   %h %s' "$before..$target"
  fi

  push_ahead

  ./link.sh

  # Relinking records or reuses the profile; all consumers use its resolver.
  source ./scripts/hardware.sh
  local machine
  select_machine || return
  if multilib_wanted; then enable_multilib; fi
  if cachyos_wanted; then enable_cachyos; fi
  local -a lists extra=() more
  local f
  mapfile -t lists < <(machine_lists "$machine")
  for f in "${lists[@]}"; do
    mapfile -t more < <(wanted "$f")
    extra+=("${more[@]}")
  done
  split_repo_aur "${extra[@]}"

  local -a want new
  mapfile -t want < <(wanted packages/pacman.txt)
  want+=("${repo_pkgs[@]}")
  mapfile -t new < <(pacman -T "${want[@]}" || true)
  if (( ${#new[@]} > 0 )); then
    log "installing ${new[*]}"
    sudo pacman -S --needed "${new[@]}"
  fi

  # Not --noconfirm: the PKGBUILD diffs are worth reading, as in install.sh.
  remove_noctalia_qs
  mapfile -t want < <(wanted packages/aur.txt)
  want+=("${aur_pkgs[@]}")
  mapfile -t new < <(pacman -T "${want[@]}" || true)
  if (( ${#new[@]} > 0 )); then
    log "installing ${new[*]} from the AUR"
    yay -S --needed --answerclean None $(aur_names "${new[@]}")
  fi

  log "done"
}

main "$@"; exit
