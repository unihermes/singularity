// One of a set of choices as a row: a ring (filled when chosen), the
// choice's icon, its name over what it does; the whole row picks it.

import QtQuick
import "../services"

SettingsField {
    id: root

    property bool selected: false
    property string glyph: ""

    clickable: enabled

    leading: Row {
        spacing: Theme.spaceM

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.fit(18)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: root.selected ? 2 : Theme.borderWidth
            border.color: root.selected ? Theme.accent : Theme.muted

            Rectangle {
                visible: root.selected
                anchors.centerIn: parent
                width: Math.round(parent.width / 2)
                height: width
                radius: width / 2
                color: Theme.accent
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph !== ""
            width: Theme.iconCell
            horizontalAlignment: Text.AlignHCenter
            text: root.glyph
            color: root.selected && Theme.hasAccent ? Qt.lighter(Theme.accent, 1.4) : Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }
    }
}
