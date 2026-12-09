#!/usr/bin/env python3
"""List models available on the local Ollama server, best first.

Models measured to work well as the sidebar's agent come first, in this order;
the rest follow as Ollama lists them (newest first). The first one is what a
tab uses until a model is picked.
"""
import json
import urllib.error
import urllib.request

PREFERRED = ["gemma4:12b", "qwen3.5:9b"]


def ranked(names):
    first = [n for n in PREFERRED if n in names]
    return first + [n for n in names if n not in first]


if __name__ == "__main__":
    try:
        with urllib.request.urlopen("http://127.0.0.1:11434/api/tags", timeout=3) as response:
            models = json.load(response).get("models", [])
        print(json.dumps(ranked([m["name"] for m in models if m.get("name")])))
    except (urllib.error.URLError, OSError, ValueError):
        print("[]")
