#!/usr/bin/env python3
"""The models Hermes Agent offers: [{ value, text, short }].

  hermes-models.py HERMES

Asks its ACP server, which lists them with a new session; one with no
messages isn't kept.
"""
import json
import subprocess
import sys
import tempfile
import threading


def choices(models):
    """The list for a menu. "auto:" is the default again, under a name Hermes
    can't switch back to."""
    rows = []
    for model in (models or {}).get("availableModels") or []:
        value = model.get("modelId") or ""
        if not value or value.startswith("auto:"):
            continue
        text = model.get("name") or value
        rows.append({"value": value, "text": text, "short": text.split(" · ")[-1]})
    return rows


def ask(hermes):
    with tempfile.TemporaryDirectory() as folder:
        try:
            proc = subprocess.Popen([hermes, "acp"], cwd=folder, text=True, stdin=subprocess.PIPE,
                                    stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        except OSError:
            return {}
        limit = threading.Timer(30, proc.kill)
        limit.start()
        try:
            for number, method, params in ((1, "initialize", {"protocolVersion": 1, "clientCapabilities": {}}),
                                           (2, "session/new", {"cwd": folder, "mcpServers": []})):
                proc.stdin.write(json.dumps({"jsonrpc": "2.0", "id": number, "method": method, "params": params}) + "\n")
                proc.stdin.flush()
                for line in proc.stdout:
                    try:
                        answer = json.loads(line)
                    except ValueError:
                        continue
                    if answer.get("id") == number and "method" not in answer:
                        break
                else:
                    return {}
            return (answer.get("result") or {}).get("models") or {}
        except OSError:
            return {}
        finally:
            limit.cancel()
            proc.kill()
            proc.wait()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    print(json.dumps(choices(ask(sys.argv[1]))))
