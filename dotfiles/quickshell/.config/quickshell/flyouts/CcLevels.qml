// The volume and this screen's brightness for the Control Centre: its DDC
// monitor, else the backlight. The monitor is read a moment after the panel
// opens and again on the Display page.
import Quickshell
import QtQuick
import "../services"

Scope {
    id: root
    required property var cc
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0
    readonly property bool dimmable: ddc || Brightness.available
    readonly property real brightness: ddc ? DdcBrightness.level(output) : Brightness.level
    function setBrightness(v) { ddc ? DdcBrightness.set(output, v) : Brightness.set(v) }

    readonly property string volumeIcon: Audio.muted ? "󰖁" : "󰕾"

    readonly property bool display: cc.page === "display"
    onDisplayChanged: if (display && cc.open) read.restart()
    Timer {
        id: read
        interval: Theme.durMedium + 100
        running: root.cc.open
        onTriggered: if (DdcBrightness.has(root.output)) DdcBrightness.refresh()
    }
}
