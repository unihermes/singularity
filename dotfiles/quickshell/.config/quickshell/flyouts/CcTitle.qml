// The first line of a section on the Control Centre's Look page: its name,
// what it's set to, and small icon buttons (the children) at the right.
import QtQuick
import Quickshell
import "../services"

Item {
    id: root
    property string label: ""
    property string value: ""
    default property alias buttons: tools.data

    width: parent ? parent.width : 0
    implicitHeight: Theme.rowHeight

    component Words: Text {
        anchors.verticalCenter: parent.verticalCenter
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }

    Words {
        id: name
        text: root.label
        color: Theme.subtext
    }
    Words {
        x: name.implicitWidth + Theme.spaceM
        width: tools.x - x - Theme.spaceS
        elide: Text.ElideRight
        text: root.value
        color: Theme.textStrong
    }
    Row {
        id: tools
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceXs
    }
}
