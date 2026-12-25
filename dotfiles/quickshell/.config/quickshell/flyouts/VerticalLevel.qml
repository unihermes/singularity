// An upright level: the fill rises from the bottom, the icon on top (a click
// on it is iconClicked), the value under it. Drag or scroll to set it.
import Quickshell
import Quickshell.Widgets
import QtQuick
import "../services"

ClippingRectangle {
    id: root
    property string icon: ""
    property real value: 0
    property string valueText: Math.round(value) + "%"
    property bool warn: false
    signal moved(real v)
    // Left and Right (KeyNav)
    function keyStep(delta) { moved(Math.max(0, Math.min(100, value + delta * 5))) }
    signal iconClicked()

    implicitWidth: Theme.fs(46)
    implicitHeight: Theme.fs(150)
    radius: Theme.cardRadius(root)
    color: Theme.meterTrack
    border.width: Theme.borderWidth
    border.color: Theme.meterStroke

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * (root.warn ? 0 : root.value / 100)
        color: Theme.meterFill
    }
    Text {
        id: glyph
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Theme.spaceM
        text: root.icon
        color: Theme.textStrong
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spaceM
        text: root.warn ? "Muted" : root.valueText
        color: Theme.textStrong
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontSmall
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function at(y) { root.moved(Math.round(Math.max(0, Math.min(1, 1 - y / root.height)) * 100)) }
        onPressed: m => { if (m.y < glyph.y + glyph.height + Theme.spaceS) root.iconClicked(); else at(m.y) }
        onPositionChanged: m => { if (pressed && m.y >= glyph.y + glyph.height + Theme.spaceS) at(m.y) }
        onWheel: w => root.moved(Math.max(0, Math.min(100, root.value + (w.angleDelta.y > 0 ? 5 : -5))))
    }
}
