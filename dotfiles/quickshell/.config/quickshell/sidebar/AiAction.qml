// A quiet word to click in the transcript (Copy, Edit). With `copies` set, a
// click puts that on the clipboard and the word reads Copied for a moment.
import Quickshell
import QtQuick
import "../services"

AiCaption {
    id: root

    property string label: ""
    property string copies: ""
    signal clicked()

    text: copied.running ? "󰄬 Copied" : label
    color: mouse.containsMouse ? Theme.textStrong : Theme.subtext

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -Theme.spaceS
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.copies !== "") {
                Quickshell.execDetached(["wl-copy", "--", root.copies])
                copied.restart()
            }
            root.clicked()
        }
    }
    Timer { id: copied; interval: 1500 }
}
