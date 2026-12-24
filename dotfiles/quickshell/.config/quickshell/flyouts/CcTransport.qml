// Previous, play or pause, and next, as bare glyphs: the Control Centre's
// Glass and Ubuntu homes.

import QtQuick
import "../services"

Row {
    spacing: Theme.spaceM
    Repeater {
        model: [
            { glyph: "󰒮", act: "previous" },
            { glyph: Media.shownPlaying ? "󰏤" : "󰐊", act: "toggle" },
            { glyph: "󰒭", act: "next" },
        ]
        Text {
            required property var modelData
            text: modelData.glyph
            color: Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize + Theme.spaceS
            MouseArea {
                anchors.fill: parent
                anchors.margins: -Theme.spaceXs
                cursorShape: Qt.PointingHandCursor
                onClicked: Media[parent.modelData.act]()
            }
        }
    }
}
