// A label on the left and its value on the right, elided to fit. Used by
// the System window.

import QtQuick
import Quickshell
import "../services"

Item {
    id: info
    property string label: ""
    property string value: ""
    // overrides the value text's default color, for a line that needs
    // to stand out (e.g. a non-empty failed-units list)
    property var valueColor: undefined

    width: parent ? parent.width : 0
    height: Theme.chipHeight

    Text {
        id: infoLabel
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: info.label
        color: Theme.text
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }

    Text {
        anchors.left: infoLabel.right
        anchors.leftMargin: Theme.spaceL
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: info.value
        color: info.valueColor !== undefined ? info.valueColor : Theme.textStrong

        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }
}
