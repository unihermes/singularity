// The foot of the Control Centre's tabbed homes, under every page: the ways out as
// an icon strip.
import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    width: parent.width
    spacing: Theme.flyoutSpacing

    FlyoutDivider {}
    Row {
        id: strip
        width: parent.width
        Repeater {
            id: ways
            model: [
                { icon: "󰀻", name: "Apps", act: "apps" },
                { icon: "󰹑", name: "Screenshot", act: "screenshot" },
                { icon: "󰒓", name: "Settings", act: "settings" },
                { icon: "󰌾", name: "Lock", act: "lock" },
            ]
            IconButton {
                id: way
                required property var modelData
                width: strip.width / ways.count
                height: Theme.rowHeightTall
                icon: modelData.icon
                onClicked: root.cc.go(modelData.act)
                HoverHandler { onHoveredChanged: root.cc.point(way.modelData.name, hovered) }
            }
        }
    }
}
