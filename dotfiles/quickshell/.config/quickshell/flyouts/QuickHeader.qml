// The title of an Ubuntu Control Centre page: a round back button, the page's
// name, and a note at the right.

import QtQuick
import "../services"

Item {
    id: root
    property string text: ""
    property string hint: ""
    signal back()

    width: parent ? parent.width : implicitWidth
    height: Theme.fs(36)

    QuickRound {
        id: backButton
        icon: "󰅁"
        onClicked: root.back()
    }
    Text {
        anchors.left: backButton.right
        anchors.leftMargin: Theme.spaceM
        anchors.right: note.left
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        text: root.text.charAt(0) + root.text.slice(1).toLowerCase()
        elide: Text.ElideRight
        color: Theme.textStrong
        font.family: Theme.fontText
        font.pixelSize: Theme.fontBody + 2
        font.weight: Theme.weightStrong
    }
    Text {
        id: note
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.hint
        color: Theme.subtext
        font.family: Theme.fontText
        font.pixelSize: Theme.fontCaption
    }
}
