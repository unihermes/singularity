// SUPER+W: every workspace and its windows. Click one to jump, a window to
// focus it, drag a window onto another workspace to move it. Specials with
// windows get one too. Theme.overviewLayout picks who draws it:
// OverviewSpread over the whole screen, or OverviewGrid as a panel, its
// backdrop shell.qml's, on every screen.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../services"
import "../controls"

OverlayWindow {
    id: root

    readonly property bool open: scope.openFlyout === "workspaceoverlay"
    readonly property bool spread: Theme.overviewLayout === "spread"

    function requestClose() { scope.openFlyout = "" }

    // the fixed workspaces the binds use, existing or not
    readonly property int workspaceCount: Settings.workspaceCount

    function windowsOf(ws) {
        if (!ws || !ws.toplevels) return []
        return ws.toplevels.values.filter(tl => !Apps.isShellWindow(tl) && !Apps.isBackTabToplevel(tl))
    }

    // the miniatures: every numbered workspace, then the specials with
    // windows. `target`: a number or "special:name"
    readonly property var cards: {
        const wss = Hyprland.workspaces.values
        const out = []
        for (let id = 1; id <= workspaceCount; id++) {
            const ws = wss.find(w => w.id === id) || null
            out.push({ target: id, title: String(id), ws: ws, windows: windowsOf(ws) })
        }
        for (const ws of wss) {
            if (ws.id >= 0) continue
            const wins = windowsOf(ws)
            const name = String(ws.name).replace(/^special:/, "")
            if (wins.length > 0)
                out.push({ target: ws.name, title: name.charAt(0).toUpperCase() + name.slice(1), ws: ws, windows: wins })
        }
        return out
    }

    // a monitor's logical box, which window positions are in; a workspace
    // that isn't on one (empty, or a hidden special) takes the focused one's
    function monitorBox(ws) {
        const m = (ws && ws.monitor) || Hyprland.focusedMonitor
        const o = m && m.lastIpcObject
        if (!o || !o.width) return { x: 0, y: 0, w: 16, h: 9 }
        const turned = (o.transform || 0) % 2 === 1
        const w = (turned ? o.height : o.width) / (o.scale || 1)
        const h = (turned ? o.width : o.height) / (o.scale || 1)
        return { x: o.x, y: o.y, w: w, h: h }
    }

    // where a window sits on monitor box `mon`: a hidden (SUPER+C, SUPER+D)
    // or parked one is below the screen, its place kept in a tag
    // (window-hide.lua). `stack`: which is over which
    function placeOf(tl, mon) {
        const ipc = tl.lastIpcObject || {}
        const tag = (ipc.tags || []).map(t => String(t).match(/^(parked|minimized)_(-?\d+)_(-?\d+)_(\d+)_(\d+)/)).find(m => m)
        const at = tag ? [Number(tag[2]), Number(tag[3])] : ipc.at || [mon.x, mon.y]
        const size = tag ? [Number(tag[4]), Number(tag[5])] : ipc.size || [mon.w, mon.h]
        const hidden = !!tag && tag[1] === "minimized"
        return {
            x: at[0] - mon.x, y: at[1] - mon.y, w: Math.max(1, size[0]), h: Math.max(1, size[1]), hidden: hidden,
            stack: hidden ? 0 : (ipc.floating ? 2000 : 1000) - Math.min(900, ipc.focusHistoryID || 0)
        }
    }

    // the workspace on this screen, as a card's target; a special over it wins
    readonly property var showing: {
        const o = monitor && monitor.lastIpcObject
        const special = o && o.specialWorkspace ? o.specialWorkspace.name : ""
        if (special && cards.some(c => c.target === special)) return special
        return monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    }
    function isFocused(card) {
        return Hyprland.focusedWorkspace !== null
            && Hyprland.focusedWorkspace.id === (card.ws ? card.ws.id : card.target)
    }

    // up a moment longer than `open`, for Spread to glide back
    property bool shown: false
    onOpenChanged: {
        if (open) {
            leave.stop()
            settled.stop()
            picked = null
            // fresh positions each time it opens
            Hyprland.refreshMonitors()
            Hyprland.refreshToplevels()
            shown = true
        } else {
            dragging = null
            dropTarget = null
            if (spread && Theme.durGlide > 0) leave.restart()
            else gone()
        }
    }
    function gone() {
        shown = false
        if (picked) settled.restart()
    }
    Component.onCompleted: if (open) shown = true
    Timer { id: leave; interval: Theme.durGlide; onTriggered: root.gone() }

    // the window being dragged, the pointer with it, and the target of the
    // miniature it's over, so that can light; null for none
    property var dragging: null
    property point dragPoint: Qt.point(0, 0)
    property var dropTarget: null
    function targetAt(p) { return view.item ? view.item.targetAt(p) : null }

    function jump(target) {
        if (typeof target === "number") Hyprland.dispatch("hl.dsp.focus({workspace=" + target + "})")
        else Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"" + String(target).replace(/^special:/, "") + "\")")
    }
    // The window clicked, focused and raised. Hyprland hands focus back to
    // the window before as the overlay lets go of the keyboard and again as
    // it goes, so it's asked for after each.
    property var picked: null
    function focusWindow(tl) {
        picked = tl
        requestClose()
        Qt.callLater(raisePicked)
    }
    function raisePicked() {
        if (!picked) return
        const addr = "address:0x" + picked.address
        Hyprland.dispatch("hl.dsp.focus({window=\"" + addr + "\"})")
        Hyprland.dispatch("hl.dsp.window.alter_zorder({mode=\"top\", window=\"" + addr + "\"})")
    }
    Timer { id: settled; interval: 60; onTriggered: { root.raisePicked(); root.picked = null } }
    // the dragged window, not whatever happens to be focused
    function moveWindow(tl, target) {
        const number = typeof target === "number"
        Hyprland.dispatch("hl.dsp.window.move({window=\"address:0x" + tl.address + "\", workspace="
            + (number ? target : "\"" + target + "\"") + (number && !spread ? "" : ", follow=false") + "})")
        Hyprland.refreshToplevels()
    }

    visible: shown
    // Exclusive, not OnDemand: Escape has to work without clicking into the
    // overlay first, and it is transient, so focus returns when it closes.
    focusMode: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    layerNamespace: "singularity-overlay"

    // close on a click that misses every cell
    Backdrop {
        onDismissed: root.requestClose()
    }

    // a press on the other monitor too
    DismissGrab { panel: root }

    // Keys only attach to Items, so they live on a focused Item
    FocusScope {
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: root.requestClose()
        // Number keys pick a workspace, matching SUPER+<n>.
        Keys.onPressed: event => {
            const id = event.key - Qt.Key_0
            if (id < 1 || id > 9 || id > root.workspaceCount || !view.item) return
            view.item.pick(id)
            event.accepted = true
        }
    }

    Loader {
        id: view
        anchors.fill: parent
        active: root.shown
        sourceComponent: root.spread ? spreadView : gridView
    }
    Component { id: spreadView; OverviewSpread { overview: root } }
    Component { id: gridView; Item {
        function targetAt(p) { return panel.targetAt(p) }
        function pick(target) { panel.pick(target) }
        OverviewGrid { id: panel; overview: root }
    } }
}
