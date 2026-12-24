// The wallpapers on one line that scrolls sideways, so only the ones in view
// are decoded; the last shows in part when there are more. A click shows one.
// Those outside the picked series are dimmed. `shuffle` keeps a chip for a
// random one at the end of the line; `names` writes each series' title over
// its first image.
import Quickshell
import Quickshell.Widgets
import QtQuick
import "../services"

Row {
    id: root
    // whole thumbnails in view
    property int columns: 6
    property bool shuffle: false
    property bool names: false
    readonly property int nameHeight: names && Wallpaper.series.length > 0 ? nameMetrics.height + Theme.spaceXs : 0
    property int thumbWidth: 128
    readonly property int count: list.count

    visible: count > 0
    width: parent ? parent.width : 0

    ListView {
        id: list
        readonly property bool more: count > root.columns
        // never under a pixel: with no width yet the cells would come out
        // negative, and the list would make them without end
        readonly property real cellWidth: Math.max(1, more ? (width - spacing * root.columns) / (root.columns + 0.5)
            : (width - spacing * (root.columns - 1)) / root.columns)

        width: root.width - (root.shuffle ? shuffler.width + root.spacing : 0)
        height: Math.round(cellWidth * 9 / 16) + root.nameHeight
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

        delegate: Item {
            id: cell
            required property string modelData
            readonly property var starts: root.nameHeight > 0
                ? Wallpaper.series.find(s => s.images[0] === modelData) || null : null

            width: list.cellWidth
            height: list.height

            // runs on over the series' other images
            Text {
                visible: cell.starts !== null
                width: cell.starts ? cell.starts.images.length * (list.cellWidth + list.spacing) - list.spacing : 0
                elide: Text.ElideRight
                text: cell.starts ? cell.starts.title : ""
                color: Theme.subtext
                font: nameMetrics.font
            }

            ClippingRectangle {
                readonly property bool current: cell.modelData === Wallpaper.current

                y: root.nameHeight
                width: parent.width
                height: parent.height - y
                radius: Theme.radiusInner
                color: Theme.base
                border.width: current ? 2 : Theme.borderWidth
                border.color: current ? Theme.accent
                    : thumbMouse.containsMouse ? Theme.strokeFocus : Theme.stroke

                Image {
                    anchors.fill: parent
                    source: "file://" + cell.modelData
                    opacity: Wallpaper.pool.indexOf(cell.modelData) !== -1 || thumbMouse.containsMouse ? 1 : 0.3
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
                    onClicked: Wallpaper.set(cell.modelData)
                }
            }
        }
    }

    FontMetrics {
        id: nameMetrics
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontSmall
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
