# Checks

The pre-commit hook (`tools/git-hooks/pre-commit`) picks the ones a commit needs and CI runs
most of them on every push. To run one by hand:

| Command | Covers |
|---|---|
| `python3 tools/check-syntax.py [files...]` | shell (extensionless helpers too), Python and Lua syntax |
| `python3 tools/check-unused.py` | anything declared in QML and never read |
| `python3 tools/check-settings-index.py` | Settings fields vs the search index |
| `node --test tools/test-js.mjs` | plain-JS modules, Hyprland readers/writers, the `window-*.lua` modules on `tools/window-harness.lua` (needs `lua`) |
| `node --test tools/test-settings.mjs` | settings setters, stored-value repair, layout defaults |
| `node --test tools/test-processes.mjs` | write queue, AI lifecycle order; an offscreen QML smoke test when `qs` is installed |
| `node --test tools/test-notification-routing.mjs` | sidebar and desktop notification routing |
| `python3 tools/test-hermes-models.py` | the sidebar's list of Hermes's models |
| `python3 tools/test-antigravity.py` | the sidebar's Antigravity helper: settings, models, limits |
| `python3 tools/test-ai-host.py` | sidebar host startup and command routing |
| `python3 tools/test-platform.py`, `tools/check-hardware.sh` | profiles, hardware gates, package lists, the installer's defaults and app fixes |
| `python3 tools/test-update.py` | `update.sh`: local commits and changes kept, conflicts, pushes, submodules |
| `python3 tools/test-state-paths.py` | XDG migration, conflicts, compatibility paths |
| `python3 tools/test-wallpapers.py` | wallpaper series: `series.tsv`, what login draws from, the installer's sparse checkout |
| `python3 tools/test-tools.py` | the repo tools and the hook's selection |
| `python3 tools/test-calendar-events.py` | calendar cache and refresh failures (needs `icalendar`, `recurring_ical_events`) |
| `python3 tools/test-phone-link.py` | large clipboard changes, failed payloads, files sent slowly |
| `python3 tools/test-version.py` | version numbers: bumps, what counts as a fix, carrying |
| `python3 tools/test-ai.py` | which messages a past conversation shows |
| `python3 tools/test-viz-capture.py` | the visualizer's capture: slow scans, stream switches, shutdown |
| `python3 tools/test-ollama-claude.py`, `python3 tools/test-ollama-status.py` | Claude Code on Ollama: local only, no account; model discovery |

`update.sh` commits uncommitted changes and pushes what is ahead; `git config
singularity.autoCommit false` and `singularity.autoPush false` turn those off.

On screen, always on a virtual one: `tools/test-shell.py` (see `CLAUDE.md`).
