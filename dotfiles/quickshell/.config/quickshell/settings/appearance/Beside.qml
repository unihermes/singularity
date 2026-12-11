// A section's picture (PanelArt of `kind`) on a stage over its settings:
// put the fields inside. `side` puts the picture left of the fields, top-aligned, without the stage's outline.

import QtQuick
import "../../services"
import ".."

Grid {
    id: bs
    property string kind: ""
    property bool side: false
    default property alias rows: col.data
    width: parent ? parent.width : 0
    columns: side ? 2 : 1
    spacing: Theme.spaceM

    SettingsPicture {
        width: bs.side ? Math.round(bs.width * 0.4) : bs.width
        height: bs.side ? Math.round(width * 0.72) : Theme.fit(230)
        pad: bs.side ? 0 : Theme.spaceL
        color: bs.side ? "transparent" : Theme.controlFill(Theme.surface)
        border.width: bs.side ? 0 : Theme.borderWidth
        PanelArt {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            kind: bs.kind
            width: Math.min(parent.width, Math.round(parent.height / 0.72))
            height: Math.round(width * 0.72)
        }
    }
    Column {
        id: col
        width: bs.side ? bs.width - Math.round(bs.width * 0.4) - bs.spacing : bs.width
        spacing: Theme.spaceM
    }
}
