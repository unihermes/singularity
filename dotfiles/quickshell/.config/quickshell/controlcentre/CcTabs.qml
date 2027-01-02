// The top of the Control Centre's tabbed homes, over every page: the heading,
// the account line, then the pages as icon tabs, the open one with its name (PageTabs).
// The heading ends in a gear for the open page's Settings.
import Quickshell
import QtQuick
import "../services"
import "../controls"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing

    readonly property var tabs: [
        { value: "", icon: "󰋜", text: "Home" },
        { value: "network", icon: "󰤨", text: "Network" },
        { value: "bluetooth", icon: "󰂯", text: "Bluetooth" },
        { value: "sound", icon: "󰕾", text: "Sound" },
        { value: "display", icon: "󰃠", text: "Display" },
        { value: "focus", icon: "󰂚", text: "Focus" },
        { value: "appearance", icon: "󰏘", text: "Look" },
        { value: "power", icon: "󰐥", text: "Power" },
    ]
    readonly property string current: cc.page === "widgets" ? "appearance" : cc.page

    FlyoutHeading {
        text: "CONTROL CENTRE"
        settingsIcon: root.cc.settingsPage !== ""
        onSettingsClicked: root.cc.openPageSettings()
    }

    HeadCard {
        compact: true
        glyph: "󰣇"
        title: Quickshell.env("USER") + "@" + root.cc.hostName
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "up " + root.cc.uptime
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontBody
        }
    }

    PageTabs {
        model: root.tabs
        current: root.current
        onPicked: v => root.cc.page = v
    }

    FlyoutDivider {}
}
