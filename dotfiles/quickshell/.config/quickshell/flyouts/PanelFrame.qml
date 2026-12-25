// The panel ground every flyout and window shares, framed per
// Theme.frameStyle (double, single, channel, none).
// ModuleFrame is the bar chip's version.

import QtQuick
import "../services"

Rectangle {
    id: root

    // no ground, stroke or shadow: the content straight on what's behind
    property bool bare: false
    property bool section: false
    // what the panel is filled with
    property color ground: Theme.panelFill

    radius: Theme.panelFrameRadius
    color: bare || Theme.frameCustom ? "transparent" : ground
    // Theme.gradient: the same ground, shaded top to bottom
    gradient: Theme.gradient && !bare && !Theme.frameCustom ? shading : null
    property Gradient shading: Gradient {
        GradientStop { position: 0; color: Theme.shadeTop(root.color) }
        GradientStop { position: 1; color: Theme.shadeBottom(root.color) }
    }
    border.width: Theme.frameStroked && !bare && !Theme.frameCustom ? Theme.borderWidth : 0
    border.color: Theme.frameLine

    // false for panels inside a window Hyprland already shadows
    property bool shadowed: true

    Shadow {
        radius: root.radius
        opaque: root.shadowed && !root.bare && Theme.panelOpacity >= 1
    }

    StyleFrame {
        visible: Theme.frameCustom && !root.bare
        ground: root.ground
        section: root.section
        sunken: root.section && Theme.frameStyle === "bevel"
    }

    Rectangle {
        anchors.fill: parent
        visible: Theme.frameDouble && !root.bare
        anchors.margins: Theme.frameInset
        // follows the outer corners, so a panel with some corners squared
        // off keeps both strokes parallel
        topLeftRadius: Math.max(0, root.topLeftRadius - Theme.frameInset)
        topRightRadius: Math.max(0, root.topRightRadius - Theme.frameInset)
        bottomLeftRadius: Math.max(0, root.bottomLeftRadius - Theme.frameInset)
        bottomRightRadius: Math.max(0, root.bottomRightRadius - Theme.frameInset)
        color: "transparent"
        border.width: Theme.borderWidth
        border.color: Theme.frameStroke
    }
}
