// The open windows after the workspaces, in one frame: the focused
// workspace's or every workspace's (Theme.windowScope), drawn per
// Theme.windowStyle, never with titles. Each has one idea of its own, and its
// own sign for an app with several windows:
//   icons      pips toward the screen's edge
//   glide      one rail along the strip, its lit part travelling
//   lift       the focused icon larger, a count on the corner
//   inset      a sunken well, pips on its rim
//   segmented  joined cells in one track (the frame, where there is one)
//   pages      an accent outline, the other windows as page edges behind
//   fade       only the focused app in colour, a column of dots
//   block      an accent block, a count after the icon
//   tint       a tile in the app's own colours, its rim in pieces
//   liquid     an accent pill that flows, a row of drops
// The icons sit dead centre in height; pips and rails go on the screen edge's
// side of them, above on a top bar and below on a bottom one.

import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../services"

ModuleFrame {
    id: windowsModule
    required property var host
    anchors.verticalCenter: parent.verticalCenter
    spacing: 0
    // an empty chip on a bare workspace would be a floating
    // rectangle with nothing in it
    visible: iconRepeater.count > 0 && Settings.widgetVisible("windows")
    hoverWhole: false
    // End slots keep half the extra module padding beyond their own icon
    // padding; segmented's cells start at the frame.
    padH: strip.style === "segmented" ? 0 : Math.max(0, Math.floor((Theme.modulePadH
        - (Theme.moduleTaskbar ? 0 : Theme.windowIconPadding)) / 2))

    // the app's own colours, for tint and pages: its icon blown up and blurred,
    // seen through `mask` (an Item of the wash's size, drawn in white)
    component Wash: Item {
        id: wash
        property string source: ""
        property Item mask
        property real iconX
        property real iconY
        property int iconPx
        // brighter, for a thin line that has to read
        property real lift: 0
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: wash.mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.01
        }
        IconImage {
            x: wash.iconX + wash.iconPx / 2 - width / 2
            y: wash.iconY + wash.iconPx / 2 - height / 2
            width: Math.max(wash.iconPx * 3, 2 * (wash.iconX + wash.iconPx / 2),
                2 * (wash.width - wash.iconX - wash.iconPx / 2), 2 * (wash.iconY + wash.iconPx / 2),
                2 * (wash.height - wash.iconY - wash.iconPx / 2))
            height: width
            source: wash.source
            layer.enabled: wash.visible
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1
                blurMax: 32
                saturation: 0.3
                brightness: wash.lift
            }
        }
    }

    Item {
        id: strip
        implicitWidth: stripRow.implicitWidth
        implicitHeight: Theme.moduleHeight

        readonly property string style: Theme.windowStyle
        // the focused window's place in the strip, -1 when it isn't in it
        readonly property int focusIndex: {
            var a = Hyprland.activeToplevel
            var m = iconRepeater.model
            if (!a || !m) return -1
            for (var i = 0; i < m.length; i++)
                if (m[i].windows.some(w => w.address === a.address)) return i
            return -1
        }
        readonly property Item focusItem: focusIndex >= 0 && focusIndex < iconRepeater.count
            ? iconRepeater.itemAt(focusIndex) : null
        // marks go toward the screen's edge
        readonly property bool atBottom: Theme.barPosition === "bottom"
        // Match the geometry actually drawn by ModuleFrame or the shared group.
        readonly property bool closedFrame: Theme.frameStroked
            && (!Theme.frameCustom || Theme.frameStyle === "bevel")
        readonly property bool grouped: Theme.moduleGrouped && closedFrame
        readonly property bool framed: grouped || (closedFrame && (Theme.moduleStyle === "outline"
            || (Theme.frameCustom && Theme.moduleStyle !== "bare")))
        readonly property real frameInset: Theme.frameCustom && Theme.frameStyle === "bevel" ? Theme.borderWidth * 1.5
            : Theme.frameDouble ? 2 + Theme.borderWidth : Theme.borderWidth
        readonly property bool leftEnd: !grouped || groupEnd(false)
        readonly property bool rightEnd: !grouped || groupEnd(true)
        function groupEnd(reverse) {
            var order = Settings.widgetOrder(host.bar.sectionOf(windowsModule))
            for (var n = 0; n < order.length; n++) {
                var key = order[reverse ? order.length - n - 1 : n]
                var item = host.bar.slotItem(key)
                if (item && item.visible) return item === windowsModule
            }
            return false
        }
        readonly property real frameHeight: grouped ? Theme.groupHeight : windowsModule.chipHeight
        readonly property real fillHeight: framed ? Math.max(0, frameHeight - frameInset * 2) : Theme.iconHoverHeight
        readonly property real fillRadius: framed ? (Theme.frameCustom ? 0
            : Math.max(0, (grouped ? Theme.groupRadius : Theme.radius) - frameInset)) : Theme.radiusSmall
        readonly property real endBleed: framed ? windowsModule.padH + (grouped ? Theme.channelWidth : 0) - frameInset : 0
        // segmented's cells: the frame's height, else the strip's, with the pips inside
        readonly property real cellHeight: framed ? fillHeight : Theme.moduleHeight
        // the shape a look draws round its icon (well, outline, block, tile,
        // pill): its own, standing clear of any frame
        readonly property real shapeHeight: framed ? Math.min(Theme.moduleHeight, fillHeight) - 2
            : style === "block" ? Theme.iconHoverHeight : Theme.moduleHeight - 2
        // room on each side of an icon beyond the user's padding, so each
        // look's shape shows round it
        readonly property int room: Theme.moduleTaskbar && style === "icons" ? 0
            : ({ icons: 2, glide: 2, lift: 1, inset: 4, segmented: 4, pages: 4, fade: 2, block: 3, tint: 3, liquid: 4 })[style] || 0
        // an icon as set, or as fits a frame with a mark's room above and
        // below; in step with the strip's height, so it centres on whole pixels
        readonly property int iconSize: {
            var n = framed ? Math.min(Theme.windowIconSize, Math.floor((fillHeight - Theme.indicatorWidth * 2) / Theme.appIconFill))
                : Theme.windowIconSize
            return Math.max(8, n - (Theme.moduleHeight - n) % 2)
        }
        // a full-size icon's top and bottom, centred in the strip
        readonly property int iconTop: Math.round((Theme.moduleHeight - strip.iconSize) / 2)
        readonly property int iconBottom: iconTop + strip.iconSize
        // glide's groove, in the gap between the icons and the screen's edge
        readonly property int markH: framed ? 2 : 3
        readonly property int markY: atBottom ? Math.min(Theme.moduleHeight - markH, iconBottom + 1)
            : Math.max(0, iconTop - markH - 1)

        // segmented: the outlined track every segment sits in
        Rectangle {
            visible: strip.style === "segmented" && !strip.framed
            z: 2
            x: stripRow.x
            width: stripRow.width
            height: strip.cellHeight
            anchors.verticalCenter: parent.verticalCenter
            radius: Theme.radiusSmall
            color: "transparent"
            border.width: 1
            border.color: Theme.stroke
        }

        // liquid: the blob behind the focused icon; on a move its leading
        // edge goes first and the trailing one catches up
        Rectangle {
            id: blob
            readonly property Item target: strip.style === "liquid" ? strip.focusItem : null
            readonly property real wantL: target ? stripRow.x + target.x + 2 : 0
            readonly property real wantR: target ? wantL + target.width - 4 : 0
            property real l: 0
            property real r: 0
            property bool rightward: true
            property int lastIndex: -1
            visible: target !== null
            x: l
            width: Math.max(0, r - l)
            height: strip.shapeHeight
            anchors.verticalCenter: parent.verticalCenter
            radius: height / 2
            color: Qt.alpha(Theme.accent, 0.6)
            onWantLChanged: place()
            onWantRChanged: place()
            function place() {
                if (strip.focusIndex !== lastIndex) {
                    rightward = strip.focusIndex > lastIndex
                    lastIndex = strip.focusIndex
                }
                l = wantL
                r = wantR
            }
            Behavior on l {
                enabled: blob.visible
                NumberAnimation { duration: blob.rightward ? Theme.dur(300) : Theme.durMedium; easing.type: Theme.ease }
            }
            Behavior on r {
                enabled: blob.visible
                NumberAnimation { duration: blob.rightward ? Theme.durMedium : Theme.dur(300); easing.type: Theme.ease }
            }
        }

        // Pane's taskbar: a pinned icon being dragged, and the place it would land
        property int dragFrom: -1
        property int dragTo: -1

        Row {
            id: stripRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Repeater {
                id: iconRepeater
                model: host.bar.focusedWorkspaceIcons()
                // the icons are made anew, one being dragged with them
                onModelChanged: { strip.dragFrom = -1; strip.dragTo = -1 }

                Item {
                    id: winIcon
                    required property var modelData
                    required property int index
                    readonly property bool focused: strip.focusIndex === index
                    // the icon whose window list is open is lit as if
                    // hovered, rather than the whole strip
                    readonly property bool opened: host.screenScope.openFlyout === "appwindows"
                        && host.bar.appWindowsKey === modelData.key
                    readonly property bool hovered: winMouse.containsMouse || opened
                    readonly property bool lit: focused || hovered
                    readonly property string style: strip.style
                    readonly property bool glide: style === "glide"
                    readonly property bool seg: style === "segmented"
                    readonly property bool inset: style === "inset"
                    readonly property bool lift: style === "lift"
                    readonly property bool pages: style === "pages"
                    readonly property bool fade: style === "fade"
                    readonly property bool block: style === "block"
                    // on an accent fill: block's own, or Terminal's under an open module
                    readonly property bool onAccent: block && (focused || Theme.textBar && opened)
                    readonly property bool tint: style === "tint"
                    readonly property bool liquid: style === "liquid"
                    // draws its own shape round the icon
                    readonly property bool shaped: inset || pages || block || tint || liquid
                    // Theme.windowMark, for the icons style
                    readonly property string mark: style === "icons" ? Theme.windowMark : ""
                    readonly property bool pillMark: mark === "pill"
                    // Flat's taskbar: each icon a wide slot, the focused
                    // one on a lit ground, the pips on the screen edge
                    readonly property bool slotted: Theme.moduleTaskbar && style === "icons"
                    readonly property bool slotLit: slotted && focused
                    // the app's window in focus, else its main one
                    readonly property var shown: {
                        var a = Hyprland.activeToplevel
                        var ws = modelData.windows
                        for (var i = 0; a && i < ws.length; i++)
                            if (ws[i].address === a.address) return ws[i]
                        return modelData
                    }
                    // how many windows the app has, and which of them is shown
                    readonly property int winCount: modelData.windows.length
                    readonly property bool multi: winCount > 1
                    readonly property int shownIndex: Math.max(0, modelData.windows.findIndex(w => w.address === shown.address))
                    // the styles without a pip of their own grow one per
                    // window when there's more than one
                    readonly property bool morePips: multi && (mark === "ground" || inset || seg)
                    readonly property bool pipsShown: pillMark || morePips
                    // the window count on the icon's corner
                    readonly property bool badged: multi && lift
                    // a mark per window, up to four, within the icon's width
                    // and as odd or even as it, so they centre on whole pixels
                    readonly property int segCount: Math.min(4, winCount)
                    readonly property int segGap: segCount % 2 === 0 && strip.iconSize % 2 === 0 ? 2 : 1
                    readonly property int segW: evenly(Math.floor((strip.iconSize - (segCount - 1) * segGap) / segCount))
                    readonly property int segX: glyphBox.x + (strip.iconSize - segCount * (segW + segGap) + segGap) / 2
                    function evenly(w) { return segCount % 2 && (strip.iconSize - w) % 2 ? w - 1 : w }
                    readonly property int shownSeg: Math.min(segCount - 1, shownIndex)
                    readonly property bool notched: glide && multi
                    readonly property int smallIconPx: Math.round(Theme.windowIconSize * 0.75)
                    readonly property int largeIconPx: Math.min(Theme.moduleHeight - 6,
                        strip.framed ? Math.floor(strip.fillHeight / Theme.appIconFill) : Theme.moduleHeight, Math.round(Theme.windowIconSize * 1.125))
                    readonly property int iconPx: lift ? (focused ? largeIconPx : smallIconPx) : strip.iconSize
                    // lift keeps a slot the size of its largest icon, so
                    // focusing a window doesn't shuffle the strip
                    readonly property int slotW: lift ? largeIconPx : strip.iconSize
                    readonly property int padX: Theme.windowIconPadding + strip.room
                    // what follows the icon for an app with several windows:
                    // page edges, dots, the count, drops
                    readonly property int extraX: padX + slotW + 2
                    readonly property int extraW: !multi ? 0 : pages ? 1 + edgeCount * 3 : fade ? 5
                        : block ? Math.ceil(countText.implicitWidth) + 2 : liquid ? 1 + segCount * 5 : 0
                    readonly property int edgeCount: Math.min(3, winCount - 1)
                    readonly property bool first: index === 0
                    readonly property bool last: index === iconRepeater.count - 1
                    readonly property real fillX: first ? -(strip.leftEnd ? strip.endBleed : strip.framed ? windowsModule.padH : 0) : 0
                    readonly property real fillWidth: width - fillX + (last ? (strip.rightEnd ? strip.endBleed : strip.framed ? windowsModule.padH : 0) : 0)
                    // a cell joined to the frame's end is wider on that side:
                    // its icon moves to the middle of it
                    readonly property real nudge: !seg || !strip.framed ? 0
                        : Math.round(((last && strip.rightEnd ? strip.endBleed : 0) - (first && strip.leftEnd ? strip.endBleed : 0)) / 2)

                    // Pane's taskbar: a pinned icon can be dragged along the pinned ones
                    readonly property bool pinned: !!modelData.pinned
                    property bool dragging: false
                    property real dragDx: 0
                    readonly property real shiftX: {
                        var f = strip.dragFrom, t = strip.dragTo
                        if (f < 0 || index === f) return 0
                        if (f < t && index > f && index <= t) return -iconRepeater.itemAt(f).width
                        if (f > t && index >= t && index < f) return iconRepeater.itemAt(f).width
                        return 0
                    }
                    z: dragging ? 10 : 0
                    transform: Translate {
                        x: winIcon.dragging ? winIcon.dragDx : winIcon.shiftX
                        Behavior on x {
                            enabled: !winIcon.dragging
                            NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease }
                        }
                    }

                    anchors.verticalCenter: parent.verticalCenter
                    // a little wider than the icon, so neighbours' pips
                    // don't run together and each is a comfortable target
                    implicitWidth: slotW + padX * 2 + extraW
                    implicitHeight: Theme.moduleHeight

                    // the rule between one workspace's windows and the next's,
                    // centred in the gap so it takes no room of its own; none in
                    // Terminal, whose icons are evenly spaced throughout
                    Rectangle {
                        visible: !Theme.textBar && winIcon.index > 0 && winIcon.modelData.groupStart
                        z: 1
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: winIcon.seg ? strip.cellHeight : Math.round(Theme.moduleHeight * 0.5)
                        color: Theme.stroke
                    }

                    // segmented: the divider between two segments, gone
                    // beside the lit one
                    Rectangle {
                        visible: winIcon.seg && winIcon.index > 0
                            && !winIcon.focused && strip.focusIndex !== winIcon.index - 1
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: strip.cellHeight
                        color: Theme.stroke
                    }

                    // the hover fill under this window, for styles with no
                    // hover of their own (and Flat's focused taskbar slot)
                    Rectangle {
                        readonly property bool joined: strip.framed && !winIcon.shaped
                        visible: (winIcon.hovered || winIcon.slotLit) && !winIcon.seg
                            && !winIcon.fade && !winIcon.tint
                            && !(winIcon.shaped && winIcon.focused) && winIcon.mark !== "ground"
                        x: winIcon.shaped ? 2 : winIcon.fillX
                        anchors.verticalCenter: parent.verticalCenter
                        width: winIcon.shaped ? winIcon.width - 4 : winIcon.fillWidth
                        height: winIcon.shaped ? strip.shapeHeight : strip.fillHeight
                        radius: winIcon.liquid ? height / 2 : winIcon.shaped || Theme.moduleStyle === "grouped" ? Theme.radius : Theme.radiusSmall
                        topLeftRadius: joined ? (winIcon.first && strip.leftEnd ? strip.fillRadius : 0) : radius
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: joined ? (winIcon.last && strip.rightEnd ? strip.fillRadius : 0) : radius
                        bottomRightRadius: topRightRadius
                        color: Theme.washed ? (winIcon.focused ? Theme.washActive : Theme.washHover)
                            : Theme.textBar && winIcon.opened ? Theme.accent : Theme.overlay
                        border.width: winIcon.opened && !strip.framed && !Theme.textBar ? Theme.borderWidth : 0
                        border.color: Theme.strokeFocus
                    }

                    // segmented: the slot's ground (accent under the focused
                    // window, hover fill under the rest), inside the track
                    Rectangle {
                        visible: winIcon.seg
                        x: winIcon.fillX
                        anchors.verticalCenter: parent.verticalCenter
                        width: winIcon.fillWidth
                        height: strip.cellHeight
                        radius: Theme.radiusSmall
                        topLeftRadius: strip.framed || winIcon.seg ? (winIcon.first && strip.leftEnd ? strip.fillRadius : 0) : radius
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: strip.framed || winIcon.seg ? (winIcon.last && strip.rightEnd ? strip.fillRadius : 0) : radius
                        bottomRightRadius: topRightRadius
                        color: winIcon.focused ? Qt.alpha(Theme.accent, 0.4)
                            : winIcon.hovered ? Theme.overlay : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
                    }

                    // the focused icon's shape: block's accent, inset's well,
                    // pages' outline round the icon and its page edges
                    Rectangle {
                        visible: winIcon.focused && (winIcon.block || winIcon.inset || winIcon.pages)
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: winIcon.width - 4
                        height: strip.shapeHeight
                        radius: Theme.radius
                        color: winIcon.block ? Theme.accent : winIcon.inset ? Theme.base : Qt.alpha(Theme.accent, 0.15)
                        border.width: winIcon.block ? 0 : 1
                        border.color: winIcon.pages ? Theme.accent : Theme.muted
                    }

                    // "ground": the hover box's size behind the icon, lit
                    // for the focused window, a hover fill for the rest
                    Rectangle {
                        visible: winIcon.mark === "ground"
                        x: strip.framed ? winIcon.fillX : 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: strip.framed ? winIcon.fillWidth : winIcon.width - 2
                        height: strip.fillHeight
                        radius: Theme.radiusSmall
                        topLeftRadius: strip.framed ? (winIcon.first && strip.leftEnd ? strip.fillRadius : 0) : radius
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: strip.framed ? (winIcon.last && strip.rightEnd ? strip.fillRadius : 0) : radius
                        bottomRightRadius: topRightRadius
                        color: winIcon.focused ? Theme.selectedFill
                            : winIcon.hovered && !winIcon.focused ? Theme.overlay : "transparent"
                        border.width: winIcon.focused && !strip.framed ? Theme.borderWidth : 0
                        border.color: Theme.strokeFocus
                        Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
                    }

                    // tint: a tile washed in the app's own colours, deeper for
                    // the focused window, its rim in a piece per window.
                    // pages: the other windows as page edges after the icon,
                    // in those colours too
                    Rectangle {
                        visible: winIcon.tint
                        x: tile.x
                        y: tile.y
                        width: tile.width
                        height: tile.height
                        radius: tile.radius
                        // no icon to take colours from: greys
                        color: winIcon.modelData.source !== "" ? Theme.surface
                            : winIcon.focused ? Theme.muted : winIcon.hovered ? Theme.overlay : Theme.surface
                    }
                    Item {
                        id: tileMask
                        anchors.fill: parent
                        visible: false
                        layer.enabled: winIcon.tint
                        Rectangle {
                            id: tile
                            x: 2
                            y: (parent.height - height) / 2
                            width: parent.width - 4
                            height: strip.shapeHeight
                            radius: Theme.radius
                        }
                    }
                    Item {
                        id: markMask
                        anchors.fill: parent
                        // drawn as it is, in grey, for a window with no icon
                        visible: winIcon.modelData.source === ""
                        layer.enabled: winIcon.multi && (winIcon.tint || winIcon.pages) && !visible
                        Repeater {
                            model: !winIcon.multi ? 0 : winIcon.pages ? winIcon.edgeCount : winIcon.tint ? winIcon.segCount : 0
                            Rectangle {
                                required property int index
                                x: winIcon.pages ? winIcon.extraX + index * 3 : winIcon.segX + index * (winIcon.segW + winIcon.segGap)
                                y: winIcon.pages ? (parent.height - height) / 2
                                    : strip.atBottom ? tile.y + tile.height - height : tile.y
                                width: winIcon.pages ? 2 : winIcon.segW
                                height: winIcon.pages ? strip.iconSize - 2 - index * 4 : 2
                                color: Theme.subtext
                                // tint's shown window
                                opacity: winIcon.tint && winIcon.focused && index !== winIcon.shownSeg ? 0.55 : 1
                            }
                        }
                    }
                    Wash {
                        visible: winIcon.tint && winIcon.modelData.source !== ""
                        anchors.fill: parent
                        mask: tileMask
                        source: visible ? winIcon.modelData.source : ""
                        iconX: glyphBox.x
                        iconY: glyphBox.y
                        iconPx: winIcon.iconPx
                        opacity: winIcon.focused ? 0.8 : winIcon.hovered ? 0.45 : 0.25
                        Behavior on opacity { NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
                    }
                    Wash {
                        visible: markMask.layer.enabled
                        anchors.fill: parent
                        mask: markMask
                        lift: 0.35
                        source: visible ? winIcon.modelData.source : ""
                        iconX: glyphBox.x
                        iconY: glyphBox.y
                        iconPx: winIcon.iconPx
                        opacity: winIcon.lit ? 1 : 0.7
                    }

                    // fade's column of dots and liquid's row of drops: one per
                    // window, up to four, after the icon
                    Grid {
                        visible: winIcon.multi && (winIcon.fade || winIcon.liquid)
                        x: winIcon.extraX + (winIcon.liquid ? 1 : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        columns: winIcon.liquid ? 4 : 1
                        spacing: 2
                        Repeater {
                            model: winIcon.multi && (winIcon.fade || winIcon.liquid) ? winIcon.segCount : 0
                            Rectangle {
                                required property int index
                                readonly property bool on: winIcon.focused && index === winIcon.shownSeg
                                width: 3
                                height: 3
                                radius: Theme.pill(height)
                                color: on ? (winIcon.liquid ? Theme.textOnAccent : Theme.accent)
                                    : winIcon.liquid && winIcon.focused ? Qt.alpha(Theme.textOnAccent, 0.45)
                                    : winIcon.lit ? Theme.subtext : Theme.muted
                            }
                        }
                    }

                    Item {
                        id: glyphBox
                        x: winIcon.padX + Math.round((winIcon.slotW - width) / 2) + winIcon.nudge
                        anchors.verticalCenter: parent.verticalCenter
                        width: winIcon.iconPx
                        height: winIcon.iconPx
                        opacity: winIcon.lit && !winIcon.fade || winIcon.focused || winIcon.tint ? 1
                            : winIcon.fade ? (winIcon.hovered ? 0.85 : 0.5)
                            : winIcon.lift || winIcon.liquid ? 0.8
                            : winIcon.shaped || winIcon.seg ? 0.7 : 0.55
                        Behavior on opacity { NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
                        Behavior on width {
                            enabled: winIcon.lift
                            NumberAnimation { duration: Theme.durMedium; easing.type: Theme.ease }
                        }
                        Behavior on height {
                            enabled: winIcon.lift
                            NumberAnimation { duration: Theme.durMedium; easing.type: Theme.ease }
                        }

                        // a dark edge, so an icon near the accent's colour
                        // stands off block's fill
                        layer.enabled: winIcon.onAccent
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: "black"
                            shadowBlur: 0.25
                            blurMax: 8
                        }

                        TintedIcon {
                            anchors.centerIn: parent
                            // grown by the same whole pixels on each side
                            width: parent.width + 2 * Math.round(parent.width * (Theme.appIconFill - 1) / 2)
                            height: width
                            visible: winIcon.modelData.source !== ""
                            source: winIcon.modelData.source
                            grey: winIcon.fade && !winIcon.lit
                        }

                        // apps with no themed icon, and the shell's own windows:
                        // sized and centred by its ink, so it fills its slot as
                        // an app's icon does and the gaps either side match
                        Text {
                            id: winGlyph
                            readonly property rect box: glyphBase.tightBoundingRect
                            readonly property real part: font.pixelSize / glyphBase.font.pixelSize
                            x: (parent.width - box.width * part) / 2 - box.x * part
                            y: (parent.height - box.height * part) / 2 - box.y * part - baselineOffset
                            // native text would snap to whole pixels, half of one off centre
                            renderType: Text.CurveRendering
                            visible: winIcon.modelData.source === ""
                            text: winIcon.modelData.glyph
                            color: winIcon.onAccent ? Theme.textOnAccent : winIcon.focused ? Theme.textStrong : Theme.text
                            font.family: Theme.fontIcon
                            font.pixelSize: Math.max(1, Math.round(parent.height * glyphBase.font.pixelSize
                                / Math.max(1, box.width, box.height)))
                            // the ink, measured large
                            TextMetrics { id: glyphBase; font.family: Theme.fontIcon; font.pixelSize: 200; text: winGlyph.text }
                        }
                    }

                    // block: the window count after the icon
                    Text {
                        id: countText
                        visible: winIcon.block && winIcon.multi
                        x: winIcon.extraX + 1
                        anchors.verticalCenter: parent.verticalCenter
                        text: winIcon.winCount
                        color: winIcon.onAccent ? Theme.textOnAccent : winIcon.hovered ? Theme.text : Theme.subtext
                        font.family: Theme.fontText
                        font.weight: Theme.weightStrong
                        font.pixelSize: Theme.barLabelSize
                    }

                    // lift: the window count on the icon's corner
                    Rectangle {
                        visible: winIcon.badged
                        height: Theme.barFs(9)
                        width: Math.max(height, badgeText.implicitWidth + 4)
                        radius: Theme.pill(height)
                        x: glyphBox.x + glyphBox.width - Math.round(width / 2) + 1
                        y: strip.atBottom ? Math.min(winIcon.height - height, glyphBox.y + glyphBox.height - height / 2 - 1)
                            : Math.max(0, glyphBox.y - height / 2 + 1)
                        color: winIcon.focused && Theme.hasAccent ? Theme.accent : Theme.overlay
                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: winIcon.winCount
                            color: winIcon.focused && Theme.hasAccent ? Theme.textOnAccent : Theme.text
                            font.family: Theme.fontText
                            font.weight: Theme.weightStrong
                            font.pixelSize: Theme.barFs(8)
                        }
                    }

                    // A pip beside the icon on the screen edge's side (on
                    // Flat's taskbar, on the edge itself); one per window (up
                    // to four, popouts shorter, the shown one in the accent)
                    // for an app with several, never wider than the icon.
                    // Inset, segmented and the "ground" mark show it only then.
                    Row {
                        id: pip
                        readonly property var segs: winIcon.modelData.windows.slice(0, 4)
                        readonly property bool split: segs.length > 1
                        visible: winIcon.pipsShown
                        readonly property int gap: 1
                        y: winIcon.slotted && !winIcon.morePips ? (strip.atBottom ? winIcon.height - height : 0)
                            : strip.atBottom ? glyphBox.y + glyphBox.height + gap
                            : glyphBox.y - gap - height
                        anchors.horizontalCenter: glyphBox.horizontalCenter
                        spacing: winIcon.segGap
                        Repeater {
                            model: pip.segs
                            Rectangle {
                                required property var modelData
                                required property int index
                                height: Theme.indicatorWidth
                                radius: Theme.pill(height)
                                width: !pip.split ? (winIcon.focused && winIcon.slotted ? winIcon.width
                                        : winIcon.focused || winIcon.slotted ? glyphBox.width - 2 : winIcon.evenly(Theme.barFs(6)))
                                    : Math.max(2, (winIcon.focused ? winIcon.segW : winIcon.evenly(Math.min(3, winIcon.segW))) - (modelData.popout ? 1 : 0))
                                color: winIcon.focused && (!pip.split || index === Math.min(3, winIcon.shownIndex)) ? Theme.accent
                                    : winIcon.focused || winIcon.hovered ? Theme.subtext : Theme.muted
                                Behavior on width {
                                    NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease }
                                }
                                Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
                            }
                        }
                    }

                    // glide: the groove's notch per window by the icon,
                    // which the slider lights for the window shown
                    Row {
                        visible: winIcon.notched
                        x: winIcon.segX
                        y: strip.markY
                        spacing: winIcon.segGap
                        Repeater {
                            model: winIcon.notched ? winIcon.segCount : 0
                            Rectangle {
                                width: winIcon.segW
                                height: strip.markH
                                radius: Theme.pill(height)
                                color: winIcon.focused ? Qt.tint(Theme.stroke, Qt.alpha(Theme.accent, 0.6)) : winIcon.hovered ? Theme.subtext : Theme.muted
                            }
                        }
                    }

                    MouseArea {
                        id: winMouse
                        x: winIcon.fillX
                        width: winIcon.fillWidth
                        height: parent.height
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        property real pressX: 0
                        property bool dragged: false
                        function pointerX() { return mapToItem(stripRow, mouseX, 0).x }
                        onPressed: mouse => { pressX = pointerX(); dragged = false }
                        onPositionChanged: {
                            if (!(pressedButtons & Qt.LeftButton) || !winIcon.pinned) return
                            var dx = pointerX() - pressX
                            if (!winIcon.dragging && Math.abs(dx) < Theme.sp(8)) return
                            var pins = iconRepeater.model.filter(m => m.pinned).length
                            winIcon.dragging = true
                            winIcon.dragDx = dx
                            strip.dragFrom = winIcon.index
                            strip.dragTo = Math.max(0, Math.min(pins - 1, Math.round(winIcon.index + dx / winIcon.width)))
                        }
                        onReleased: {
                            if (!winIcon.dragging) return
                            dragged = true
                            winIcon.dragging = false
                            var to = strip.dragTo
                            strip.dragFrom = -1
                            strip.dragTo = -1
                            if (to !== winIcon.index) Apps.moveTaskbarPin(winIcon.modelData.entry, to)
                        }
                        onCanceled: { winIcon.dragging = false; strip.dragFrom = -1; strip.dragTo = -1 }
                        onClicked: mouse => {
                            if (dragged) return
                            // a pinned app with no window: start it
                            if (winIcon.modelData.windows.length === 0 && mouse.button !== Qt.RightButton) {
                                if (winIcon.modelData.entry) Apps.launch(winIcon.modelData.entry)
                                return
                            }
                            // Pane's taskbar: middle click starts another window
                            if (mouse.button === Qt.MiddleButton && Apps.taskbarOn && winIcon.modelData.entry) {
                                Apps.launch(winIcon.modelData.entry)
                                return
                            }
                            // the app's window in focus, or its main one
                            var target = winIcon.shown.address
                            var addr = "address:0x" + target
                            var bar = host.bar
                            // several windows, or a right-click: the app's
                            // windows to pick from, a right-click opening the
                            // clicked window's actions (another app's icon
                            // retargets it)
                            var right = mouse.button === Qt.RightButton
                            if (right || (mouse.button === Qt.LeftButton && winIcon.modelData.windows.length > 1)) {
                                bar.appWindowsOpen = right ? target : ""
                                if (host.screenScope.openFlyout === "appwindows"
                                        && bar.appWindowsKey !== winIcon.modelData.key) {
                                    bar.appWindowsKey = winIcon.modelData.key
                                    host.screenScope.flyoutAnchorItem = winIcon
                                    host.screenScope.flyoutAnchorX = winIcon.mapToItem(null, winIcon.width / 2, 0).x
                                    return
                                }
                                bar.appWindowsKey = winIcon.modelData.key
                                host.screenScope.toggleFlyout("appwindows", winIcon)
                            } else if (mouse.button === Qt.MiddleButton) {
                                Hyprland.dispatch("hl.dsp.window.close({window=\"" + addr + "\"})")
                            } else if (Hyprland.activeToplevel && Hyprland.activeToplevel.address === target) {
                                // the window in focus: minimize it
                                Quickshell.execDetached(["hyprctl", "eval", "singularityMinimize(\"" + target + "\")"])
                            } else {
                                // focus and bring to top -- so floating windows stay
                                // accessible even when behind a monocle-maximized window
                                Hyprland.dispatch("hl.dsp.focus({window=\"" + addr + "\"})")
                                Hyprland.dispatch("hl.dsp.window.bring_to_top()")
                            }
                        }
                    }
                }
            }
        }

        // glide: the groove along every icon, and the slider that
        // travels in it to the focused one
        Rectangle {
            visible: strip.style === "glide"
            z: -1
            x: stripRow.x + strip.room
            y: strip.markY
            width: stripRow.width - strip.room * 2
            height: strip.markH
            radius: Theme.pill(height)
            color: Theme.stroke
        }
        Rectangle {
            id: slider
            readonly property Item target: strip.style === "glide" ? strip.focusItem : null
            visible: target !== null
            x: target ? stripRow.x + target.x + (target.notched ? target.segX + target.shownSeg * (target.segW + target.segGap) : target.padX) : 0
            y: strip.markY
            width: target ? (target.notched ? target.segW : target.iconPx) : 0
            z: 2
            height: strip.markH
            radius: Theme.pill(height)
            color: Theme.accent
            Behavior on x {
                enabled: slider.visible
                NumberAnimation { duration: Theme.durSlow; easing.type: Theme.ease }
            }
        }
    }
}
