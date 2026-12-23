// A Control Centre switch as a row: its icon on an accent block while it's on,
// its name, its state in words. A click flips it; the chevron opens its page.
import Quickshell
import QtQuick
import "../services"

Item {
    id: row
    required property var cc
    // one of CcSwitches' entries
    required property var entry
    property string page: entry.page
    width: parent ? parent.width : 0
    height: Theme.rowHeight

    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius(row)
        color: rowMouse.containsMouse ? Theme.hoverFill : "transparent"
    }
    Rectangle {
        id: block
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconCell
        height: Theme.controlSize
        radius: Theme.radiusInner
        color: row.entry.on ? Theme.accent : "transparent"
        Text {
            anchors.centerIn: parent
            text: row.entry.icon
            color: row.entry.on ? Theme.textOnAccent : Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontBody
        }
    }
    Text {
        id: name
        anchors.left: block.right
        anchors.leftMargin: Theme.spaceM
        anchors.verticalCenter: parent.verticalCenter
        text: row.entry.title
        color: rowMouse.containsMouse ? Theme.textStrong : Theme.text
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }
    Text {
        anchors.left: name.right
        anchors.leftMargin: Theme.spaceL
        anchors.right: more.left
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: row.entry.caption
        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }
    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.entry.toggle()
    }
    // keeps its room without a page, so the states line up
    IconButton {
        id: more
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: row.page !== ""
        icon: "󰅂"
        onClicked: row.cc.page = row.page
    }
}
