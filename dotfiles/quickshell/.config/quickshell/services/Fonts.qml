// The fonts Appearance offers, for the shell and for apps: every installed
// family that can set English text. Qt reads the installed fonts once at
// startup, so one that arrives later is loaded from its files when it's
// picked; if Qt won't take them it's `pending` until a restart. A family Qt
// doesn't have resolves to the first of Looks.fonts.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Looks.js" as Looks

Singleton {
    id: root

    // The families Qt can draw. One two foundries ship comes back as
    // "Name [Foundry]"; Qt still resolves the bare name.
    property var loaded: families()
    // what the scan found, family -> its files
    property var installed: ({})
    // picked families Qt didn't have at startup. This only grows: dropping
    // one would unload its font
    property var wanted: []
    property var pending: []

    // by the name they show under
    readonly property var available: Looks.fonts.filter(has).concat(Object.keys(installed))
        .filter((f, i, all) => all.indexOf(f) === i)
        .sort((a, b) => Looks.fontLabel(a).localeCompare(Looks.fontLabel(b)))

    function families() { return Qt.fontFamilies().map(f => f.replace(/ \[[^\]]*\]$/, "")) }
    function has(family) { return loaded.indexOf(family) !== -1 }
    function resolve(family) { return has(family) ? family : Looks.fonts[0] }

    // a Nerd Font goes by the font's own name, unless that one is installed too
    function label(family) {
        var own = Looks.fontLabel(family)
        return own !== family && available.indexOf(own) !== -1 ? family : own
    }

    function refresh() { if (!scan.running) scan.running = true }

    // loads a picked font Qt doesn't have, once the scan knows its files
    function need(family) {
        if (has(family) || wanted.indexOf(family) !== -1) return
        wanted = wanted.concat([family])
        refresh()
    }

    function reread() {
        loaded = families()
        pending = wanted.filter(f => installed[f] && !has(f))
    }

    Process {
        id: scan
        running: true
        command: ["fc-list", ":lang=en:scalable=True", "--format", "%{family[0]}\t%{file}\n"]
        stdout: StdioCollector {
            onStreamFinished: {
                var found = Looks.parseFonts(text)
                // an unchanged list is left alone, so an open dropdown keeps its place
                if (JSON.stringify(found) !== JSON.stringify(root.installed)) root.installed = found
            }
        }
    }

    Variants {
        model: root.wanted.reduce((all, f) => all.concat(root.installed[f] || []), [])
            .filter((f, i, all) => all.indexOf(f) === i)
        FontLoader {
            required property string modelData
            source: "file://" + modelData.split("/").map(encodeURIComponent).join("/")
            onStatusChanged: if (status === FontLoader.Ready || status === FontLoader.Error) Qt.callLater(root.reread)
        }
    }
}
