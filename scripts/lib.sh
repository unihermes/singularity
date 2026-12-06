# Singularity - helpers the scripts share
#
# Sourced by install.sh, link.sh, update.sh and tools/check-hardware.sh.

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

# a package list without its comments and blank lines
list() { sed -E -e 's/#.*//' -e 's/^[[:space:]]+|[[:space:]]+$//g' -e '/^$/d' "$1"; }

# What install.sh's choices turned off, one per line: package names, and
# installer steps as step:NAME.
skip_file=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/install-skip
# true when the choices turned off package or step $1
skipping() { [[ -s $skip_file ]] && grep -qxF -- "$1" "$skip_file"; }
# a package list without what the choices turned off
wanted() {
  if [[ -s $skip_file ]]; then list "$1" | { grep -vxF -f "$skip_file" || true; }; else list "$1"; fi
}
