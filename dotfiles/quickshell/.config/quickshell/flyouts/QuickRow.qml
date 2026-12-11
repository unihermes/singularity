// A pill row of the Ubuntu Control Centre's pages: a network, a device, a
// choice. The one in use fills with the accent.

import QtQuick
import "../services"

Rectangle {
    id: row
    property string icon: ""
    property string label: ""
    property string caption: ""
    property string trailing: ""
    property bool lit: false
    property bool busy: false
    signal clicked()

    width: parent ? parent.width : implicitWidth
    height: Theme.fs(44)
    radius: height / 2
    color: lit ? Theme.accent : rowMouse.containsMouse && enabled ? Theme.border : Theme.overlay
    opacity: enabled ? 1 : 0.5

    Text {
        id: glyph
        visible: row.icon !== ""
        x: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: row.icon
        color: row.lit ? Theme.textOnAccent : Theme.textStrong
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize
    }
    Column {
        anchors.left: glyph.visible ? glyph.right : parent.left
        anchors.leftMargin: glyph.visible ? Theme.spaceM : Theme.spaceL
        anchors.right: tail.left
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            text: row.label
            elide: Text.ElideRight
            color: row.lit ? Theme.textOnAccent : Theme.textStrong
            font.family: Theme.fontText
            font.pixelSize: Theme.fontBody
            font.weight: row.caption !== "" ? Theme.weightStrong : Font.Normal
        }
        Text {
            visible: row.caption !== ""
            width: parent.width
            text: row.caption
            elide: Text.ElideRight
            color: row.lit ? Qt.alpha(Theme.textOnAccent, 0.75) : Theme.subtext
            font.family: Theme.fontText
            font.pixelSize: Theme.fontCaption
        }
    }
    Text {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: row.busy ? "…" : row.trailing
        color: row.lit ? Qt.alpha(Theme.textOnAccent, 0.75) : Theme.subtext
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontCaption
    }
    MouseArea {
        id: rowMouse
        anchors.fill: parent
        enabled: row.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }
}
