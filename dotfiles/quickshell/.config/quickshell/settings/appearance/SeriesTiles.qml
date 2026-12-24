// The wallpaper series as picture tiles, All first. A click adds a series to
// what the slideshow draws from, or takes it out; none is All. All's tile is
// as many columns wide as it takes for the last row to be full.

import Quickshell
import Quickshell.Widgets
import QtQuick
import "../../services"

Item {
    id: root

    readonly property var picked: Wallpaper.series.map(s => s.key).filter(k => Settings.wallpaperSeries.indexOf(k) !== -1)
    readonly property int count: Wallpaper.series.length + 1
    // the column count that leaves the fewest cells over
    readonly property int columns: count < 3 ? count
        : over(3) < over(4) ? 3 : 4
    readonly property int allSpan: 1 + over(columns)
    readonly property int gap: Theme.spaceM
    readonly property real cell: (width - gap * (columns - 1)) / columns
    readonly property int pictureHeight: Theme.fit(76)

    function over(c) { return (c - count % c) % c }

    function toggle(key) {
        var on = picked.indexOf(key) === -1 ? picked.concat(key) : picked.filter(k => k !== key)
        Settings.setWallpaperSeries(on.length === Wallpaper.series.length ? [] : on)
    }

    visible: Wallpaper.series.length > 1
    width: parent ? parent.width : 0
    implicitHeight: flow.height

    Flow {
        id: flow
        // the rounding of the cells must never push the last one down
        width: root.width + 1
        spacing: root.gap

        Repeater {
            model: [{ key: "", title: "All", count: Wallpaper.images.length,
                      images: Wallpaper.series.map(s => s.images[0]) }]
                .concat(Wallpaper.series.map(s => ({ key: s.key, title: s.title, count: s.images.length, images: s.images })))

            ClippingRectangle {
                id: tile
                required property var modelData
                readonly property bool all: modelData.key === ""
                readonly property bool on: all ? root.picked.length === 0 : root.picked.indexOf(modelData.key) !== -1

                width: all ? root.cell * root.allSpan + root.gap * (root.allSpan - 1) : root.cell
                height: root.pictureHeight + words.height + Theme.spaceS * 2
                radius: Theme.radiusInner
                color: on ? Theme.accent : mouse.containsMouse ? Theme.overlay : Theme.surface
                border.width: on ? 2 : Theme.borderWidth
                border.color: on ? Theme.accent : mouse.containsMouse ? Theme.strokeFocus : Theme.stroke

                Item {
                    id: pictures
                    readonly property int gap: 2
                    // All: two rows of one from each series. A series: a large
                    // one and two small, or only the large one.
                    readonly property int shown: tile.all ? Math.max(1, Math.floor(tile.modelData.images.length / 2) * 2)
                        : tile.modelData.images.length < 3 ? 1 : 3
                    width: parent.width
                    height: root.pictureHeight

                    Repeater {
                        model: tile.modelData.images.slice(0, pictures.shown)

                        Image {
                            required property string modelData
                            required property int index
                            readonly property bool large: pictures.shown === 1 || (!tile.all && index === 0)
                            readonly property int across: tile.all ? pictures.shown / 2 : 3
                            // the column and row of a small one
                            readonly property int column: tile.all ? index % across : 2
                            readonly property int row: tile.all ? Math.floor(index / across) : index - 1
                            readonly property real step: (pictures.width + pictures.gap) / across

                            x: large ? 0 : column * step
                            y: large ? 0 : row * (height + pictures.gap)
                            width: pictures.shown === 1 ? pictures.width : (large ? 2 : 1) * step - pictures.gap
                            height: large ? pictures.height : (pictures.height - pictures.gap) / 2
                            source: "file://" + modelData
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 320
                        }
                    }
                }

                Column {
                    id: words
                    x: Theme.spaceL
                    y: root.pictureHeight + Theme.spaceS
                    width: parent.width - Theme.spaceL * 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: tile.modelData.title
                        color: tile.on ? Theme.textOnAccent : Theme.textStrong
                        font.family: Theme.textFont(QsWindow.window)
                        font.weight: Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontBody
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: tile.modelData.count + (tile.modelData.count === 1 ? " wallpaper" : " wallpapers")
                        color: tile.on ? Theme.textOnAccent : Theme.subtext
                        font.family: Theme.textFont(QsWindow.window)
                        font.weight: Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontSmall
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tile.all ? Settings.setWallpaperSeries([]) : root.toggle(tile.modelData.key)
                }
            }
        }
    }
}
