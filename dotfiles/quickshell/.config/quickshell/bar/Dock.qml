// The Dock: Glass's frosted pill floating along the bottom, or Ubuntu's
// dock down the side (Settings.dockPosition: left, bottom or right), with
// the pinned apps and whatever else is open. Glass marks a running app with
// a dot under it; Ubuntu with a dot per window (up to four) on the edge
// side, lights the focused app's tile, and ends with Show Apps (the
// full-screen app grid). Ubuntu's Panel mode (Settings.dockPanel) runs the whole edge,
// square to it. Click raises an app's window (minimizes the one in focus), or
// starts it; middle click starts another; dragging a pinned app moves it
// among the pinned ones; right click opens its menu (windows, new window,
// pin, close), on the Dock itself its own. Shown while Settings.dockOn. It
// reserves a strip of its own, or with Settings.dockAutohide slides away
// over the windows, which fill the screen, and returns when the pointer
// reaches its edge.

import "../services"
import "../controls"
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: dock

    required property var screenScope
    screen: dock.screenScope.modelData
    // a display scaled under 1 can't use the blur (looks.lua), so its ground is lifted to match
    BlurName { id: blurName; screen: dock.screen }
    readonly property bool unblurred: blurName.unblurred
    WlrLayershell.namespace: blurName.namespace

    readonly property string side: Settings.dockPosition
    readonly property bool vertical: side !== "bottom"
    readonly property bool ubuntu: Settings.style === "ubuntu"
    readonly property bool panel: Settings.dockPanel

    visible: Settings.dockOn && blurName.mapped
    // hidden or in Panel mode, the window spans the edge, so all of it
    // calls the Dock back
    readonly property bool spans: Settings.dockAutohide || panel
    anchors.bottom: side === "bottom" || (vertical && spans)
    anchors.top: vertical && spans
    anchors.left: side === "left" || (!vertical && spans)
    anchors.right: side === "right" || (!vertical && spans)
    color: "transparent"

    readonly property int iconSize: ubuntu ? Theme.sp(44) : Theme.sp(46)
    readonly property int gap: ubuntu ? Theme.spaceM : Math.round(iconSize * 0.3)
    readonly property int pad: ubuntu ? Theme.panelPad : Theme.spaceL
    readonly property int margin: panel ? 0 : Theme.spaceL
    // room beside the pill for the name label
    readonly property int headroom: vertical ? Theme.sp(220) : Theme.sp(56)
    // how far the pointer's pull reaches (it names the icon pointed at)
    readonly property real reach: iconSize * 1.1
    // the pill across the edge, and along it
    readonly property int thickness: iconSize + pad * 2 + (ubuntu ? 0 : Theme.spaceM)
    readonly property int step: iconSize + gap
    // its own length, and what it takes: Panel mode the whole edge
    readonly property int runLength: pad * 2 + items.length * step - gap + (ubuntu ? step + gap : 0)
    readonly property int length: panel ? (vertical ? dock.height : dock.width) : runLength

    // Out of sight until the pointer has rested on the edge a moment,
    // and for a while after it leaves the edge, the pill and its menu.
    property bool called: false
    readonly property bool pointerIn: edgeHover.hovered || pillHover.hovered
    readonly property bool shown: !Settings.dockAutohide || called || menu.visible
    onPointerInChanged: {
        if (pointerIn) {
            leave.stop()
            menuAway.stop()
            if (!called) arrive.restart()
        } else {
            arrive.stop()
            leave.restart()
            if (menu.visible) menuAway.restart()
        }
    }
    Timer {
        id: arrive
        interval: 90
        onTriggered: if (dock.pointerIn) dock.called = true
    }
    Timer {
        id: leave
        interval: 600
        onTriggered: if (!dock.pointerIn) dock.called = false
    }

    implicitWidth: vertical ? thickness + margin + headroom : runLength
    implicitHeight: vertical ? runLength : thickness + margin + headroom
    exclusiveZone: Settings.dockAutohide ? 0 : thickness + margin + (panel ? 0 : Theme.spaceS)
    // the strip it keeps from the desktop's widgets
    readonly property int reserve: visible ? exclusiveZone : 0
    // the strip the Dock reserves reaches Hyprland, then the windows re-tile
    onExclusiveZoneChanged: refit.soon()
    onSideChanged: refit.soon()
    onVisibleChanged: refit.soon()
    onPanelChanged: refit.soon()
    RefitTimer { id: refit }
    // only the pill takes the pointer
    mask: Region { item: hit; Region { item: edge } }

    // Pinned apps first, then the other open ones; each as { key, name,
    // source, entry, windows, pinned }, windows being Hyprland toplevels.
    readonly property var items: {
        var out = [], byId = {}
        var pins = Apps.pinned
        for (var i = 0; i < pins.length; i++) {
            var e = pins[i]
            byId[e.id] = { key: "p:" + e.id, name: Apps.displayName(e), source: e.icon ? Apps.iconPath(e.icon, true) : "",
                           entry: e, windows: [], pinned: true }
            out.push(byId[e.id])
        }
        var extra = [], byClass = {}
        var tls = Hyprland.toplevels.values
        for (var j = 0; j < tls.length; j++) {
            var tl = tls[j], ipc = tl.lastIpcObject
            if (!ipc || !ipc.class || ipc.class === "singularity.scratch" || Apps.isShellWindow(tl) || Apps.isBackTabToplevel(tl)) continue
            var tags = ipc.tags || []
            if (tags.indexOf("menu") >= 0 || tags.indexOf("menu*") >= 0) continue
            var cls = ipc.class
            var ent = Apps.byClass(cls).entry
            var it = ent && byId[ent.id] ? byId[ent.id] : byClass[cls]
            if (!it) {
                it = byClass[cls] = { key: "c:" + cls, name: Apps.nameForWindow(cls, ipc.title),
                                      source: Apps.iconForClass(cls), entry: ent || null, windows: [], pinned: false }
                extra.push(it)
            }
            it.windows.push(tl)
        }
        return out.concat(extra)
    }

    readonly property int pinnedCount: items.filter(i => i.pinned).length

    // raise the app's window, on whatever workspace it's on; the one in
    // focus minimizes
    function open(item) {
        if (item.windows.length === 0) {
            if (item.entry) Apps.launch(item.entry)
            return
        }
        var at = item.windows.indexOf(Hyprland.activeToplevel)
        if (at !== -1) {
            Quickshell.execDetached(["hyprctl", "eval", "singularityMinimize(\"" + item.windows[at].address + "\")"])
            return
        }
        var win = item.windows[0]
        Hyprland.dispatch("hl.dsp.focus({window=\"address:0x" + win.address + "\"})")
        Hyprland.dispatch("hl.dsp.window.bring_to_top()")
    }

    // The menu: of the app right-clicked, its windows then what to do with
    // it; of the Dock itself, its own settings. Rows are { kind: "header" |
    // "rule" | "row", label, icon, act, win, alert, checked }.
    property var menuApp: null
    property bool confirmKill: false
    readonly property var menuRows: {
        var it = menuApp
        if (!it) {
            var own = [
                { kind: "row", label: "Auto-hide", icon: "󰍜", act: "autohide", checked: Settings.dockAutohide },
            ]
            if (dock.ubuntu) own.push({ kind: "row", label: "Panel mode", icon: "󰕰", act: "panel", checked: dock.panel })
            own.push({ kind: "rule" })
            own.push({ kind: "header", label: "Position on screen" })
            ;[["left", "Left", "󰁍"], ["bottom", "Bottom", "󰁅"], ["right", "Right", "󰁔"]].forEach(p =>
                own.push({ kind: "row", label: p[1], icon: p[2], act: "side", side: p[0], checked: dock.side === p[0] }))
            own.push({ kind: "rule" })
            own.push({ kind: "row", label: "Dock settings", icon: "󰒓", act: "settings" })
            return own
        }
        var n = it.windows.length
        var rows = [{ kind: "header", label: it.name, source: it.source }]
        if (n > 0) {
            it.windows.slice(0, 6).forEach(w => rows.push({ kind: "row", label: w.title || it.name, icon: "󰖯", act: "focus", win: w }))
            if (n > 6) rows.push({ kind: "header", label: "and " + (n - 6) + " more" })
            rows.push({ kind: "rule" })
        }
        if (it.entry) rows.push({ kind: "row", label: n > 0 ? "New window" : "Open", icon: "󰐕", act: "new" })
        if (n > 1) rows.push({ kind: "row", label: "Bring all here", icon: "󰁌", act: "here" })
        if (it.entry) rows.push({ kind: "row", label: Apps.isPinned(it.entry) ? (dock.ubuntu ? "Remove from Favourites" : "Unpin from Dock")
                                 : (dock.ubuntu ? "Add to Favourites" : "Keep in Dock"),
                                 icon: Apps.isPinned(it.entry) ? "󰤱" : "󰐃", act: "pin" })
        if (n > 0) {
            rows.push({ kind: "rule" })
            rows.push({ kind: "row", label: n > 1 ? "Close all" : "Close", icon: "󰅖", act: "close" })
            rows.push({ kind: "row", label: dock.confirmKill ? "Click again to kill" : (n > 1 ? "Kill all" : "Kill"),
                       icon: "󰚌", act: "kill", alert: true })
        }
        return rows
    }
    function openMenu(slot) {
        // closed first, so an open menu reopens at the new icon
        menu.visible = false
        menuApp = slot ? slot.modelData : null
        confirmKill = false
        menu.anchor.item = slot ? slot : pill
        menu.visible = true
    }
    // Show Apps: every app in a full-screen grid (the launcher's Activities
    // layout, whatever the set one is), again to close it
    function showApps() {
        var sc = dock.screenScope
        if (sc.openFlyout === "launcher") { sc.openFlyout = ""; return }
        sc.launcherMode = "apps"
        sc.launcherLayout = "activities"
        sc.openFlyout = "launcher"
    }
    function winCmd(w, verb) { Hyprland.dispatch("hl.dsp.window." + verb + "({window=\"address:0x" + w.address + "\"})") }
    function pick(row) {
        var it = menuApp
        if (row.act === "kill" && !confirmKill) { confirmKill = true; return }
        menu.visible = false
        if (row.act === "focus") {
            Hyprland.dispatch("hl.dsp.focus({window=\"address:0x" + row.win.address + "\"})")
            Hyprland.dispatch("hl.dsp.window.bring_to_top()")
        } else if (row.act === "new") Apps.launch(it.entry)
        else if (row.act === "pin") Apps.togglePin(it.entry)
        else if (row.act === "here") {
            var ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
            if (ws >= 0) it.windows.forEach(w => Hyprland.dispatch("hl.dsp.window.move({window=\"address:0x" + w.address + "\", workspace=" + ws + "})"))
        } else if (row.act === "close") it.windows.slice().forEach(w => dock.winCmd(w, "close"))
        else if (row.act === "kill") it.windows.slice().forEach(w => dock.winCmd(w, "kill"))
        else if (row.act === "autohide") Settings.setStyleOption("autohide", !Settings.dockAutohide)
        else if (row.act === "panel") Settings.setStyleOption("panel", !dock.panel)
        else if (row.act === "side") Settings.set("dockPosition", row.side)
        else if (row.act === "settings") Quickshell.execDetached(["qs", "ipc", "call", "settings", "open", "appearance"])
    }

    PopupWindow {
        id: menu
        // opens away from the screen edge the Dock is on
        anchor.edges: dock.side === "left" ? Edges.Right : dock.side === "right" ? Edges.Left : Edges.Top
        anchor.gravity: anchor.edges
        anchor.margins.top: dock.side === "bottom" ? Theme.spaceL : 0
        anchor.margins.right: dock.side === "left" ? Theme.spaceL : 0
        anchor.margins.left: dock.side === "right" ? Theme.spaceL : 0
        implicitWidth: Theme.sp(250)
        implicitHeight: menuColumn.height + Theme.spaceXl
        color: "transparent"
        onVisibleChanged: if (!visible) { dock.confirmKill = false; leave.restart() }

        // a press anywhere outside the menu closes it
        HyprlandFocusGrab {
            active: menu.visible
            windows: [menu]
            onCleared: menu.visible = false
        }

        // gone a moment after the pointer leaves both it and the Dock
        Timer {
            id: menuAway
            interval: 900
            onTriggered: if (!dock.pointerIn && !menuHover.hovered) menu.visible = false
        }
        HoverHandler {
            id: menuHover
            onHoveredChanged: if (hovered) menuAway.stop(); else menuAway.restart()
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: Theme.alpha(Theme.bar, Math.min(1, Theme.barOpacity + 0.2))
            border.width: 1
            border.color: pill.border.color

            Column {
                id: menuColumn
                x: Theme.spaceM
                y: Theme.spaceM
                width: parent.width - Theme.spaceXl

                Repeater {
                    model: dock.menuRows

                    Item {
                        id: row
                        required property var modelData
                        readonly property bool isRow: modelData.kind === "row"
                        width: menuColumn.width
                        height: modelData.kind === "rule" ? Theme.sp(9) : Theme.sp(modelData.kind === "header" ? 34 : 30)

                        Rectangle {
                            visible: row.modelData.kind === "rule"
                            anchors.verticalCenter: parent.verticalCenter
                            x: Theme.spaceM
                            width: parent.width - Theme.spaceXl
                            height: 1
                            color: Theme.stroke
                        }

                        // the app's name over its icon
                        Row {
                            visible: row.modelData.kind === "header"
                            anchors.verticalCenter: parent.verticalCenter
                            x: Theme.panelPad
                            spacing: Theme.spaceL
                            IconImage {
                                visible: !!row.modelData.source
                                anchors.verticalCenter: parent.verticalCenter
                                width: Theme.sp(20)
                                height: width
                                source: row.modelData.source || ""
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: menuColumn.width - Theme.sp(50)
                                elide: Text.ElideRight
                                text: row.modelData.label || ""
                                color: Theme.subtext
                                font.family: Theme.fontText
                                font.pixelSize: Theme.barLabelSize
                                font.weight: Theme.weightStrong
                            }
                        }

                        Rectangle {
                            visible: row.isRow
                            anchors.fill: parent
                            radius: Theme.radiusSmall
                            color: rowMouse.containsMouse ? (row.modelData.alert ? Theme.alert : Theme.accent) : "transparent"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Theme.panelPad
                                width: Theme.sp(18)
                                text: row.modelData.checked ? "󰄬" : row.modelData.icon || ""
                                color: rowMouse.containsMouse ? Theme.textOnAccent : row.modelData.alert ? Theme.alert : Theme.subtext
                                font.family: Theme.fontIcon
                                font.pixelSize: Theme.iconSize
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Theme.panelPad + Theme.sp(18) + Theme.spaceL
                                width: parent.width - x - Theme.panelPad
                                elide: Text.ElideRight
                                text: row.modelData.label || ""
                                color: rowMouse.containsMouse ? Theme.textOnAccent : row.modelData.alert ? Theme.alert : Theme.text
                                font.family: Theme.fontText
                                font.pixelSize: Theme.barLabelSize
                            }
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dock.pick(row.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // The shown dock takes input over the pill and its margin; a thin strip
    // along the screen's edge, there whether the Dock is shown or not, calls
    // it back and keeps it out while the pointer rests on the edge.
    Item {
        id: hit
        x: !dock.shown ? 0 : dock.side === "left" ? 0 : pill.x
        y: !dock.shown ? 0 : pill.y
        width: !dock.shown ? 0 : dock.side === "left" ? pill.x + pill.width
            : dock.side === "right" ? dock.width - pill.x : pill.width
        height: !dock.shown ? 0 : dock.vertical ? pill.height : dock.height - pill.y
    }
    Item {
        id: edge
        readonly property int t: Theme.spaceS
        x: dock.side === "right" ? dock.width - t : 0
        y: dock.side === "bottom" ? dock.height - t : 0
        width: dock.vertical ? t : dock.width
        height: dock.vertical ? dock.height : t

        HoverHandler { id: edgeHover }
    }

    Rectangle {
        id: pill
        // how far it has slid off the edge
        property real away: dock.shown ? 0 : dock.thickness + dock.margin + Theme.spaceXl
        Behavior on away {
            NumberAnimation { duration: Theme.durMedium; easing.type: Theme.ease }
        }
        width: dock.vertical ? dock.thickness : dock.length
        height: dock.vertical ? dock.length : dock.thickness
        x: dock.side === "left" ? dock.margin - away
            : dock.side === "right" ? dock.width - dock.margin - width + away
            : Math.round((dock.width - width) / 2)
        y: dock.side === "bottom" ? dock.height - dock.margin - height + away
            : Math.round((dock.height - height) / 2)
        radius: dock.panel ? 0 : Theme.radius + Theme.spaceM
        color: dock.unblurred ? Qt.alpha(Theme.unfrostedTone(Theme.barTone), Theme.unfrosted(Theme.barOpacity))
            : Theme.alpha(Theme.barTone, Theme.barOpacity)
        border.width: dock.panel ? 0 : 1
        border.color: Theme.ink(0.12, 0.2)

        Shadow { visible: !dock.panel; radius: pill.radius }

        // the pointer's place along the strip, far off while it's away
        HoverHandler {
            id: pillHover
            onHoveredChanged: if (!hovered) strip.pull = -10000
            onPointChanged: if (hovered) strip.pull = (dock.vertical ? point.position.y : point.position.x) - dock.pad
        }
        // a right click between the icons opens the Dock's own menu, a left one closes it
        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => { if (mouse.button === Qt.RightButton) dock.openMenu(null); else menu.visible = false }
        }

        Grid {
            id: strip
            x: dock.pad
            y: dock.pad
            columns: dock.vertical ? 1 : Math.max(1, dock.items.length)
            rowSpacing: dock.gap
            columnSpacing: dock.gap

            property real pull: -10000
            // a pinned app being dragged, and the place it would land
            property int dragFrom: -1
            property int dragTo: -1

            Repeater {
                model: dock.items
                // the icons are made anew, one being dragged with them
                onModelChanged: { strip.dragFrom = -1; strip.dragTo = -1 }

                Item {
                    id: slot
                    required property var modelData
                    required property int index
                    readonly property bool lead: index > 0 && dock.items[index - 1].pinned && !modelData.pinned
                    readonly property int count: modelData.windows.length
                    readonly property bool running: count > 0
                    readonly property bool focused: running && modelData.windows.indexOf(Hyprland.activeToplevel) !== -1
                    readonly property real centre: (dock.vertical ? y : x) + dock.iconSize / 2
                    property bool dragging: false
                    property real dragD: 0
                    // the others step aside to open the gap
                    readonly property real shift: {
                        var f = strip.dragFrom, t = strip.dragTo, p = dock.step
                        if (f < 0 || index === f) return 0
                        if (f < t && index > f && index <= t) return -p
                        if (f > t && index >= t && index < f) return p
                        return 0
                    }
                    readonly property real pulled: Math.exp(-Math.pow((centre - strip.pull) / dock.reach, 2))
                    width: dock.iconSize
                    height: dock.iconSize

                    // a hairline between the pinned apps and the others
                    Rectangle {
                        visible: slot.lead
                        x: dock.vertical ? Theme.spaceS : -dock.gap / 2 - width / 2
                        y: dock.vertical ? -dock.gap / 2 - height / 2 : Theme.spaceS
                        width: dock.vertical ? parent.width - Theme.spaceL : 1
                        height: dock.vertical ? 1 : parent.height - Theme.spaceL
                        color: Theme.stroke
                    }

                    Item {
                        width: parent.width
                        height: parent.height
                        readonly property real off: slot.dragging ? slot.dragD : slot.shift
                        x: dock.vertical ? 0 : off
                        y: dock.vertical ? off : 0
                        z: slot.dragging ? 10 : 0
                        Behavior on x {
                            enabled: !slot.dragging
                            NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease }
                        }
                        Behavior on y {
                            enabled: !slot.dragging
                            NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease }
                        }

                        // Ubuntu's tile behind the focused app and the one pointed at
                        Rectangle {
                            visible: dock.ubuntu && (slot.focused || slotMouse.containsMouse)
                            anchors.fill: parent
                            anchors.margins: -Theme.sp(3)
                            radius: Theme.radius
                            color: slot.focused ? Theme.alpha(Theme.text, slotMouse.containsMouse ? 0.2 : 0.14)
                                : Theme.alpha(Theme.text, 0.1)
                        }
                        IconImage {
                            anchors.fill: parent
                            anchors.margins: dock.ubuntu ? Theme.sp(3) : 0
                            visible: slot.modelData.source !== ""
                            source: slot.modelData.source
                        }
                        // no icon found: a tile with the app's initial
                        Rectangle {
                            anchors.fill: parent
                            visible: slot.modelData.source === ""
                            radius: Theme.radius
                            color: Theme.surface
                            Text {
                                anchors.centerIn: parent
                                text: slot.modelData.name.charAt(0).toUpperCase()
                                color: Theme.text
                                font.family: Theme.fontText
                                font.pixelSize: dock.iconSize / 2
                            }
                        }
                    }

                    DockTip {
                        side: dock.side
                        visible: slot.pulled > 0.85
                        text: slot.modelData.name
                    }

                    // running: Glass a dot under the icon, Ubuntu one per
                    // window, on the screen edge's side
                    Grid {
                        visible: slot.running
                        readonly property int dot: Theme.sp(dock.ubuntu ? 5 : 4)
                        readonly property int out: dock.ubuntu ? dock.pad - Theme.sp(1) : Theme.sp(3) + dot
                        columns: dock.vertical ? 1 : 4
                        spacing: Theme.sp(3)
                        x: dock.side === "left" ? -out : dock.side === "right" ? slot.width + out - dot
                            : (slot.width - width) / 2
                        y: dock.side === "bottom" ? slot.height + out - dot : (slot.height - height) / 2
                        Repeater {
                            model: dock.ubuntu ? Math.min(4, slot.count) : 1
                            Rectangle {
                                width: parent.dot
                                height: width
                                radius: width / 2
                                color: dock.ubuntu ? Theme.accent : Theme.text
                            }
                        }
                    }

                    MouseArea {
                        id: slotMouse
                        anchors.fill: parent
                        anchors.margins: -dock.gap / 2
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        property real pressAt: 0
                        property bool dragged: false
                        onPressed: mouse => { pressAt = dock.vertical ? mouse.y : mouse.x; dragged = false }
                        onPositionChanged: mouse => {
                            if (!(pressedButtons & Qt.LeftButton) || !slot.modelData.pinned) return
                            var d = (dock.vertical ? mouse.y : mouse.x) - pressAt
                            if (!slot.dragging && Math.abs(d) < Theme.sp(8)) return
                            slot.dragging = true
                            slot.dragD = d
                            strip.dragFrom = slot.index
                            strip.dragTo = Math.max(0, Math.min(dock.pinnedCount - 1,
                                Math.round(slot.index + d / dock.step)))
                        }
                        onReleased: {
                            if (!slot.dragging) return
                            dragged = true
                            slot.dragging = false
                            var to = strip.dragTo
                            strip.dragFrom = -1
                            strip.dragTo = -1
                            if (to !== slot.index) Apps.movePin(slot.modelData.entry, to)
                        }
                        onCanceled: { slot.dragging = false; strip.dragFrom = -1; strip.dragTo = -1 }
                        onClicked: mouse => {
                            if (dragged) return
                            if (mouse.button === Qt.MiddleButton) {
                                if (slot.modelData.entry) Apps.launch(slot.modelData.entry)
                            } else if (mouse.button === Qt.RightButton) dock.openMenu(slot)
                            else { menu.visible = false; dock.open(slot.modelData) }
                        }
                    }
                }
            }
        }

        // Ubuntu's Show Apps, after the apps or, in Panel mode, at the far end
        Item {
            id: showApps
            visible: dock.ubuntu
            readonly property int at: dock.panel ? dock.length - dock.pad - dock.iconSize
                : dock.pad + dock.items.length * dock.step + dock.gap
            x: dock.vertical ? dock.pad : at
            y: dock.vertical ? at : dock.pad
            width: dock.iconSize
            height: dock.iconSize

            // a hairline between it and the apps, unless the Panel's gap parts them
            Rectangle {
                visible: !dock.panel && dock.items.length > 0
                x: dock.vertical ? Theme.spaceS : -dock.gap - width / 2
                y: dock.vertical ? -dock.gap - height / 2 : Theme.spaceS
                width: dock.vertical ? parent.width - Theme.spaceL : 1
                height: dock.vertical ? 1 : parent.height - Theme.spaceL
                color: Theme.stroke
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -Theme.sp(3)
                radius: Theme.radius
                readonly property bool lit: dock.screenScope.openFlyout === "launcher"
                color: Theme.alpha(Theme.text, lit ? 0.18 : appsMouse.containsMouse ? 0.1 : 0)
            }
            Text {
                anchors.centerIn: parent
                text: "󰀻"
                color: Theme.text
                font.family: Theme.fontIcon
                font.pixelSize: Math.round(dock.iconSize * 0.62)
            }
            DockTip {
                side: dock.side
                visible: appsMouse.containsMouse
                text: "Show Apps"
            }
            MouseArea {
                id: appsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { menu.visible = false; dock.showApps() }
            }
        }
    }
}
