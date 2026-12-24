// A box edged as the style edges its controls: two strokes (Double), a
// groove (Channel), a rule under it (Rail), a bevel, or its ground alone
// (Solid). For tiles, cards, keycaps and wells; what's in it goes in as
// children. `on` is the chosen one, `hot` the one under the pointer; set
// `edge` or `ground` for any other state.

import QtQuick
import "../services"

Rectangle {
    id: root

    property bool on: false
    property bool hot: false
    // a field or a well, rather than something raised
    property bool sunken: false
    // false: the ground alone
    property bool edged: true
    property color edge: on ? Theme.selectedStroke : hot ? Theme.strokeHover : Theme.stroke
    // without strokes the hover needs a step more to show on the ground
    property color ground: on ? Theme.selectedFill
        : hot ? (Theme.frameNone ? Theme.hoverFill : Theme.hoverFillSoft)
        : Theme.glass ? Theme.sectionFill : "transparent"

    radius: Theme.radiusInner
    color: edged ? Theme.controlFill(ground) : ground
    border.width: edged ? Theme.controlBorder(edge) : 0
    border.color: Theme.controlStroke(edge)

    ControlEdge {
        visible: root.edged
        stroke: root.edge
        sunken: root.sunken || root.on
        radius: root.radius
    }
}
