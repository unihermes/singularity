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

    Rectangle { width: parent.width; height: Theme.blockLine; color: root.ink }
    Rectangle { y: parent.height - height; width: parent.width; height: Theme.blockLine; color: root.ink }
}
