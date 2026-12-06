// Shared geometry for the ruled and bevelled frames.
//   ruled  rules only, no sides: a panel a heavy rule above and below, a
//          section a hairline above, a control or chip a hairline under
//   bevel  a light edge top-left and a dark one bottom-right, swapped when
//          sunken; a focused stroke rings it
import QtQuick
import QtQuick.Shapes
import "../services"

Shape {
    id: root
    anchors.fill: parent
    property string kind: Theme.frameStyle
    property color ground: "transparent"
    property color stroke: Theme.stroke
    property bool section: false
    property bool control: false
    property bool sunken: false
    readonly property real bw: Theme.borderWidth
    readonly property bool panel: !section && !control
    // a ruled panel's rules, twice a hairline
    readonly property real heavy: bw * 2
    property LinearGradient shading: LinearGradient {
        x1: 0; y1: 0; x2: 0; y2: root.height
        GradientStop { position: 0; color: Theme.shadeTop(root.ground) }
        GradientStop { position: 1; color: Theme.shadeBottom(root.ground) }
    }
    readonly property string outline: {
        var b = bw / 2, w = Math.max(b, width - b), h = Math.max(b, height - b)
        return "M " + b + " " + b + " H " + w + " V " + h + " H " + b + " Z"
    }

    // the ground, ringed when a bevel takes focus
    ShapePath {
        fillColor: root.ground
        fillGradient: Theme.gradient && root.ground.a > 0 ? root.shading : null
        strokeColor: root.kind === "bevel" && Qt.colorEqual(root.stroke, Theme.strokeFocus) ? root.stroke : "transparent"
        strokeWidth: root.bw
        joinStyle: ShapePath.MiterJoin
        PathSvg { path: root.outline }
    }
    // ruled: the rule above (a panel's, a section's) or under (a control's);
    // bevel: the top-left edge
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.kind === "ruled" ? (root.panel ? Theme.ruleHeavy : root.stroke)
            : root.kind === "bevel" ? (root.sunken ? Theme.bevelDark : Theme.bevelLight) : "transparent"
        strokeWidth: root.kind === "ruled" && root.panel ? root.heavy : root.bw
        PathSvg {
            path: {
                var b = root.bw, w = Math.max(b, root.width - b), h = Math.max(b, root.height - b)
                if (root.kind === "ruled") {
                    var y = root.control ? root.height - b / 2 : root.panel ? root.heavy / 2 : b / 2
                    return "M 0 " + y + " H " + root.width
                }
                return "M " + b + " " + h + " V " + b + " H " + w
            }
        }
    }
    // ruled: a panel's rule below; bevel: the bottom-right edge
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.kind === "ruled" ? (root.panel ? Theme.ruleHeavy : "transparent")
            : root.kind === "bevel" ? (root.sunken ? Theme.bevelLight : Theme.bevelDark) : "transparent"
        strokeWidth: root.kind === "ruled" ? root.heavy : root.bw
        PathSvg {
            path: root.kind === "ruled" ? "M 0 " + (root.height - root.heavy / 2) + " H " + root.width
                : "M " + root.bw + " " + (root.height - root.bw) + " H " + (root.width - root.bw) + " V " + root.bw
        }
    }
}
