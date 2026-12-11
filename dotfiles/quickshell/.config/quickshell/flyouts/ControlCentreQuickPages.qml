// Ubuntu's Control Centre pages for the devices (Wi-Fi, Bluetooth, sound,
// display, focus), drawn in the home's pills, round buttons and thin levels.

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import QtQuick
import "../services"
import "../services/BtKind.js" as BtKind

Column {
    id: root

    required property var cc
    readonly property var pages: ["network", "bluetooth", "sound", "display", "focus"]
    readonly property string page: cc.page
    readonly property var bar: cc.scope.barWindow
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: !!bar && bar.btAdapterOn(adapter)
    readonly property var saved: (adapter && adapter.devices ? adapter.devices.values : [])
        .filter(d => d.paired || d.connected)
        .sort((a, b) => a.connected !== b.connected ? (a.connected ? -1 : 1)
            : (a.deviceName || "").localeCompare(b.deviceName || ""))
    readonly property var nearby: (adapter && adapter.devices ? adapter.devices.values : [])
        .filter(d => !d.paired && !d.connected && d.name !== "")
    readonly property var sinks: Audio.sinks.filter(n => Audio.unplugged.indexOf(n.id) < 0 || n === Audio.sink)
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sourceReady: !!source && source.ready && !!source.audio
    readonly property string output: cc.scope.modelData.name
    readonly property bool ddc: DdcBrightness.answered.indexOf(output) >= 0
    property string pendingSsid: ""
    property bool scanning: false
    property bool allNetworks: false

    width: parent.width
    spacing: Theme.spaceS

    Binding {
        target: Audio; property: "flyoutWatching"; value: true
        when: root.cc.open && root.page === "sound"
        restoreMode: Binding.RestoreBindingOrValue
    }
    PwObjectTracker { objects: root.cc.open && root.page === "sound" ? Audio.devices : [] }

    function stopScan() {
        if (scanning && adapter && btOn) adapter.discovering = false
        scanning = false
    }
    function clearPassphrase() { pendingSsid = ""; pass.text = "" }
    function connectTo(ssid, password) {
        Network.connect(ssid, password)
        clearPassphrase()
    }
    onBtOnChanged: if (!btOn) stopScan()
    onPageChanged: { allNetworks = false; clearPassphrase(); if (page !== "bluetooth") stopScan() }
    Component.onDestruction: stopScan()
    Connections {
        target: root.cc
        function onOpenChanged() { if (!root.cc.open) { root.clearPassphrase(); root.stopScan() } }
    }
    Connections {
        target: Network
        function onPoweredChanged() { if (!Network.powered) root.clearPassphrase() }
    }
    Timer {
        interval: Theme.durMedium + 100
        running: root.cc.open && root.page === "display"
        onTriggered: if (DdcBrightness.has(root.output)) DdcBrightness.refresh()
    }

    // a quiet line: an empty state or a note
    component Note: Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: Theme.spaceS
        bottomPadding: Theme.spaceS
        color: Theme.subtext
        font.family: Theme.fontText
        font.pixelSize: Theme.fontCaption
        wrapMode: Text.WordWrap
    }

    // a level: round button, thin track, its reading
    component Level: Row {
        id: level
        property string icon: ""
        property int value: 0
        property bool dimmed: false
        signal moved(int v)
        signal iconClicked()
        width: parent.width
        spacing: Theme.spaceM
        QuickRound { icon: level.icon; lit: level.dimmed; onClicked: level.iconClicked() }
        QuickLevel {
            width: parent.width - Theme.fs(36) - Theme.fs(40) - parent.spacing * 2
            anchors.verticalCenter: parent.verticalCenter
            value: level.value
            dimmed: level.dimmed
            onMoved: v => level.moved(v)
        }
        Text {
            width: Theme.fs(40)
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: level.value + "%"
            color: Theme.subtext
            font.family: Theme.fontText
            font.pixelSize: Theme.fontCaption
        }
    }

    // a pill that leads on to the page's Settings
    component SettingsLink: QuickRow {
        required property string target
        icon: "󰒓"
        label: "Settings"
        trailing: "󰁔"
        onClicked: root.cc.scope.openSettings(target)
    }

    // --- Wi-Fi ---------------------------------------------------

    Column {
        visible: root.page === "network"
        width: parent.width
        spacing: Theme.spaceS

        QuickToggle {
            visible: Network.device !== ""
            width: parent.width
            menu: false
            icon: Network.powered ? "󰤨" : "󰤭"
            title: "Wi-Fi"
            caption: Network.powered ? Network.ssid || "Not connected" : "Off"
            lit: Network.powered
            onToggled: Network.setPowered(!Network.powered)
        }
        Note { visible: Network.device === ""; text: "No Wi-Fi adapter" }

        QuickRow {
            visible: root.pendingSsid !== ""
            icon: "󰤨"; label: root.pendingSsid; enabled: false
        }
        FlyoutInput {
            id: pass
            visible: root.pendingSsid !== ""
            placeholder: "Passphrase"
            echoPassword: true
            onAccepted: root.connectTo(root.pendingSsid, text)
            onEscapePressed: root.clearPassphrase()
        }
        Row {
            visible: root.pendingSsid !== ""
            width: parent.width
            spacing: Theme.spaceS
            QuickRow { width: (parent.width - parent.spacing) / 2; label: "Connect"; onClicked: root.connectTo(root.pendingSsid, pass.text) }
            QuickRow { width: (parent.width - parent.spacing) / 2; label: "Cancel"; onClicked: root.clearPassphrase() }
        }

        QuickCard {
            Repeater {
                model: ScriptModel { values: root.page === "network" && root.pendingSsid === "" && Network.powered ? (root.allNetworks ? Network.networks : Network.networks.slice(0, 8)) : [] }
                QuickRow {
                    flat: true
                    required property var modelData
                    icon: Network.strengthGlyphs[Math.max(1, modelData.bars) - 1]
                    label: modelData.ssid
                    caption: Network.failedSsid === modelData.ssid ? "Failed" : modelData.connected ? "Connected"
                        : modelData.known ? "Saved" : ""
                    trailing: modelData.security !== "open" && !modelData.known ? "󰌾" : ""
                    lit: modelData.connected
                    busy: Network.connecting === modelData.ssid
                    onClicked: {
                        if (modelData.connected || Network.connecting === modelData.ssid) return
                        if (modelData.known || modelData.security === "open") root.connectTo(modelData.ssid, "")
                        else { root.pendingSsid = modelData.ssid; pass.forceFocus() }
                    }
                }
            }
            QuickRow {
                flat: true
                visible: root.pendingSsid === "" && Network.powered && Network.networks.length > 8
                label: root.allNetworks ? "Show fewer networks" : "Show all " + Network.networks.length + " networks"
                trailing: root.allNetworks ? "󰅃" : "󰅀"
                onClicked: root.allNetworks = !root.allNetworks
            }
        }
        Note {
            visible: root.pendingSsid === "" && Network.device !== "" && (!Network.powered || Network.networks.length === 0)
            text: !Network.powered ? "Wi-Fi is off" : Network.listError || (Network.scanning ? "Looking for networks…" : "No networks found")
        }
        Row {
            visible: Network.device !== "" && root.pendingSsid === ""
            width: parent.width
            spacing: Theme.spaceS
            QuickRow { width: (parent.width - parent.spacing) / 2; label: "Rescan"; enabled: Network.powered && !Network.scanning; onClicked: Network.scan() }
            QuickRow { width: (parent.width - parent.spacing) / 2; visible: Network.ssid !== ""; label: "Disconnect"; onClicked: Network.disconnect() }
        }

        QuickRow {
            visible: Network.wired
            icon: "󰈀"; label: "Ethernet"; caption: "Connected"; enabled: false
        }
        QuickToggle {
            visible: Vpn.servers.length > 0
            width: parent.width
            menu: false
            icon: "󰖂"; title: "VPN"
            caption: Vpn.busy ? "Connecting…" : Vpn.stalled ? "No answer" : Vpn.up ? Vpn.currentName : "Off"
            lit: Vpn.up; usable: Vpn.available
            onToggled: Vpn.toggle()
        }
        QuickCard {
            Repeater {
                model: root.page === "network" ? Vpn.servers : []
                QuickRow {
                    flat: true
                    required property var modelData
                    icon: "󰒃"
                    label: modelData.country || modelData.name
                    caption: modelData.country ? modelData.name : ""
                    lit: Vpn.up && Vpn.upServer === modelData.id
                    busy: Vpn.busy && Settings.vpnServer === modelData.id
                    onClicked: if (!(Vpn.up && Vpn.upServer === modelData.id)) Vpn.connect(modelData.id)
                }
            }
        }
        SettingsLink { target: "network" }
    }

    // --- Bluetooth -----------------------------------------------

    Column {
        visible: root.page === "bluetooth"
        width: parent.width
        spacing: Theme.spaceS

        QuickToggle {
            width: parent.width
            menu: false
            icon: "󰂯"; title: "Bluetooth"
            caption: !root.adapter ? "No adapter" : root.bar && root.bar.btAdapterBlocked(root.adapter) ? "Blocked" : root.btOn ? "On" : "Off"
            usable: !!root.adapter; lit: root.btOn
            onToggled: if (root.bar) root.bar.setBtPowered(root.adapter, !root.btOn)
        }
        QuickCard {
            Repeater {
                model: ScriptModel { values: root.page === "bluetooth" && root.btOn ? root.saved : [] }
                QuickRow {
                    flat: true
                    required property var modelData
                    readonly property var device: modelData
                    icon: BtKind.glyph(device.icon)
                    label: device.name !== "" ? device.name : device.deviceName !== "" ? device.deviceName : device.address
                    caption: {
                        var lv = BtBattery.level(device)
                        return (device.connected ? "Connected" : "Not connected") + (lv >= 0 ? "  ·  " + lv + "%" : "")
                    }
                    lit: device.connected
                    busy: device.pairing || device.state === BluetoothDeviceState.Connecting
                        || device.state === BluetoothDeviceState.Disconnecting
                    onClicked: device.connected ? device.disconnect() : device.connect()
                }
            }
        }
        Note { visible: !root.btOn || root.saved.length === 0; text: !root.btOn ? "Bluetooth is off" : "No paired devices" }
        QuickRow {
            icon: "󰂰"
            label: root.scanning ? "Stop scanning" : "Pair a device"
            enabled: root.btOn
            onClicked: {
                if (root.scanning) root.stopScan()
                else { root.adapter.discovering = true; root.scanning = true }
            }
        }
        QuickCard {
            Repeater {
                model: ScriptModel { values: root.page === "bluetooth" && root.btOn && root.scanning ? root.nearby : [] }
                QuickRow {
                    flat: true
                    required property var modelData
                    icon: BtKind.glyph(modelData.icon)
                    label: modelData.name
                    caption: BtKind.word(modelData.icon)
                    busy: modelData.pairing
                    onClicked: BtPairing.pair(modelData)
                }
            }
        }
        Note { visible: root.scanning && root.nearby.length === 0; text: "Looking for devices…" }
        SettingsLink { target: "bluetooth" }
    }

    // --- sound ---------------------------------------------------

    Column {
        visible: root.page === "sound"
        width: parent.width
        spacing: Theme.spaceS

        Level {
            icon: Audio.muted ? "󰖁" : "󰕾"
            value: Audio.percent
            dimmed: Audio.muted
            onMoved: v => Audio.setVolume(v)
            onIconClicked: Audio.toggleMute()
        }
        Text {
            text: "Output"
            topPadding: Theme.spaceS
            color: Theme.subtext
            font.family: Theme.fontText
            font.pixelSize: Theme.fontCaption
            font.weight: Theme.weightStrong
        }
        QuickCard {
            Repeater {
                model: ScriptModel { values: root.page === "sound" ? root.sinks : [] }
                QuickRow {
                    flat: true
                    required property var modelData
                    icon: Audio.glyph(modelData); label: Audio.plainName(modelData)
                    lit: modelData === Audio.sink
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData
                }
            }
        }
        Note { visible: root.sinks.length === 0; text: "No output devices" }
        Text {
            text: "Input"
            topPadding: Theme.spaceS
            color: Theme.subtext
            font.family: Theme.fontText
            font.pixelSize: Theme.fontCaption
            font.weight: Theme.weightStrong
        }
        QuickCard {
            Repeater {
                model: ScriptModel { values: root.page === "sound" ? Audio.sources : [] }
                QuickRow {
                    flat: true
                    required property var modelData
                    icon: Audio.glyph(modelData); label: Audio.plainName(modelData)
                    lit: modelData === root.source
                    onClicked: Pipewire.preferredDefaultAudioSource = modelData
                }
            }
        }
        Note { visible: Audio.sources.length === 0; text: "No input devices" }
        QuickToggle {
            visible: root.sourceReady
            width: parent.width
            menu: false
            icon: "󰍬"; title: "Mute microphone"
            caption: root.sourceReady && root.source.audio.muted ? "Muted" : "Live"
            lit: root.sourceReady && root.source.audio.muted
            onToggled: if (root.sourceReady) root.source.audio.muted = !root.source.audio.muted
        }
        SettingsLink { target: "audio" }
    }

    // --- display -------------------------------------------------

    Column {
        visible: root.page === "display"
        width: parent.width
        spacing: Theme.spaceS

        Level {
            visible: root.ddc || Brightness.available
            icon: "󰃠"
            value: root.ddc ? DdcBrightness.level(root.output) : Brightness.level
            onMoved: v => root.ddc ? DdcBrightness.set(root.output, v) : Brightness.set(v)
        }
        Note { visible: !root.ddc && !Brightness.available; text: "Brightness control unavailable" }
        QuickToggle {
            width: parent.width
            menu: false
            icon: root.cc.shellRoot.nightLight ? "󰖔" : "󰖙"; title: "Night Light"
            caption: root.cc.shellRoot.hasHyprsunset ? root.cc.shellRoot.nightLight ? Settings.nightLightKelvin + " K" : "Off"
                : "Hyprsunset unavailable"
            lit: root.cc.shellRoot.nightLight
            usable: root.cc.shellRoot.hasHyprsunset
            onToggled: root.cc.shellRoot.nightLight = !root.cc.shellRoot.nightLight
        }
        Level {
            visible: root.cc.shellRoot.nightLight
            icon: "󰖙"
            readonly property int lo: Settings.limits.nightLightKelvin.min
            readonly property int hi: Settings.limits.nightLightKelvin.max
            value: Math.round((Settings.nightLightKelvin - lo) / (hi - lo) * 100)
            onMoved: v => Settings.set("nightLightKelvin", Math.round((lo + v / 100 * (hi - lo)) / 250) * 250)
        }
        SettingsLink { target: "display" }
    }

    // --- focus ---------------------------------------------------

    Column {
        visible: root.page === "focus"
        width: parent.width
        spacing: Theme.spaceS

        QuickToggle {
            width: parent.width; menu: false
            icon: Notifications.dnd ? "󰂛" : "󰂚"; title: "Quiet"
            caption: Notifications.dnd ? "Banners held" : "Allow notifications"
            lit: Notifications.dnd; onToggled: Notifications.toggleDnd()
        }
        QuickToggle {
            width: parent.width; menu: false
            icon: root.cc.shellRoot.keepAwake ? "󰅶" : "󰾪"; title: "Keep Awake"
            caption: root.cc.shellRoot.keepAwake ? "No sleep" : "Allow idle sleep"
            lit: root.cc.shellRoot.keepAwake
            onToggled: root.cc.shellRoot.keepAwake = !root.cc.shellRoot.keepAwake
        }
        QuickToggle {
            width: parent.width; menu: false
            icon: "󰊴"; title: "Game Mode"
            caption: GameMode.active ? "On" : "Off"
            lit: GameMode.active; onToggled: GameMode.toggle()
        }
        Note { text: "Quiet keeps notifications in history" }
    }
}
