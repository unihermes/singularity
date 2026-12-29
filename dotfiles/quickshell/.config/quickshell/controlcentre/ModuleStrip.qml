// Bar modules as icons in joined strips: as many lines as they need, each
// running the full width with its cells sharing it evenly. Dim is hidden;
// a click hides or shows one.
import QtQuick
import Quickshell
import "../services"
import "../controls"

Column {
    id: root
    property var keys: []
    // the module under the pointer, "" for none
    property string hovered: ""

    readonly property int perLine: Math.max(6, Math.floor(width / (Theme.rowHeightTall * 1.3)))
    // shared out so no line is more than one short of another
    readonly property var lines: {
        var out = [], n = Math.ceil(keys.length / perLine)
        for (var i = 0, at = 0; i < n; i++) {
            var take = Math.ceil((keys.length - at) / (n - i))
            out.push(keys.slice(at, at + take))
            at += take
        }
        return out
    }

    width: parent ? parent.width : 0
    spacing: Theme.spaceXs

    Repeater {
        model: root.lines

        ControlBox {
            id: strip
            required property var modelData
            readonly property int inset: Theme.sectionDepth
            width: root.width
            height: Theme.rowHeightTall + Theme.spaceS

            Repeater {
                model: strip.modelData

                Rectangle {
                    id: cell
                    required property string modelData
                    required property int index
                    readonly property bool first: index === 0
                    readonly property bool last: index === strip.modelData.length - 1
                    readonly property real corner: Math.max(0, strip.radius - strip.inset)
                    readonly property real share: (strip.width - strip.inset * 2) / strip.modelData.length
                    // whole pixels, so the lines between cells stay sharp
                    x: strip.inset + Math.round(index * share)
                    width: strip.inset + Math.round((index + 1) * share) - x
                    y: strip.inset
                    height: strip.height - strip.inset * 2
                    color: mouse.containsMouse ? Theme.hoverFill : "transparent"
                    topLeftRadius: first ? corner : 0
                    bottomLeftRadius: first ? corner : 0
                    topRightRadius: last ? corner : 0
                    bottomRightRadius: last ? corner : 0

                    Rectangle {
                        visible: !cell.first
                        width: Theme.borderWidth
                        height: parent.height
                        color: Theme.sectionLine
                    }
                    Text {
                        anchors.centerIn: parent
                        text: (Settings.widgetMeta[cell.modelData] || { icon: "" }).icon
                        opacity: Settings.widgetVisible(cell.modelData) ? 1 : 0.4
                        color: mouse.containsMouse ? Theme.textStrong : Theme.text
                        font.family: Theme.fontIcon
                        font.weight: Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontIconSize
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: {
                            if (containsMouse) root.hovered = cell.modelData
                            else if (root.hovered === cell.modelData) root.hovered = ""
                        }
                        onClicked: Settings.setWidgetVisible(cell.modelData, !Settings.widgetVisible(cell.modelData))
                    }
                }
            }
        }
    }
}
