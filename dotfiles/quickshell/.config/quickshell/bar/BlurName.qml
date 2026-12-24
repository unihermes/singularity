// The layer namespace of a surface that stays up (Bar, Dock): "quickshell",
// or "unblurred-quickshell" on a display scaled under 1, which can't use the
// blur (looks.lua).
//
// A surface keeps the namespace it was made with. So it's `mapped` only once
// Hyprland has said the scale (0 until then), and made again when the scale
// crosses 1.

import Quickshell.Hyprland
import QtQuick

QtObject {
    id: root

    required property var screen
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool known: !monitor || monitor.scale > 0
    readonly property bool unblurred: !!monitor && monitor.scale > 0 && monitor.scale < 1
    readonly property string namespace: unblurred ? "unblurred-quickshell" : "quickshell"
    readonly property bool mapped: known && !remap.running

    // Hyprland sends no event for a new scale, but it resizes the screen
    readonly property real screenWidth: screen ? screen.width : 0
    onScreenWidthChanged: Hyprland.refreshMonitors()

    onUnblurredChanged: remap.restart()
    readonly property Timer remap: Timer { interval: 50 }
}
