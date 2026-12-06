// Asks Hyprland to refit the windows (singularityRefitWindows) once a bar
// or the Dock has changed the edge it reserves: soon(), then again a moment
// later, in case the new reservation reached Hyprland late.

import Quickshell
import QtQuick

Timer {
    id: root
    property int left: 0
    function soon() {
        left = 2
        interval = 250
        restart()
    }
    onTriggered: {
        Quickshell.execDetached(["hyprctl", "eval", "singularityRefitWindows()"])
        if (--left > 0) {
            interval = 600
            restart()
        }
    }
}
