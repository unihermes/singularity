# Claude Code: the theme the shell writes (unless one was picked with /theme)
# and the fullscreen renderer (unless /tui picked one).
applies() { command -v claude >/dev/null; }
apply() {
  python3 - <<'PY'
import json, os
path = os.path.expanduser("~/.claude/settings.json")
try:
    with open(path) as f:
        settings = json.load(f)
except FileNotFoundError:
    settings = {}
before = dict(settings)
if settings.get("theme", "dark") == "dark":
    settings["theme"] = "custom:singularity"
settings.setdefault("tui", "fullscreen")
if settings != before:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".new", "w") as f:
        json.dump(settings, f, indent=2)
        f.write("\n")
    os.replace(path + ".new", path)
PY
}
