// Dashboard home. Device controls open dedicated pages in the same flyout.
import Quickshell
import Quickshell.Bluetooth
import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var bar: cc.scope.barWindow
    readonly property bool btOn: !!bar && bar.btAdapterOn(adapter)
    readonly property bool pane: Theme.style === "pane"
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

    TileGrid {
        visible: !root.pane
        columns: 2
        QuickTile {
            width: parent.cell
            icon: Network.powered ? "󰤨" : "󰤭"
            title: "Network"
            caption: Network.wired ? "Wired" : Network.device === "" ? "No Wi-Fi adapter"
                : !Network.powered ? "Wi-Fi off" : Network.ssid || "Not connected"
            goes: true
            onClicked: root.cc.page = "network"
        }
        QuickTile {
            width: parent.cell
            icon: "󰂯"
            title: "Bluetooth"
            caption: !root.adapter ? "No adapter" : root.btOn ? "On" : "Off"
            goes: true
            onClicked: root.cc.page = "bluetooth"
        }
    }
    FlyoutHeading { visible: root.pane; text: "QUICK CONTROLS" }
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
    FlyoutHeading { text: "SESSION" }
    ControlRow {
        icon: "󰂚"; title: "Quiet"
        caption: Notifications.dnd ? "Banners held" : "Off"
        checked: Notifications.dnd
        onClicked: Notifications.toggleDnd()
    }
    ControlRow {
        icon: "󰖔"; title: "Night Light"
        caption: root.cc.shellRoot.nightLight ? Settings.nightLightKelvin + " K" : "Off"
        checked: root.cc.shellRoot.nightLight
        usable: root.cc.shellRoot.hasHyprsunset
        split: true
        onClicked: root.cc.shellRoot.nightLight = !root.cc.shellRoot.nightLight
        onMoreClicked: root.cc.page = "display"
    }
    ControlRow {
        icon: "󰅶"; title: "Keep Awake"
        caption: root.cc.shellRoot.keepAwake ? "No sleep" : "Off"
        checked: root.cc.shellRoot.keepAwake
        onClicked: root.cc.shellRoot.keepAwake = !root.cc.shellRoot.keepAwake
    }
    ControlRow {
        visible: !root.pane
        icon: "󰂚"; title: "Focus"; caption: "Notifications and game mode"
        checkable: false; goes: true
        onClicked: root.cc.page = "focus"
    }
    CcMedia { id: media; cc: root.cc }

    FlyoutDivider { visible: !media.playing }

    TileGrid {
        visible: !root.pane
        columns: 2
        QuickTile { width: parent.cell; icon: "󰏘"; title: "Appearance"; goes: true; onClicked: root.cc.page = "appearance" }
        QuickTile { width: parent.cell; icon: "󰕮"; title: "Bar Widgets"; goes: true; onClicked: root.cc.page = "widgets" }
    }
    // the screen tools, last on the page
    FlyoutChipLine {
        onPicked: act => root.cc.run(act)
        chips: root.cc.toolActions
            .filter(t => ["screenshot", "colourpick", "copytext", "record"].indexOf(t.act) >= 0)
            .map(t => ({ icon: t.icon, text: { screenshot: "Capture", colourpick: "Colour", copytext: "Text" }[t.act] || t.name, act: t.act }))
    }
}
