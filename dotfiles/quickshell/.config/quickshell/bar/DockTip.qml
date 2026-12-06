// The Dock's name label beside an icon, on the side away from the screen
// edge (`side`, Settings.dockPosition).

import "../services"
import QtQuick

Rectangle {
    property alias text: tipText.text
    property string side: "bottom"
    x: side === "left" ? parent.width + Theme.sp(14)
        : side === "right" ? -width - Theme.sp(14)
        : (parent.width - width) / 2
    y: side === "bottom" ? -height - Theme.sp(8) : (parent.height - height) / 2
    z: 20
    width: tipText.implicitWidth + Theme.sp(16)
    height: tipText.implicitHeight + Theme.sp(8)
    radius: Theme.radius
    color: Qt.rgba(Theme.bar.r, Theme.bar.g, Theme.bar.b, Math.min(1, Theme.barOpacity + 0.25))
    border.width: 1
    border.color: Theme.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.2)
    Text {
        id: tipText
        anchors.centerIn: parent
        color: Theme.text
        font.family: Theme.fontText
        font.pixelSize: Theme.barLabelSize
    }
}
