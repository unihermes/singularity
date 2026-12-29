// Night Light (hyprsunset): on or off, the warmth in force, and the schedule.
// Session-only: `on` is never saved. shell.qml reads it at startup, so the
// schedule runs before anything shows it.

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "TimeWindow.js" as TimeWindow

Singleton {
    id: root

    // while hyprsunset runs (stopping it restores normal gamma)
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
    onOnChanged: { since = on ? Date.now() : 0; updateKelvin() }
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
        ? [Weather.sunsetMin >= 0 ? Weather.sunsetMin : 1140, Weather.sunriseMin >= 0 ? Weather.sunriseMin : 420]
        : [Settings.nightLightFrom, Settings.nightLightTo]
    // whether it was within them at the last check; undefined makes the next one act
    property var scheduled: undefined

    function checkSchedule() {
        if (Settings.nightLightSchedule === "off") { scheduled = undefined; return }
        const want = TimeWindow.contains(hours[0], hours[1], new Date())
        if (want === scheduled) return
        scheduled = want
        on = want
    }
    // a schedule just picked or retimed applies straight away
    function reschedule() { scheduled = undefined; checkSchedule() }
    onHoursChanged: checkSchedule()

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

    // also kills a hyprsunset left behind by an earlier shell
    Process {
        running: true
        command: ["sh", "-c", "pkill -x hyprsunset; command -v hyprsunset"]
        onExited: code => root.available = (code === 0)
    }

    Process {
        id: proc
        command: ["hyprsunset", "-t", String(root.kelvin)]
        running: root.on && root.available
        // exited on its own (crash, refused gamma): the toggle follows
        onExited: if (root.on) root.on = false
    }
}
