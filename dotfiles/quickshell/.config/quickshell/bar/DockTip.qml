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
    y: side === "bottom" ? -height - Theme.spaceL : (parent.height - height) / 2
    z: 20
    width: tipText.implicitWidth + Theme.spaceXxl
    height: tipText.implicitHeight + Theme.spaceL
    radius: Theme.radius
    color: Theme.alpha(Theme.bar, Math.min(1, Theme.barOpacity + 0.25))
    border.width: 1
    border.color: Theme.ink(0.12, 0.2)
    Text {
        id: tipText
        anchors.centerIn: parent
        color: Theme.text
        font.family: Theme.fontText
        font.pixelSize: Theme.barLabelSize
    }
}
