// A System page's rows that open something: [{ icon, label, note, run }], run
// the shell line a terminal gets, or a function.

import Quickshell
import QtQuick
import "../../services"
import "../../controls"

Column {
    id: root

    property var tools: []

    width: parent ? parent.width : 0

    Repeater {
        model: root.tools

        FlyoutRow {
            required property var modelData
            leadingIcon: modelData.icon
            label: modelData.label
            note: modelData.note
            onActivated: typeof modelData.run === "function" ? modelData.run()
                : Quickshell.execDetached([Settings.terminal, "-e", "sh", "-c", modelData.run])
        }
    }
}
