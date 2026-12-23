// The top of Terminal's Control Centre, over every page: the account line,
// then the pages as icon tabs, the open one on an accent block with its name.
// Pointing at a tab, a bar module or a foot button (CcFoot) names it in the
// account line.
import Quickshell
import QtQuick
import "../services"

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
            text: root.cc.hint !== "" ? root.cc.hint : "up " + root.cc.uptime
            color: Theme.subtext
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontBody
        }
    }

    Row {
        id: strip
        width: parent.width
        spacing: Theme.spaceXs
        // the open tab is as wide as its name; the others share what's left
        property real openWidth: 0
        readonly property real cell: (width - openWidth - spacing * (root.tabs.length - 1)) / (root.tabs.length - 1)

        Repeater {
            model: root.tabs
            Rectangle {
                id: tab
                required property var modelData
                readonly property bool open: modelData.page === root.current
                width: open ? face.implicitWidth + Theme.spaceL * 2 : strip.cell
                height: Theme.rowHeight
                radius: Theme.radiusInner
                color: open ? Theme.accent : tabMouse.containsMouse ? Theme.hoverFill : "transparent"
                Binding { when: tab.open; target: strip; property: "openWidth"; value: face.implicitWidth + Theme.spaceL * 2; restoreMode: Binding.RestoreNone }

                Row {
                    id: face
                    anchors.centerIn: parent
                    spacing: Theme.spaceS
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.icon
                        color: tab.open ? Theme.textOnAccent : tabMouse.containsMouse ? Theme.textStrong : Theme.subtext
                        font.family: Theme.fontIcon
                        font.pixelSize: Theme.fontIconSize
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: tab.open
                        text: tab.modelData.name
                        color: Theme.textOnAccent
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
                    onContainsMouseChanged: root.cc.point(tab.modelData.name, containsMouse)
                    onClicked: root.cc.page = tab.modelData.page
                }
            }
        }
    }

    FlyoutDivider {}
}
