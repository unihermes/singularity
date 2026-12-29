// A small label under what the pointer rests on: what a bare glyph does, and
// its key. One serves a whole panel, laid over it (`anchors.fill`); each
// button reports its hover with point().
import QtQuick
import "../services"

Item {
    id: root

    property Item target: null
    property string text: ""
    property point at: Qt.point(0, 0)

    function point(item, on, words) {
        if (on) {
            target = item
            text = words
            at = item.mapToItem(root, item.width, item.height)
            rest.restart()
        } else if (target === item) {
            target = null
            rest.stop()
        }
    }

    z: 45

    Timer { id: rest; interval: 350 }

    ControlBox {
        visible: root.target !== null && !rest.running
        width: label.implicitWidth + Theme.spaceM * 2
        height: label.implicitHeight + Theme.spaceS * 2
        x: Math.max(Theme.spaceS, Math.min(root.width - width - Theme.spaceS, root.at.x - width))
        y: root.at.y + Theme.spaceXs
        edge: Theme.strokeHover
        ground: Theme.overlay

        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            color: Theme.textStrong
            font.family: Theme.fontText
            font.weight: Theme.weightBody
            font.pixelSize: Theme.fontCaption
        }
    }
}
