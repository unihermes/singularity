// The sidebar's keyboard shortcuts (Ctrl+/ or /keys), in the conversation's place.
import QtQuick
import "../services"
import "../controls"

ListView {
    id: root

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: [
        ["Send, or queue while it works", "Enter"], ["New line", "Shift+Enter"],
        ["Allow, Approve or Answer", "Alt+Enter"], ["Pick a numbered choice", "Alt+1 to 9"],
        ["Chat, Code", "Ctrl+1, Ctrl+2"], ["New conversation", "Ctrl+N"], ["History", "Ctrl+H"],
        ["Provider", "Ctrl+M"], ["Model", "Ctrl+Shift+M"], ["Next mode, in Code", "Shift+Tab"],
        ["Pin", "Ctrl+P"], ["Dock or center", "Ctrl+D"], ["Reload", "Ctrl+R"],
        ["This list", "Ctrl+/"], ["Close", "Escape"]
    ]
    delegate: FlyoutRow {
        required property var modelData
        width: root.width - Theme.scrollGutter
        label: modelData[0]
        trailing: modelData[1]
        trailingIsValue: true
        enabled: false
    }
    ScrollBar { flickable: root; anchors.right: parent.right }
}
