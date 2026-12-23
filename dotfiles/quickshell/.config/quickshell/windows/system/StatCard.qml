// A headline figure on System's Home: caption, big number, optional meter
// (`fraction` -1 drops it), a line of detail, and with `history` the last
// minute over the meter.

import QtQuick
import Quickshell
import "../../services"
import "../../flyouts"

Item {
    id: root

    property string caption: ""
    property string value: "--"
    property string detail: ""
    // 0..1, or -1 for no meter
    property real fraction: -1
    property bool critical: false
    property bool available: true
    // samples for the line, one a second; empty for none
    property var history: []
    // false: no line, nor room for one
    property bool graph: true
    property real historyFloor: 0
    property real historyCeiling: 1

    signal activated()

    implicitHeight: body.implicitHeight + Theme.spaceXl * 2

    Rectangle {
        id: card
        readonly property color edge: mouse.containsMouse ? Theme.strokeHover : Theme.stroke
        anchors.fill: parent
        radius: Theme.radiusInner
        color: Theme.controlFill(mouse.containsMouse ? Theme.hoverFillSoft : "transparent")
        border.width: Theme.controlBorder(edge)
        border.color: Theme.controlStroke(edge)

        ControlEdge { stroke: card.edge; radius: card.radius }
    }

    Column {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.spaceXl
        anchors.rightMargin: Theme.spaceXl
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceS

        Text {
            width: parent.width
            text: Theme.heading(root.caption)
            elide: Text.ElideRight
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.pixelSize: Theme.fontSmall
            font.weight: Theme.headingBold ? Theme.strongWeight(QsWindow.window) : Theme.bodyWeight(QsWindow.window)
            font.letterSpacing: Theme.headingSpacing
        }

        Text {
            width: parent.width
            text: root.value
            elide: Text.ElideRight
            color: !root.available ? Theme.subtext
                : root.critical ? Theme.alert : Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontTitle
        }

        Spark {
            visible: root.graph
            opacity: root.history.length > 0 ? 1 : 0
            width: parent.width
            height: Theme.row(26)
            bare: true
            series: [{ values: root.history, color: root.critical ? Theme.alert : Theme.accent, fill: true }]
            floor: root.historyFloor
            ceiling: root.historyCeiling
        }

        // the style's own level
        Slider {
            interactive: false
            visible: root.fraction >= 0
            width: parent.width
            value: root.available ? root.fraction * 100 : 0
            fillColor: root.critical ? Theme.alert : Theme.meterFill
        }

        Text {
            visible: root.detail !== ""
            width: parent.width
            text: root.detail
            elide: Text.ElideRight
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontSmall
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
