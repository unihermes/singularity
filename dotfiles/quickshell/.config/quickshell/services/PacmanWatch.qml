// One tail of pacman's log for every CommandProbe still waiting for its
// command: `transactions` counts each completed transaction.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // probes whose command is still missing
    property int waiting: 0
    property int transactions: 0

    Process {
        running: root.waiting > 0
        command: ["tail", "-n0", "-F", "/var/log/pacman.log"]
        stdout: SplitParser {
            onRead: line => { if (line.indexOf("transaction completed") !== -1) root.transactions++ }
        }
    }
}
