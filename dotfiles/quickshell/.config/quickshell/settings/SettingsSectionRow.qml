// A row of Settings' sidebar: a page's name over what it's set to, or a
// search hit's name over the page and heading it lives on (`blurb`), with
// the page's icon.
//
// `current` marks the page on show or the arrow keys' hit (fill, tick,
// chevron); hover shows the fill and chevron.

import QtQuick
import Quickshell
import "../services"
import "../flyouts"

Item {
    id: root

    property string icon: ""
    property string label: ""
    property string blurb: ""
    property color blurbColor: Theme.subtext
    property bool current: false
    // the sidebar's form: name and value on one line, the open page drawn as
    // the style's chosen one (ChoiceFace) with no chevron
    property bool oneLine: false

    signal clicked()
    signal hovered()

    width: parent ? parent.width : 0
    // just clear of the two lines of text, so a long list fits unscrolled
    implicitHeight: oneLine ? Theme.fieldHeight
        : Math.max(Theme.fieldHeight, texts.implicitHeight + Theme.spaceS)

    Item {
        anchors.fill: parent

        ChoiceFace {
            id: face
            visible: root.oneLine
            anchors.fill: parent
            row: true
            on: root.current
            hot: mouse.containsMouse
        }
        Rectangle {
            visible: !root.oneLine && (root.current || mouse.containsMouse)
            anchors.fill: parent
            radius: Theme.radiusInner
            color: Theme.hoverFill
        }

        // the arrow keys' row: a tick on the left edge, as a selected row
        Rectangle {
            visible: root.current && !root.oneLine
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.indicatorWidth
            height: parent.height - 6
            radius: Theme.pill(width)
            color: Theme.accent
        }

        Item {
            id: iconCell
            x: Theme.spaceL
            width: Theme.iconCell
            height: parent.height

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.oneLine && root.current ? face.ink
                    : root.current || mouse.containsMouse ? Theme.textStrong : Theme.subtext
                font.family: Theme.fontIcon
                font.pixelSize: Theme.fontIconSize
            }
        }

        Column {
            id: texts
            anchors.left: iconCell.right
            anchors.leftMargin: Theme.spaceM
            anchors.right: root.oneLine ? value.left : chevron.left
            anchors.rightMargin: Theme.spaceS
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
                id: nameText
                width: parent.width
                text: root.label
                elide: Text.ElideRight
                color: root.oneLine ? face.ink : root.current || mouse.containsMouse ? Theme.textStrong : Theme.text
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }

            Text {
                width: parent.width
                visible: text !== "" && !root.oneLine
                text: root.blurb
                elide: Text.ElideRight
                color: root.blurbColor
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontCaption
            }
        }

        // the sidebar's value, after the name
        Text {
            id: value
            visible: root.oneLine
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceM
            anchors.verticalCenter: parent.verticalCenter
            // what the name leaves
            width: !root.oneLine ? 0 : Math.max(0, Math.min(implicitWidth,
                root.width - iconCell.x - iconCell.width - Theme.spaceM - nameText.implicitWidth - Theme.spaceL - Theme.spaceM))
            text: root.blurb
            elide: Text.ElideRight
            color: root.current ? face.ink : root.blurbColor
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontSmall
        }

        Text {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅂"
            visible: !root.oneLine && (root.current || mouse.containsMouse)
            color: Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontSmall
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.hovered()
            onClicked: root.clicked()
        }
    }
}
