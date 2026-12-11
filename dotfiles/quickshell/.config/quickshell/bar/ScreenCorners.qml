// Ubuntu's rounded screen corners: a quarter-disc cut from the bar's colour
// under (or over, for a bottom bar) each end of the bar, so the windows
// meet a curve where the bar meets the screen's side. Shown while the style's
// Rounded corners option is on. They take no input and reserve no space; a
// Dock on a side pushes that side's corner in past it.

import "../services"
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes

Scope {
    id: root

    required property var screenScope
    required property var bar
    required property var dock

    readonly property bool shown: Theme.opt("corners") && Theme.barFull
    readonly property int size: Theme.sp(14)
    readonly property bool top: Theme.barPosition === "top"
    // a dock's strip on a side
    readonly property int leftIn: dock.visible && dock.side === "left" ? dock.reserve : 0
    readonly property int rightIn: dock.visible && dock.side === "right" ? dock.reserve : 0

    component Corner: PanelWindow {
        id: win
        required property bool onLeft
        screen: root.screenScope.modelData
        visible: root.shown
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "singularity-corners"
        anchors {
            top: root.top
            bottom: !root.top
            left: win.onLeft
            right: !win.onLeft
        }
        margins {
            top: root.top ? Theme.barHeight + Theme.barMargin : 0
            bottom: root.top ? 0 : Theme.barHeight + Theme.barMargin
            left: win.onLeft ? root.leftIn : 0
            right: win.onLeft ? 0 : root.rightIn
        }
        implicitWidth: root.size
        implicitHeight: root.size
        mask: Region {}

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // the disc's centre sits in the corner that's away from the bar
            // edge, so what's drawn is the square less that quarter disc
            ShapePath {
                id: cut
                readonly property real s: root.size
                readonly property real sx: win.onLeft ? 0 : s
                readonly property real sy: root.top ? 0 : s
                strokeWidth: -1
                fillColor: root.bar.barGround
                startX: sx
                startY: sy
                PathLine { x: win.onLeft ? cut.s : 0; y: root.top ? 0 : cut.s }
                PathArc {
                    x: win.onLeft ? 0 : cut.s
                    y: root.top ? cut.s : 0
                    radiusX: cut.s
                    radiusY: cut.s
                    direction: (win.onLeft === root.top) ? PathArc.Counterclockwise : PathArc.Clockwise
                }
                PathLine { x: cut.sx; y: cut.sy }
            }
        }
    }

    Corner { onLeft: true }
    Corner { onLeft: false }
}
