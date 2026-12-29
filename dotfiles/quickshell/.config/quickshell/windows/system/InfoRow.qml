// A label on the left and its value on the right, elided to fit. Used by
// the System window.

import QtQuick
import Quickshell
import "../../services"

Item {
    id: info
    property string label: ""
    property string value: ""
    // overrides the value text's default color, for a line that needs
    // to stand out (e.g. a non-empty failed-units list)
    property var valueColor: undefined
    // the row opens where its value is set (󰁔)
    property bool goes: false
    signal activated()

    width: parent ? parent.width : 0
    // a window's rows are the height of a Settings row, with a hairline
    // between one and the next
    readonly property bool ui: Theme.isUi(QsWindow.window)
    readonly property bool isInfoRow: true
    height: ui ? Theme.fieldHeight : Theme.chipHeight

    readonly property bool followsRow: {
        if (!ui || !parent) return false
        var kids = parent.children, prev = null
        for (var i = 0; i < kids.length; i++) {
            if (kids[i] === info) break
            if (kids[i].visible && kids[i].height > 0) prev = kids[i]
        }
        return !!prev && (prev.isInfoRow === true || prev.isSettingsField === true)
    }
    Rectangle {
        visible: info.followsRow
        readonly property real gap: info.parent && info.parent.rowSpacing !== undefined ? info.parent.rowSpacing
            : info.parent && info.parent.spacing !== undefined ? info.parent.spacing : 0
        y: -gap / 2 - height / 2
        width: parent.width
        height: Theme.borderWidth
        color: Theme.stroke
    }

    Rectangle {
        visible: goMouse.containsMouse
        anchors.fill: parent
        anchors.leftMargin: -Theme.spaceS
        anchors.rightMargin: -Theme.spaceS
        radius: Theme.radiusInner
        color: Theme.hoverFill
    }
    Text {
        id: goGlyph
        visible: info.goes
        width: info.goes ? implicitWidth : 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: "󰁔"
        color: goMouse.containsMouse ? Theme.textStrong : Theme.subtext
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontBody
    }
    MouseArea {
        id: goMouse
        anchors.fill: parent
        enabled: info.goes
        hoverEnabled: info.goes
        cursorShape: info.goes ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: info.activated()
    }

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
        anchors.right: goGlyph.left
        anchors.rightMargin: info.goes ? Theme.spaceS : 0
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
