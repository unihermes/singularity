// An open page's icon (the accent, lightened) and name, large, over the page
// beside the sidebar, with the page's own buttons (`actions`) at the right.

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    property string icon: ""
    property string label: ""
    property Component actions: null

    width: parent ? parent.width : 0
    height: Math.max(iconText.implicitHeight, nameText.implicitHeight, actionsBox.height) + Theme.spaceS

    Row {
        x: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceL

        Text {
            id: iconText
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            color: Theme.hasAccent ? Qt.lighter(Theme.accent, 1.4) : Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontTitle
        }

        Text {
            id: nameText
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.pixelSize: Theme.fontTitle
            font.weight: Theme.strongWeight(QsWindow.window)
        }
    }

    Loader {
        id: actionsBox
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        active: root.actions !== null
        sourceComponent: root.actions
    }
}
