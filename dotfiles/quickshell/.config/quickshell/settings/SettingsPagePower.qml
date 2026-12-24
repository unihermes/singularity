// One POWER section (the battery card and its charge, the power profile,
// remembered by PPD, and charging), then the idle ladder: a timeline whose
// dots drag to set each step's time, and a row per step with its time or
// Never; suspend on battery and plugged in share one row. Charging is the BIOS's charge mode and Custom stop/resume,
// read from sysfs and written by singularity-charge via pkexec once a drag
// or stepper settles (each is a firmware write). The ladder is
// hypridle.conf's listener blocks, edited in place: the `timeout = N`
// number, or a step turned off commented out with `#~ `; the rest of the
// file is untouched, and hypridle restarts once per burst. Then the LID
// (LidConfig.qml), on machines with one.

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import "../services"
import "../services/Format.js" as Format
import "../flyouts"

SettingsPage {
    id: page

    sectioned: true

    title: Platform.has("battery") ? "Battery & Idle" : "Power & Idle"
    description: Session.hasLid ? "Power profile, charging, idle steps and the lid."
        : "Power profile, charging and idle steps."


    readonly property string idlePath: Quickshell.env("HOME") + "/.config/hypr/hypridle.conf"

    readonly property var glyphs: ({
        "power-saver": String.fromCodePoint(0xF032A),
        "balanced": String.fromCodePoint(0xF05D1),
        "performance": String.fromCodePoint(0xF0463),
        charging: String.fromCodePoint(0xF0084),
        plug: String.fromCodePoint(0xF06A5),
        battery: String.fromCodePoint(0xF0079),
        "Dim the screen": String.fromCodePoint(0xF00DF),
        "Lock": String.fromCodePoint(0xF033E),
        "Turn screens off": String.fromCodePoint(0xF0D90),
        "Suspend on battery": String.fromCodePoint(0xF0079),
        "Suspend": String.fromCodePoint(0xF04B2),
        "Hibernate": String.fromCodePoint(0xF0904),
    })
    function batteryGlyph(pct) {
        return String.fromCodePoint(pct >= 90 ? 0xF0079 : pct >= 70 ? 0xF0080
            : pct >= 50 ? 0xF007E : pct >= 30 ? 0xF007C : 0xF007A)
    }

    // --- power profile -------------------------------------------------------

    readonly property var profileHints: ({
        "power-saver": "Slower and cooler, battery lasts longer",
        "balanced": "Speeds up only when it's needed",
        "performance": "Full speed, more heat and fan",
    })

    // true between this page's own set() and its result, so a change made
    // from the battery flyout meanwhile doesn't report here
    property bool profilePending: false

    Connections {
        target: PpdProfile
        function onSetFinished(ok, error) {
            if (!page.profilePending) return
            page.profilePending = false
            if (!ok) page.say("power-profiles-daemon refused: " + error, true)
            else page.say("Power profile: " + PpdProfile.profile, false)
        }
    }

    // --- charging ------------------------------------------------------------

    readonly property string chargeHelper: "/usr/local/lib/singularity/singularity-charge"
    // the kernel's charge_types name, "" until read or on a battery without one
    property string chargeMode: ""
    property int chargeStart: 0
    property int chargeStop: 0
    property bool chargeHelperFound: false
    property bool chargeBusy: false

    // Express is the kernel's Fast. Trickle is the BIOS's "Primarily AC
    // use": it can be set there, but has no segment here, so it lights none.
    readonly property var chargeModes: [
        { value: "Standard", text: "Standard" },
        { value: "Adaptive", text: "Adaptive" },
        { value: "Fast", text: "Express" },
        { value: "Custom", text: "Custom" },
    ]
    readonly property var chargeHints: ({
        "Standard": "Charges to full at a normal rate",
        "Adaptive": "The BIOS sets limits from your use",
        "Fast": "Charges faster, wears the battery more",
        "Custom": "Your own stop and resume points",
        "Trickle": "Primarily AC use, set in the BIOS",
    })

    function chargeHint() {
        if (chargeMode === "") return "This battery has no charge modes"
        if (!chargeHelperFound) return "Run install.sh to change this from here"
        return chargeHints[chargeMode] || chargeMode
    }

    Connections {
        target: Platform
        function onInventoryChanged() { page.chargeRead() }
    }

    function chargeRead() { if (Platform.has("charge-modes")) chargeReader.running = true }

    function chargeWrite(mode) {
        chargeBusy = true
        chargeWriter.command = mode === "Custom"
            ? ["pkexec", chargeHelper, mode, String(chargeStart), String(chargeStop)]
            : ["pkexec", chargeHelper, mode]
        chargeWriter.running = true
    }

    // steps of 5, kept 5 apart (Dell: stop 55-100, start 50-95); written on release
    function chargeSet(which, pct) {
        pct = Math.round(pct / 5) * 5
        if (which === "stop") {
            chargeStop = Math.max(55, Math.min(100, pct))
            chargeStart = Math.min(chargeStart, chargeStop - 5)
        } else {
            chargeStart = Math.max(50, Math.min(95, pct))
            chargeStop = Math.max(chargeStop, chargeStart + 5)
        }
    }

    // the card's second line: what it's doing, how long, the band, health
    function batteryLine() {
        if (!Battery.present) return ""
        var d = Battery.device, st = d.state
        var parts = [st === UPowerDeviceState.Charging ? "Charging"
            : st === UPowerDeviceState.Discharging ? "On battery"
            : st === UPowerDeviceState.FullyCharged ? "Full"
            : "Not charging"]
        if (st === UPowerDeviceState.Discharging && d.timeToEmpty > 0) parts.push(Format.duration(d.timeToEmpty) + " left")
        if (st === UPowerDeviceState.Charging && d.timeToFull > 0) parts.push(Format.duration(d.timeToFull) + " to full")
        if (chargeMode === "Custom") parts.push("kept " + chargeStart + "–" + chargeStop + "%")
        if (d.healthSupported) parts.push("Health " + Math.round(d.healthPercentage) + "%")
        return parts.join("  ·  ")
    }

    Process {
        id: chargeReader
        command: ["sh", "-c",
            "[ -x " + page.chargeHelper + " ] && echo helper; "
            + "for b in /sys/class/power_supply/BAT*; do [ -e \"$b/charge_types\" ] || continue; "
            + "cat \"$b/charge_types\" \"$b/charge_control_start_threshold\" \"$b/charge_control_end_threshold\"; break; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n").filter(l => l !== "")
                page.chargeHelperFound = lines[0] === "helper"
                if (page.chargeHelperFound) lines.shift()
                var m = lines.length >= 3 ? /\[(\w+)\]/.exec(lines[0]) : null
                page.chargeMode = m ? m[1] : ""
                if (m) {
                    page.chargeStart = Number(lines[1])
                    page.chargeStop = Number(lines[2])
                }
            }
        }
    }

    Process {
        id: chargeWriter
        stderr: StdioCollector { id: chargeErr }
        onExited: code => {
            page.chargeBusy = false
            var e = chargeErr.text.trim()
            if (code === 0) page.say(page.chargeMode === "Custom"
                ? "Charging stops at " + page.chargeStop + "%, resumes below " + page.chargeStart + "%"
                : "Charge mode saved", false)
            // 126/127: pkexec was dismissed or refused
            else page.say("The BIOS refused the change" + (e ? ": " + e : ""), true)
            page.chargeRead()
        }
    }

    Timer {
        id: chargeDebounce
        interval: 700
        onTriggered: page.chargeWrite("Custom")
    }

    // --- idle ladder ---------------------------------------------------------

    // [{ timeout, action, label, line, open, close, on }]: line is the
    // `timeout = N` line's index, open/close the braces, on false when `#~ `'d
    property var listeners: []
    property bool idleRunning: false
    // the listeners' indices, soonest first: taken once when the page opens,
    // so a row doesn't jump past its neighbour while its time is stepped
    property var ladder: []

    function describe(cmd) {
        if (/brightnessctl/.test(cmd)) return "Dim the screen"
        if (/lock-session|hyprlock/.test(cmd)) return "Lock"
        if (/dpms/.test(cmd)) return "Turn screens off"
        // hypridle.conf's battery-only step: suspends unless a charger is online
        if (/power_supply/.test(cmd) && /suspend/.test(cmd)) return "Suspend on battery"
        if (/suspend|hibernate/.test(cmd)) return /hibernate/.test(cmd) ? "Hibernate" : "Suspend"
        return cmd
    }

    // blocks are found line by line (hyprlang has no strings to hide a brace in)
    // what a step does, in words; a command it doesn't recognise shows as is
    readonly property var stepHints: ({
        "Dim the screen": "Lowers the backlight",
        "Lock": "Locks the session",
        "Turn screens off": "Wakes on any input",
        "Suspend on battery": "Only while unplugged",
        "Suspend": "Sleeps the whole machine",
        "Hibernate": "Saves to disk and powers off, also about an hour into a suspend",
    })

    function parseIdle(text) {
        var lines = text.split("\n")
        var out = [], cur = null
        for (var i = 0; i < lines.length; i++) {
            var off = /^\s*#~/.test(lines[i])
            var l = lines[i].replace(/^\s*#~ ?/, "").replace(/#.*/, "").trim()
            if (/^listener\s*\{$/.test(l)) { cur = { timeout: -1, action: "", line: -1, open: i, on: !off }; continue }
            if (!cur) continue
            var m
            if ((m = /^timeout\s*=\s*(\d+)$/.exec(l))) { cur.timeout = Number(m[1]); cur.line = i }
            else if ((m = /^on-timeout\s*=\s*(.*)$/.exec(l))) cur.action = m[1]
            else if (l === "}") {
                cur.close = i
                // lid.sh's input detector, not a step
                if (cur.line >= 0 && cur.action !== "" && !cur.action.includes("singularity-idle")) { cur.label = describe(cur.action); out.push(cur) }
                cur = null
            }
        }
        return out
    }

    function reread() {
        idleFile.reload()
        idleFile.waitForJob()
        var text = idleFile.text()
        if (text === "") { say("Couldn't read " + idlePath, true); listeners = []; return }
        listeners = parseIdle(text)
    }

    function setStep(index, change) {
        var copy = listeners.slice()
        copy[index] = Object.assign({}, copy[index], change)
        listeners = copy
        idleDebounce.restart()
    }

    // applied to the file as it is then, by listener position; left alone if
    // listeners were added or removed since
    function writeIdle() {
        var want = listeners.map(l => ({ timeout: l.timeout, on: l.on }))
        AtomicFileWrite.write({
            path: idlePath,
            transform: text => {
                var fresh = parseIdle(text)
                if (text === "" || fresh.length !== want.length) return null
                var lines = text.split("\n")
                fresh.forEach((l, i) => {
                    lines[l.line] = lines[l.line].replace(/(timeout\s*=\s*)\d+/, "$1" + want[i].timeout)
                    if (l.on === want[i].on) return
                    for (var j = l.open; j <= l.close; j++)
                        lines[j] = want[i].on ? lines[j].replace(/^(\s*)#~ ?/, "$1")
                            : lines[j].replace(/^(\s*)/, "$1#~ ")
                })
                return lines.join("\n")
            },
            refusal: "hypridle.conf changed on disk; nothing written",
            // whichever way it was started -- the unit, or the bare fallback
            // autostart.lua uses when the unit won't start
            after: "pkill -x hypridle; "
                + "systemctl --user reset-failed hypridle.service 2>/dev/null; "
                + "systemctl --user restart hypridle.service 2>/dev/null || setsid -f hypridle >/dev/null 2>&1",
            done: (status, detail) => {
                if (status === "ok" || status === "unchanged") page.say("Saved, hypridle restarted", false)
                else page.say(status === "refused" ? detail : "Couldn't write hypridle.conf" + (detail ? ": " + detail : ""), true)
                page.reread()
                idleRecheck.restart()
            }
        })
    }

    function minutes(s) {
        return s % 60 === 0 ? (s / 60) + " min" : (s / 60).toFixed(1) + " min"
    }
    function timeText(s) { return s >= 3600 && s % 3600 === 0 ? (s / 3600) + " h" : minutes(s) }

    // the times a step can take, in seconds; a step's own odd time is
    // offered too
    readonly property var stepTimes: [60, 120, 180, 240, 300, 450, 600, 900, 1200, 1800, 3600]
    function nearestTime(sec) {
        return stepTimes.reduce((a, b) => Math.abs(b - sec) < Math.abs(a - sec) ? b : a)
    }

    // the page goes when another opens: a write still waiting goes now, the
    // charge limits' apart from the page's own process
    Component.onDestruction: {
        if (idleDebounce.running) writeIdle()
        if (chargeDebounce.running) Quickshell.execDetached(["pkexec", chargeHelper, "Custom",
            String(chargeStart), String(chargeStop)])
    }

    Component.onCompleted: {
        reread()
        ladder = listeners.map((l, i) => i).sort((a, b) => listeners[a].timeout - listeners[b].timeout)
        idleCheck.running = true
        PpdProfile.refresh()
        chargeRead()
    }

    FileView {
        id: idleFile
        path: page.idlePath
        blockLoading: true
        printErrors: false
    }

    Timer {
        id: idleDebounce
        interval: 700
        onTriggered: page.writeIdle()
    }

    // after a restart, once hypridle has had a moment to come back
    Timer {
        id: idleRecheck
        interval: 1500
        onTriggered: idleCheck.running = true
    }

    Process {
        id: idleCheck
        command: ["pgrep", "-x", "hypridle"]
        onExited: code => page.idleRunning = code === 0
    }

    // --- layout --------------------------------------------------------------

    FlyoutHeading { text: "POWER" }

    // the charge now, what it's doing, and its health
    HeadCard {
        visible: Battery.present
        glyph: Battery.present && Battery.device.state === UPowerDeviceState.Charging
            ? page.glyphs.charging : page.batteryGlyph(Battery.percent)
        title: Battery.percent + "%"
        lines: [page.batteryLine()]
    }

    // The charge as a level chip. In Custom the resume-to-stop band
    // sits over it, and its two ends drag in steps of 5.
    Item {
        id: band
        visible: Battery.present
        readonly property bool custom: page.chargeMode === "Custom"
        readonly property bool draggable: custom && page.chargeHelperFound && !page.chargeBusy
        width: parent.width
        implicitHeight: level.height + Theme.spaceM * 2 + (custom ? bandScale.height : 0)

        function pctAt(px) { return Math.max(0, Math.min(100, px / level.width * 100)) }

        Slider {
            id: level
            y: Theme.spaceM
            width: parent.width
            value: Battery.percent
            interactive: false
            fillColor: Theme.good
        }

        Rectangle {
            visible: band.custom
            x: level.width * page.chargeStart / 100
            width: level.width * (page.chargeStop - page.chargeStart) / 100
            y: level.y - Theme.spaceS
            height: level.height + Theme.spaceS * 2
            color: Qt.alpha(Theme.accent, 0.18)

            Rectangle { width: Theme.indicatorWidth; height: parent.height; color: Theme.accent }
            Rectangle { width: Theme.indicatorWidth; height: parent.height; anchors.right: parent.right; color: Theme.accent }
        }

        Repeater {
            model: band.draggable ? ["start", "stop"] : []

            MouseArea {
                required property string modelData
                readonly property int at: modelData === "stop" ? page.chargeStop : page.chargeStart
                x: level.width * at / 100 - width / 2
                y: level.y - Theme.spaceS
                width: Theme.spaceL * 2
                height: level.height + Theme.spaceS * 2
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                preventStealing: true

                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.indicatorWidth * 3
                    height: parent.height
                    radius: Theme.pill(width)
                    color: Theme.accent
                    opacity: parent.pressed || parent.containsMouse ? 1 : 0
                }

                onPositionChanged: mouse => {
                    if (pressed) page.chargeSet(modelData, band.pctAt(mapToItem(level, mouse.x, 0).x))
                }
                onReleased: chargeDebounce.restart()
            }
        }

        // the band's two numbers, under its ends
        Item {
            id: bandScale
            visible: band.custom
            anchors.top: level.bottom
            anchors.topMargin: Theme.spaceS
            width: parent.width
            height: Theme.fontCaption + Theme.spaceS

            Repeater {
                model: [page.chargeStart, page.chargeStop]
                Text {
                    required property int modelData
                    required property int index
                    x: Math.max(0, Math.min(bandScale.width - width, level.width * modelData / 100 - width / 2))
                    text: modelData + "%"
                    color: Theme.textStrong
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontCaption
                }
            }
        }

        // keeps the card and chip apart from the mode under them
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Theme.borderWidth
            color: Theme.stroke
        }
    }

    // the profiles as a choice of rows, each saying what it does
    Repeater {
        model: PpdProfile.choices

        SettingsRadio {
            required property var modelData
            label: modelData.text
            hint: page.profileHints[modelData.value] || ""
            glyph: page.glyphs[modelData.value] || ""
            selected: PpdProfile.profile === modelData.value
            dimmed: PpdProfile.profile === ""
            enabled: PpdProfile.profile !== "" && !PpdProfile.busy
            onClicked: {
                if (selected) return
                page.profilePending = true
                PpdProfile.set(modelData.value)
            }
        }
    }

    SettingsNote {
        visible: PpdProfile.profile === ""
        text: "power-profiles-daemon isn't answering"
        alert: true
    }

    SettingsField {
        visible: Platform.has("charge-modes")
        label: "Charging"
        hint: page.chargeMode === "Custom" && page.chargeHelperFound
            ? "Drag the band's ends to set it" : page.chargeHint()

        FlyoutSegmented {
            anchors.right: parent.right
            fill: false
            model: page.chargeModes
            current: page.chargeMode
            enabled: page.chargeMode !== "" && page.chargeHelperFound && !page.chargeBusy
            onPicked: v => {
                page.chargeMode = v
                page.chargeWrite(v)
            }
        }
    }

    Item { width: 1; height: Theme.spaceM }
    FlyoutHeading { text: "WHEN IDLE" }

    SettingsNote {
        visible: !page.idleRunning
        text: "hypridle isn't running; a change starts it"
        alert: true
    }

    // each step at its time, from idle to the last one
    Item {
        id: timeline
        visible: page.listeners.length > 0
        // held while a dot is dragged, so the scale doesn't move under it
        property real heldSpan: 0
        // the steps that are on set the scale; one that's off past them sits at the end
        readonly property real span: heldSpan > 0 ? heldSpan
            : Math.max(60, ...page.listeners.filter(l => l.on).map(l => l.timeout)) * 1.04
        width: parent.width
        implicitHeight: Theme.fontTitle + Theme.fontCaption + Theme.spaceL * 2 + Theme.spaceM

        Rectangle {
            id: track
            x: Theme.spaceL
            width: parent.width - Theme.spaceL * 2
            y: Theme.spaceM + Theme.fontTitle + Theme.spaceS
            height: Theme.borderWidth
            color: Theme.stroke
        }

        Text {
            x: track.x
            anchors.top: track.bottom
            anchors.topMargin: Theme.spaceS
            text: "idle"
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontCaption
        }

        Repeater {
            model: page.listeners

            Item {
                id: marker
                required property var modelData
                required property int index
                visible: page.stepApplicable(modelData) && (Session.canHibernate || modelData.on || modelData.label !== "Hibernate")
                x: track.x + track.width * Math.min(1, modelData.timeout / timeline.span)
                y: Theme.spaceM

                // a drag sets the step's time, to the nearest on offer
                MouseArea {
                    x: -Theme.spaceL
                    width: Theme.spaceL * 2
                    height: timeline.height - Theme.spaceM
                    cursorShape: Qt.SizeHorCursor
                    preventStealing: true
                    onPressed: timeline.heldSpan = timeline.span
                    onPositionChanged: mouse => {
                        var at = mapToItem(track, mouse.x, 0).x / track.width * timeline.heldSpan
                        var t = page.nearestTime(Math.max(0, at))
                        if (t !== marker.modelData.timeout || !marker.modelData.on)
                            page.setStep(marker.index, { timeout: t, on: true })
                    }
                    onReleased: timeline.heldSpan = 0
                }

                Text {
                    anchors.horizontalCenter: parent.left
                    anchors.bottom: dot.top
                    anchors.bottomMargin: Theme.spaceS / 2
                    text: page.glyphs[modelData.label] || "•"
                    color: modelData.on ? Theme.textStrong : Theme.muted
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontBody
                }
                Rectangle {
                    id: dot
                    x: -width / 2
                    y: track.y - Theme.spaceM - height / 2
                    width: Theme.spaceS * 2
                    height: width
                    radius: Theme.pill(width)
                    color: modelData.on ? Theme.accent : Theme.muted
                }
                Text {
                    anchors.horizontalCenter: parent.left
                    anchors.top: dot.bottom
                    anchors.topMargin: Theme.spaceS / 2
                    text: page.timeText(modelData.timeout).replace(" min", "")
                    color: Theme.subtext
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontCaption
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Theme.borderWidth
            color: Theme.stroke
        }
    }

    // A step's time as a dropdown, Never turning it off.
    component StepTime: SettingsDropdown {
        property int index: -1
        readonly property var step: page.listeners[index]
        width: Theme.fit(120)
        model: (page.stepTimes.indexOf(step.timeout) >= 0 ? page.stepTimes
            : page.stepTimes.concat([step.timeout]).sort((a, b) => a - b)).concat(["never"])
        labelFor: v => v === "never" ? "Never" : page.timeText(v)
        current: step.on ? step.timeout : "never"
        onPicked: v => page.setStep(index, v === "never" ? { on: false } : { on: true, timeout: v })
    }

    // the battery-only suspend, which shares its row with the plain one
    function stepApplicable(step) {
        return (step.label !== "Dim the screen" || Platform.has("backlight"))
            && (step.label !== "Suspend on battery" || Platform.has("battery"))
    }

    readonly property int batterySuspend: !Platform.has("battery") ? -1 : listeners.findIndex(l => l.label === "Suspend on battery")
    readonly property int pluggedSuspend: batterySuspend < 0 ? -1 : listeners.findIndex(l => l.label === "Suspend")

    Repeater {
        // a file whose listeners changed under the page shows in file order
        model: (page.ladder.length === page.listeners.length ? page.ladder : page.listeners.map((l, i) => i))
            .filter(i => i !== page.pluggedSuspend && page.stepApplicable(page.listeners[i]))

        SettingsField {
            id: stepRow
            required property int modelData
            readonly property int index: modelData
            readonly property var step: page.listeners[index]
            readonly property bool both: index === page.batterySuspend && page.pluggedSuspend >= 0
            readonly property var plugged: both ? page.listeners[page.pluggedSuspend] : null
            // a Hibernate step logind can't carry out (no swapfile or resume=)
            readonly property bool unavailable: step.label === "Hibernate" && !Session.canHibernate && !step.on
            label: both ? "Suspend" : step.label
            hint: both ? (step.on || plugged.on ? page.stepHints["Suspend"] : "Skipped")
                : unavailable ? "Hibernation isn't set up on this machine"
                : !step.on ? "Skipped" : page.stepHints[step.label] || ""
            dimmed: both ? !step.on && !plugged.on : !step.on

            Row {
                anchors.right: parent.right
                spacing: Theme.spaceM

                Text {
                    visible: stepRow.both
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.glyphs.battery
                    color: Theme.subtext
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontIconSize
                }
                StepTime {
                    index: stepRow.index
                    enabled: !stepRow.unavailable
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    visible: stepRow.both
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: Theme.spaceL
                    text: page.glyphs.plug
                    color: Theme.subtext
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontIconSize
                }
                StepTime {
                    visible: stepRow.both
                    index: Math.max(0, page.pluggedSuspend)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // --- the lid (moved from Lock Screen) ----------------------------------

    LidConfig { id: lid; page: page }

    Item { width: 1; height: Theme.spaceM; visible: lid.hasLid }
    FlyoutHeading { text: "LID"; visible: lid.hasLid }

    // what closing it does, and for Suspend how long after
    SettingsField {
        visible: lid.hasLid
        label: "When the lid closes"
        hint: lid.closeAction === "suspend" ? "Not with a monitor plugged in"
            : "Screen off; the idle steps above still apply"

        Row {
            anchors.right: parent.right
            spacing: Theme.spaceM

            FlyoutSegmented {
                anchors.verticalCenter: parent.verticalCenter
                fill: false
                model: [{ value: "suspend", text: "Suspend" }, { value: "screen-off", text: "Screen off" }]
                current: lid.closeAction
                onPicked: v => lid.setLid("close_action", v,
                    v === "suspend" ? "Closing the lid suspends" : "Closing the lid only turns the screen off")
            }
            Text {
                visible: lid.closeAction === "suspend"
                anchors.verticalCenter: parent.verticalCenter
                text: "after"
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }
            FlyoutStepper {
                visible: lid.closeAction === "suspend"
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.fit(170)
                value: Math.round(lid.closeDelay / 60)
                minimum: 1
                maximum: 60
                valueWidth: 64
                displayValue: Math.round(lid.closeDelay / 60) + " min"
                onStepped: delta => {
                    var m = Math.max(1, Math.min(60, Math.round(lid.closeDelay / 60) + delta))
                    lid.stepDelay(m)
                }
            }
        }
    }

    SettingsField {
        visible: lid.hasLid
        label: "Lock right away"
        hint: lid.lockOnClose ? "The moment it shuts" : "Only when it sleeps"

        Switch {
            anchors.right: parent.right
            checked: lid.lockOnClose
            onToggled: lid.setLid("lock_on_close", lid.lockOnClose ? 0 : 1,
                lid.lockOnClose ? "Locks when it goes to sleep" : "Locks as soon as the lid closes")
        }
    }

    // lid.sh's suspend-then-hibernate; the power menu's Hibernate stays
    SettingsField {
        visible: lid.hasLid
        label: "Hibernate when shut"
        hint: !Session.canHibernate ? "Needs hibernation (install.sh)"
            : lid.closeAction !== "suspend" ? "Only when the lid suspends"
            : lid.hibernate ? "After an hour shut"
            : "Stays asleep"

        Switch {
            anchors.right: parent.right
            checked: lid.hibernate && Session.canHibernate
            enabled: Session.canHibernate && lid.closeAction === "suspend"
            onToggled: lid.setLid("hibernate", lid.hibernate ? 0 : 1,
                lid.hibernate ? "A shut lid only suspends" : "A lid shut an hour hibernates")
        }
    }
}
