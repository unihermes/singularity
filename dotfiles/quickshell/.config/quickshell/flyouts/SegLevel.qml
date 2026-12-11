// A level as a row of cells: a short label, twenty cells lit up to the
// value, the value. Click or drag along it; scroll steps by five.
import Quickshell
import QtQuick
import "../services"

Item {
    id: root
    property string label: ""
    property real value: 0
    property string valueText: Math.round(value) + "%"
    property bool warn: false
    signal moved(real v)

    readonly property int cells: 20
    width: parent ? parent.width : 0
    height: Theme.rowHeightTall

    Text {
        id: name
        anchors.left: parent.left
        anchors.leftMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.fs(30)
        text: root.label
        color: Theme.textStrong
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }
    Text {
        id: readout
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.fs(46)
        horizontalAlignment: Text.AlignRight
        text: root.warn ? "mute" : root.valueText
        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.pixelSize: Theme.fontSmall
    }
    Row {
        id: track
        anchors.left: name.right
        anchors.leftMargin: Theme.spaceS
        anchors.right: readout.left
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        height: Theme.fs(12)
        spacing: Theme.fs(2)
        Repeater {
            model: root.cells
            Rectangle {
                required property int index
                width: (track.width - track.spacing * (root.cells - 1)) / root.cells
                height: track.height
                radius: Theme.fs(2)
                color: !root.warn && index < Math.round(root.value / 100 * root.cells) ? Theme.meterFill : Theme.overlay
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function at(x) {
            root.moved(Math.round(Math.max(0, Math.min(1, (x - track.x) / track.width)) * 100))
        }
        onPressed: m => at(m.x)
        onPositionChanged: m => { if (pressed) at(m.x) }
        onWheel: w => root.moved(Math.max(0, Math.min(100, root.value + (w.angleDelta.y > 0 ? 5 : -5))))
    }
}
