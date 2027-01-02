// A flyout's pages as icon tabs on one line, the open one wider with its
// name (ChoiceFace). `count` follows a tab's icon or name while it has one.
//
//   PageTabs {
//       model: [{ value: "output", icon: "󰕾", text: "Output" },
//               { value: "apps", icon: "󰀻", text: "Apps", count: 2 }]
//       current: root.tab
//       onPicked: v => root.tab = v
//   }

import Quickshell
import QtQuick
import "../services"

Item {
    id: root

    // [{ value, icon, text, count }]; no count for none, 0 or ""
    property var model: []
    property var current
    signal picked(var value)

    // stands between a sectioned flyout's frames, clear of them
    readonly property bool isSectionBreak: true
    readonly property bool sectioned: {
        for (var p = parent; p; p = p.parent)
            if (p.sectioned !== undefined) return p.sectioned === true
        return false
    }
    readonly property int clear: sectioned && Theme.sectionFramed ? Theme.spaceS : 0

    // Solid and Islands sink the tabs in a track
    readonly property int pad: Theme.controlStyle === "solid" ? Theme.spaceXs : 0
    width: parent ? parent.width : 0
    implicitHeight: Theme.rowHeight + (pad + clear) * 2

    Rectangle {
        y: root.clear
        width: parent.width
        height: Theme.rowHeight + root.pad * 2
        radius: Theme.radius
        color: root.pad > 0 ? Theme.meterTrack : "transparent"
    }

    Row {
        id: strip
        x: root.pad
        y: root.clear + root.pad
        width: parent.width - root.pad * 2
        spacing: Theme.spaceXs
        // the open tab is as wide as its name; the others share what's left
        property real openWidth: 0
        readonly property real cell: (width - openWidth - spacing * (root.model.length - 1)) / Math.max(1, root.model.length - 1)

        Repeater {
            model: root.model
            ChoiceFace {
                id: tab
                required property var modelData
                readonly property bool open: modelData.value === root.current
                readonly property real hug: face.implicitWidth + Theme.spaceL * 2
                width: open ? hug : strip.cell
                height: Theme.rowHeight
                on: open
                hot: tabMouse.containsMouse
                Binding { when: tab.open; target: strip; property: "openWidth"; value: tab.hug; restoreMode: Binding.RestoreNone }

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
                        text: tab.modelData.text
                        color: tab.ink
                        font.family: Theme.textFont(QsWindow.window)
                        font.weight: Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontBody
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !!tab.modelData.count
                        text: tab.modelData.count || ""
                        color: tab.open || tab.hot ? tab.ink : Theme.subtext
                        font.family: Theme.textFont(QsWindow.window)
                        font.weight: Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontSmall
                    }
                }
                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!tab.open) root.picked(tab.modelData.value)
                }
            }
        }
    }
}
