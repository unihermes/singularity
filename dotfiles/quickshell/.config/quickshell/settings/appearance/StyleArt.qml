// A style's tile: a small panel of its own, with its frame, its heading's
// mark and its slider. Drawn in washes of the text colour and the accent
// with no ground behind it, so it reads the same on any page, see-through
// or not, whatever style that is in. Reads `parent.value`, the style's id.

import QtQuick
import "../../services"

Item {
    id: art

    readonly property string v: parent ? parent.value : ""
    function u(n) { return Theme.fs(n) }
    function ink(a) { return Theme.alpha(Theme.text, a) }

    readonly property string mark: ({ channel: "//", double: "//", terminal: "bar", rail: "§", bevel: "::" })[v] || ""
    // as headings draw it
    readonly property color markColour: Theme.isLight ? Theme.accent : Qt.lighter(Theme.accent, 1.4)
    readonly property int pad: u(8)

    width: u(56)
    height: u(46)

    // a light edge top-left and a dark one bottom-right, or the other way
    component Bevel: Item {
        property bool sunken: false
        readonly property color lit: art.ink(sunken ? 0.2 : 0.65)
        readonly property color shade: art.ink(sunken ? 0.65 : 0.2)
        anchors.fill: parent
        Rectangle { width: parent.width; height: 1; color: parent.lit }
        Rectangle { y: 1; width: 1; height: parent.height - 1; color: parent.lit }
        Rectangle { x: 1; y: parent.height - 1; width: parent.width - 1; height: 1; color: parent.shade }
        Rectangle { x: parent.width - 1; y: 1; width: 1; height: parent.height - 2; color: parent.shade }
    }
    component Line: Rectangle { height: art.u(3); radius: height / 2 }

    // --- the frame -----------------------------------------------------------

    Rectangle {
        anchors.fill: parent
        radius: art.u(({ channel: 6, double: 6, glass: 8, ubuntu: 8, terminal: 2, solid: 6, capsule: 11 })[art.v] || 0)
        color: art.ink(({ glass: 0.2, solid: 0.14, capsule: 0.13, ubuntu: 0.1, terminal: 0 })[art.v] ?? 0.05)
        border.width: ["solid", "capsule", "rail", "bevel"].indexOf(art.v) === -1 ? 1 : 0
        border.color: art.ink(art.v === "ubuntu" ? 0.22 : 0.38)

        // the inner line: Channel's fainter than its outer, Double's stronger
        Rectangle {
            visible: art.v === "channel" || art.v === "double"
            anchors.fill: parent
            anchors.margins: 2
            radius: parent.radius - 2
            color: "transparent"
            border.width: 1
            border.color: art.ink(art.v === "double" ? 0.55 : 0.18)
        }
    }
    // Ruled: heavy rules above and below, no sides
    Rectangle { visible: art.v === "rail"; width: parent.width; height: 2; color: art.ink(0.65) }
    Rectangle { visible: art.v === "rail"; y: parent.height - 2; width: parent.width; height: 2; color: art.ink(0.65) }
    Bevel { visible: art.v === "bevel" }

    // --- the heading: the style's mark, then its words -----------------------

    Row {
        x: art.pad
        y: art.u(11) - height / 2
        height: art.u(10)
        spacing: art.u(4)

        Rectangle {
            visible: art.mark === "bar"
            anchors.verticalCenter: parent.verticalCenter
            width: 2; height: parent.height
            color: art.markColour
        }
        Text {
            visible: art.mark !== "" && art.mark !== "bar"
            anchors.verticalCenter: parent.verticalCenter
            text: art.mark
            color: art.markColour
            font.family: Theme.fontText
            font.pixelSize: art.u(10)
            font.bold: true
        }
        Line { anchors.verticalCenter: parent.verticalCenter; width: art.u(20); color: art.ink(0.6) }
    }

    // --- the slider ----------------------------------------------------------

    Item {
        id: slider
        readonly property int at: Math.round(width * 0.55)
        readonly property bool cells: art.v === "pane" || art.v === "terminal"
        readonly property bool thin: art.v === "glass" || art.v === "rail"
        // a well with an edge round it, or a bare track
        readonly property bool well: ["channel", "double", "bevel"].indexOf(art.v) !== -1
        x: art.pad
        y: art.u(19)
        width: parent.width - art.pad * 2
        height: art.u(8)

        Rectangle {
            visible: !slider.cells
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: slider.thin ? 2 : slider.well ? parent.height : art.u(5)
            radius: art.v === "bevel" || art.v === "rail" ? 0 : slider.well ? art.u(3) : height / 2
            color: slider.well ? "transparent" : art.ink(slider.thin ? 0.3 : 0.2)
            border.width: slider.well && art.v !== "bevel" ? 1 : 0
            border.color: art.ink(0.38)

            Rectangle {
                readonly property int inset: art.v === "double" ? 2 : slider.well ? 1 : 0
                x: inset
                y: inset
                width: slider.at - inset
                height: parent.height - inset * 2
                radius: Math.max(0, parent.radius - inset)
                color: Theme.accent
            }
            Bevel { visible: art.v === "bevel"; sunken: true }
        }
        Row {
            visible: slider.cells
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Repeater {
                model: 9
                Rectangle {
                    required property int index
                    width: (slider.width - 8) / 9
                    height: art.u(6)
                    radius: art.v === "terminal" ? 1 : 0
                    color: index < 5 ? Theme.accent : art.ink(0.18)
                }
            }
        }
        // the thumb: round (macOS, Islands), an upright marker (Channel, Ruled)
        Rectangle {
            readonly property bool round: art.v === "glass" || art.v === "capsule"
            visible: round || art.v === "channel" || art.v === "rail"
            anchors.verticalCenter: parent.verticalCenter
            x: slider.at - Math.round(width / 2)
            width: round ? art.u(8) : 2
            height: round ? width : parent.height - (art.v === "channel" ? 2 : 0)
            radius: round ? width / 2 : 0
            color: art.v === "glass" ? Theme.accent : round ? Theme.knob : Theme.textStrong
            border.width: art.v === "capsule" && Theme.isLight ? 1 : 0
            border.color: art.ink(0.4)
        }
    }

    Line { x: art.pad; y: art.u(34); width: art.u(22); color: art.ink(0.8) }
}
