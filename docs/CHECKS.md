# Checks

The pre-commit hook runs these when relevant files are staged; run them before committing:

- `python3 tools/check-unused.py`: anything declared and never read fails.
- `python3 tools/check-settings-index.py`: Settings fields vs the search index.
- `node --test tools/test-processes.mjs`: write queue and AI lifecycle ordering;
  includes an isolated native QML smoke test when `qs` is installed.
- `node --test tools/test-settings.mjs`: settings public setters and stored-value repair.
- `node --test tools/test-js.mjs`: plain-JS modules, Hyprland Lua readers/writers,
  and the window-*.lua modules on `tools/window-harness.lua`, a stand-in for Hyprland (requires `lua`).
- `tools/check-hardware.sh`: `packages/hardware/*.txt` against `scripts/hardware.sh`'s capabilities.
- `python3 tools/test-update.py`: `update.sh` keeps local commits and uncommitted changes,
  after committing them (off with `git config singularity.autoCommit false`), and changes nothing
  when they conflict, and pushes what is ahead (submodules first, off with
  `git config singularity.autoPush false`); `sync_submodules` (run by `link.sh`) fetches a missing
  submodule, moves a lagging one up and leaves one with local commits or changes alone.
- `python3 tools/test-state-paths.py`: XDG migration, conflicts and compatibility paths.
- `python3 tools/test-tools.py`: compact inventory, syntax detection and pre-commit check selection.
- `python3 tools/check-syntax.py [files...]`: shell (including extensionless helpers), Python and Lua syntax.
- `python3 tools/test-ai-host.py`: independent sidebar host startup and command routing.
- `node --test tools/test-notification-routing.mjs`: sidebar and desktop notification routing.
- `python3 tools/test-ollama-agent.py`: the Ollama proxy's request adaptation and empty-reply retries.
- `python3 tools/test-ollama-status.py`: model capability discovery and GPU offload reporting.
- `python3 tools/test-calendar-events.py`: calendar cache fallback, refresh failures and state repair
  (requires `icalendar` and `recurring_ical_events`).
- `python3 tools/test-phone-link.py`: large clipboard changes and failed payload cleanup.
