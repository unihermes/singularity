// A labelled slider per display it can set, this bar's own first, then
// Night Light as one switch row, its warmth, ramp and schedule folded under
// "Schedule and warmth" (root's state; its schedule runs in shell.qml).

import "../services"
import "../controls"
import "../services/TimeWindow.js" as TimeWindow
import QtQuick

FlyoutPanel {
    id: brightnessFlyout
    flyout: "brightness"
    menuWidth: Theme.flyoutMenuWidth

    required property var shellRoot

    // the warmth, ramp and schedule under Night Light, folded each time this opens
    property bool nightOpen: false

    // the backlight and each DDC monitor (this bar's first), built from who
    // has answered so reads and drags don't rebuild the sliders
    readonly property string output: scope.modelData.name
    readonly property var controls: {
        var out = []
        var ds = DdcBrightness.displays.slice()
            .filter(d => DdcBrightness.answered.indexOf(d.output) >= 0)
            .sort((a, b) => (b.output === output) - (a.output === output))
        for (var i = 0; i < ds.length; i++)
            out.push({ output: ds[i].output, label: (ds[i].model || ds[i].output)
                + (ds[i].output === output && ds.length + (Brightness.available ? 1 : 0) > 1 ? "  · this screen" : "") })
        if (Brightness.available) out.push({ output: "", label: "Built-in display" })
        return out
    }
    function levelOf(o) { return o === "" ? Brightness.level : DdcBrightness.level(o) }
    function setOf(o, v) { if (o === "") Brightness.set(v); else DdcBrightness.set(o, v) }

    // The monitors' own buttons may have moved them since the last look.
    // Read once the box is up, not as it opens: while a DDC read is on the
    // wire the panel's first frame waits for it, and the flyout appeared
    // half a second late.
    onOpenChanged: { nightOpen = false; if (open) refreshLater.restart(); else refreshLater.stop() }
    Component.onCompleted: if (open) refreshLater.restart()
    Timer {
        id: refreshLater
        interval: Theme.durMedium + 100
        onTriggered: DdcBrightness.refresh()
    }

    FlyoutHeading {
        settingsIcon: true
        onSettingsClicked: scope.openSettings("display")
        text: "BRIGHTNESS  " + (brightnessFlyout.controls.length > 0
            ? brightnessFlyout.levelOf(brightnessFlyout.controls[0].output) + "%" : "—")
    }

    Repeater {
        model: brightnessFlyout.controls

        FlyoutSliderRow {
            required property var modelData
            label: modelData.label
            suffix: "%"
            value: brightnessFlyout.levelOf(modelData.output)
            onMoved: v => brightnessFlyout.setOf(modelData.output, v)
        }
    }

    FlyoutDivider {}

    FlyoutAction {
        icon: shellRoot.nightLight ? "󰖔" : "󰖙"
        label: "Night Light"
        status: !shellRoot.hasHyprsunset ? "hyprsunset not installed"
            : Settings.nightLightSchedule === "off" ? ""
            : shellRoot.nightLight ? "Until " + brightnessFlyout.time(shellRoot.nightWindow[1])
            : "From " + brightnessFlyout.time(shellRoot.nightWindow[0])
        enabled: shellRoot.hasHyprsunset
        checked: shellRoot.nightLight
        onActivated: shellRoot.nightLight = !shellRoot.nightLight
    }

    FlyoutRow {
        leadingIcon: "󰔎"
        label: "Schedule and warmth"
        trailing: brightnessFlyout.nightOpen ? "󰅀" : "󰅂"
        onActivated: brightnessFlyout.nightOpen = !brightnessFlyout.nightOpen
    }

    // Same reasoning as the Control Centre's Warmth: only shown while there's an
    // effect to see.
    FlyoutStepper {
        visible: brightnessFlyout.nightOpen && shellRoot.nightLight
        label: "Warmth"
        labelInset: Theme.iconCell + Theme.spaceL
        valueWidth: 52
        suffix: "K"
        value: Settings.nightLightKelvin
        minimum: Settings.limits.nightLightKelvin.min
        maximum: Settings.limits.nightLightKelvin.max
        onStepped: d => Settings.step("nightLightKelvin", d * 250)
    }

    FlyoutStepper {
        visible: brightnessFlyout.nightOpen && shellRoot.nightLight
        label: "Ramp"
        labelInset: Theme.iconCell + Theme.spaceL
        valueWidth: 52
        suffix: " min"
        value: Settings.nightLightRamp
        minimum: Settings.limits.nightLightRamp.min
        maximum: Settings.limits.nightLightRamp.max
        onStepped: d => Settings.step("nightLightRamp", d * 15)
    }

    function time(m) { return TimeWindow.format(m, Theme.hours("HH:mm")) }

    // the schedule: off, sunset to sunrise (from the weather; 19:00 to
    // 07:00 until it loads), or two set times
    FlyoutSegmented {
        visible: brightnessFlyout.nightOpen
        enabled: shellRoot.hasHyprsunset
        model: [{ value: "off", text: "Manual" }, { value: "sun", text: "Sunset" }, { value: "custom", text: "Custom" }]
        current: Settings.nightLightSchedule
        onPicked: v => Settings.setNightLightSchedule(v)
    }

    Repeater {
        model: brightnessFlyout.nightOpen && Settings.nightLightSchedule === "custom"
            ? [{ key: "nightLightFrom", label: "From" }, { key: "nightLightTo", label: "To" }] : []

        FlyoutStepper {
            required property var modelData
            label: modelData.label
            labelInset: Theme.iconCell + Theme.spaceL
            valueWidth: 72
            // never inert at an end: the time wraps past midnight
            minimum: -1
            maximum: 1440
            value: Settings[modelData.key]
            displayValue: brightnessFlyout.time(value)
            onStepped: d => Settings.setScheduleTime(modelData.key, value + d * 30)
        }
    }

    FlyoutDivider {}
}
