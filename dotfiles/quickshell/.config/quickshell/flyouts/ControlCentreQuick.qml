// Ubuntu's Control Centre home, laid out like GNOME's Quick Settings: the
// battery and round buttons (capture, settings, lock, power) across the top,
// a slider each for sound and brightness, then pill toggles whose arrow opens
// the details page, and what's playing.

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import QtQuick
import "../services"

Column {
    id: root

    required property var cc
    readonly property var bar: cc.scope.barWindow
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: !!bar && bar.btAdapterOn(adapter)
    readonly property var btConnected: (adapter && adapter.devices ? adapter.devices.values : []).filter(d => d.connected)
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0
    readonly property real cell: (width - spacing) / 2

    width: parent.width
    spacing: Theme.spaceM

    // the monitor's own brightness is read a moment after the panel opens
    Timer {
        id: ddcRead
        interval: Theme.durMedium + 100
        onTriggered: if (DdcBrightness.has(root.output)) DdcBrightness.refresh()
    }
    Connections {
        target: root.cc
        function onOpenChanged() { if (root.cc.open) ddcRead.restart(); else ddcRead.stop() }
    }

    // a round, filled button
    // a thin track, filled from the left, with a round handle
    // a pill toggle: the body switches it, the arrow opens its page
    // --- battery and the round buttons ---------------------------

    Item {
        width: parent.width
        height: Theme.fs(36)

        Rectangle {
            visible: Battery.present
            height: parent.height
            width: batteryRow.width + Theme.spaceL * 2
            radius: height / 2
            color: Theme.overlay
            Row {
                id: batteryRow
                anchors.centerIn: parent
                spacing: Theme.spaceS
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: UPower.onBattery ? "󰁹" : "󰂄"
                    color: Theme.textStrong
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontIconSize
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Battery.percent + "%"
                    color: Theme.textStrong
                    font.family: Theme.fontText
                    font.pixelSize: Theme.fontBody
                }
            }
        }

        Row {
            anchors.right: parent.right
            spacing: Theme.spaceS
            QuickRound { icon: "󰀻"; onClicked: root.cc.openApps() }
            QuickRound { icon: "󰹑"; onClicked: root.cc.run("screenshot") }
            QuickRound { icon: "󰒓"; onClicked: root.cc.run("settings") }
            QuickRound { icon: "󰌾"; onClicked: root.cc.run("lock") }
            QuickRound { icon: "󰐥"; onClicked: root.cc.page = "power" }
        }
    }

    // --- sound and brightness ------------------------------------

    Row {
        width: parent.width
        spacing: Theme.spaceM
        QuickRound {
            icon: Audio.muted ? "󰖁" : "󰕾"
            lit: Audio.muted
            onClicked: Audio.toggleMute()
        }
        QuickLevel {
            width: parent.width - Theme.fs(36) * 2 - parent.spacing * 2
            anchors.verticalCenter: parent.verticalCenter
            value: Audio.percent
            dimmed: Audio.muted
            onMoved: v => Audio.setVolume(v)
        }
        QuickRound { icon: "󰅂"; onClicked: root.cc.page = "sound" }
    }

    Row {
        visible: root.ddc || Brightness.available
        width: parent.width
        spacing: Theme.spaceM
        QuickRound { icon: "󰃠"; onClicked: root.cc.page = "display" }
        QuickLevel {
            width: parent.width - Theme.fs(36) * 2 - parent.spacing * 2
            anchors.verticalCenter: parent.verticalCenter
            value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
            onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
        }
        QuickRound { icon: "󰅂"; onClicked: root.cc.page = "display" }
    }

    // --- toggles --------------------------------------------------

    Grid {
        width: parent.width
        columns: 2
        spacing: Theme.spaceS

        QuickToggle {
            width: root.cell
            visible: Network.device !== ""
            icon: Network.powered ? "󰤨" : "󰤭"
            title: "Wi-Fi"
            caption: !Network.powered ? "Off" : Network.ssid !== "" ? Network.ssid
                : Network.wired ? "Wired" : "Not connected"
            lit: Network.powered
            onToggled: Network.setPowered(!Network.powered)
            onOpened: root.cc.page = "network"
        }
        QuickToggle {
            width: root.cell
            visible: !!root.adapter
            icon: "󰂯"
            title: "Bluetooth"
            caption: !root.btOn ? "Off" : root.btConnected.length === 1
                ? root.btConnected[0].deviceName || root.btConnected[0].name
                : root.btConnected.length > 1 ? root.btConnected.length + " connected" : "On"
            lit: root.btOn
            onToggled: if (root.bar) root.bar.setBtPowered(root.adapter, !root.btOn)
            onOpened: root.cc.page = "bluetooth"
        }
        QuickToggle {
            width: root.cell
            icon: root.cc.shellRoot.nightLight ? "󰖔" : "󰖙"
            title: "Night Light"
            caption: root.cc.shellRoot.nightLight ? Settings.nightLightKelvin + " K" : "Off"
            lit: root.cc.shellRoot.nightLight
            usable: root.cc.shellRoot.hasHyprsunset
            onToggled: root.cc.shellRoot.nightLight = !root.cc.shellRoot.nightLight
            onOpened: root.cc.page = "display"
        }
        QuickToggle {
            width: root.cell
            icon: Notifications.dnd ? "󰂛" : "󰂚"
            title: "Quiet"
            caption: Notifications.dnd ? "Banners held" : "Off"
            lit: Notifications.dnd
            onToggled: Notifications.toggleDnd()
            onOpened: root.cc.page = "focus"
        }
        QuickToggle {
            width: root.cell
            menu: Vpn.servers.length > 0
            icon: Vpn.servers.length > 0 ? "󰖂" : "󰀝"
            title: Vpn.servers.length > 0 ? "VPN" : "Airplane"
            caption: Vpn.servers.length > 0 ? (Vpn.busy ? "Connecting…" : Vpn.up ? Vpn.currentName : "Off")
                : root.cc.airplane ? "Radios off" : "Off"
            lit: Vpn.servers.length > 0 ? Vpn.up : root.cc.airplane
            usable: Vpn.servers.length === 0 || Vpn.available
            onToggled: Vpn.servers.length > 0 ? Vpn.toggle() : root.cc.setAirplane(!root.cc.airplane)
            onOpened: root.cc.page = "network"
        }
        QuickToggle {
            width: root.cell
            icon: root.cc.shellRoot.keepAwake ? "󰅶" : "󰾪"
            title: "Keep Awake"
            caption: root.cc.shellRoot.keepAwake ? "No sleep" : "Off"
            lit: root.cc.shellRoot.keepAwake
            menu: false
            onToggled: root.cc.shellRoot.keepAwake = !root.cc.shellRoot.keepAwake
        }
        QuickToggle {
            width: root.cell
            icon: "󰏘"
            title: "Appearance"
            caption: "Look and wallpaper"
            menu: false
            onToggled: root.cc.page = "appearance"
        }
        QuickToggle {
            width: root.cell
            icon: "󰕮"
            title: "Bar Widgets"
            caption: root.cc.widgetsShown + " of " + root.cc.widgetKeys.length
            menu: false
            onToggled: root.cc.page = "widgets"
        }
    }

    // --- now playing ----------------------------------------------

    Rectangle {
        visible: !!Media.player && Media.titleOf(Media.player) !== ""
        width: parent.width
        height: Theme.fs(60)
        radius: Theme.fs(14)
        color: Theme.overlay

        Text {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spaceL
            anchors.right: transport.left
            anchors.rightMargin: Theme.spaceM
            anchors.verticalCenter: parent.verticalCenter
            text: Media.titleOf(Media.player)
            elide: Text.ElideRight
            color: Theme.textStrong
            font.family: Theme.fontText
            font.pixelSize: Theme.fontBody
            font.weight: Theme.weightStrong
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cc.openModule("media")
            }
        }
        Row {
            id: transport
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceM
            Repeater {
                model: [
                    { glyph: "󰒮", act: "previous" },
                    { glyph: Media.shownPlaying ? "󰏤" : "󰐊", act: "toggle" },
                    { glyph: "󰒭", act: "next" },
                ]
                Text {
                    required property var modelData
                    text: modelData.glyph
                    color: Theme.textStrong
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontIconSize + Theme.spaceS
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -Theme.spaceXs
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Media[parent.modelData.act]()
                    }
                }
            }
        }
    }
}
