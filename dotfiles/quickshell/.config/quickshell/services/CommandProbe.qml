// Whether a command is on PATH (cava, claude, checkupdates): checked at
// startup, then after each pacman transaction (PacmanWatch) while
// missing. Installed another way: seen on the next reload.

import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    required property string name
    property bool found: false
    // the first check is done, so `found` false means missing
    property bool checked: false

    Process {
        id: probe
        running: true
        command: ["sh", "-c", "command -v " + root.name]
        onExited: code => { root.found = (code === 0); root.checked = true }
    }

    Component.onCompleted: if (!found) PacmanWatch.waiting++
    Component.onDestruction: if (!found) PacmanWatch.waiting--
    onFoundChanged: PacmanWatch.waiting += found ? -1 : 1

    Connections {
        target: PacmanWatch
        function onTransactionsChanged() { if (!root.found && !probe.running) probe.running = true }
    }
}
