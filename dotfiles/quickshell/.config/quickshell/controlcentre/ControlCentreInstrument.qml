// Instrument home (Double, and every style with no home of its own): the
// machine's readouts as full fills, the switches as a grid of chips, the two
// levels and what's playing. The pages are tabs over it (CcTabs), the ways
// out under it (CcFoot).
import Quickshell
import Quickshell.Widgets
import QtQuick
import "../services"
import "../controls"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing

    // CPU, memory and temperature only sample while something shows them
    Binding { when: root.cc.open && root.visible; target: SystemStats; property: "flyoutActive"; value: true }

    // a readout: the fill is the share, the figure and its name over it
    component Gauge: ClippingRectangle {
        id: gauge
        property string icon: ""
        property real share: 0
        property string figure: ""
        property string name: ""
        property bool warn: false
        height: figures.height + Theme.spaceS * 2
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
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceM
            y: Theme.spaceS
            text: gauge.icon
            color: Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontBody
        }
        Column {
            id: figures
            x: Theme.spaceM
            y: Theme.spaceS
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

    FlyoutDivider {}
    Grid {
        id: toggles
        width: parent.width
        columns: 2
        spacing: Theme.spaceS
        readonly property real cell: Math.floor((width - spacing * (columns - 1)) / columns)
        Repeater {
            model: root.cc.switches.list
            FlyoutChip {
                required property var modelData
                width: toggles.cell
                height: Theme.rowHeightTall
                icon: modelData.icon
                text: modelData.title
                selected: modelData.on
                enabled: modelData.usable
                onClicked: modelData.toggle()
            }
        }
    }

    FlyoutDivider {}
    LevelRow {
        icon: root.cc.levels.volumeIcon
        warn: Audio.muted
        value: Audio.percent
        valueText: Audio.muted ? "Muted" : Audio.percent + "%"
        onIconClicked: Audio.toggleMute()
        onMoved: v => Audio.setVolume(v)
    }
    LevelRow {
        visible: root.cc.levels.dimmable
        icon: "󰃠"
        value: root.cc.levels.brightness
        onIconClicked: root.cc.page = "display"
        onMoved: v => root.cc.levels.setBrightness(v)
    }

    FlyoutDivider { visible: media.playing }
    CcMedia { id: media; cc: root.cc; framed: false }
}
