// Terminal's level popup: the icon, twenty blocks of 5% each, how far this
// run of changes has moved it, and the level as a figure. The blocks gained
// are lighter, the ones lost dim. Muted keeps the level, in grey.

import Quickshell
import QtQuick
import "../services"

Row {
    id: root

    property string icon: ""
    property int level: 0
    // the level this run of changes started at
    property int from: level
    property bool muted: false

    readonly property int change: muted ? 0 : level - from
    readonly property color fill: muted ? Theme.muted : Theme.meterFill

    spacing: Theme.spaceL

    // the widest each figure gets, so nothing moves as they change
    TextMetrics {
        id: figureSize
        font: figure.font
        text: "Muted"
    }
    TextMetrics {
        id: changeSize
        font: changed.font
        text: "+100"
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        color: Theme.text
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontLead
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceXs

        Repeater {
            model: 20

            Rectangle {
                id: block
                required property int index
                readonly property int start: index * 5
                readonly property real fraction: Math.max(0, Math.min(1, (root.level - start) / 5))
                readonly property bool gained: root.change > 0 && start + 5 > root.from
                readonly property bool lost: root.change < 0 && start < root.from

                width: Theme.fs(8)
                height: Theme.fs(18)
                radius: Theme.radiusCell
                color: lost ? Qt.tint(Theme.meterTrack, Qt.alpha(root.fill, 0.45)) : Theme.meterTrack

                Rectangle {
                    width: Math.round(parent.width * block.fraction)
                    height: parent.height
                    radius: parent.radius
                    color: block.gained ? Qt.tint(root.fill, Qt.alpha(Theme.textStrong, 0.45)) : root.fill
                }
            }
        }
    }

    Text {
        id: changed
        anchors.verticalCenter: parent.verticalCenter
        width: Math.ceil(changeSize.advanceWidth) + 1
        horizontalAlignment: Text.AlignRight
        text: root.change === 0 ? "" : (root.change > 0 ? "+" : "−") + Math.abs(root.change)
        color: Theme.subtext
        font.family: Theme.textFont(QsWindow.window)
        font.pixelSize: Theme.fontSmall
    }

    Text {
        id: figure
        anchors.verticalCenter: parent.verticalCenter
        width: Math.ceil(figureSize.advanceWidth) + 1
        horizontalAlignment: Text.AlignRight
        text: root.muted ? "Muted" : root.level + "%"
        color: Theme.textStrong
        font.family: Theme.textFont(QsWindow.window)
        font.pixelSize: Theme.fontLead
        font.bold: true
    }
}
