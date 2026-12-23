// The thick lines along the top and bottom of a filled background in
// Terminal's bar, so the colour stops short of the bar's edges. Fills its
// parent, over the parent's own ground.

import QtQuick
import "../services"

Item {
    id: root

    // the accent, for a level module that's open
    property bool lit: false
    // a step over the bar, and another over a hover fill, which is that grey itself
    readonly property color ink: lit ? Theme.headingMarkColor
        : parent && Qt.colorEqual(parent.color, Theme.overlay) ? Theme.border : Theme.overlay

    anchors.fill: parent
    visible: Theme.textBar

    // each a strip of the parent's own shape, so the line follows its corners
    Repeater {
        model: 2

        Item {
            id: edge
            required property int index
            y: index * (root.height - height)
            width: root.width
            height: Theme.blockLine
            clip: true

            Rectangle {
                y: -edge.y
                width: root.width
                height: root.height
                radius: root.parent ? root.parent.radius : 0
                color: root.ink
            }
        }
    }
}
