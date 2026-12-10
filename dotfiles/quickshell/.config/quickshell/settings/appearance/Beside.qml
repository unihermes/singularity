// A section's picture (PanelArt of `kind`) on a stage over its settings:
// put the fields inside.

import QtQuick
import "../../services"
import ".."

Column {
    id: bs
    property string kind: ""
    default property alias rows: col.data
    width: parent ? parent.width : 0
    spacing: Theme.spaceM

    SettingsPicture {
        PanelArt {
            anchors.centerIn: parent
            kind: bs.kind
            height: parent.height
            width: Math.round(height / 0.72)
        }
    }
    Column {
        id: col
        width: bs.width
        spacing: Theme.spaceM
    }
}
