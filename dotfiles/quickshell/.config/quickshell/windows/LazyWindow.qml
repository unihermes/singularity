// Builds a window on first open; callers use open() on this. One already open
// comes to the front, from wherever it is.
//
//   LazyWindow { id: system; System {} }
//   system.open()

import Quickshell
import Quickshell.Hyprland
import QtQuick

LazyLoader {
    id: root

    property bool used: false
    active: used

    function open(arg) {
        used = true
        var w = item
        // torn down on close, so the next open is at its set size (hooked
        // here, deferred, as Connections can't see the loader's item change)
        if (hooked !== w) {
            hooked = w
            w.visibleChanged.connect(() => {
                if (!w.visible) Qt.callLater(() => { if (root.item === w && !w.visible) root.used = false })
            })
        }
        var wasOpen = w.visible
        // with no page asked for, it stays as it was left
        if (arg || !wasOpen) w.open(arg)
        if (wasOpen) raise(w.title)
    }

    // focusing a hidden window also brings it back (window-hide.lua)
    function raise(title) {
        var win = Hyprland.toplevels.values.find(t => t.title === title && t.wayland && t.wayland.appId === "org.quickshell")
        if (!win) return
        Hyprland.dispatch("hl.dsp.focus({window=\"address:0x" + win.address + "\"})")
        Hyprland.dispatch("hl.dsp.window.bring_to_top()")
    }

    property var hooked: null
}
