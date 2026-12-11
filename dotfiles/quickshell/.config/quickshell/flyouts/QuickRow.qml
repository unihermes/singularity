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
    // in a QuickCard: no fill of its own, the one in use shows a tick
    property bool flat: false
    // a fill in the alert colour (an action armed for its second click)
    property bool danger: false
    readonly property bool filled: !flat && lit || danger
    signal clicked()

    width: parent ? parent.width : implicitWidth
    height: flat ? Theme.fs(caption !== "" ? 50 : 42) : Theme.fs(44)
    radius: flat ? 0 : height / 2
    color: danger ? Theme.alert : filled ? Theme.accent
        : rowMouse.containsMouse && enabled ? Theme.border
        : flat ? "transparent" : Theme.overlay
    opacity: enabled ? 1 : 0.5

    Text {
        id: glyph
        visible: row.icon !== ""
        x: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: row.icon
        color: row.filled ? Theme.textOnAccent : row.lit ? Theme.accent : Theme.textStrong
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
            color: row.filled ? Theme.textOnAccent : row.lit ? Theme.accent : Theme.textStrong
            font.family: Theme.fontText
            font.pixelSize: Theme.fontBody
            font.weight: row.caption !== "" ? Theme.weightStrong : Font.Normal
        }
        Text {
            visible: row.caption !== ""
            width: parent.width
            text: row.caption
            elide: Text.ElideRight
            color: row.filled ? Qt.alpha(Theme.textOnAccent, 0.75) : Theme.subtext
            font.family: Theme.fontText
            font.pixelSize: Theme.fontCaption
        }
    }
    Text {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        text: row.busy ? "…" : row.flat && row.lit && row.trailing === "" ? "󰄬" : row.trailing
        color: row.filled ? Qt.alpha(Theme.textOnAccent, 0.75) : row.flat && row.lit ? Theme.accent : Theme.subtext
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
