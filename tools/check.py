#!/usr/bin/env python3
"""Every automated check of the repo, and which changes call for each.

    tools/check.py              the checks for what differs from HEAD, new files included
    tools/check.py --staged     the checks for what is staged (the pre-commit hook)
    tools/check.py --all        every check (CI)
    tools/check.py --list       what each one covers
    tools/check.py NAME...      by name: js, settings-index, platform, ...

They run a few at a time; only a failing check's output is shown.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent.parent
JOBS = min(4, os.cpu_count() or 1)

# a change to one of these runs everything
RUNNER = r"^(tools/check\.py|tools/git-hooks/pre-commit)$"

HOST = r"quickshell/(scripts/ai_host\.py|AiHost\.qml|services/(ai/Ai|Notifications)\.qml)$|^tools/test-(ai-host\.py|notification-routing\.mjs)$"


def helper(name):
    """The paths of a script in qs/scripts/ and its test."""
    return rf"quickshell/scripts/{name}\.py$|^tools/test-{name}\.py$"


# name: (what it covers, the paths that call for it, command)
CHECKS = {
    "syntax": ("shell (extensionless helpers too), Python and Lua syntax",
               r"\.(sh|py|lua)$|^system/usr/local/lib/singularity/",
               "python3 tools/check-syntax.py"),
    "unused": ("anything declared in QML and never read",
               r"quickshell/.*\.(qml|js)$|^tools/check-unused\.py$",
               "python3 tools/check-unused.py"),
    "settings-index": ("Settings fields vs the search index",
                       r"quickshell/settings/|services/SettingsIndex\.js$|^tools/check-settings-index\.py$",
                       "python3 tools/check-settings-index.py"),
    "js": ("the plain-JS modules: calculator, time windows, outlines, layouts, Markdown, search",
           r"quickshell/.*\.js$|^tools/(test-js|js-harness)\.mjs$",
           "node --test tools/test-js.mjs"),
    "looks": ("looks, styles and settings, and the themes written for other apps",
              r"quickshell/.*\.js$|services/Settings\.qml$|fastfetch/config\.jsonc$|^wallpapers/|^tools/(test-looks|js-harness|contour-logo)\.mjs$",
              "node --test tools/test-looks.mjs"),
    "keybinds": ("the readers and writers of Hyprland's tables and binds, the Keybinds page's groups",
                 r"services/(Hypr\w+|KeybindGroups)\.js$|hypr/(looks|input)\.lua$|binds\.defaults\.lua$"
                 r"|^tools/(test-keybinds|js-harness|merge-binds)\.mjs$",
                 "node --test tools/test-keybinds.mjs"),
    "services": ("functions in the services: sampling, files, media, recorder, startup apps, display",
                 r"services/(SystemStats|Files|Media|Recorder|Autostart)\.qml$|services/HyprTables\.js$"
                 r"|settings/SettingsPage(Shell|Display)\.qml$|^tools/(test-services|js-harness|qml-harness)\.mjs$",
                 "node --test tools/test-services.mjs"),
    "hypr": ("the window-*.lua modules on tools/window-harness.lua, the lid, the login apps (needs lua)",
             r"hypr/\.config/hypr/.*\.lua$|binds\.defaults\.lua$|singularity/autostart\.sh$"
             r"|^tools/(window-harness\.lua|(test-hypr|js-harness)\.mjs)$",
             "node --test tools/test-hypr.mjs"),
    "settings": ("settings setters, stored-value repair, layout defaults",
                 r"services/(Settings\.qml|SettingsValues\.js)$|tools/(test-settings|qml-harness)\.mjs$",
                 "node --test tools/test-settings.mjs"),
    "processes": ("write queue, AI lifecycle order; an offscreen QML smoke test when qs is installed",
                  r"quickshell/(sidebar/(AiSidebar|NotificationSidebar)|AiHost)\.qml$"
                  r"|services/(AtomicFileWrite|KeptProcess|Files|Apps|ai/\w+)\.qml$|scripts/kept-run\.sh$"
                  r"|tools/(test-processes|qml-harness)\.mjs$",
                  "node --test tools/test-processes.mjs"),
    "notification-routing": ("sidebar and desktop notification routing", HOST,
                             "node --test tools/test-notification-routing.mjs"),
    "ai-host": ("sidebar host startup and command routing", HOST,
                "python3 tools/test-ai-host.py"),
    "ai": ("which messages a past conversation shows", helper("ai"),
           "python3 tools/test-ai.py"),
    "antigravity": ("the sidebar's Antigravity helper: settings, models, limits", helper("antigravity"),
                    "python3 tools/test-antigravity.py"),
    "hermes-models": ("the sidebar's list of Hermes's models", helper("hermes-models"),
                      "python3 tools/test-hermes-models.py"),
    "ollama-claude": ("Claude Code on Ollama: local only, no account", helper("ollama-claude"),
                      "python3 tools/test-ollama-claude.py"),
    "ollama-status": ("Ollama model discovery", r"^tools/(ollama-status|test-ollama-status)\.py$",
                      "python3 tools/test-ollama-status.py"),
    "calendar-events": ("calendar cache and refresh failures (needs icalendar, recurring_ical_events)",
                        helper("calendar-events"),
                        "python3 tools/test-calendar-events.py"),
    "phone-link": ("large clipboard changes, failed payloads, files sent slowly", helper("phone-link"),
                   "python3 tools/test-phone-link.py"),
    "viz-capture": ("the visualizer's capture: slow scans, stream switches, shutdown", helper("viz-capture"),
                    "python3 tools/test-viz-capture.py"),
    "state-paths": ("XDG migration, conflicts, compatibility paths",
                    r"state-paths\.py$|^link\.sh$|hypr/autostart\.lua$|quickshell/services/Paths\.qml$",
                    "python3 tools/test-state-paths.py"),
    "hardware": ("package lists against the hardware capabilities",
                 r"^(packages/|scripts/(hardware|lib)\.sh$|install\.sh$|update\.sh$|tools/check-hardware\.sh$)|singularity/(platform\.sh|profiles/)",
                 "tools/check-hardware.sh"),
    "platform": ("profiles, hardware gates, the installer's defaults and app fixes",
                 r"^(packages/|scripts/(install|apps)/)|^(scripts/(hardware|lib|choices)\.sh|scripts/wanted\.awk|install\.sh|link\.sh|update\.sh|tools/test-platform\.py)$"
                 r"|singularity/(platform\.sh|profiles/)|hypr/platform\.lua$",
                 "python3 tools/test-platform.py"),
    "update": ("update.sh: local commits and changes kept, conflicts, pushes, submodules",
               r"^(update\.sh|scripts/(lib|pending)\.sh|tools/test-update\.py)$",
               "python3 tools/test-update.py"),
    "version": ("version numbers: bumps, what counts as a fix, carrying",
                r"^(VERSION|scripts/version\.sh|tools/test-version\.py)$",
                "python3 tools/test-version.py"),
    "wallpapers": ("wallpaper series: series.tsv, what login draws from, the installer's sparse checkout",
                   r"^(wallpapers/|install\.sh$|scripts/(choices|install/wallpapers)\.sh$|tools/test-wallpapers\.py$)|hypr/wallpaper\.sh$",
                   "python3 tools/test-wallpapers.py"),
    "tools": ("the repo tools and which checks a change calls for",
              r"^tools/(context|check-syntax|check-unused|test-tools)\.py$",
              "python3 tools/test-tools.py"),
}


def selected(paths):
    """The names of the checks a change to `paths` calls for."""
    if any(re.search(RUNNER, p) for p in paths):
        return list(CHECKS)
    return [name for name, (_, pattern, _) in CHECKS.items() if any(re.search(pattern, p) for p in paths)]


def git(*args):
    out = subprocess.run(["git", *args, "-z"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    return [p for p in out.split("\0") if p]


def run(names, checks=CHECKS):
    # git tells its hooks which repo and index to use; the tests make repos of their own
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}

    def one(name):
        began = time.monotonic()
        done = subprocess.run(checks[name][2].split(), cwd=ROOT, env=env, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        return name, done, time.monotonic() - began

    failed = []
    with ThreadPoolExecutor(JOBS) as pool:
        for job in as_completed([pool.submit(one, name) for name in names]):
            name, done, took = job.result()
            if done.returncode:
                failed.append(name)
                print(done.stdout.rstrip())
            print(f"{'FAIL' if done.returncode else 'PASS'} {name} ({took:.1f}s)", flush=True)
    if failed:
        print("failed: " + " ".join(sorted(failed)) + "  (tools/check.py NAME runs one again)", file=sys.stderr)
    return 1 if failed else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", metavar="NAME")
    which = parser.add_mutually_exclusive_group()
    for flag in ("--staged", "--all", "--list"):
        which.add_argument(flag, action="store_true")
    args = parser.parse_args()
    if unknown := [n for n in args.names if n not in CHECKS]:
        parser.error(f"no check called {', '.join(unknown)} (see --list)")
    if args.list:
        for name, (covers, _, command) in CHECKS.items():
            print(f"{name:21} {covers}\n{'':21} {command}")
        return 0
    if args.names:
        names = args.names
    elif args.all:
        names = list(CHECKS)
    elif args.staged:
        names = selected(git("diff", "--cached", "--name-only", "--no-renames"))
    else:
        names = selected(git("diff", "HEAD", "--name-only", "--no-renames")
                         + git("ls-files", "--others", "--exclude-standard"))
    return run(names)


if __name__ == "__main__":
    sys.exit(main())
