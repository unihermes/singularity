// A visual picker: one tile per value, each drawing what it does, the
// current one lit as the style lights a control (docs/design/settings.md, Visual pickers). Goes
// under a SettingsField that names the choice.
//
// `model` is [{ value, text }]. `art` is a Component drawn midway above
// the name; it reads `parent.value`. `inline` draws it two fifths size with the
// name beside it, for short tiles. `across` is how many to a row, moved to a
// near number that fills every row if there is one.

import QtQuick
import Quickshell
import "../services"
import "../controls"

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

        ControlBox {
            id: tile
            required property var modelData
            on: root.current === modelData.value
            width: (root.width - root.spacing * (root.columns - 1)) / root.columns
            height: root.tileHeight
            radius: Theme.sectionRadius
            hot: tileMouse.containsMouse

            Loader {
                id: artLoader
                property var value: tile.modelData.value
                // for art that moves while its tile is under the pointer
                property bool hovered: tileMouse.containsMouse
                x: root.inline ? Theme.spaceM : (tile.width - width) / 2
                y: root.inline ? (tile.height - height * scale) / 2
                    : Math.max(Theme.spaceS, Math.round((name.y - height) / 2))
                scale: root.inline ? 0.4 : 1
                transformOrigin: Item.TopLeft
                sourceComponent: root.art
            }

            Text {
                id: name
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
