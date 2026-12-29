# Checks

`tools/check.py` holds every automated check, what it covers and the paths that call for it.
The pre-commit hook and CI both run it.

| Command | Runs |
|---|---|
| `python3 tools/check.py` | the checks for what you have changed |
| `python3 tools/check.py --staged` | those for what is staged (the hook) |
| `python3 tools/check.py --all` | all of them (CI) |
| `python3 tools/check.py --list` | nothing: prints each one's name, cover and command |
| `python3 tools/check.py js platform` | the ones named |

A new check is one entry in `CHECKS` there.

`update.sh` commits uncommitted changes and pushes what is ahead; `git config
singularity.autoCommit false` and `singularity.autoPush false` turn those off.

On screen, always on a virtual one: `tools/test-shell.py` (see `CLAUDE.md`).
`tools/test-sidebar-focus.py` and `tools/test-scratchpad-focus.py` move the real pointer and
aren't part of the checks.
