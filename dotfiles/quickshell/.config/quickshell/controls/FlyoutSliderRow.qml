// A number setting as a slider, label and value over it. `step` snaps;
// Slider's 0..100 maps onto minimum..maximum. `live: false` commits on
// release (Font Size, which rescales the panel mid-drag).

import QtQuick
import Quickshell
import "../services"

Column {
    id: root

    property string label: ""
    property real value: 0
    property real minimum: 0
    property real maximum: 100
    property real step: 1
    property string suffix: ""
    property bool enabled: true
    property bool live: true
    // named points under the slider (Slider.qml's `marks`), in this row's units
    property var marks: []
    // the slider short, beside the value on the label's line, for a row
    // that doesn't need a full-width track's precision
    property bool inline: false
    property int inlineWidth: 80
    // the same in pixels already scaled, to line up with other controls
    property real controlWidth: 0

    // fired while dragging (on release when !live), already snapped and clamped
    signal moved(real value)

    // the value mid-drag when !live; NaN otherwise
    property real pending: NaN
    readonly property real shown: isNaN(pending) ? value : pending

    width: parent ? parent.width : 0
    spacing: 0
    opacity: enabled ? 1 : 0.5

    Item {
        width: parent.width
        height: Theme.rowHeight

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: Theme.text
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontBody
        }

        Text {
            anchors.right: root.inline ? track.left : parent.right
            anchors.rightMargin: root.inline ? Theme.spaceM : 0
            anchors.verticalCenter: parent.verticalCenter
            // a named point reads as its name
            text: {
                var m = root.marks.find(m => m.at === root.shown)
                return m ? m.label : root.shown + root.suffix
            }
            color: Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.bodyWeight(QsWindow.window)
            font.pixelSize: Theme.fontBody
        }

        // the track sits here when inline, under the line otherwise
        Item {
            id: track
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: root.inline ? (root.controlWidth > 0 ? root.controlWidth : Theme.fit(root.inlineWidth)) : 0
            height: slider.height
        }
    }

    Slider {
        id: slider
        parent: root.inline ? track : root
        width: root.inline ? track.width : root.width
        enabled: root.enabled
        marks: root.marks.map(m => ({
            at: (m.at - root.minimum) / Math.max(1, root.maximum - root.minimum) * 100,
            label: m.label,
        }))
        value: (root.shown - root.minimum) / Math.max(1, root.maximum - root.minimum) * 100
        onMoved: pct => {
            var v = root.minimum + (root.maximum - root.minimum) * pct / 100
            v = Math.round(v / root.step) * root.step
            v = Math.max(root.minimum, Math.min(root.maximum, v))
            if (!root.live) root.pending = v
            else if (v !== root.value) root.moved(v)
        }
        onReleased: {
            var v = root.pending
            root.pending = NaN
            if (!isNaN(v) && v !== root.value) root.moved(v)
        }
    }
}
