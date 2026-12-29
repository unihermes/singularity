// A Settings boolean as a switch at the right of its field; `clicked` asks
// for the flip, so the setting stays the one place it's kept.

import QtQuick
import "../../controls"

Switch {
    property bool on: false
    signal clicked()

    anchors.right: parent ? parent.right : undefined
    checked: on
    onToggled: clicked()
}
