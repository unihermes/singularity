// The touchscreen's switch. Off is a state file, touch-off, holding the names of
// the touchscreens turned off, which the Hyprland config reads on load (input.lua,
// and lid-input.lua when the lid opens). Kept across restarts, like the rest of
// the state directory.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string path: Settings.stateDir + "/touch-off"
    // the touchscreens' names, as Hyprland has them (listed while off too)
    property var devices: []
    readonly property bool available: devices.length > 0
    property bool on: true

    function toggle() { set(!on) }

    function set(want) {
        if (!want && !available) return
        // optimistic, so the switch moves on the click; the file's change
        // notification settles it
        on = want
        const names = want ? "" : devices.join(" ")
        AtomicFileWrite.write({
            path: root.path,
            transform: () => names + "\n",
            after: "hyprctl reload config-only >/dev/null",
        })
    }

    FileView {
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.on = text().trim() === ""
        onLoadFailed: root.on = true
    }

    Process {
        id: probe
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.devices = (JSON.parse(text).touch || []).map(d => d.name) } catch (e) {}
            }
        }
    }
    // a touch monitor plugged in or out; its touch part follows its picture
    Connections {
        target: Quickshell
        function onScreensChanged() { settle.restart() }
    }
    Timer { id: settle; interval: 3000; onTriggered: probe.running = true }
}
