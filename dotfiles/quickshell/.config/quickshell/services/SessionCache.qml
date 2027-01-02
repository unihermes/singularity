// A DiskCache for state that lasts the login: a reload or restart of the shell
// takes it up, a new login starts afresh.

import Quickshell

DiskCache {
    blockLoading: true

    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""

    function keep(data) { save(Object.assign({ session: session }, data)) }
    // what this login kept, {} when nothing
    function recall() {
        try {
            var d = JSON.parse(text())
            if (d.session === session) return d
        } catch (e) {}
        return {}
    }
}
