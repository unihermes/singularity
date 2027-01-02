// The keyboard in a flyout or window: arrows go to the nearest control that
// way, Tab and Shift+Tab through all of them, Enter or Space press the one
// that's ringed. The ring shows from the first key until the pointer moves.
//
// Nothing registers: what's walked is every hand-cursor MouseArea on show. A
// control that takes values instead (Slider) has keyStep(delta), for
// Left and Right; a text field (FlyoutInput) has forceFocus(). An item with
// a `keyHere` property is told when the ring is on it or in it, so what it
// shows on hover shows then too; one with `keySkip` (a picture of the shell)
// is left out.

import QtQuick
import Quickshell
import "../services"
import "../services/KeyMoves.js" as KeyMoves

Item {
    id: root

    // what's walked
    required property Item scope
    // where the first key starts, if not at the top of `scope`
    property Item home: null
    // has the keys while no field does; Escape in a field comes back to it
    property Item sink: null
    // off while the surface is shut
    property bool live: true

    property Item current: null
    // where the ring was last, to go on from if its control went away
    property var last: null

    anchors.fill: parent
    z: 9500
    // beside the dropdowns' lists, which fill the window's root item
    // (SettingsDropdown), so the ring draws over them; from the first key,
    // since there's no window yet while it's built. A panel's window can be
    // made again (a style change) and take that item with it: back to `base`,
    // then up into the new one.
    property Item base: null
    Component.onCompleted: base = parent
    function rise() {
        if (!parent) parent = base
        var host = root.Window ? root.Window.contentItem : null
        if (host && parent !== host) parent = host
    }

    onLiveChanged: if (!live) drop()

    // --- what there is to walk -----------------------------------------------

    function isStep(item) { return typeof item.keyStep === "function" && item.keySteps !== false }
    function isField(item) { return typeof item.forceFocus === "function" }
    function isButton(item) {
        return item.containsMouse !== undefined && item.cursorShape === Qt.PointingHandCursor
    }

    // an open dropdown's list takes over from what's under it
    function dropdown() {
        if (!parent) return null
        for (var i = 0; i < parent.children.length; i++) {
            var c = parent.children[i]
            if (c.isDropdownMenu === true && c.visible) return c
        }
        return null
    }

    function collect(item, out) {
        for (var i = 0; i < item.children.length; i++) {
            var c = item.children[i]
            if (c === root || !c.visible || c.enabled === false || c.opacity === 0 || c.keySkip === true) continue
            if (c.width > 0 && c.height > 0 && (isStep(c) || isField(c) || isButton(c))) out.push(c)
            if (!isStep(c)) collect(c, out)
        }
        return out
    }
    function stops(within) { return collect(within || dropdown() || scope, []) }

    // an item drawn past its own bounds names what the ring goes round (keyBox)
    function rectOf(item) {
        var box = item.keyBox || item
        var r = box.mapToItem(root, 0, 0, box.width, box.height)
        return { x: r.x, y: r.y, w: r.width, h: r.height }
    }

    function inside(item, box) {
        for (var p = item; p; p = p.parent) if (p === box) return true
        return false
    }

    // --- moving --------------------------------------------------------------

    function setHere(item, on) {
        for (var p = item; p && p !== scope; p = p.parent)
            if (p.keyHere !== undefined) p.keyHere = on
    }

    function go(item) {
        if (current) setHere(current, false)
        current = item
        if (!item) return
        setHere(item, true)
        show(item)
        follow()
    }
    function drop() { go(null); last = null }

    // scrolls every list it's in until it's on show
    function show(item) {
        for (var p = item.parent; p && p !== parent; p = p.parent) {
            if (p.contentY === undefined || p.flickableDirection === undefined) continue
            var y = item.mapToItem(p.contentItem, 0, 0).y, room = Theme.rowHeight
            var top = p.originY || 0, max = Math.max(top, top + p.contentHeight - p.height)
            if (y - room < p.contentY) p.contentY = Math.max(top, y - room)
            else if (y + item.height + room > p.contentY + p.height)
                p.contentY = Math.min(max, y + item.height + room - p.height)
        }
    }

    function first(backwards) {
        var list = stops(dropdown() || home)
        if (list.length === 0) list = stops()
        // the choice a dropdown opens on
        var menu = dropdown()
        if (menu) return list.find(i => i.parent && i.parent.isCurrent === true) || list[0] || null
        return list[backwards ? list.length - 1 : 0] || null
    }

    function move(dir) {
        var list = stops()
        var from = list.indexOf(current) >= 0 ? rectOf(current) : null
        if (!from) {
            var near = last && !dropdown() ? KeyMoves.nearest(list.map(rectOf), last) : -1
            go(near >= 0 ? list[near] : first(dir === "up"))
            return
        }
        // up and down stay in the page, or in the list beside it
        if (home && (dir === "up" || dir === "down")) {
            var side = inside(current, home)
            list = list.filter(i => inside(i, home) === side)
        }
        var i = KeyMoves.pick(list.map(rectOf), from, dir)
        if (i >= 0) go(list[i])
    }

    function tab(delta) {
        var list = stops(), i = list.indexOf(current)
        if (list.length === 0) return
        go(i < 0 ? first(delta < 0) : list[(i + delta + list.length) % list.length])
    }

    function press() {
        var item = current, menu = dropdown()
        if (menu) opener = menu.owner
        if (isField(item)) enter(item)
        // the same signal a click sends, so confirm-twice still asks
        else if (isButton(item)) item.clicked(null)
        settle.restart()
    }

    property var field: null
    function enter(item) {
        item.forceFocus()
        if (field === item || !item.escapePressed) return
        field = item
        item.escapePressed.connect(leave)
    }
    function leave() {
        if (field) field.escapePressed.disconnect(leave)
        field = null
        if (sink) sink.forceActiveFocus()
    }

    // the dropdown whose list just shut, which the ring goes back to
    property var opener: null

    // true if it took the key
    function handle(event) {
        rise()
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return false
        var side = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1 : 0
        if (side !== 0) {
            if (current && isStep(current)) current.keyStep(side)
            else move(side > 0 ? "right" : "left")
        } else if (event.key === Qt.Key_Down) move("down")
        else if (event.key === Qt.Key_Up) move("up")
        else if (event.key === Qt.Key_Backtab) tab(-1)
        else if (event.key === Qt.Key_Tab) tab(event.modifiers & Qt.ShiftModifier ? -1 : 1)
        else if (current && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) press()
        else if (event.key === Qt.Key_Escape && dropdown()) {
            opener = dropdown().owner
            go(null)
            dropdown().dismissed()
            settle.restart()
        }
        else return false
        return true
    }

    // --- the ring ------------------------------------------------------------

    // on the control as it moves, scrolls or grows; gone with it
    function follow() {
        if (!current) return
        if (!current.visible || current.width <= 0) { setHere(current, false); current = null; return }
        var r = rectOf(current)
        last = r
        ring.x = r.x - 2; ring.y = r.y - 2; ring.width = r.w + 4; ring.height = r.h + 4
        var on = true
        for (var p = current.parent; p && p !== parent; p = p.parent) {
            if (!p.clip) continue
            var c = rectOf(p), mid = r.y + r.h / 2
            if (mid < c.y || mid > c.y + c.h) on = false
        }
        ring.on = on
    }
    Timer {
        interval: 50
        repeat: true
        running: root.live && root.current !== null
        onTriggered: root.follow()
    }

    // a press can swap the control for another (a page, a longer list): the
    // ring goes on from the nearest one
    Timer {
        id: settle
        interval: 120
        onTriggered: {
            var list = root.stops(), from = root.opener
            root.opener = null
            var box = from && !root.dropdown() ? list.find(i => root.inside(i, from)) : null
            if (box) { root.go(box); return }
            if (list.length === 0 || (root.current && list.indexOf(root.current) >= 0)) return
            var i = root.last && !root.dropdown() ? KeyMoves.nearest(list.map(root.rectOf), root.last) : -1
            root.go(i >= 0 ? list[i] : root.first(false))
        }
    }

    Rectangle {
        id: ring
        property bool on: false
        visible: root.live && root.current !== null && on
        color: "transparent"
        radius: Theme.radiusInner
        border.width: 2
        border.color: Theme.hasAccent ? Qt.lighter(Theme.accent, 1.4) : Theme.bright
    }

    // on the item round the controls: on this one, which lies over them, it
    // would keep the pointer's hover from every control below
    HoverHandler {
        parent: root.parent
        property point at: Qt.point(-1, -1)
        onPointChanged: {
            var p = point.position
            if (Math.abs(p.x - at.x) + Math.abs(p.y - at.y) < 3) return
            at = Qt.point(p.x, p.y)
            if (root.current) root.drop()
        }
    }
}
