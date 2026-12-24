// A visual picker: one tile per value, each drawing what it does, the
// current one lit with the accent groove (DESIGN.md, Visual pickers). Goes
// under a SettingsField that names the choice.
//
// `model` is [{ value, text }]. `art` is a Component drawn near the top of
// each tile; it reads `parent.value`. `inline` draws it two fifths size with the
// name beside it, for short tiles. `across` is how many to a row, moved to a
// near number that fills every row if there is one.

import QtQuick
import Quickshell
import "../services"

Grid {
    id: root

    property var model: []
    property var current
    property Component art: null
    property int across: 4
    property int tileHeight: Theme.fs(70)
    property bool inline: false
    signal picked(var value)

    width: parent ? parent.width : 0
    columns: {
        var n = model.length
        for (var d = 0; d < across / 2; d++) {
            if (n % (across - d) === 0) return across - d
            if (n % (across + d) === 0) return across + d
        }
        return across
    }
    spacing: Theme.spaceS
    bottomPadding: Theme.spaceXs

    Repeater {
        model: root.model

        Rectangle {
            id: tile
            required property var modelData
            readonly property bool on: root.current === modelData.value
            width: (root.width - root.spacing * (root.columns - 1)) / root.columns
            height: root.tileHeight
            radius: Theme.radius > 0 ? Theme.radius + 3 : 0
            color: Theme.glass ? (on ? Theme.washActive : tileMouse.containsMouse ? Theme.washHover : Theme.sectionFill)
                : on ? Theme.overlay : tileMouse.containsMouse ? Theme.surface : Theme.panel
            border.width: Theme.borderWidth
            border.color: on ? Theme.channelOuter : tileMouse.containsMouse ? Theme.subtext : Theme.border

            // lit: the groove inside the line, in the accent
            Rectangle {
                visible: tile.on
                anchors.fill: parent
                anchors.margins: Theme.borderWidth
                radius: Math.max(0, parent.radius - Theme.borderWidth)
                color: "transparent"
                border.width: Theme.channelGrooveWidth
                border.color: Theme.accent
            }

            Loader {
                id: artLoader
                property var value: tile.modelData.value
                // for art that moves while its tile is under the pointer
                property bool hovered: tileMouse.containsMouse
                x: root.inline ? Theme.spaceM : (tile.width - width) / 2
                y: root.inline ? (tile.height - height * scale) / 2 : Theme.spaceL
                scale: root.inline ? 0.4 : 1
                transformOrigin: Item.TopLeft
                sourceComponent: root.art
            }

            Text {
                x: root.inline ? Theme.spaceM * 2 + artLoader.width * artLoader.scale : (tile.width - width) / 2
                y: root.inline ? (tile.height - height) / 2 : tile.height - height - Theme.spaceS
                text: tile.modelData.text
                color: tile.on || tileMouse.containsMouse ? Theme.textStrong : Theme.text
                font.family: Theme.textFont(QsWindow.window)
                font.pixelSize: Theme.fontSmall
                font.weight: Theme.bodyWeight(QsWindow.window)
            }

            MouseArea {
                id: tileMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(tile.modelData.value)
            }
        }
    }
}
