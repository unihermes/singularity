// What the Control Centre's device pages (Wi-Fi, Bluetooth, sound) share
// whatever their look: the lists, the Wi-Fi passphrase step and the Bluetooth
// scan, both ended when the page or the flyout closes.

import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import QtQuick
import "../services"

Column {
    id: root

    required property var cc
    // the page's passphrase field
    property var passInput: null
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
    property string pendingSsid: ""
    property bool scanning: false
    property bool allNetworks: false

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
    function clearPassphrase() { pendingSsid = ""; if (passInput) passInput.text = "" }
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
}
