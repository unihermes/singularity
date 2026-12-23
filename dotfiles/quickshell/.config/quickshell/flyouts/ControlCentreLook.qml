// The Control Centre's Appearance page: the looks, the wallpapers on one
// line, the style and its tiles, see-through and the font size.
import Quickshell
import QtQuick
import "../services"
import "../services/Looks.js" as Looks

GlassPage {
    id: root
    required property var cc

    // a look's palette, dark to light, then its accent if it has one
    function swatches(name) {
        var l = Looks.looks[name]
        if (!l) return []
        var p = l.palette
        return [p.base, p.border, p.subtext, p.text].concat(l.accent ? [l.accent] : [])
    }
    function nextStyle() {
        var all = Settings.choices.style
        return all[(all.indexOf(Settings.style) + 1) % all.length]
    }

    Column {
        width: parent.width
        spacing: Theme.flyoutSpacing
        // its headings and rows get sections as if they sat in the panel
        readonly property bool isSectionGroup: true
        readonly property bool sectioned: root.cc.framedRuns

        FlyoutRow {
            visible: Theme.glass || Theme.quickSettings
            leadingIcon: "󰕮"
            label: "Bar Widgets"
            trailingIcons: ["󰅂"]
            onActivated: root.cc.page = "widgets"
        }

        Grid {
            id: lookGrid
            width: parent.width
            columns: root.cc.tabbed ? 3 : 4
            spacing: Theme.spaceXs
            readonly property real cell: (width - spacing * (columns - 1)) / columns

            Repeater {
                model: Looks.order

                Rectangle {
                    id: lookCard
                    required property string modelData
                    readonly property bool isCurrent: modelData === Settings.look
                    width: lookGrid.cell
                    height: lookCol.implicitHeight + Theme.spaceS * 2
                    radius: Theme.radiusInner
                    color: lookMouse.containsMouse ? Theme.hoverFill : Theme.base
                    border.width: isCurrent ? 2 : Theme.borderWidth
                    border.color: isCurrent ? Theme.selectedStroke : Theme.stroke

                    Column {
                        id: lookCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Theme.spaceS
                        spacing: Theme.spaceXs

                        Row {
                            id: band
                            width: parent.width
                            readonly property var colours: root.swatches(lookCard.modelData)
                            Repeater {
                                model: band.colours
                                Rectangle {
                                    required property string modelData
                                    width: band.width / band.colours.length
                                    height: Theme.spaceS
                                    color: modelData
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: (Looks.looks[lookCard.modelData] || {}).name || lookCard.modelData
                            color: lookCard.isCurrent ? Theme.textStrong : Theme.text
                            font.family: Theme.textFont(QsWindow.window)
                            font.weight: Theme.bodyWeight(QsWindow.window)
                            font.pixelSize: Theme.fontCaption
                        }
                    }

                    MouseArea {
                        id: lookMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.set("look", lookCard.modelData)
                    }
                }
            }
        }

        FlyoutDivider { visible: root.cc.tabbed }
        FlyoutHeading {
            visible: !root.cc.tabbed
            text: "WALLPAPER"
            hints: [Wallpaper.title !== "" ? Wallpaper.title : "None"]
        }

        WallpaperStrip { shuffle: true; columns: root.cc.tabbed ? 3 : 4; spacing: Theme.spaceXs }

        FlyoutDivider {}

        Flow {
            id: lookTiles
            width: parent.width
            spacing: Theme.spaceS
            readonly property real cell: (width - spacing) / 2

            // the look's own colours, or tinted by the wallpaper
            QuickTile {
                width: lookTiles.cell
                icon: "󰏘"
                title: "Colours"
                caption: Settings.colourMode === "wallpaper"
                    ? "Wallpaper · " + Settings.choiceLabel(Settings.colourScheme) + (Wallpaper.generating ? " …" : "")
                    : "From the look"
                split: true
                expanded: root.cc.expanded === "colours"
                onClicked: Settings.set("colourMode", Settings.colourMode === "wallpaper" ? "grayscale" : "wallpaper")
                onMoreClicked: root.cc.expand("colours")
            }
            QuickTile {
                width: lookTiles.cell
                icon: "󰕰"
                title: "Style"
                caption: Settings.choiceLabel(Settings.style, "style")
                split: true
                expanded: root.cc.expanded === "style"
                onClicked: Settings.set("style", root.nextStyle())
                onMoreClicked: root.cc.expand("style")
            }
            Column {
                visible: root.cc.expanded === "colours"
                width: lookTiles.width
                spacing: Theme.spaceS

                FlyoutSegmented {
                    model: [{ value: "grayscale", text: "Look" }, { value: "wallpaper", text: "Wallpaper" }]
                    current: Settings.colourMode
                    onPicked: v => Settings.set("colourMode", v)
                }
                // only means anything once the colours come from the image
                SegmentedRows {
                    width: parent.width
                    visible: Settings.colourMode === "wallpaper"
                    perRow: root.cc.tabbed ? 3 : model.length
                    model: Settings.choices.colourScheme.map(v => ({ value: v, text: Settings.choiceLabel(v) }))
                    current: Settings.colourScheme
                    onPicked: v => Settings.set("colourScheme", v)
                }
            }
            SegmentedRows {
                visible: root.cc.expanded === "style"
                width: lookTiles.width
                perRow: root.cc.tabbed ? 3 : model.length
                model: Settings.choices.style.map(v => ({ value: v, text: Settings.choiceLabel(v, "style") }))
                current: Settings.style
                onPicked: v => Settings.set("style", v)
            }
            // two ends only, so a click is the whole choice
            QuickTile {
                width: lookTiles.cell
                icon: Settings.barPosition === "top" ? "󰁝" : "󰁅"
                title: "Bar"
                caption: Settings.barPosition === "top" ? "At the top" : "At the bottom"
                onClicked: Settings.set("barPosition", Settings.barPosition === "top" ? "bottom" : "top")
            }
            // the slider's named points; anything between them is Settings' to set
            QuickTile {
                id: motion
                readonly property var mark: Settings.animTimeMarks.find(m => m.at === Settings.animTime)
                width: lookTiles.cell
                icon: "󰄉"
                title: "Animations"
                caption: mark ? mark.label : Settings.animTime + "%"
                split: true
                expanded: root.cc.expanded === "motion"
                onClicked: {
                    var next = Settings.animTimeMarks.find(m => m.at > Settings.animTime) || Settings.animTimeMarks[0]
                    Settings.set("animTime", next.at)
                }
                onMoreClicked: root.cc.expand("motion")
            }
            SegmentedRows {
                visible: root.cc.expanded === "motion"
                width: lookTiles.width
                perRow: root.cc.tabbed ? 3 : model.length
                model: Settings.animTimeMarks.map(m => ({ value: m.at, text: m.label }))
                current: Settings.animTime
                onPicked: v => Settings.set("animTime", v)
            }
        }

        FlyoutSliderRow {
            label: "See-through"
            inline: true
            suffix: "%"
            // fives: nothing between two of them is visible anyway
            step: 5
            value: Settings.seeThrough
            minimum: Settings.limits.seeThrough.min
            maximum: Settings.limits.seeThrough.max
            onMoved: v => Settings.set("seeThrough", v)
        }

        // a step a click: each one rescales this panel
        FlyoutStepper {
            label: "Font size"
            suffix: "px"
            value: Settings.fontSize
            minimum: Settings.limits.fontSize.min
            maximum: Settings.limits.fontSize.max
            onStepped: d => Settings.set("fontSize", Settings.fontSize + d)
        }

        FlyoutDivider {}

        Row {
            id: wayOut
            width: parent.width
            spacing: Theme.spaceS

            FlyoutChip {
                width: (wayOut.width - wayOut.spacing) / 2
                icon: "󰕌"
                text: "Reset"
                confirmText: "Reset?"
                enabled: !Settings.isDefault
                onClicked: Settings.reset()
            }

            // everything this page leaves out
            FlyoutChip {
                width: (wayOut.width - wayOut.spacing) / 2
                icon: "󰒓"
                text: "All settings"
                onClicked: root.cc.scope.openSettings("appearance/colour")
            }
        }
    }
}
