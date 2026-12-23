// The ground of one choice among several (a segment, a tab, the open page in
// a sidebar) as the style draws the chosen one: ringed in accent (Double), a
// frosted wash (Glass), sunk (Bevel), an accent fill elsewhere. `row` is a
// row of a list, which Pane marks with its tick. Draw what's on it in `ink`.
import QtQuick
import "../services"

Rectangle {
    id: root
    property bool on: false
    property bool hot: false
    property bool row: false
    // the resting choices keep the style's edge too (a control's segments)
    property bool edged: false

    readonly property string kind: Theme.controlStyle
    readonly property bool ticked: row && Theme.style === "pane"
    // on an accent fill, where only textOnAccent reads
    readonly property bool filled: on && !ticked && kind !== "double" && kind !== "glass"
    readonly property color ink: filled ? Theme.textOnAccent : on || hot ? Theme.textStrong : Theme.text

    radius: Theme.radiusInner
    color: !on ? (hot ? Theme.hoverFillSoft : "transparent")
        : filled ? Theme.accent
        : ticked ? Theme.selectedFill
        : kind === "double" ? Theme.overlay
        : Theme.isLight ? Qt.rgba(1, 1, 1, 0.7) : Qt.rgba(1, 1, 1, 0.2)
    border.width: !on ? 0 : kind === "double" ? Theme.borderWidth : kind === "channel" ? Theme.channelGrooveWidth : 0
    border.color: kind === "channel" ? Theme.channelGroove : Theme.accent

    ControlEdge {
        visible: Theme.frameCustom && (root.edged || root.on || root.hot)
        sunken: root.on
        stroke: root.on ? Theme.accent : Theme.stroke
    }
    Rectangle {
        visible: root.ticked && root.on
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.indicatorWidth
        height: parent.height - 6
        color: Theme.accent
    }
}
