// The track playing now: art, title and artist, and the transport. Takes no
// room while nothing plays.
import Quickshell
import QtQuick
import "../services"

Item {
    id: root
    required property var cc
    // false: no outline of its own, in line with the rows round it
    property bool framed: true
    readonly property bool playing: !!Media.player && Media.titleOf(Media.player) !== ""
    function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;") }

    visible: playing
    width: parent ? parent.width : 0
    height: Theme.rowHeightTall + (framed ? Theme.spaceM + 4 : 0)

    // the player's own outline
    Rectangle {
        id: outline
        visible: root.framed
        anchors.fill: parent
        radius: Theme.cardRadius(parent)
        color: Theme.controlFill("transparent")
        border.width: Theme.controlBorder(Theme.stroke)
        border.color: Theme.controlStroke(Theme.stroke)

        ControlEdge {
            visible: Theme.controlStyle === "channel" || Theme.controlStyle === "double" || Theme.frameCustom
                stroke: Theme.stroke; radius: outline.radius
            lit: false
        }
    }

    // a small thumbnail of the track's art, the note glyph while it has none
    Rectangle {
        id: noteGlyph
        anchors.left: parent.left
        anchors.leftMargin: root.framed ? Theme.spaceS + 2 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.rowHeightTall
        height: width
        radius: Theme.inside(outline.radius, Math.min(anchors.leftMargin, y))
        color: Theme.washHover
        clip: true

        Image {
            id: thumb
            readonly property var urls: Media.artUrls(Media.player)
            property int attempt: 0
            onUrlsChanged: attempt = 0
            onStatusChanged: if (status === Image.Error && attempt < urls.length - 1) attempt++
            anchors.fill: parent
            source: urls[attempt] || ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: parent.width * 2
            asynchronous: true
            visible: status === Image.Ready
        }
        Text {
            anchors.centerIn: parent
            visible: thumb.status !== Image.Ready
            text: "󰎆"
            color: Theme.accent
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }
    }
    Text {
        anchors.left: noteGlyph.right
        anchors.leftMargin: Theme.spaceL
        anchors.right: transport.left
        anchors.rightMargin: Theme.spaceM
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        textFormat: Text.StyledText
        text: root.esc(Media.titleOf(Media.player))
            + (Media.artistOf(Media.player) !== ""
                ? "<font color='" + Theme.subtext + "'> · " + root.esc(Media.artistOf(Media.player)) + "</font>" : "")
        color: trackMouse.containsMouse ? Theme.textStrong : Theme.text
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody

        MouseArea {
            id: trackMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cc.openModule("media")
        }
    }
    Row {
        id: transport
        anchors.right: parent.right
        anchors.rightMargin: root.framed ? Theme.spaceS : 0
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: [
                { glyph: "󰒮", act: "previous" },
                { glyph: Media.shownPlaying ? "󰏤" : "󰐊", act: "toggle" },
                { glyph: "󰒭", act: "next" },
            ]
            IconButton {
                required property var modelData
                icon: modelData.glyph
                onClicked: Media[modelData.act]()
            }
        }
    }
}
