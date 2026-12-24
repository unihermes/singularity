// Shared detail pages. Pane keeps its navigation beside these; Glass opens
// them as focused sheets, and the dashboard returns through the breadcrumb.
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "../services"

// Under the tabs (cc.tabbed) hairlines stand in for the headings.
CcDevicePages {
    id: root
    passInput: pass
    // anything besides Wi-Fi to list on Network
    readonly property bool hasLinks: Network.wired || Vpn.servers.length > 0

    width: parent.width
    spacing: Theme.flyoutSpacing

    Column {
        visible: root.page === "network"
        width: parent.width
        spacing: Theme.glass ? Theme.spaceL : Theme.spaceS
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        ControlRow {
            visible: Network.device !== ""
            icon: "󰤨"; title: "Wi-Fi"
            caption: Network.powered ? Network.ssid || "Not connected" : "Off"
            checked: Network.powered
            onClicked: Network.setPowered(!Network.powered)
        }
        FlyoutRow {
            visible: Network.device === ""
            label: "No Wi-Fi adapter"; enabled: false
        }
        FlyoutRow {
            visible: root.pendingSsid !== ""
            label: root.pendingSsid; enabled: false
        }
        FlyoutInput {
            id: pass
            visible: root.pendingSsid !== ""
            placeholder: "Passphrase"
            echoPassword: true
            onAccepted: root.connectTo(root.pendingSsid, text)
            onEscapePressed: root.clearPassphrase()
        }
        FlyoutChipLine {
            visible: root.pendingSsid !== ""
            chips: [{ icon: "", text: "Cancel", act: "cancel" }, { icon: "", text: "Connect", act: "connect" }]
            onPicked: act => act === "connect" ? root.connectTo(root.pendingSsid, pass.text) : root.clearPassphrase()
        }
        FlyoutHeading { visible: !root.cc.tabbed && root.pendingSsid === "" && Network.device !== ""; text: "NETWORKS" }
        FlyoutDivider { visible: root.cc.tabbed && root.pendingSsid === "" && Network.device !== "" }
        Repeater {
            model: ScriptModel { values: root.page === "network" && root.pendingSsid === "" && Network.powered ? (root.allNetworks ? Network.networks : Network.networks.slice(0, 8)) : [] }
            FlyoutRow {
                required property var modelData
                label: modelData.ssid
                highlighted: modelData.connected
                busy: Network.connecting === modelData.ssid
                trailing: Network.failedSsid === modelData.ssid ? "Failed" : ""
                trailingIcons: [Network.strengthGlyphs[Math.max(1, modelData.bars) - 1]]
                onActivated: {
                    if (modelData.connected || Network.connecting === modelData.ssid) return
                    if (modelData.known || modelData.security === "open") root.connectTo(modelData.ssid, "")
                    else { root.pendingSsid = modelData.ssid; pass.forceFocus() }
                }
            }
        }
        FlyoutRow {
            visible: root.pendingSsid === "" && Network.powered && Network.networks.length > 8
            label: root.allNetworks ? "Show fewer networks" : "Show all " + Network.networks.length + " networks"
            trailingIcons: [root.allNetworks ? "󰅃" : "󰅀"]
            onActivated: root.allNetworks = !root.allNetworks
        }
        FlyoutRow {
            visible: root.pendingSsid === "" && (!Network.powered || Network.networks.length === 0)
            label: !Network.powered ? "Wi-Fi is off" : Network.listError || (Network.scanning ? "Looking for networks…" : "No networks found")
            enabled: false
        }
        FlyoutChipLine {
            visible: Network.device !== "" && root.pendingSsid === ""
            chips: [{ icon: "󰑐", text: "Rescan", act: "scan", spinning: Network.scanning, enabled: Network.powered && !Network.scanning }]
                .concat(Network.ssid !== "" ? [{ icon: "󰖪", text: "Disconnect", act: "disconnect" }] : [])
            onPicked: act => act === "scan" ? Network.scan() : Network.disconnect()
        }
            }
        }
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        FlyoutHeading { visible: !root.cc.tabbed && root.hasLinks; text: "CONNECTIONS" }
        FlyoutDivider { visible: root.cc.tabbed && root.hasLinks }
        FlyoutRow {
            visible: Network.wired
            label: "Ethernet"
            trailing: "Connected"
            enabled: false
        }
        ControlRow {
            visible: Vpn.servers.length > 0
            icon: "󰖂"; title: "VPN"
            caption: Vpn.busy ? "Connecting…" : Vpn.stalled ? "No answer" : Vpn.up ? Vpn.currentName : "Off"
            checked: Vpn.up; usable: Vpn.available
            onClicked: Vpn.toggle()
        }
        Repeater {
            model: root.page === "network" ? Vpn.servers : []
            FlyoutRow {
                required property var modelData
                label: modelData.country || modelData.name
                note: modelData.country ? modelData.name : ""
                highlighted: Vpn.up && Vpn.upServer === modelData.id
                busy: Vpn.busy && Settings.vpnServer === modelData.id
                onActivated: if (!(Vpn.up && Vpn.upServer === modelData.id)) Vpn.connect(modelData.id)
            }
        }
        CcSettingsLink { cc: root.cc; target: "network"; label: "Network settings"; rule: !Theme.glass || root.hasLinks }
            }
        }
    }

    Column {
        visible: root.page === "bluetooth"
        width: parent.width
        spacing: Theme.glass ? Theme.spaceL : Theme.spaceS
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        ControlRow {
            icon: "󰂯"; title: "Bluetooth"
            caption: !root.adapter ? "No adapter" : root.bar && root.bar.btAdapterBlocked(root.adapter) ? "Blocked" : root.btOn ? "On" : "Off"
            usable: !!root.adapter; checked: root.btOn
            onClicked: if (root.bar) root.bar.setBtPowered(root.adapter, !root.btOn)
        }
            }
        }
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        FlyoutHeading { visible: !root.cc.tabbed; text: "YOUR DEVICES" }
        FlyoutDivider { visible: root.cc.tabbed }
        Repeater {
            model: ScriptModel { values: root.page === "bluetooth" && root.btOn ? root.saved : [] }
            BtDeviceRow { required property var modelData; device: modelData }
        }
        FlyoutRow {
            visible: !root.btOn || root.saved.length === 0
            label: !root.btOn ? "Bluetooth is off" : "No paired devices"
            enabled: false
        }
        FlyoutChip {
            width: parent.width
            icon: root.scanning ? "󰓛" : "󰐕"
            text: root.scanning ? "Stop scanning" : "Pair a device"
            enabled: root.btOn
            onClicked: {
                if (root.scanning) root.stopScan()
                else { root.adapter.discovering = true; root.scanning = true }
            }
        }
        FlyoutHeading { visible: !root.cc.tabbed && root.scanning; text: "NEARBY" }
        FlyoutDivider { visible: root.cc.tabbed && root.scanning }
        Repeater {
            model: ScriptModel { values: root.page === "bluetooth" && root.btOn && root.scanning ? root.nearby : [] }
            BtDeviceRow { required property var modelData; device: modelData }
        }
        FlyoutRow {
            visible: root.scanning && root.nearby.length === 0
            label: "Looking for devices…"; enabled: false
        }
        CcSettingsLink { cc: root.cc; target: "bluetooth"; label: "Bluetooth settings" }
            }
        }
    }

    Column {
        visible: root.page === "sound"
        width: parent.width
        spacing: Theme.glass ? Theme.spaceL : Theme.spaceS
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        FlyoutSliderRow { visible: !Theme.glass; label: "Volume"; suffix: "%"; value: Audio.percent; onMoved: v => Audio.setVolume(v) }
        GlassLevelHead { visible: Theme.glass; title: "Volume"; device: Audio.percent + "%" }
        GlassSlider {
            visible: Theme.glass
            width: parent.width
            icon: Audio.muted ? "󰖁" : "󰕾"
            value: Audio.percent
            dimmed: Audio.muted
            onMoved: v => Audio.setVolume(v)
        }
        ControlRow { icon: "󰖁"; title: "Mute"; checked: Audio.muted; onClicked: Audio.toggleMute() }
            }
        }
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        FlyoutHeading { visible: !root.cc.tabbed; text: "OUTPUT" }
        FlyoutDivider { visible: root.cc.tabbed }
        Repeater {
            model: ScriptModel { values: root.page === "sound" ? root.sinks : [] }
            FlyoutRow {
                required property var modelData
                leadingIcon: Audio.glyph(modelData); label: Audio.plainName(modelData)
                highlighted: modelData === Audio.sink
                onActivated: Pipewire.preferredDefaultAudioSink = modelData
            }
        }
        FlyoutRow { visible: root.sinks.length === 0; label: "No output devices"; enabled: false }
            }
        }
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        FlyoutHeading { visible: !root.cc.tabbed; text: "INPUT" }
        FlyoutDivider { visible: root.cc.tabbed }
        Repeater {
            model: ScriptModel { values: root.page === "sound" ? Audio.sources : [] }
            FlyoutRow {
                required property var modelData
                leadingIcon: Audio.glyph(modelData); label: Audio.plainName(modelData)
                highlighted: modelData === root.source
                onActivated: Pipewire.preferredDefaultAudioSource = modelData
            }
        }
        FlyoutRow { visible: Audio.sources.length === 0; label: "No input devices"; enabled: false }
        ControlRow {
            visible: root.sourceReady
            icon: "󰍬"; title: "Mute microphone"
            checked: root.sourceReady && root.source.audio.muted
            onClicked: if (root.sourceReady) root.source.audio.muted = !root.source.audio.muted
        }
        CcSettingsLink { cc: root.cc; target: "audio"; label: "Sound settings" }
            }
        }
    }

    Column {
        visible: root.page === "display"
        width: parent.width
        spacing: Theme.glass ? Theme.spaceL : Theme.spaceS
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        FlyoutRow { label: root.cc.levels.output; trailing: "This display"; enabled: false }
        FlyoutSliderRow {
            visible: !Theme.glass && root.cc.levels.dimmable
            label: "Brightness"; suffix: "%"
            value: root.cc.levels.brightness
            onMoved: v => root.cc.levels.setBrightness(v)
        }
        GlassLevelHead { visible: Theme.glass && root.cc.levels.dimmable; title: "Brightness" }
        GlassSlider {
            visible: Theme.glass && root.cc.levels.dimmable
            width: parent.width
            icon: "󰃠"
            value: root.cc.levels.brightness
            onMoved: v => root.cc.levels.setBrightness(v)
        }
        FlyoutRow {
            visible: !root.cc.levels.dimmable
            label: "Brightness control unavailable"; enabled: false
        }
            }
        }
        GlassPage {
            Column {
                width: parent.width
                spacing: Theme.spaceS
        ControlRow {
            icon: "󰖔"; title: "Night Light"; checked: root.cc.shellRoot.nightLight
            usable: root.cc.shellRoot.hasHyprsunset
            caption: root.cc.shellRoot.hasHyprsunset ? (root.cc.tabbed ? "Warmer colours" : "Warmer display colours") : "Hyprsunset unavailable"
            onClicked: root.cc.shellRoot.nightLight = !root.cc.shellRoot.nightLight
        }
        FlyoutSliderRow {
            visible: root.cc.shellRoot.nightLight
            label: "Warmth"; suffix: " K"; step: 250
            value: Settings.nightLightKelvin
            minimum: Settings.limits.nightLightKelvin.min; maximum: Settings.limits.nightLightKelvin.max
            onMoved: v => Settings.set("nightLightKelvin", v)
        }
        CcSettingsLink { cc: root.cc; target: "display"; label: "Display settings" }
            }
        }
    }

    Column {
        visible: root.page === "focus"
        width: parent.width
        spacing: Theme.spaceS
        ControlRow {
            icon: "󰂚"; title: "Quiet"; caption: Notifications.dnd ? "Banners held" : "Allow notifications"
            checked: Notifications.dnd; onClicked: Notifications.toggleDnd()
        }
        ControlRow {
            icon: "󰅶"; title: "Keep Awake"; caption: root.cc.shellRoot.keepAwake ? "No sleep" : "Allow idle sleep"
            checked: root.cc.shellRoot.keepAwake
            onClicked: root.cc.shellRoot.keepAwake = !root.cc.shellRoot.keepAwake
        }
        ControlRow {
            icon: "󰊴"; title: "Game Mode"; caption: GameMode.active ? "On" : "Off"
            checked: GameMode.active; onClicked: GameMode.toggle()
        }
        FlyoutRow { label: root.cc.tabbed ? "Quiet keeps the history" : "Quiet keeps notifications in history"; enabled: false }
    }
}
