// Console home (Terminal): one dense list. Levels are rows of cells, the
// switches are checkbox lines with their state in words, and the pages are
// a few chips at the foot.
import Quickshell
import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0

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

    HeadCard {
        compact: true
        glyph: "󰣇"
        title: Quickshell.env("USER") + "@" + root.cc.hostName
        lines: ["up " + root.cc.uptime]
        Repeater {
            model: [
                { icon: "󰀻", act: "apps" }, { icon: "󰒓", act: "settings" },
                { icon: "󰌾", act: "lock" }, { icon: "󰐥", act: "page:power" },
            ]
            IconButton {
                required property var modelData
                icon: modelData.icon
                onClicked: root.cc.go(modelData.act)
            }
        }
    }

    FlyoutHeading { text: "LEVELS" }
    SegLevel {
        label: "VOL"
        value: Audio.percent
        warn: Audio.muted
        onMoved: v => Audio.setVolume(v)
    }
    SegLevel {
        visible: root.ddc || Brightness.available
        label: "LUX"
        value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
        onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
    }

    FlyoutHeading { text: "RADIOS" }
    Repeater {
        model: sw.list.slice(0, 3)
        FlyoutRow {
            required property var modelData
            visible: modelData.usable
            leadingIcon: modelData.on ? "󰄲" : "󰄱"
            leadingColor: modelData.on ? Theme.meterFill : Theme.subtext
            label: modelData.title
            trailing: modelData.caption
            onActivated: modelData.toggle()
        }
    }

    FlyoutHeading { text: "SESSION" }
    Repeater {
        model: sw.list.slice(3)
        FlyoutRow {
            required property var modelData
            visible: modelData.usable
            leadingIcon: modelData.on ? "󰄲" : "󰄱"
            leadingColor: modelData.on ? Theme.meterFill : Theme.subtext
            label: modelData.title
            trailing: modelData.caption
            onActivated: modelData.toggle()
        }
    }

    FlyoutHeading { visible: media.playing; text: "NOW PLAYING" }
    CcMedia { id: media; cc: root.cc }

    FlyoutHeading { text: "GO TO" }
    FlyoutChipLine {
        onPicked: act => root.cc.go(act)
        chips: [
            { icon: "󰀻", text: "Apps", act: "apps" },
            { icon: "󰤨", text: "Network", act: "page:network" },
            { icon: "󰕾", text: "Sound", act: "page:sound" },
            { icon: "󰃠", text: "Display", act: "page:display" },
        ]
    }
    FlyoutChipLine {
        onPicked: act => root.cc.go(act)
        chips: [
            { icon: "󰂚", text: "Focus", act: "page:focus" },
            { icon: "󰏘", text: "Look", act: "page:appearance" },
            { icon: "󰕮", text: "Widgets", act: "page:widgets" },
            { icon: "󰹑", text: "Capture", act: "screenshot" },
        ]
    }
}
