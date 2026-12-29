// A level row: an icon button, a slider and the value, with an optional
// chevron that opens the control's page. Volume, brightness.
import Quickshell
import QtQuick
import "../services"
import "../controls"

Item {
    id: level
    property string icon: ""
    property bool warn: false
    property real value: 0
    property string valueText: Math.round(value) + "%"
    property bool chevron: false
    property bool expanded: false
    signal iconClicked()
    signal moved(real v)
    signal moreClicked()

    width: parent ? parent.width : 0
    height: Theme.rowHeightTall + 4
    readonly property real spacing: Theme.spaceS
    // the icon button's own outline stays clear of the row's
    readonly property real inset: Theme.spaceS
    readonly property bool hot: rowHover.hovered && level.chevron
    readonly property color edge: hot ? Theme.strokeHover : "transparent"

    HoverHandler { id: rowHover }

    // the outline runs over the whole row, slider included
    Rectangle {
        z: 1
        anchors.fill: parent
        radius: Theme.cardRadius(level)
        color: "transparent"
        border.width: Theme.controlBorder(level.edge)
        border.color: Theme.controlStroke(level.edge)
        ControlEdge {
            visible: level.hot
            stroke: level.edge
            radius: parent.radius
        }
    }

    IconButton {
        id: glyphBtn
        anchors.left: parent.left
        anchors.leftMargin: level.inset
        anchors.verticalCenter: parent.verticalCenter
        icon: level.icon
        warn: level.warn
        onClicked: level.iconClicked()
    }
    Slider {
        anchors.left: glyphBtn.right
        anchors.leftMargin: level.spacing
        anchors.verticalCenter: parent.verticalCenter
        width: level.width - level.inset - glyphBtn.width - more.width - level.spacing * 2
        value: level.value
        opacity: level.warn ? 0.5 : 1
        onMoved: v => level.moved(v)
    }
    // the percent and the chevron are one button, framed together
    Rectangle {
        id: more
        readonly property bool hot: level.chevron && moreMouse.containsMouse
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.fs(44) + (level.chevron ? Theme.controlSize : 0) + Theme.spaceS
        height: level.height
        radius: Theme.cardRadius(level)
        color: hot ? Theme.hoverFillSoft : "transparent"

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.fs(44)
            horizontalAlignment: Text.AlignRight
            text: level.valueText
            color: Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontSmall
        }
        Text {
            visible: level.chevron
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.controlSize
            horizontalAlignment: Text.AlignHCenter
            text: level.expanded ? "󰅀" : "󰅂"
            color: more.hot ? Theme.textStrong : Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }
        MouseArea {
            id: moreMouse
            anchors.fill: parent
            enabled: level.chevron
            hoverEnabled: enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: level.moreClicked()
        }
    }
}
