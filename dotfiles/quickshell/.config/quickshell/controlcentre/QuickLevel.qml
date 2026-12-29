// A thin track, filled from the left, with a round handle.

import QtQuick
import "../services"

Item {
    id: level
    property int value: 0
    property bool dimmed: false
    signal moved(int v)
    // Left and Right (KeyNav)
    function keyStep(delta) { moved(Math.max(0, Math.min(100, value + delta * 5))) }
    implicitHeight: Theme.fs(36)
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Theme.fs(6)
        radius: height / 2
        color: Theme.overlay
        Rectangle {
            width: handle.x + handle.width / 2
            height: parent.height
            radius: parent.radius
            color: level.dimmed ? Theme.subtext : Theme.accent
        }
    }
    Rectangle {
        id: handle
        width: Theme.fs(18)
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: (level.width - width) * level.value / 100
        color: Theme.bright
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function at(x) {
            level.moved(Math.round(Math.max(0, Math.min(1, (x - handle.width / 2) / (level.width - handle.width))) * 100))
        }
        onPressed: m => at(m.x)
        onPositionChanged: m => { if (pressed) at(m.x) }
        onWheel: w => level.moved(Math.max(0, Math.min(100, level.value + (w.angleDelta.y > 0 ? 5 : -5))))
    }
}
