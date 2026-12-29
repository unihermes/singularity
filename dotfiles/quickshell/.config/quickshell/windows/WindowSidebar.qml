// The pages beside an open page (Settings, System): each group under its
// heading, a row per page (its icon, name and what it's set to or reading
// now, on one line), the open one on a pill.
//
// A group with no heading is just its rows.
// groups: [{ heading, items: [{ id, icon, label, line, lineColor }] }]

import QtQuick
import "../services"
import "../settings"
import "../controls"

Item {
    id: root

    property var groups: []
    // the open page's id
    property string current: ""

    signal selected(string id)

    // the open page's row stays on screen, however it was opened
    onCurrentChanged: Qt.callLater(reveal, current)

    // scrolls to a page's row, with the heading for a group's first; before
    // there is a height to scroll in, flick calls it again
    function reveal(id) {
        if (flick.height <= 0) return
        for (var g = 0; g < groupRep.count; g++) {
            var rows = groupRep.itemAt(g).rowRepeater
            for (var r = 0; r < rows.count; r++) {
                var row = rows.itemAt(r)
                if (row.pageId !== id) continue
                var y = row.mapToItem(col, 0, 0).y
                var top = r === 0 ? groupRep.itemAt(g).y : y
                if (top < flick.contentY) flick.contentY = top
                else if (y + row.height > flick.contentY + flick.height) flick.contentY = y + row.height - flick.height
                return
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.rightMargin: Theme.scrollGutter
        contentHeight: col.implicitHeight
        onHeightChanged: Qt.callLater(root.reveal, root.current)
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: flick.width
            spacing: Theme.spaceS

            Repeater {
                id: groupRep
                model: root.groups

                Column {
                    id: group
                    required property var modelData
                    property Item rowRepeater: rows
                    width: col.width
                    spacing: 0

                    FlyoutHeading { visible: text !== ""; width: parent.width; text: group.modelData.heading.toUpperCase() }

                    Repeater {
                        id: rows
                        model: group.modelData.items

                        SettingsSectionRow {
                            required property var modelData
                            readonly property string pageId: modelData.id
                            icon: modelData.icon
                            label: modelData.label
                            blurb: modelData.line
                            blurbColor: modelData.lineColor
                            current: root.current === modelData.id
                            oneLine: true
                            onClicked: root.selected(modelData.id)
                        }
                    }
                }
            }
        }
    }

    ScrollBar {
        anchors.right: parent.right
        visible: flick.interactive
        flickable: flick
    }
}
