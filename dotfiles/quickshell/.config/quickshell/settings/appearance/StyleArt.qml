// A style's tile: the corner of a screen in it, its bar with the volume
// open under it. Drawn after the style's stock look over the wallpaper, in
// solid palette colours, so it reads the same whatever style, see-through or
// ground the page itself has. Reads `parent.value`, the style's id.

import Quickshell.Widgets
import QtQuick
import "../../services"
import "../../flyouts"

ClippingRectangle {
    id: art

    readonly property string v: parent ? parent.value : ""
    function u(n) { return Theme.fs(n) }

    readonly property bool taskbar: v === "pane"
    readonly property bool islands: v === "capsule"
    readonly property bool frost: v === "glass"
    readonly property bool words: v === "terminal"
    // the corner of a chip and of the flyout
    readonly property int chipR: ({ channel: 3, double: 3, glass: 6, ubuntu: 6, terminal: 2, solid: 4, capsule: 6 })[v] || 0
    readonly property int panelR: ({ channel: 5, double: 5, glass: 7, ubuntu: 7, terminal: 3, solid: 6, capsule: 8, bevel: 1 })[v] || 0

    readonly property int barH: u(taskbar ? 19 : 16)
    readonly property int chipH: taskbar ? barH : u(words ? 10 : 12)
    // from the bar to the flyout; the rest hang flush from it
    readonly property int gap: ["double", "ubuntu", "capsule"].indexOf(v) !== -1 ? u(2) : 0
    readonly property color line: Theme.border
    readonly property color ground: frost ? Qt.tint(Theme.bar, Theme.ink(0, 0.14)) : Theme.bar
    readonly property color hair: frost ? Qt.tint(ground, Theme.ink(0.14, 0.14)) : line
    readonly property color dim: Theme.roles.subtext

    width: u(112)
    height: u(60)
    radius: Math.min(Theme.radius, u(5))
    color: Theme.base

    Image {
        anchors.fill: parent
        source: Wallpaper.current ? "file://" + Wallpaper.current : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 320
    }

    // a light edge top-left and a dark one bottom-right, or the other way
    component Bevel: Item {
        property bool sunken: false
        readonly property color a: sunken ? Theme.bevelDark : Theme.bevelLight
        readonly property color b: sunken ? Theme.bevelLight : Theme.bevelDark
        anchors.fill: parent
        Rectangle { width: parent.width; height: 1; color: parent.a }
        Rectangle { width: 1; height: parent.height; color: parent.a }
        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: parent.b }
        Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: parent.b }
    }

    // a module: an icon, or a level when `level` is set
    component Chip: Item {
        id: chip
        property string icon: ""
        property string word: ""
        property real level: -1
        property color fill: Theme.accent
        property bool open: false
        readonly property bool gauge: level >= 0

        width: art.u(gauge ? (art.words ? 26 : 22) : 13)
        height: art.chipH
        anchors.verticalCenter: parent.verticalCenter

        // the chip's ground, on the styles whose modules have one
        Rectangle {
            anchors.fill: parent
            radius: art.chipR
            color: art.v === "solid" || (art.words && chip.gauge) ? Theme.surface
                : art.v === "double" && chip.open ? Theme.overlay
                : art.taskbar && chip.open ? Qt.tint(art.ground, Theme.ink(0.13, 0.16)) : "transparent"
            border.width: art.v === "double" || (art.frost && chip.gauge && !chip.open) ? 1 : 0
            border.color: art.v === "double" && chip.open ? Theme.accent : art.hair
        }
        // the level, up to its share of the chip
        ClippingRectangle {
            readonly property int inset: art.v === "double" ? 2 : art.v === "bevel" || art.v === "rail" || art.v === "solid" ? 1 : 0
            visible: chip.gauge && !(art.frost && chip.open)
            anchors.fill: parent
            anchors.margins: inset
            radius: Math.max(0, art.chipR - inset)
            color: art.words ? "transparent" : art.frost ? Qt.tint(art.ground, Qt.rgba(0, 0, 0, 0.16)) : Theme.base
            Rectangle {
                width: Math.round(parent.width * chip.level)
                height: parent.height
                color: art.taskbar || art.frost ? Theme.alpha(chip.fill, 0.6) : chip.fill
            }
        }
        // Double's inner stroke
        Rectangle {
            visible: art.v === "double"
            anchors.fill: parent
            anchors.margins: 2
            radius: 1
            color: "transparent"
            border.width: 1
            border.color: chip.open ? Theme.muted : Theme.surface
        }
        // Ruled: a hairline under it
        Rectangle {
            visible: art.v === "rail"
            y: parent.height
            width: parent.width
            height: 1
            color: chip.open ? Theme.accent : art.line
        }
        Bevel { visible: art.v === "bevel"; sunken: chip.open }
        // the open one's ring, or on the taskbar a rule on the screen's edge
        Rectangle {
            visible: chip.open && ["channel", "ubuntu", "solid", "capsule", "bevel"].indexOf(art.v) !== -1
            anchors.fill: parent
            radius: art.chipR
            color: "transparent"
            border.width: art.v === "bevel" ? 1 : 2
            border.color: Theme.accent
        }
        Rectangle {
            visible: chip.open && art.taskbar
            y: parent.height - height
            width: parent.width
            height: 2
            color: Theme.accent
        }

        Text {
            anchors.centerIn: parent
            text: art.words && chip.word !== "" ? chip.word : chip.icon
            color: Theme.bright
            font.family: Theme.fontIcon
            font.pixelSize: art.u(art.words && chip.word !== "" ? 7 : 8)
            font.bold: art.words
        }
    }

    // --- the bar -------------------------------------------------------------

    Rectangle {
        id: bar
        x: art.islands ? parent.width - width - art.u(4) : 0
        y: art.taskbar ? parent.height - height : art.islands ? art.u(3) : 0
        width: art.islands ? chips.width + art.u(10) : parent.width
        height: art.barH
        radius: art.islands ? height / 2 : 0
        color: art.ground

        // its edge: a heavy rule (Ruled), a hairline where it has strokes
        Rectangle {
            visible: !art.islands && art.v !== "solid" && art.v !== "ubuntu"
            y: art.taskbar ? 0 : parent.height - height
            width: parent.width
            height: 1
            color: art.v === "rail" ? art.dim : art.hair
        }
        // Channel: one grooved band round the group
        Item {
            visible: art.v === "channel"
            anchors.fill: chips
            anchors.margins: -2
            anchors.leftMargin: -art.u(3)
            anchors.rightMargin: -art.u(3)
            Channel { radius: 4; fill: art.ground }
        }

        Row {
            id: chips
            anchors.right: parent.right
            anchors.rightMargin: art.u(5)
            anchors.verticalCenter: parent.verticalCenter
            height: art.chipH
            spacing: art.v === "channel" || art.taskbar ? 0 : art.u(2)

            Chip { icon: "󰂯"; visible: !art.islands }
            Chip { icon: "󰖩" }
            Chip {
                id: volume
                icon: "󰕾"; word: "VOL"
                level: art.taskbar ? -1 : 0.35
                open: true
            }
            Chip { icon: "󰁹"; word: "BAT"; level: 0.8; fill: Theme.good }
        }
    }

    // Ubuntu's dock, down the side
    Rectangle {
        visible: art.v === "ubuntu"
        y: bar.height
        width: art.u(13)
        height: parent.height - y
        color: art.ground
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: art.u(4)
            spacing: art.u(4)
            Repeater {
                model: [Theme.accent, Theme.good, Theme.alert]
                Rectangle {
                    required property color modelData
                    width: art.u(7); height: width; radius: art.u(2)
                    color: modelData
                }
            }
        }
    }

    // --- the flyout ----------------------------------------------------------

    // macOS: the open module is a tab of its flyout
    Rectangle {
        visible: art.frost
        x: panel.tabX
        y: art.u(2)
        width: volume.width
        height: bar.height - y + 1
        topLeftRadius: art.u(4)
        topRightRadius: art.u(4)
        color: panel.color
        border.width: 1
        border.color: art.hair
        Text {
            anchors.centerIn: parent
            text: "󰕾"
            color: Theme.bright
            font.family: Theme.fontIcon
            font.pixelSize: art.u(8)
        }
    }

    Rectangle {
        id: panel
        readonly property real tabX: bar.x + chips.x + volume.x
        readonly property int pad: art.u(5)
        x: Math.round(Math.min(art.width - width - art.u(4), tabX + (volume.width - width) / 2))
        y: art.taskbar ? bar.y - height : bar.y + bar.height + art.gap
        width: art.u(58)
        height: art.u(art.islands ? 32 : 34)
        radius: art.panelR
        color: art.frost ? art.ground : Theme.panel
        border.width: ["double", "glass", "pane", "ubuntu", "terminal"].indexOf(art.v) !== -1 ? 1 : 0
        border.color: art.hair

        Item {
            visible: art.v === "channel"
            anchors.fill: parent
            Channel { radius: art.panelR; fill: Theme.panel }
        }
        Rectangle {
            visible: art.v === "double"
            anchors.fill: parent
            anchors.margins: 2
            radius: art.panelR - 2
            color: "transparent"
            border.width: 1
            border.color: Theme.muted
        }
        Rectangle { visible: art.v === "rail"; width: parent.width; height: 2; color: art.dim }
        Rectangle { visible: art.v === "rail"; y: parent.height - 2; width: parent.width; height: 2; color: art.dim }
        Bevel { visible: art.v === "bevel" }
        // the tab opens into it
        Rectangle {
            visible: art.frost
            x: panel.tabX - panel.x + 1
            width: volume.width - 2
            height: 1
            color: panel.color
        }

        // a heading, the level as the style's slider, a row
        Rectangle { x: panel.pad; y: art.u(7); width: art.u(16); height: art.u(2); radius: height / 2; color: art.dim }

        Item {
            id: slider
            readonly property real level: 0.45
            readonly property bool cells: art.taskbar || art.words
            readonly property bool thin: art.frost || art.v === "rail"
            x: panel.pad
            y: art.u(13)
            width: panel.width - panel.pad * 2
            height: art.u(6)

            Rectangle {
                visible: !slider.cells
                readonly property int edge: art.v === "channel" || art.v === "double" ? 1 : 0
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: slider.thin ? 2 : art.v === "solid" || art.v === "ubuntu" || art.islands ? art.u(4) : art.u(6)
                radius: art.v === "rail" || art.v === "bevel" ? 0 : height / 2
                color: art.frost ? Qt.tint(art.ground, Theme.ink(0.14, 0.14)) : Theme.base
                border.width: edge
                border.color: art.line
                Rectangle {
                    x: parent.edge
                    y: parent.edge
                    width: Math.round(parent.width * slider.level)
                    height: parent.height - y * 2
                    radius: Math.max(0, parent.radius - y)
                    color: Theme.accent
                }
            }
            Row {
                visible: slider.cells
                spacing: 1
                Repeater {
                    model: 12
                    Rectangle {
                        required property int index
                        width: (slider.width - 11) / 12
                        height: slider.height
                        radius: art.words ? 1 : 0
                        color: index < 5 ? Theme.accent : art.words ? Theme.overlay : Theme.base
                    }
                }
            }
            // the thumb: round (macOS, Islands), an upright marker (Channel, Ruled)
            Rectangle {
                readonly property bool round: art.frost || art.islands
                visible: round || art.v === "channel" || art.v === "rail"
                anchors.verticalCenter: parent.verticalCenter
                x: Math.round(parent.width * slider.level) - width / 2
                width: round ? art.u(6) : 2
                height: round ? width : parent.height
                radius: round ? width / 2 : 0
                color: art.frost ? Theme.accent : round ? Theme.knob : Theme.bright
                border.width: art.islands && Theme.isLight ? 1 : 0
                border.color: art.line
            }
        }

        Rectangle { x: panel.pad; y: art.u(24); width: art.u(22); height: art.u(3); radius: height / 2; color: Theme.text }
        // a switch, on
        Rectangle {
            readonly property bool box: art.taskbar || art.words
            readonly property bool rule: art.v === "rail"
            readonly property bool knobbed: !box && !rule && art.v !== "channel" && art.v !== "bevel"
            x: panel.width - panel.pad - width
            y: art.u(22) + (rule ? height / 2 : 0)
            width: art.u(box ? 7 : 12)
            height: rule ? 1 : art.u(7)
            radius: rule || art.taskbar || art.v === "bevel" ? 0 : box ? 2 : art.v === "double" || art.v === "channel" ? 3 : height / 2
            color: art.v === "double" ? "transparent" : Theme.accent
            border.width: art.v === "double" ? 1 : 0
            border.color: Theme.accent
            Rectangle {
                visible: parent.knobbed
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width - width - 2
                width: parent.height - 4
                height: width
                radius: art.v === "double" ? 1 : width / 2
                color: art.v === "double" ? Theme.accent : Theme.knob
            }
            Rectangle {
                visible: parent.rule
                x: parent.width - width
                y: -art.u(3)
                width: 2
                height: art.u(6)
                color: Theme.bright
            }
        }
    }
}
