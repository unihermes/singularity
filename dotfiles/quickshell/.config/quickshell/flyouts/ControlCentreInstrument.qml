// Instrument home (Double, and every style with no home of its own): the
// machine's readouts as full fills, the switches as a grid of chips, the two
// levels, and a row of icon buttons at the foot.
import Quickshell
import Quickshell.Widgets
import QtQuick
import "../services"
import "../services/Format.js" as Format

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0

    // CPU, memory and temperature only sample while something shows them
    Binding { when: root.cc.open && root.visible; target: SystemStats; property: "flyoutActive"; value: true }
    Timer {
        id: ddcRead
        interval: Theme.durMedium + 100
        onTriggered: if (DdcBrightness.has(root.output)) DdcBrightness.refresh()
    }
    Connections {
        target: root.cc
        function onOpenChanged() { if (root.cc.open) ddcRead.restart(); else ddcRead.stop() }
    }
    CcSwitches { id: sw; cc: root.cc }

    // a readout: the fill is the share, the figure and its name over it
    component Gauge: ClippingRectangle {
        id: gauge
        property string icon: ""
        property real share: 0
        property string figure: ""
        property string name: ""
        property bool warn: false
        height: Theme.fs(64)
        radius: Theme.cardRadius(gauge)
        color: Theme.meterTrack
        border.width: Theme.borderWidth
        border.color: Theme.meterStroke
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * Math.max(0, Math.min(1, gauge.share))
            color: gauge.warn ? Theme.alert : Theme.meterFill
        }
        Text {
            x: Theme.spaceM
            y: Theme.spaceS
            text: gauge.icon
            color: Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }
        Column {
            x: Theme.spaceM
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.spaceS
            Text {
                text: gauge.figure
                color: Theme.textStrong
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }
            Text {
                text: gauge.name
                color: Theme.textStrong
                opacity: 0.75
                font.family: Theme.textFont(QsWindow.window)
                font.pixelSize: Theme.fontCaption
            }
        }
    }

    FlyoutHeading { text: "SYSTEM"; hints: ["up " + root.cc.uptime] }
    Row {
        id: gauges
        width: parent.width
        spacing: Theme.spaceS
        readonly property int shown: 2 + (SystemStats.tempC >= 0 ? 1 : 0) + (Battery.present ? 1 : 0)
        readonly property real cell: (width - spacing * (shown - 1)) / shown
        Gauge { width: gauges.cell; icon: "󰻠"; name: "CPU"; share: SystemStats.cpu; figure: Math.round(SystemStats.cpu * 100) + "%" }
        Gauge { width: gauges.cell; icon: "󰍛"; name: "RAM"; share: SystemStats.mem; figure: Math.round(SystemStats.mem * 100) + "%" }
        Gauge {
            visible: SystemStats.tempC >= 0
            width: gauges.cell; icon: "󰔏"; name: "TEMP"
            share: SystemStats.tempC / 100; warn: SystemStats.tempC >= 85
            figure: Math.round(SystemStats.tempC) + "°"
        }
        Gauge {
            visible: Battery.present
            width: gauges.cell; icon: "󰁹"; name: "BAT"
            share: Battery.percent / 100; warn: Battery.percent <= 15
            figure: Battery.percent + "%"
        }
    }

    FlyoutHeading { text: "TOGGLES" }
    Grid {
        id: toggles
        width: parent.width
        columns: 3
        spacing: Theme.spaceS
        readonly property real cell: (width - spacing * (columns - 1)) / columns
        Repeater {
            model: sw.list
            FlyoutChip {
                required property var modelData
                width: toggles.cell
                height: Theme.rowHeightTall + Theme.spaceM
                icon: modelData.icon
                text: modelData.title === "Night Light" ? "Night" : modelData.title === "Keep Awake" ? "Awake" : modelData.title
                selected: modelData.on
                enabled: modelData.usable
                onClicked: modelData.toggle()
            }
        }
    }

    FlyoutHeading { text: "LEVELS" }
    LevelRow {
        icon: Audio.muted ? "󰖁" : "󰕾"
        warn: Audio.muted
        value: Audio.percent
        valueText: Audio.muted ? "Muted" : Audio.percent + "%"
        chevron: true
        onIconClicked: Audio.toggleMute()
        onMoved: v => Audio.setVolume(v)
        onMoreClicked: root.cc.page = "sound"
    }
    LevelRow {
        visible: root.ddc || Brightness.available
        icon: "󰃠"
        value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
        chevron: true
        onIconClicked: root.cc.page = "display"
        onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
        onMoreClicked: root.cc.page = "display"
    }

    CcMedia { cc: root.cc }

    FlyoutChipLine {
        onPicked: act => root.cc.go(act)
        chips: [
            { icon: "󰀻", text: "", act: "apps" },
            { icon: "󰹑", text: "", act: "screenshot" },
            { icon: "󰏘", text: "", act: "page:appearance" },
            { icon: "󰒓", text: "", act: "settings" },
            { icon: "󰌾", text: "", act: "lock" },
            { icon: "󰐥", text: "", act: "page:power" },
        ]
    }
}
