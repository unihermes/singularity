// The Control Centre's Appearance page: the looks on one line, the
// wallpapers on another, then the settings as a list whose controls line up.
import Quickshell.Widgets
import QtQuick
import "../services"
import "../controls"
import "../services/Looks.js" as Looks

GlassPage {
    id: root
    required property var cc

    // a look's palette, dark to light, then its accent if it has one
    function swatches(name) {
        var l = Looks.shade(name, Settings.colourVariant)
        if (!l) return []
        var p = l.palette
        return [p.base, p.border, p.subtext, p.text].concat(l.accent ? [l.accent] : [])
    }
    // the next of a list of choices, round past either end
    function step(list, current, delta) {
        var at = Math.max(0, list.indexOf(current))
        return list[(at + delta + list.length) % list.length]
    }
    // Animations' named points; between two of them (set in Settings) a step
    // goes to the nearer one that way
    function stepMotion(delta) {
        var at = Settings.animTimeMarks.map(m => m.at)
        if (at.indexOf(Settings.animTime) >= 0) return step(at, Settings.animTime, delta)
        var past = delta > 0 ? at.find(v => v > Settings.animTime) : at.filter(v => v < Settings.animTime).pop()
        return past !== undefined ? past : delta > 0 ? at[0] : at[at.length - 1]
    }
    property string hoveredLook: ""

    Column {
        width: parent.width
        spacing: Theme.flyoutSpacing
        // its headings and rows get sections as if they sat in the panel
        readonly property bool isSectionGroup: true
        readonly property bool sectioned: root.cc.framedRuns

        // the current look, or the one under the pointer
        CcTitle {
            label: "Look"
            value: (Looks.looks[root.hoveredLook || Settings.look] || {}).name || Settings.look
            FlyoutChip {
                glyph: true
                transparent: true
                text: "󰕌"
                confirmText: "Reset appearance?"
                enabled: !Settings.isDefault
                onClicked: Settings.reset()
            }
        }

        Row {
            id: lookLine
            width: parent.width
            spacing: Theme.spaceXs

            Repeater {
                model: Looks.order

                ClippingRectangle {
                    id: lookCard
                    required property string modelData
                    readonly property bool current: modelData === Settings.look
                    readonly property var colours: root.swatches(modelData)
                    width: (lookLine.width - lookLine.spacing * (Looks.order.length - 1)) / Looks.order.length
                    height: Theme.rowHeightTall + Theme.spaceS
                    radius: Theme.radiusInner
                    color: Theme.base
                    border.width: current ? 2 : Theme.borderWidth
                    border.color: current ? Theme.selectedStroke
                        : lookMouse.containsMouse ? Theme.strokeHover : Theme.stroke

                    Column {
                        anchors.fill: parent
                        Repeater {
                            model: lookCard.colours
                            Rectangle {
                                required property string modelData
                                width: parent.width
                                height: parent.height / lookCard.colours.length
                                color: modelData
                            }
                        }
                    }

                    MouseArea {
                        id: lookMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: {
                            if (containsMouse) root.hoveredLook = lookCard.modelData
                            else if (root.hoveredLook === lookCard.modelData) root.hoveredLook = ""
                        }
                        onClicked: Settings.set("look", lookCard.modelData)
                    }
                }
            }
        }

        WallpaperStrip { shuffle: true; columns: root.cc.tabbed ? 3 : 4; spacing: Theme.spaceXs }

        FlyoutDivider {}

        Column {
            id: list
            width: parent.width
            readonly property real controlWidth: Math.round(width * 0.47)

            FlyoutStepper {
                wrap: true
                controlWidth: list.controlWidth
                label: "Style"
                displayValue: Settings.choiceLabel(Settings.style, "style")
                onStepped: d => Settings.set("style", root.step(Settings.choices.style, Settings.style, d))
            }
            // the look's own colours, or tinted by the wallpaper
            FlyoutStepper {
                wrap: true
                controlWidth: list.controlWidth
                label: "Colours"
                displayValue: Settings.colourMode === "wallpaper" ? "Wallpaper" + (Wallpaper.generating ? " …" : "") : "Look"
                onStepped: Settings.set("colourMode", Settings.colourMode === "wallpaper" ? "grayscale" : "wallpaper")
            }
            FlyoutStepper {
                wrap: true
                controlWidth: list.controlWidth
                label: "Shade"
                displayValue: Settings.choiceLabel(Settings.colourVariant)
                onStepped: Settings.set("colourVariant", Settings.colourVariant === "dark" ? "light" : "dark")
            }
            // only means anything once the colours come from the image
            FlyoutStepper {
                wrap: true
                controlWidth: list.controlWidth
                visible: Settings.colourMode === "wallpaper"
                label: "Intensity"
                displayValue: Settings.choiceLabel(Settings.colourScheme)
                onStepped: d => Settings.set("colourScheme", root.step(Settings.choices.colourScheme, Settings.colourScheme, d))
            }
            FlyoutStepper {
                wrap: true
                controlWidth: list.controlWidth
                label: "Bar"
                displayValue: Settings.barPosition === "top" ? "Top" : "Bottom"
                onStepped: Settings.set("barPosition", Settings.barPosition === "top" ? "bottom" : "top")
            }
            FlyoutStepper {
                wrap: true
                controlWidth: list.controlWidth
                readonly property var mark: Settings.animTimeMarks.find(m => m.at === Settings.animTime)
                label: "Animations"
                displayValue: mark ? mark.label : Settings.animTime + "%"
                onStepped: d => Settings.set("animTime", root.stepMotion(d))
            }
            FlyoutSliderRow {
                label: "See-through"
                inline: true
                controlWidth: list.controlWidth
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
                controlWidth: list.controlWidth
                suffix: "px"
                value: Settings.fontSize
                minimum: Settings.limits.fontSize.min
                maximum: Settings.limits.fontSize.max
                onStepped: d => Settings.set("fontSize", Settings.fontSize + d)
            }
        }

        FlyoutDivider { visible: bars.visible }
        FlyoutRow {
            id: bars
            visible: Theme.glass || Theme.quickSettings
            leadingIcon: "󰕮"
            label: "Bar Widgets"
            trailingIcons: ["󰅂"]
            onActivated: root.cc.page = "widgets"
        }
    }
}
