#!/usr/bin/env python3
"""Antigravity's CLI (agy) for the sidebar (services/ai/AntigravitySession.qml).

  antigravity.py acp      become its ACP server, with the sidebar's settings
  antigravity.py models   the account's models: [{ value, text, levels }]
  antigravity.py usage    its limits: [{ label, used: 0..1, resets: epoch }]

The server's settings are a folder of their own next to the user's
(--cli_dir_name), so agy in a terminal keeps its own; conversations and the
sign-in are shared.
"""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from datetime import datetime

CLI = Path.home() / ".gemini" / "antigravity-cli"
OWN = "singularity"
# agy writes in the project without asking unless a rule says to; the sidebar
# answers for the modes that allow it
ASK_EDITS = "write_file(*)"
LEVEL = re.compile(r"-(low|medium|high|xhigh|max)$")


def settings(user):
    """The user's settings, asking before edits; the sidebar's mode chip
    stands in for their permission presets."""
    own = {k: v for k, v in user.items() if k not in ("toolPermission", "agentMode")}
    rules = own.get("permissions")
    rules = dict(rules) if isinstance(rules, dict) else {}
    ask = rules.get("ask")
    rules["ask"] = [ASK_EDITS] + [r for r in (ask if isinstance(ask, list) else []) if r != ASK_EDITS]
    own["permissions"] = rules
    return own


def read_settings(path):
    try:
        data = json.loads(path.read_text())
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def environment(env):
    """env with the sudo that asks in a window first on PATH."""
    folder = str(Path(__file__).resolve().parent / "sudo")
    return {**env, "PATH": folder + os.pathsep + env.get("PATH", os.defpath)}


def acp():
    own = CLI / OWN / "settings.json"
    own.parent.mkdir(parents=True, exist_ok=True)
    new = own.with_name(f"settings.json.{os.getpid()}")
    new.write_text(json.dumps(settings(read_settings(CLI / "settings.json")), indent=2) + "\n")
    new.replace(own)
    os.execvpe("agy", ["agy", "acp", "--cli_dir_name", OWN], environment(os.environ))


def models(text):
    """agy's list has a row per model and level; one per model here."""
    found = {}
    for line in text.splitlines():
        slug, tab, name = line.strip().partition("\t")
        if not tab:
            continue
        level = LEVEL.search(slug)
        base = slug[:level.start()] if level else slug
        model = found.setdefault(base, {"value": base, "text": name, "levels": []})
        if level:
            model["text"] = re.sub(r"\s*\([^()]*\)$", "", name)
            model["levels"].append(level[1])
    order = ["low", "medium", "high", "xhigh", "max"]
    for model in found.values():
        model["levels"].sort(key=order.index)
    return list(found.values())


def usage(data):
    """Its quota groups' limits; the group's name leads when there are several."""
    groups = (((data.get("command") or {}).get("data") or {}).get("groups")) or []
    rows = []
    for group in groups:
        lead = str(group.get("name") or "").split(" ")[0]
        for bucket in group.get("buckets") or []:
            left = bucket.get("remaining_fraction")
            if not isinstance(left, (int, float)):
                continue
            weekly = "week" in str(bucket.get("window") or bucket.get("id") or "").lower()
            label = "Week" if weekly else "5 hours"
            try:
                resets = int(datetime.fromisoformat(bucket.get("reset_time") or "").timestamp())
            except (TypeError, ValueError):
                resets = 0
            rows.append({"label": f"{lead} {label.lower()}" if len(groups) > 1 and lead else label,
                         "used": min(1, max(0, 1 - left)), "resets": resets})
    return rows


def run(*args):
    try:
        return subprocess.run(["agy", *args], capture_output=True, text=True, timeout=20, stdin=subprocess.DEVNULL).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    if command == "acp":
        acp()
    elif command == "models":
        print(json.dumps(models(run("models"))))
    elif command == "usage":
        try:
            data = json.loads(run("usage", "--json"))
        except ValueError:
            data = {}
        print(json.dumps(usage(data)))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
