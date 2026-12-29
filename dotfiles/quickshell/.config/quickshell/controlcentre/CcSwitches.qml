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
        { key: "night", icon: NightLight.on ? "󰖔" : "󰖙", title: "Night Light",
          caption: NightLight.on ? Settings.nightLightKelvin + " K" : "Off",
          on: NightLight.on, usable: NightLight.available, page: "display",
          toggle: () => { NightLight.on = !NightLight.on } },
        { key: "awake", icon: Session.keepAwake ? "󰅶" : "󰾪", title: "Keep Awake",
          caption: Session.keepAwake ? "No sleep" : "Off",
          on: Session.keepAwake, usable: true, page: "",
          toggle: () => { Session.keepAwake = !Session.keepAwake } },
    ]
    function get(key) { return list.find(e => e.key === key) }
}
