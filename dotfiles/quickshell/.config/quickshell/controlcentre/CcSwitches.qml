// The Control Centre's switches as data, so every home can draw them its own
// way: Wi-Fi, Bluetooth, Airplane, Quiet, Night Light and Keep Awake. Each
// entry is { key, icon, title, caption, on, usable, toggle(), page }.
import Quickshell
import Quickshell.Bluetooth
import QtQuick
import "../services"

QtObject {
    id: root
    required property var cc
    readonly property var bar: cc.scope.barWindow
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: !!bar && bar.btAdapterOn(adapter)

    readonly property var list: [
        { key: "wifi", icon: Network.powered ? "󰤨" : "󰤭", title: "Wi-Fi",
          caption: !Network.powered ? "Off" : Network.ssid !== "" ? Network.ssid
              : Network.wired ? "Wired" : "Not connected",
          on: Network.powered, usable: Network.device !== "", page: "network",
          toggle: () => Network.setPowered(!Network.powered) },
        { key: "bt", icon: "󰂯", title: "Bluetooth",
          caption: !root.adapter ? "No adapter" : root.btOn ? "On" : "Off",
          on: root.btOn, usable: !!root.adapter, page: "bluetooth",
          toggle: () => { if (root.bar) root.bar.setBtPowered(root.adapter, !root.btOn) } },
        { key: "air", icon: "󰀝", title: "Airplane",
          caption: root.cc.airplane ? "Radios off" : "Off",
          on: root.cc.airplane, usable: true, page: "network",
          toggle: () => root.cc.setAirplane(!root.cc.airplane) },
        { key: "quiet", icon: Notifications.dnd ? "󰂛" : "󰂚", title: "Quiet",
          caption: Notifications.dnd ? "Banners held" : "Off",
          on: Notifications.dnd, usable: true, page: "focus",
          toggle: () => Notifications.toggleDnd() },
        { key: "night", icon: root.cc.shellRoot.nightLight ? "󰖔" : "󰖙", title: "Night Light",
          caption: root.cc.shellRoot.nightLight ? Settings.nightLightKelvin + " K" : "Off",
          on: root.cc.shellRoot.nightLight, usable: root.cc.shellRoot.hasHyprsunset, page: "display",
          toggle: () => { root.cc.shellRoot.nightLight = !root.cc.shellRoot.nightLight } },
        { key: "awake", icon: root.cc.shellRoot.keepAwake ? "󰅶" : "󰾪", title: "Keep Awake",
          caption: root.cc.shellRoot.keepAwake ? "No sleep" : "Off",
          on: root.cc.shellRoot.keepAwake, usable: true, page: "",
          toggle: () => { root.cc.shellRoot.keepAwake = !root.cc.shellRoot.keepAwake } },
    ]
    function get(key) { return list.find(e => e.key === key) }
}
