// A pill toggle: the body switches it, the arrow opens its page.

import QtQuick
import "../services"

Rectangle {
    id: tog
    property string icon: ""
    property string title: ""
    property string caption: ""
    property bool lit: false
    property bool usable: true
    property bool menu: true
    signal toggled()
    signal opened()
    height: Theme.fs(50)
    radius: height / 2
    color: tog.lit ? Theme.accent : togMouse.containsMouse ? Theme.border : Theme.overlay
    opacity: usable ? 1 : 0.5

    Text {
        id: glyph
        x: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: tog.icon
        color: tog.lit ? Theme.textOnAccent : Theme.textStrong
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize + Theme.spaceXs
    }
    Column {
        anchors.left: glyph.right
        anchors.leftMargin: Theme.spaceM
        anchors.right: arrow.visible ? arrow.left : parent.right
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            text: tog.title
            elide: Text.ElideRight
            color: tog.lit ? Theme.textOnAccent : Theme.textStrong
            font.family: Theme.fontText
            font.pixelSize: Theme.fontBody
            font.weight: Theme.weightStrong
        }
        Text {
            width: parent.width
            text: tog.caption
            elide: Text.ElideRight
            color: tog.lit ? Qt.alpha(Theme.textOnAccent, 0.75) : Theme.subtext
            font.family: Theme.fontText
            font.pixelSize: Theme.fontCaption
        }
    }
    MouseArea {
        id: togMouse
        anchors.fill: parent
        enabled: tog.usable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tog.toggled()
    }
    Item {
        id: arrow
        visible: tog.menu
        width: Theme.fs(40)
        height: parent.height
        anchors.right: parent.right
        Text {
            anchors.centerIn: parent
            text: "󰅂"
            color: tog.lit ? Theme.textOnAccent : Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }
        MouseArea {
            anchors.fill: parent
            enabled: tog.usable
            cursorShape: Qt.PointingHandCursor
            onClicked: tog.opened()
        }
    }
}
