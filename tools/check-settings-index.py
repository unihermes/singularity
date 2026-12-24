#!/usr/bin/env python3
# Checks services/SettingsIndex.js against the Settings pages, both ways:
#   - a field on a page with no index entry (search can't find it)
#   - an index entry whose label is nowhere on its page (the result opens the
#     page but highlights nothing, since scrollTo matches the label exactly)
#
# Run by the pre-commit hook when a page or the index is staged; exits 1 on
# drift. Runtime-built labels are skipped; an entry may name a heading.
# Intended exceptions go in ALLOW, with the reason.
import os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                    "..", "dotfiles", "quickshell", ".config", "quickshell")

# (page, label) pairs that are fine as they are, with the reason
ALLOW = {
    # rows in the Appearance page's live preview, a picture of a flyout
    ("appearance", "Speakers"): "a row in the live preview",
    ("appearance", "More in Settings"): "a row in the live preview",
    # readouts inside one saved network, opened from its row
    ("network", "Security"): "a readout under each saved network",
    ("network", "Last joined"): "a readout under each saved network",
    ("network", "Networks"): "a heading that carries a count (NETWORKS  n)",
    ("windowrules", "Open now"): "chips under the Add a rule… row while it's open",
    ("bluetooth", "Reconnect by itself"): "a switch under each paired device",
    ("bluetooth", "Type"): "a readout under each paired device",
    ("bluetooth", "Address"): "a readout under each paired device",
    ("bluetooth", "Name"): "a field under each paired device",
    ("bluetooth", "Remove"): "a button under each paired device",
    ("datetime", "Zone name"): "only while the zone is an old alias",
    ("audio", "Plays on"): "a dropdown under each app playing",
    ("notifications", "Popups"): "a switch under each app",
    ("display", "Status"): "a readout under each display that's off",
    ("power", "Balanced"): "a radio row built from PpdProfile.choices",
    ("display", "Showing"): "a readout under each duplicated display",
    ("display", "Keep this?"): "only while a display change waits to be kept",
    ("display", "Resolution"): "a dropdown under each display",
    ("display", "Refresh rate"): "a choice under each display",
    ("display", "Scale"): "a choice under each display",
    ("display", "Rotation"): "a choice under each display",
    ("updates", "Finish updating"): "only while an update has steps left to do",
    ("input", "Variant"): "a dropdown under each keyboard layout",
}

def main():
    idx = open(os.path.join(ROOT, "services", "SettingsIndex.js")).read()
    indexed = {}
    for page, label in re.findall(
            r'\{\s*page:\s*"([a-z]+)",\s*section:\s*"[^"]*",\s*label:\s*"([^"]*)"', idx):
        indexed.setdefault(page, set()).add(label)

    problems = []
    pages = set()
    for f in sorted(os.listdir(os.path.join(ROOT, "settings"))):
        m = re.match(r"SettingsPage([A-Z]\w+)\.qml$", f)
        if not m:
            continue
        page = m.group(1).lower()
        pages.add(page)
        src = open(os.path.join(ROOT, "settings", f)).read()
        # Appearance's rows are in settings/appearance/<Tab>Tab.qml, and its
        # changes bar in ChangesBar.qml
        if page == "appearance":
            app = os.path.join(ROOT, "settings", "appearance")
            for g in sorted(os.listdir(app)):
                if g.endswith("Tab.qml") or g == "ChangesBar.qml":
                    src += "\n" + open(os.path.join(app, g)).read()

        # a field: a SettingsField block, or a one-line component use that
        # carries a label (Appearance's Stepper)
        fields = set()
        for blk in re.finditer(r"SettingsField\s*\{(.*?)\n\s{4}\}", src, re.S):
            # a label built at runtime ("Workspace " + key) can't be checked
            lm = re.search(r'^\s*label:\s*"([^"]+)"\s*(?:$|;|//)', blk.group(1), re.M)
            if lm:
                fields.add(lm.group(1))
        for lm in re.finditer(r'^\s*[A-Z]\w*\s*\{\s*label:\s*"([^"]+)"', src, re.M):
            fields.add(lm.group(1))

        have = indexed.get(page, set())
        for label in sorted(fields - have):
            if (page, label) not in ALLOW:
                problems.append(f"{page}: field \"{label}\" has no index entry")
        for label in sorted(have):
            # a field's label, or a section heading (FlyoutHeading, in capitals)
            if f'"{label}"' in src or f'"{label.upper()}"' in src:
                continue
            if (page, label) not in ALLOW:
                problems.append(f"{page}: index entry \"{label}\" is not on the page")

    for page in sorted(set(indexed) - pages):
        problems.append(f"{page}: index entries for a page that doesn't exist")

    for p in problems:
        print(p)
    return 1 if problems else 0

if __name__ == "__main__":
    sys.exit(main())
