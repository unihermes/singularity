// The adapter, paired devices and what's in range, straight on Quickshell's
// Bluetooth service (BlueZ keeps the bonds). The adapter is a card pinned
// on top with Discoverable and Pairable chips and the round power button.
// Each paired device is a card: its icon, name, kind and state, the
// battery as bars, Connect / Disconnect, and behind its ⋯ Rename, Reconnect
// by itself, the address and Remove. Pair a new device starts a scan, and
// only then does In range appear: devices as pills with Pair, unnamed ones
// behind a last pill.

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import "../services"
import "../services/BtKind.js" as BtKind
import "../flyouts"

SettingsPage {
    id: page

    sectioned: true

    title: "Bluetooth"
    description: "The adapter, paired devices and what's in range."

    readonly property var adapter: Bluetooth.defaultAdapter

    // repeated from the bar (they need the BluetoothAdapterState enum);
    // adapter.state, not `enabled`, which Quickshell sets optimistically
    readonly property bool poweredOn: !!adapter && adapter.state === BluetoothAdapterState.Enabled
    readonly property bool blocked: !!adapter && adapter.state === BluetoothAdapterState.Blocked

    function setPowered(on) {
        if (!adapter || blocked) return
        adapter.enabled = on
    }

    // show nameless advertisements (mostly BLE privacy beacons); not saved
    property bool showUnnamed: false
    // the paired device opened for its settings, and the one being renamed
    property string openAddr: ""
    property string renaming: ""

    readonly property var allDevices: (adapter && adapter.devices) ? adapter.devices.values : []

    // nameless hardware BlueZ could still classify (a device class)
    function named(d) {
        return d.deviceName !== "" || d.icon !== ""
    }

    // `name` is BlueZ's Alias; nameless, BlueZ fills it with a dashed MAC
    function labelOf(d) {
        var aliasIsMac = d.name === d.address.replace(/:/g, "-")
        return d.name !== "" && !aliasIsMac ? d.name
            : d.deviceName !== "" ? d.deviceName : d.address
    }

    function byName(list) {
        return list.sort((x, y) => {
            if (x.connected !== y.connected) return x.connected ? -1 : 1
            return (x.deviceName || "").localeCompare(y.deviceName || "")
        })
    }

    readonly property var paired: byName(allDevices.filter(d => d.paired || d.connected))
    readonly property var nearby: byName(allDevices.filter(d =>
        !d.paired && !d.connected && (page.showUnnamed || page.named(d))))
    readonly property int unnamedCount: allDevices.filter(d =>
        !d.paired && !d.connected && !page.named(d)).length
    readonly property int connectedCount: paired.filter(d => d.connected).length
    readonly property bool scanning: poweredOn && adapter.discovering
    // In range waits for Pair a new device: it shows while a scan runs, or
    // while a device found by it is still pairing
    readonly property bool rangeShown: scanning || (poweredOn && nearby.some(d => d.pairing))

    // BlueZ turns discoverable off by itself after discoverableTimeout
    // seconds (0: never), so the chip counts down to it.
    readonly property bool discoverable: !!adapter && adapter.discoverable
    readonly property int discTimeout: adapter ? adapter.discoverableTimeout : 0
    property real discUntil: 0
    property real now: Date.now()

    onDiscoverableChanged: if (discoverable) discUntil = Date.now() + discTimeout * 1000
    Component.onCompleted: if (discoverable) discUntil = Date.now() + discTimeout * 1000

    Timer {
        running: page.discoverable && page.discTimeout > 0
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: page.now = Date.now()
    }

    function clock(sec) {
        sec = Math.max(0, Math.round(sec))
        return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0")
    }

    // A scan left running keeps the radio busy and churns the list, so it is
    // stopped on the way out -- the flyout does the same when it closes.
    Component.onDestruction: if (scanning) adapter.discovering = false

    // the radio's switch, first; the adapter's own settings close the page
    SettingsField {
        label: "Bluetooth"
        hint: !page.adapter ? "BlueZ reports no Bluetooth adapter"
            : page.blocked ? "Blocked by rfkill; unblock it to power on"
            : !page.poweredOn ? "Off"
            : page.connectedCount > 0 ? page.connectedCount + " connected" : "On, nothing connected"

        Switch {
            anchors.right: parent.right
            checked: page.poweredOn
            enabled: !!page.adapter && !page.blocked
            onToggled: page.setPowered(!page.poweredOn)
        }
    }

    // --- your devices -----------------------------------------------------

    FlyoutHeading { text: "YOUR DEVICES" + (page.poweredOn ? "  " + page.paired.length : "") }

    // A paired device as a row: its type, name, kind and state, the battery
    // at the end; a click opens the rest under it.
    component DeviceRow: Column {
        id: dev
        required property var modelData
        readonly property var d: modelData
        readonly property string name: page.labelOf(d)
        readonly property bool isOpen: page.openAddr === d.address
        readonly property bool settling: d.state === BluetoothDeviceState.Connecting
            || d.state === BluetoothDeviceState.Disconnecting
        width: parent ? parent.width : 0

        FlyoutRow {
            leadingIcon: BtKind.glyph(dev.d.icon)
            label: dev.name
            note: BtKind.word(dev.d.icon) + "  ·  " + (dev.d.state === BluetoothDeviceState.Connecting ? "Connecting…"
                : dev.d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                : dev.d.connected ? "Connected" : "Not connected")
            highlighted: dev.isOpen
            level: dev.d.connected ? BtBattery.level(dev.d) : -1
            trailing: (dev.isOpen ? "󰅀" : "󰅂")
            onActivated: {
                page.openAddr = dev.isOpen ? "" : dev.d.address
                page.renaming = ""
            }
        }

        SettingsIndent {
            visible: dev.isOpen

            SettingsField {
                label: dev.d.connected ? "Connected" : "Not connected"
                hint: dev.d.connected ? "" : "Connect to use it"

                FlyoutChip {
                    anchors.right: parent.right
                    text: dev.d.state === BluetoothDeviceState.Connecting ? "Connecting…"
                        : dev.d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                        : dev.d.connected ? "Disconnect" : "Connect"
                    selected: !dev.d.connected && !dev.settling
                    enabled: !dev.settling
                    onClicked: dev.d.connected ? dev.d.disconnect() : dev.d.connect()
                }
            }

            BatteryBars {
                visible: bars.length > 0
                width: parent.width
                device: dev.d
            }

            SettingsField {
                label: "Name"
                hint: dev.d.deviceName !== "" && dev.d.deviceName !== dev.name ? "It calls itself " + dev.d.deviceName : ""

                FlyoutInput {
                    anchors.right: parent.right
                    width: Theme.fit(240)
                    echoPassword: false
                    text: dev.name
                    placeholder: dev.d.deviceName !== "" ? dev.d.deviceName : "name"
                    hints: focused ? ["Enter save"] : []
                    // an empty name goes back to the one the device advertises
                    onAccepted: dev.d.name = text.trim()
                }
            }

            SettingsField {
                label: "Reconnect by itself"
                hint: dev.d.trusted ? "Joins whenever it's in range" : "Only when you connect it"

                Switch {
                    anchors.right: parent.right
                    checked: dev.d.trusted
                    onToggled: dev.d.trusted = !dev.d.trusted
                }
            }

            SettingsValue {
                label: "Address"
                value: dev.d.address
                copyable: true
            }

            // unpair and drop it from BlueZ, so it has to be paired again
            SettingsField {
                label: "Remove"
                hint: "It has to be paired again"

                FlyoutChip {
                    anchors.right: parent.right
                    text: "󰆴 Remove"
                    confirmText: "Remove " + dev.name + "?"
                    onClicked: {
                        page.openAddr = ""
                        dev.d.forget()
                    }
                }
            }
        }
    }

    Repeater {
        model: ScriptModel { values: page.poweredOn ? page.paired : []; objectProp: "address" }
        DeviceRow {}
    }

    FlyoutRow {
        visible: page.poweredOn
        leadingIcon: page.scanning ? BtKind.scanning : "󰐕"
        label: "Pair a new device…"
        note: page.scanning ? "Scanning; pick it in range below" : ""
        onActivated: page.adapter.discovering = true
    }

    FlyoutRow {
        visible: !page.poweredOn
        enabled: false
        label: "The radio is off"
    }

    // --- in range ---------------------------------------------------------

    Item { visible: page.rangeShown; width: 1; height: Theme.spaceM }

    // the heading shares its line with Scan
    Item {
        visible: page.rangeShown
        readonly property bool isSectionBreak: true
        readonly property bool sectioned: true
        width: parent.width
        height: Math.max(Theme.controlSize, rangeHeading.implicitHeight)

        FlyoutHeading {
            id: rangeHeading
            firstInColumn: false
            anchors.left: parent.left
            anchors.right: scan.left
            anchors.rightMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            text: "IN RANGE" + (page.poweredOn && page.nearby.length > 0 ? "  " + page.nearby.length : "")
        }

        FlyoutChip {
            id: scan
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: rangeHeading.lift
            icon: page.scanning ? BtKind.scanning : ""
            spinning: page.scanning
            text: page.scanning ? "Stop" : "Scan"
            selected: page.scanning
            onClicked: page.adapter.discovering = !page.adapter.discovering
        }
    }

    // each a row: its icon and name, Pair at the end; the unnamed behind
    // the last row
    Repeater {
        model: ScriptModel { values: page.rangeShown && page.poweredOn ? page.nearby : []; objectProp: "address" }

        FlyoutRow {
            required property var modelData
            leadingIcon: BtKind.glyph(modelData.icon)
            label: page.labelOf(modelData)
            trailing: modelData.pairing ? "Pairing…" : "Pair"
            enabled: !modelData.pairing
            onActivated: BtPairing.pair(modelData)
        }
    }

    FlyoutRow {
        visible: page.rangeShown && page.unnamedCount > 0
        label: page.showUnnamed ? "Hide unnamed" : "Show " + page.unnamedCount + " unnamed"
        onActivated: page.showUnnamed = !page.showUnnamed
    }

    FlyoutRow {
        visible: page.rangeShown && page.nearby.length === 0
        enabled: false
        label: "Nothing found yet"
    }

    // --- adapter ------------------------------------------------------------

    FlyoutHeading { text: "ADAPTER" + (page.adapter ? "  " + page.adapter.adapterId : "") }

    SettingsField {
        label: "Discoverable"
        hint: !page.poweredOn ? "While Bluetooth is on"
            : !page.discoverable ? "Others can find this PC" + (page.adapter ? " as " + page.adapter.name : "")
            : page.discTimeout > 0 ? "Visible for " + page.clock((page.discUntil - page.now) / 1000)
            : "Visible" + (page.adapter ? " as " + page.adapter.name : "")
        dimmed: !page.poweredOn

        Switch {
            anchors.right: parent.right
            checked: page.discoverable
            enabled: page.poweredOn
            onToggled: page.adapter.discoverable = !page.discoverable
        }
    }

    SettingsField {
        label: "Pairable"
        hint: page.poweredOn ? "New devices can pair" : "While Bluetooth is on"
        dimmed: !page.poweredOn

        Switch {
            anchors.right: parent.right
            checked: !!page.adapter && page.adapter.pairable
            enabled: page.poweredOn
            onToggled: page.adapter.pairable = !page.adapter.pairable
        }
    }
}
