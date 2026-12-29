// The top of the Control Centre's tabbed homes, over every page: the account
// line, then the pages as icon tabs, the open one with its name (ChoiceFace).
// The account line ends in a gear for the open page's Settings.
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
        { page: "", icon: "󰋜", name: "Home" },
        { page: "network", icon: "󰤨", name: "Network" },
        { page: "bluetooth", icon: "󰂯", name: "Bluetooth" },
        { page: "sound", icon: "󰕾", name: "Sound" },
        { page: "display", icon: "󰃠", name: "Display" },
        { page: "focus", icon: "󰂚", name: "Focus" },
        { page: "appearance", icon: "󰏘", name: "Look" },
        { page: "power", icon: "󰐥", name: "Power" },
    ]
    readonly property string current: cc.page === "widgets" ? "appearance" : cc.page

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
        // the open page's Settings, as a module flyout's heading has it
        IconButton {
            visible: root.cc.settingsPage !== ""
            icon: "󰒓"
            onClicked: root.cc.openPageSettings()
        }
    }

    // Solid and Islands sink the tabs in a track
    Rectangle {
        readonly property int pad: Theme.controlStyle === "solid" ? Theme.spaceXs : 0
        width: parent.width
        height: Theme.rowHeight + pad * 2
        radius: Theme.radius
        color: pad > 0 ? Theme.meterTrack : "transparent"
        Row {
            id: strip
            x: parent.pad
            y: parent.pad
            width: parent.width - parent.pad * 2
            spacing: Theme.spaceXs
            // the open tab is as wide as its name; the others share what's left
            property real openWidth: 0
            readonly property real cell: (width - openWidth - spacing * (root.tabs.length - 1)) / (root.tabs.length - 1)

            Repeater {
                model: root.tabs
                ChoiceFace {
                    id: tab
                    required property var modelData
                    readonly property bool open: modelData.page === root.current
                    width: open ? face.implicitWidth + Theme.spaceL * 2 : strip.cell
                    height: Theme.rowHeight
                    on: open
                    hot: tabMouse.containsMouse
                    Binding { when: tab.open; target: strip; property: "openWidth"; value: face.implicitWidth + Theme.spaceL * 2; restoreMode: Binding.RestoreNone }

                    Row {
                        id: face
                        anchors.centerIn: parent
                        spacing: Theme.spaceS
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.icon
                            color: tab.open || tab.hot ? tab.ink : Theme.subtext
                            font.family: Theme.fontIcon
                            font.pixelSize: Theme.fontIconSize
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tab.open
                            text: tab.modelData.name
                            color: tab.ink
                            font.family: Theme.textFont(QsWindow.window)
                            font.weight: Theme.bodyWeight(QsWindow.window)
                            font.pixelSize: Theme.fontBody
                        }
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cc.page = tab.modelData.page
                    }
                }
            }
        }
    }

    FlyoutDivider {}
}
