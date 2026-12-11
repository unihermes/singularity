// A round, filled button of the Ubuntu Control Centre (Quick Settings).

import QtQuick
import "../services"

Rectangle {
    id: round
    property string icon: ""
    property bool lit: false
    signal clicked()
    implicitWidth: Theme.fs(36)
    implicitHeight: implicitWidth
    radius: width / 2
    color: round.lit ? Theme.accent : roundMouse.containsMouse ? Theme.border : Theme.overlay
    Text {
        anchors.centerIn: parent
        text: round.icon
        color: round.lit ? Theme.textOnAccent : Theme.textStrong
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize
    }
    MouseArea {
        id: roundMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: round.clicked()
    }
}
