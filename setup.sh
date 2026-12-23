#!/usr/bin/env bash
# Sets an installed system up again without installing or upgrading packages:
# dotfiles, helpers, boot images, services. See ./install.sh --help (--setup).
exec "$(dirname "${BASH_SOURCE[0]}")/install.sh" --setup "$@"
