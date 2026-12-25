#!/usr/bin/env bash
# Singularity's version, X.YY.ZZ: major, minor, bug fix.
#
#   version.sh [COMMIT]     the version as of COMMIT (HEAD)
#   version.sh minor|major  start the next one: writes VERSION, to be
#                           committed with the change it is for
#
# VERSION holds X.YY only. ZZ is how many commits have followed the one that
# last changed it, docs and tools aside, so ordinary commits never touch (or
# conflict over) a number. Past 99 it carries into YY, and YY into X.
set -euo pipefail

cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.."

# version COMMIT -- sets major, minor and fix
version() {
  local base text
  base=$(git log -1 --format=%H "$1" -- VERSION)
  [[ -n $base ]] || { echo "no VERSION as of $1" >&2; return 1; }
  text=$(git show "$base:VERSION")
  [[ $text =~ ^([0-9]+)\.([0-9][0-9])$ ]] || { echo "VERSION should be X.YY, not '$text'" >&2; return 1; }
  major=$((10#${BASH_REMATCH[1]})) minor=$((10#${BASH_REMATCH[2]}))
  fix=$(git rev-list --count --no-merges "$base..$1" -- . ':!docs' ':!tools' ':!*.md')
  carry
}

carry() {
  minor=$((minor + fix / 100)) fix=$((fix % 100))
  major=$((major + minor / 100)) minor=$((minor % 100))
}

case ${1:-HEAD} in
  minor|major)
    version HEAD
    if [[ $1 == major ]]; then major=$((major + 1)) minor=0; else minor=$((minor + 1)); fi
    fix=0
    carry
    printf '%d.%02d\n' "$major" "$minor" > VERSION
    printf '%d.%02d.00\n' "$major" "$minor" ;;
  -*) echo "usage: version.sh [COMMIT | minor | major]" >&2; exit 2 ;;
  *)
    version "${1:-HEAD}"
    printf '%d.%02d.%02d\n' "$major" "$minor" "$fix" ;;
esac
