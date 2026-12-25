// The workspace overview as Spread: over the blurred wallpaper, one
// workspace's windows glide from where they sit to side by side (Spread.js),
// under a row of every workspace. A click on a window goes to it, one on a
// workspace spreads that one's, and a drag onto a workspace moves the
// window. Gliding back is the way out: WorkspaceOverlay keeps this up for it.

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../services"
import "../services/Spread.js" as Spread

Item {
    id: root
    // WorkspaceOverlay
    required property var overview

    // the workspace spread: the one picked in the row, else the one showing
    property var chosen: null
    readonly property var current: chosen !== null ? chosen : overview.showing
    readonly property var card: overview.cards.find(c => c.target === current) || overview.cards[0]
    readonly property var mon: overview.monitorBox(card.ws)

    // held back until the pictures are in, so the windows never blink out
    property bool ready: false
    property int waiting: 0
    function settle() {
        if (!ready && waiting <= 0 && wall.status !== Image.Loading) ready = true
    }
    Component.onCompleted: Qt.callLater(settle)
    Timer { running: true; interval: 250; onTriggered: root.ready = true }

    // 0: every window where it sits; 1: spread
    property real progress: ready && overview.open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.durGlide; easing.type: Theme.ease } }
    readonly property bool spreadOut: progress === 1

    // the miniature under a point of the window, as its target
    function targetAt(p) {
        const at = row.mapFromItem(null, p.x, p.y)
        const c = row.childAt(at.x, at.y)
        return c && c.target !== undefined ? c.target : null
    }
    function pick(target) {
        if (target === current) { overview.requestClose(); return }
        // a special stays over the workspace it was opened on until toggled
        if (typeof current === "string") overview.jump(current)
        overview.jump(target)
        chosen = target
    }

    property var hovered: null
    readonly property real gap: Theme.fs(44)
    readonly property var spots: {
        const boxes = card.windows.map(tl => overview.placeOf(tl, mon))
        const top = strip.height + gap
        const at = Spread.layout(boxes, { x: gap * 1.5, y: top, w: width - gap * 3, h: height - top - gap * 1.5 }, gap, 0.82)
        const out = {}
        card.windows.forEach((tl, i) => out[tl.address] = at[i])
        return out
    }

    opacity: ready ? 1 : 0

    Rectangle { anchors.fill: parent; color: Theme.base }

    // small, since blurring loses the detail anyway
    Item {
        width: parent.width / 4
        height: parent.height / 4
        scale: 4
        transformOrigin: Item.TopLeft
        layer.enabled: true
        layer.smooth: true

        Image {
            id: wall
            anchors.fill: parent
            visible: false
            source: Wallpaper.current !== "" ? "file://" + Wallpaper.current : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 640
            onStatusChanged: root.settle()
        }
        MultiEffect {
            anchors.fill: parent
            source: wall
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 40
        }
        Rectangle { anchors.fill: parent; color: Theme.base; opacity: 0.4 }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.overview.requestClose()
    }

    Text {
        anchors.centerIn: parent
        visible: root.card.windows.length === 0
        opacity: root.progress
        text: "No windows on this workspace"
        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontTitle
    }

    // --- the row of workspaces ---------------------------------------------

    Rectangle {
        id: strip
        width: parent.width
        height: row.height + Theme.panelPad * 4
        color: Qt.alpha(Theme.base, 0.55)
        opacity: root.progress

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.panelPad * 2
            spacing: Theme.spaceXxl + Theme.spaceL

            Repeater {
                model: ScriptModel { values: root.overview.cards.map(c => c.target) }

                Column {
                    id: cell
                    required property var modelData
                    readonly property var target: modelData
                    readonly property var card: root.overview.cards.find(c => c.target === target)
                        || { target: target, title: "", ws: null, windows: [] }
                    readonly property bool isCurrent: target === root.current
                    spacing: Theme.spaceM

                    OverviewThumb {
                        id: thumb
                        width: Math.round(Math.min(root.width * 0.108,
                            root.width * 0.94 / root.overview.cards.length - row.spacing))
                        overview: root.overview
                        card: cell.card
                        current: cell.isCurrent
                        previews: true
                        onPicked: root.pick(cell.target)
                    }
                    Text {
                        width: thumb.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: cell.card.title
                        color: cell.isCurrent ? Theme.textStrong : Theme.text
                        font.family: Theme.textFont(QsWindow.window)
                        font.weight: cell.isCurrent ? Theme.strongWeight(QsWindow.window) : Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontSmall
                    }
                }
            }
        }
    }

    // --- the windows -------------------------------------------------------

    Repeater {
        model: ScriptModel { values: root.card.windows }

        Item {
            id: win
            required property var modelData
            readonly property var place: root.overview.placeOf(modelData, root.mon)
            readonly property var spot: root.spots[modelData.address] || { x: place.x, y: place.y, k: 1 }
            readonly property bool dragged: root.overview.dragging === modelData
            // carried, it shrinks to show the miniature it's over
            readonly property real carryK: Math.min(spot.k, Theme.fs(130) / place.w, Theme.fs(80) / place.h)

            // the spot, gliding when the others make room
            property real spotX: spot.x
            property real spotY: spot.y
            property real spotK: spot.k
            Behavior on spotX { enabled: root.spreadOut; NumberAnimation { duration: Theme.durGlide; easing.type: Theme.ease } }
            Behavior on spotY { enabled: root.spreadOut; NumberAnimation { duration: Theme.durGlide; easing.type: Theme.ease } }
            Behavior on spotK { enabled: root.spreadOut; NumberAnimation { duration: Theme.durGlide; easing.type: Theme.ease } }

            readonly property real k: dragged ? carryK : 1 + (spotK - 1) * root.progress
            width: place.w * k
            height: place.h * k
            x: dragged ? root.overview.dragPoint.x - width / 2 : place.x + (spotX - place.x) * root.progress
            y: dragged ? root.overview.dragPoint.y - height / 2 : place.y + (spotY - place.y) * root.progress
            z: dragged || root.overview.picked === modelData ? 10000 : place.stack
            // a hidden window isn't on screen to glide from
            opacity: dragged ? 0.85 : place.hidden ? root.progress : 1

            ClippingRectangle {
                anchors.fill: parent
                radius: Theme.radiusInner
                color: Theme.surface

                OverviewIcon {
                    anchors.centerIn: parent
                    visible: !shot.hasContent
                    toplevel: win.modelData
                }
                ScreencopyView {
                    id: shot
                    anchors.fill: parent
                    captureSource: win.modelData.wayland || null
                    live: false
                    constraintSize: Qt.size(width, height)

                    property bool counted: false
                    function arrived() {
                        if (!counted) return
                        counted = false
                        root.waiting--
                        root.settle()
                    }
                    Component.onCompleted: if (captureSource && !hasContent && !root.ready) {
                        counted = true
                        root.waiting++
                    }
                    onHasContentChanged: if (hasContent) arrived()
                    onStopped: arrived()
                    Component.onDestruction: arrived()
                }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -border.width
                radius: Theme.radiusInner + border.width
                color: "transparent"
                opacity: root.progress
                border.width: drag.containsMouse || win.dragged ? 3 : Theme.borderWidth
                border.color: drag.containsMouse || win.dragged ? Theme.accent : Theme.stroke
            }

            OverviewDrag {
                id: drag
                enabled: root.spreadOut
                overview: root.overview
                toplevel: win.modelData
                home: root.current
                onContainsMouseChanged: {
                    if (containsMouse) root.hovered = win
                    else if (root.hovered === win) root.hovered = null
                }
            }
            Component.onDestruction: if (root.hovered === win) root.hovered = null
        }
    }

    // the name of the window under the pointer, below it
    Rectangle {
        readonly property var of: root.hovered
        visible: of !== null && !of.dragged && root.spreadOut
        z: 10001
        x: of ? Math.max(Theme.spaceL, Math.min(root.width - width - Theme.spaceL, of.x + (of.width - width) / 2)) : 0
        y: of ? of.y + of.height + Theme.spaceL : 0
        width: label.width + Theme.spaceXl * 2
        height: label.height + Theme.spaceM * 2
        radius: Theme.radiusInner
        color: Theme.panel
        border.width: Theme.borderWidth
        border.color: Theme.stroke

        Row {
            id: label
            anchors.centerIn: parent
            spacing: Theme.spaceL
            OverviewIcon {
                anchors.verticalCenter: parent.verticalCenter
                toplevel: root.hovered ? root.hovered.modelData : null
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Theme.fs(420))
                elide: Text.ElideRight
                text: root.hovered ? root.hovered.modelData.title || "" : ""
                color: Theme.textStrong
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }
        }
    }
}
