// The standalone windows' one-line title bar: accent bar, name and subtitle,
// `slot` (Settings' search), Close; drags the window. While `linked` (a page
// is open), the name is a link `back` to Home.

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    // the FloatingWindow this heads; needs close() and startSystemMove()
    required property var window
    property string title: ""
    property string subtitle: ""
    property bool linked: false
    // the space between the title and Close, for a search field
    readonly property alias slot: slot

    signal back()

    x: Theme.windowPad
    y: Theme.windowPad
    width: window.width - Theme.windowPad * 2
    height: Theme.rowHeightTall + Theme.spaceM

    MouseArea {
        anchors.fill: parent
        onPressed: root.window.startSystemMove()
    }

    Rectangle {
        id: bar
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(3, Theme.borderWidth * 3)
        height: titleText.implicitHeight
        radius: Theme.pill(width)
        color: Theme.accent
    }

    Text {
        id: titleText
        anchors.left: bar.right
        anchors.leftMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: titleMouse.containsMouse ? Theme.accent : Theme.textStrong
        font.family: Theme.textFont(QsWindow.window)
        font.pixelSize: Theme.fontTitle
        font.weight: Theme.strongWeight(QsWindow.window)

        MouseArea {
            id: titleMouse
            anchors.fill: parent
            enabled: root.linked
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.back()
        }
    }

    Text {
        id: subtitleText
        anchors.left: titleText.right
        anchors.leftMargin: Theme.spaceM
        anchors.baseline: titleText.baseline
        // as much as fits beside a search field, all of it without one
        width: Math.min(implicitWidth, slot.children.length > 0 ? Theme.fit(280) : closeBtn.x - x - Theme.spaceL)
        elide: Text.ElideRight
        text: root.subtitle
        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontCaption
    }

    Item {
        id: slot
        anchors.left: subtitleText.right
        anchors.leftMargin: Theme.spaceXl
        anchors.right: closeBtn.left
        anchors.rightMargin: Theme.spaceL
        height: parent.height
    }

    Rectangle {
        id: closeBtn
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: closeLabel.implicitWidth + Theme.spaceXl * 2
        height: Theme.rowHeight
        radius: Theme.radiusInner
        color: closeMouse.containsMouse ? Theme.hoverFill : Theme.fieldFill
        border.width: Theme.borderWidth
        border.color: closeMouse.containsMouse ? Theme.strokeHover : Theme.stroke

        Text {
            id: closeLabel
            anchors.centerIn: parent
            text: "Close"
            color: closeMouse.containsMouse ? Theme.textStrong : Theme.text
            font.family: Theme.textFont(QsWindow.window)
            font.pixelSize: Theme.fontSmall
            font.weight: Theme.strongWeight(QsWindow.window)
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.window.close()
        }
    }
}
