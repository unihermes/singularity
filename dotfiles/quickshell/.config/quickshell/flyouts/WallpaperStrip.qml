// The wallpapers on one line that scrolls sideways, so only the ones in view
// are decoded; the last shows in part when there are more. A click shows one.
// `shuffle` keeps a chip for a random one at the end of the line.
import Quickshell.Widgets
import QtQuick
import "../services"

Row {
    id: root
    // whole thumbnails in view
    property int columns: 6
    property bool shuffle: false
    property int thumbWidth: 128
    readonly property int count: list.count

    visible: count > 0
    width: parent ? parent.width : 0

    ListView {
        id: list
        readonly property bool more: count > root.columns
        readonly property real cellWidth: more ? (width - spacing * root.columns) / (root.columns + 0.5)
            : (width - spacing * (root.columns - 1)) / root.columns

        width: root.width - (root.shuffle ? shuffler.width + root.spacing : 0)
        height: Math.round(cellWidth * 9 / 16)
        orientation: ListView.Horizontal
        spacing: root.spacing
        clip: true
        cacheBuffer: 0
        boundsBehavior: Flickable.StopAtBounds
        interactive: more
        model: Wallpaper.images
        // a new wallpaper comes into view
        currentIndex: Wallpaper.index
        highlightMoveDuration: Theme.durMedium

        // a plain wheel moves the line too, and the page once it's at its end
        MouseArea {
            parent: list
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.NoButton
            onWheel: event => {
                var to = Math.max(0, Math.min(list.contentWidth - list.width,
                    list.contentX - list.originX - event.angleDelta.y / 120 * (list.cellWidth + list.spacing)))
                event.accepted = Math.abs(to + list.originX - list.contentX) > 0.5
                if (event.accepted) list.contentX = to + list.originX
            }
        }

        delegate: ClippingRectangle {
            id: thumb
            required property string modelData
            readonly property bool current: modelData === Wallpaper.current

            width: list.cellWidth
            height: list.height
            radius: Theme.radiusInner
            color: Theme.base
            border.width: current ? 2 : Theme.borderWidth
            border.color: current ? Theme.accent
                : thumbMouse.containsMouse ? Theme.strokeFocus : Theme.stroke

            Image {
                anchors.fill: parent
                source: "file://" + thumb.modelData
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                // decoded at thumbnail size, not the image's own 4K
                sourceSize.width: root.thumbWidth
            }

            MouseArea {
                id: thumbMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Wallpaper.set(thumb.modelData)
            }
        }
    }

    FlyoutChip {
        id: shuffler
        visible: root.shuffle
        width: Theme.fontIconSize + Theme.spaceM * 2 + Theme.spaceS
        height: list.height
        glyph: true
        text: "󰒝"
        enabled: root.count > 1
        onClicked: Wallpaper.shuffle()
    }
}
