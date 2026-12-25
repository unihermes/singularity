// The frame style inside a control's own stroke: double adds an inset inner
// stroke; channel, single and none nothing. `sunken` marks a field or a pressed button.

import QtQuick
import "../services"

Item {
    id: root

    property color stroke: Theme.stroke
    property color ground: "transparent"
    property bool sunken: false
    // the host's corner radius, which the inner stroke follows
    property real radius: 0

    anchors.fill: parent

    StyleFrame {
        visible: Theme.frameCustom
        stroke: root.stroke
        ground: root.ground
        control: true
        sunken: root.sunken
    }

    Rectangle {
        visible: Theme.frameDouble
        anchors.fill: parent
        anchors.margins: 2
        radius: Math.max(0, root.radius - 2)
        color: "transparent"
        border.width: Theme.borderWidth
        // fainter at rest, so the pair reads as one edge; lit with the state
        border.color: Qt.colorEqual(root.stroke, Theme.stroke)
            ? Theme.alpha(Theme.frameStroke, 0.45) : Theme.frameStroke
    }
}
