# Singularity - helpers the scripts share
#
# Sourced by install.sh, link.sh, update.sh and tools/check-hardware.sh.

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

# a package list without its comments and blank lines
list() { sed -E -e 's/#.*//' -e 's/^[[:space:]]+|[[:space:]]+$//g' -e '/^$/d' "$1"; }

# install.sh's choices, one per line: -NAME for a package or step:NAME turned
# off, +NAME for an opt-in one (tagged `#+` in its list) turned on.
choices_file=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/install-choices
# true when the choices turned package or step $1 off
skipping() { [[ -s $choices_file ]] && grep -qxF -- "-$1" "$choices_file"; }
# true when the choices turned opt-in package or step $1 on
picked() { [[ -s $choices_file ]] && grep -qxF -- "+$1" "$choices_file"; }
# a package list as the choices have it (scripts/wanted.awk)
wanted() { awk -v choices="$choices_file" -f "$(dirname "${BASH_SOURCE[0]}")/wanted.awk" "$1"; }
