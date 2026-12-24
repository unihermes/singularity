// The mark on a list's current row, over the row's ground, as the style
// draws it (Theme.rowMark): a tick on the left edge, or an accent tint.

import QtQuick
import "../services"

Rectangle {
    id: root

    property bool on: false
    // the tick's distance from the edge, in a list inside a rounded frame
    property int inset: 0

    anchors.fill: parent
    visible: on
    color: Theme.rowMark === "tint" ? Theme.alpha(Theme.accent, 0.24) : "transparent"

    Rectangle {
        visible: Theme.rowMark === "tick"
        x: root.inset
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.indicatorWidth
        height: parent.height - 6
        radius: Theme.pill(width)
        color: Theme.accent
    }
}
