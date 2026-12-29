// The upright accent bar before a heading or a window's title: a little
// taller than the text's capitals and centred on them, not on the line box,
// which leaves more room under the text than over it. Sits beside `label`,
// or in an item whose top is level with the label's.
import QtQuick
import "../services"

Rectangle {
    id: root
    required property Text label
    readonly property int caps: Math.round(metrics.tightBoundingRect("H").height)

    FontMetrics { id: metrics; font: root.label.font }

    width: Math.max(3, Theme.borderWidth * 3)
    height: caps + 2
    y: Math.round((label.parent === parent ? label.y : 0) + label.baselineOffset) - caps - 1
    radius: Theme.pill(width)
    color: Theme.headingMarkColor
}
