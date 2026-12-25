// The channel frame (Theme.frameStyle "channel"): an outer line, a dark
// groove, an inner line, then the ground. Drawn as nested fills, outside in,
// so every band follows the corners; over a see-through ground each is only
// its own ring, or the bands would show through it. `lit` turns the groove the accent: an
// open bar module, a switch that's on, a focused field.

import QtQuick
import "../services"

Item {
    id: root

    property real radius: Theme.radius
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property color fill: Theme.surface
    property color outer: Theme.channelOuter
    property bool lit: false
    property color groove: lit ? Theme.accent : Theme.channelGroove
    property int grooveWidth: Theme.channelGrooveWidth
    // false leaves the inner line out: outer line and groove only, for
    // small controls where three bands would crowd the fill
    property bool innerLine: true

    readonly property int bw: Theme.borderWidth
    // from the edge in to the ground
    readonly property int depth: bw + grooveWidth + (innerLine ? bw : 0)

    anchors.fill: parent

    component Band: Rectangle {
        property real inset: 0
        property color tone
        property int ring: 0
        readonly property bool hollow: ring > 0 && root.fill.a < 1
        color: hollow ? "transparent" : tone
        border.width: hollow ? ring : 0
        border.color: tone
        anchors.fill: parent
        anchors.margins: inset
        topLeftRadius: Math.max(0, root.topLeftRadius - inset)
        topRightRadius: Math.max(0, root.topRightRadius - inset)
        bottomLeftRadius: Math.max(0, root.bottomLeftRadius - inset)
        bottomRightRadius: Math.max(0, root.bottomRightRadius - inset)
    }

    Band { tone: root.outer; ring: root.bw }
    Band {
        inset: root.bw
        ring: root.grooveWidth
        tone: root.groove
        Behavior on tone { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
    }
    Band { visible: root.innerLine; inset: root.bw + root.grooveWidth; ring: root.bw; tone: Theme.channelInner }
    Band { inset: root.depth; tone: root.fill }
}
