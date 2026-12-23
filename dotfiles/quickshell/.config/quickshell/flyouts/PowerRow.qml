// A one-line boxed row for a session action (Lock, Reboot, Shut Down): the
// glyph, the title, its caption at the right, and `buttons` at the end for
// its variants (Reboot's boot targets), the one under the pointer named in
// the caption. `confirmText` makes the row and its buttons two clicks,
// armed for 3s.

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    property string icon: ""
    property string label: ""
    property string caption: ""
    property string confirmText: ""
    // the variants at the end: [{ icon, label, act }]
    property var buttons: []
    // the armed button's caption, else the hovered one's, "" for none
    readonly property string hint: {
        var over = ""
        for (var i = 0; i < endButtons.count; i++) {
            var b = endButtons.itemAt(i)
            if (!b) continue
            if (b.armed) return b.modelData.label + ": " + root.confirmText.toLowerCase()
            if (b.hovered) over = b.modelData.label
        }
        return over
    }
    readonly property bool armed: disarm.running

    signal activated()
    signal picked(string act)

    width: parent ? parent.width : 0
    implicitHeight: Theme.row(27)

    Rectangle {
        id: box
        readonly property color edge: root.armed ? Theme.alert
            : mouse.containsMouse ? Theme.strokeHover : Theme.stroke
        anchors.fill: parent
        radius: Theme.radiusInner
        color: root.armed ? Qt.rgba(Theme.alert.r, Theme.alert.g, Theme.alert.b, 0.12)
            : Theme.controlFill(mouse.containsMouse ? Theme.hoverFillSoft : "transparent")
        border.width: Theme.controlBorder(edge)
        border.color: Theme.controlStroke(edge)

        ControlEdge {
            visible: Theme.controlStyle === "channel" || Theme.controlStyle === "double" || Theme.frameCustom
            stroke: box.edge; radius: box.radius
            lit: false
        }
    }

    Text {
        id: glyph
        anchors.left: parent.left
        anchors.leftMargin: Theme.spaceM
        y: (root.height - height) / 2
        width: Theme.iconCell
        horizontalAlignment: Text.AlignHCenter
        text: root.icon
        color: root.armed ? Theme.alert : mouse.containsMouse ? Theme.textStrong : Theme.accent
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize
    }

    Text {
        id: title
        anchors.left: glyph.right
        anchors.leftMargin: Theme.spaceM
        y: (root.height - height) / 2
        text: root.label
        color: root.armed ? Theme.alert : Theme.textStrong
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.strongWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }

    Text {
        anchors.left: title.right
        anchors.leftMargin: Theme.spaceL
        anchors.right: ends.visible ? ends.left : parent.right
        anchors.rightMargin: ends.visible ? Theme.spaceS : Theme.spaceL
        y: (root.height - height) / 2
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: root.armed ? root.confirmText : root.hint || root.caption
        color: root.armed ? Theme.alert : Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.pixelSize: Theme.fontCaption
    }

    MouseArea {
        id: mouse
        width: parent.width
        height: root.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.confirmText !== "" && !disarm.running) { disarm.restart(); return }
            disarm.stop()
            root.activated()
        }
    }

    Row {
        id: ends
        visible: root.buttons.length > 0
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceS
        y: (root.height - height) / 2
        spacing: Theme.spaceXs

        Repeater {
            id: endButtons
            model: root.buttons

            IconButton {
                required property var modelData
                icon: modelData.icon
                confirm: root.confirmText !== ""
                onClicked: root.picked(modelData.act)
            }
        }
    }

    Timer { id: disarm; interval: 3000 }
}
