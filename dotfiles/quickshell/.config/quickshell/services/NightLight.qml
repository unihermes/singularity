// Night Light (hyprsunset): on or off, the warmth in force, and the schedule.
// hyprsunset runs apart from the shell, so a reload or restart leaves the screen
// as it is and takes the light up where it was; a new login starts afresh.
// shell.qml reads `on` at startup, so the schedule runs before anything shows it.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "TimeWindow.js" as TimeWindow

Singleton {
    id: root

    // whether hyprsunset should run (stopping it restores normal gamma)
    property bool on: false
    // false until the probe below finds the binary
    property bool available: false

    // the temperature in force: eases from a slight tint (startK) down to
    // Settings.nightLightKelvin over Settings.nightLightRamp minutes after it
    // turns on, in steps of 50 K so each retune is a visible change
    readonly property int startK: 5500
    property double since: 0
    property int kelvin: startK
    function updateKelvin() {
        const target = Settings.nightLightKelvin
        const ramp = Settings.nightLightRamp * 60000
        const frac = !on || ramp <= 0 ? 1 : Math.min(1, (Date.now() - since) / ramp)
        const start = Math.max(target, startK)
        kelvin = Math.round((start + (target - start) * frac) / 50) * 50
    }
    onOnChanged: {
        if (!restored) return
        since = on ? Date.now() : 0
        updateKelvin()
        if (!on) stop.running = true
        Qt.callLater(save)
    }
    // one cheap check a minute, only while the light is on and still deepening
    Timer {
        interval: 60000
        repeat: true
        running: root.on && Settings.nightLightRamp > 0
            && root.kelvin > Settings.nightLightKelvin
        onTriggered: root.updateKelvin()
    }
    // retuned in place: a restart would flash the screen cold
    onKelvinChanged: if (proc.running)
        Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(kelvin)])

    // The schedule, as minutes of the day [from, to]. Acts only when the window
    // opens or closes, so a hand toggle holds until the next edge; rechecked on
    // waking.
    readonly property var hours: Settings.nightLightSchedule === "sun"
        ? [Weather.sunsetMin >= 0 ? Weather.sunsetMin : lastSun[0], Weather.sunriseMin >= 0 ? Weather.sunriseMin : lastSun[1]]
        : [Settings.nightLightFrom, Settings.nightLightTo]
    // sunset and sunrise until the weather is in: the last ones known
    property var lastSun: [1140, 420]
    // whether it was within them at the last check; undefined makes the next one act
    property var scheduled: undefined

    function checkSchedule() {
        if (!restored) return
        if (Settings.nightLightSchedule === "off") { scheduled = undefined; return }
        const want = TimeWindow.contains(hours[0], hours[1], new Date())
        if (want === scheduled) return
        scheduled = want
        on = want
        Qt.callLater(save)
    }
    // a schedule just picked or retimed applies straight away
    function reschedule() { scheduled = undefined; checkSchedule() }
    onHoursChanged: { checkSchedule(); Qt.callLater(save) }

    Connections {
        target: Settings
        function onNightLightKelvinChanged() { root.updateKelvin() }
        function onNightLightRampChanged() { root.updateKelvin() }
        function onNightLightScheduleChanged() { root.reschedule() }
        function onNightLightFromChanged() { root.reschedule() }
        function onNightLightToChanged() { root.reschedule() }
    }
    Connections {
        target: Session
        function onResumed() { root.checkSchedule() }
    }
    Timer {
        interval: 20000
        repeat: true
        running: Settings.nightLightSchedule !== "off"
        triggeredOnStart: true
        onTriggered: root.checkSchedule()
    }

    // --- across reloads --------------------------------------------------------
    // The state of this login (`session`), and the sun's hours from any.

    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    // nothing acts or saves before the saved state is in
    property bool restored: false

    DiskCache {
        id: cache
        name: "night-light"
        blockLoading: true
    }
    function save() {
        if (!restored) return
        const sun = Weather.sunsetMin >= 0 && Weather.sunriseMin >= 0
            ? [Weather.sunsetMin, Weather.sunriseMin] : lastSun
        cache.save({ session: session, on: on, since: since, scheduled: scheduled, sun: sun })
    }
    Component.onCompleted: {
        let d = {}
        try { d = JSON.parse(cache.text()) || {} } catch (e) {}
        if (Array.isArray(d.sun) && d.sun.length === 2) lastSun = d.sun
        if (d.session === session) {
            scheduled = d.scheduled
            since = Number(d.since) || 0
            on = d.on === true
        }
        updateKelvin()
        // one left behind by another login
        if (!on) stop.running = true
        restored = true
        checkSchedule()
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset"]
        onExited: code => root.available = (code === 0)
    }

    // Takes up the hyprsunset already running, else starts one in a session of
    // its own, then waits on it: ending this process leaves the light on.
    Process {
        id: proc
        command: ["sh", "-c", `
            if pid=$(pgrep -xo -u "$(id -u)" hyprsunset); then
                hyprctl hyprsunset temperature "$1"
            else
                setsid hyprsunset -t "$1" >/dev/null 2>&1 &
                pid=$!
            fi
            exec waitpid "$pid"`, "sh", String(root.kelvin)]
        running: root.on && root.available && !stop.running
        // hyprsunset exited on its own (crash, refused gamma): the toggle follows
        onExited: if (root.on) root.on = false
    }

    // ends once it's gone, so a quick toggle back on doesn't take up a dying one
    Process {
        id: stop
        command: ["sh", "-c", `
            pkill -x hyprsunset || exit 0
            for i in $(seq 40); do pgrep -x -u "$(id -u)" hyprsunset >/dev/null || exit 0; sleep 0.05; done`]
    }
}
