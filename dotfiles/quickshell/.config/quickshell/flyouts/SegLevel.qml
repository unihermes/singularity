// A level on one line: a short label, the style's slider, the value and an
// optional chevron that opens its page. Click or drag along it; scroll steps
// by five.
import Quickshell
import QtQuick
import "../services"

Item {
    id: root
    property string label: ""
    property real value: 0
    property string valueText: Math.round(value) + "%"
    property bool warn: false
    property bool chevron: false
    signal moved(real v)
    signal moreClicked()

    width: parent ? parent.width : 0
    height: Theme.rowHeightTall

    Text {
        id: name
        anchors.left: parent.left
        anchors.leftMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.fs(30)
        text: root.label
        color: Theme.textStrong
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }
    Text {
        id: readout
        anchors.right: root.chevron ? more.left : parent.right
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.fs(root.chevron ? 34 : 46)
        horizontalAlignment: Text.AlignRight
        text: root.warn ? "MUTE" : root.valueText
        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.pixelSize: Theme.fontSmall
    }
    IconButton {
        id: more
        visible: root.chevron
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        icon: "󰅂"
        onClicked: root.moreClicked()
    }
    Slider {
        anchors.left: name.right
        anchors.leftMargin: Theme.spaceS
        anchors.right: readout.left
        anchors.rightMargin: Theme.spaceS
        anchors.verticalCenter: parent.verticalCenter
        value: root.warn ? 0 : root.value
        onMoved: v => root.moved(v)
    }
    WheelHandler {
        onWheel: w => root.moved(Math.max(0, Math.min(100, root.value + (w.angleDelta.y > 0 ? 5 : -5))))
    }
}
