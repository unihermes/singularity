// The battery's charge mode and Custom's resume and stop points, for the
// Settings window's Power page: read from sysfs, written by
// singularity-charge through pkexec. Here rather than on the page, so a
// write outlives it.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string helper: "/usr/local/lib/singularity/singularity-charge"
    property bool helperFound: false
    // the kernel's charge_types name, "" until read or on a battery without one
    property string mode: ""
    property int start: 0
    property int stop: 0
    readonly property bool busy: writer.running

    // a write() has settled; error is the helper's complaint
    signal writeFinished(bool ok, string error)

    function refresh() { if (Platform.has("charge-modes")) reader.running = true }

    // steps of 5, kept 5 apart (Dell: stop 55-100, start 50-95); shown at
    // once, saved by write("Custom")
    function setPoint(which, pct) {
        pct = Math.round(pct / 5) * 5
        if (which === "stop") {
            stop = Math.max(55, Math.min(100, pct))
            start = Math.min(start, stop - 5)
        } else {
            start = Math.max(50, Math.min(95, pct))
            stop = Math.max(stop, start + 5)
        }
    }

    function write(name) {
        if (busy) return
        mode = name
        writer.command = ["pkexec", helper, name].concat(name === "Custom" ? [String(start), String(stop)] : [])
        writer.running = true
    }

    Connections {
        target: Platform
        function onInventoryChanged() { root.refresh() }
    }

    Process {
        id: reader
        command: ["sh", "-c",
            "[ -x " + root.helper + " ] && echo helper; "
            + "for b in /sys/class/power_supply/BAT*; do [ -e \"$b/charge_types\" ] || continue; "
            + "cat \"$b/charge_types\" \"$b/charge_control_start_threshold\" \"$b/charge_control_end_threshold\"; break; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n").filter(l => l !== "")
                root.helperFound = lines[0] === "helper"
                if (root.helperFound) lines.shift()
                var m = lines.length >= 3 ? /\[(\w+)\]/.exec(lines[0]) : null
                root.mode = m ? m[1] : ""
                if (m) {
                    root.start = Number(lines[1])
                    root.stop = Number(lines[2])
                }
            }
        }
    }

    Process {
        id: writer
        stderr: StdioCollector { id: writeErr }
        onExited: code => {
            root.writeFinished(code === 0, writeErr.text.trim())
            root.refresh()
        }
    }
}
