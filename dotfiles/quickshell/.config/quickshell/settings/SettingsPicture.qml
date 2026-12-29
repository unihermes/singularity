// A picture of what a section sets (the lock screen, where popups land), on a
// full-width stage above the section's rows. The picture goes in as the
// child, centred in the stage's padding.

import QtQuick
import "../services"
import "../controls"

ControlBox {
    id: root

    default property alias picture: stage.data
    property int pad: Theme.spaceL

    width: parent ? parent.width : 0
    height: Theme.fit(230)
    radius: Theme.sectionRadius
    ground: Theme.fieldFill

    Item {
        id: stage
        anchors.fill: parent
        anchors.margins: root.pad
    }
}
