// The last row of a Control Centre device page: on to that page in Settings.
import QtQuick
import "../services"

Column {
    id: root
    required property var cc
    required property string target
    required property string label
    // the hairline over it; off where nothing sits above
    property bool rule: true

    width: parent ? parent.width : 0
    spacing: Theme.spaceS

    FlyoutDivider { visible: root.rule }
    FlyoutRow {
        leadingIcon: "󰒓"
        label: root.label
        trailing: "󰁔"
        onActivated: root.cc.scope.openSettings(root.target)
    }
}
