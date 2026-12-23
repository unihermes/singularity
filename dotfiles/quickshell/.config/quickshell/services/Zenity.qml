// Whether zenity, which draws the file and folder dialogs, is installed.

pragma Singleton

import Quickshell

Singleton {
    readonly property bool found: probe.found

    CommandProbe { id: probe; name: "zenity" }
}
