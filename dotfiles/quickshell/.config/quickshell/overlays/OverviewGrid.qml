// The workspace overview as a panel of miniatures: Grid (three across) or
// One row. Laid out as the launcher is: a heading with the key hints, then
// the body.

import Quickshell
import QtQuick
import "../services"
import "../controls"

PanelFrame {
    id: root
    // WorkspaceOverlay
    required property var overview
    readonly property bool strip: Theme.overviewLayout === "strip"
    readonly property var cards: overview.cards

    anchors.centerIn: parent
    width: body.implicitWidth + Theme.panelPad * 4
    height: body.implicitHeight + Theme.panelPad * 4

    // the miniature under a point of the window, as its target
    function targetAt(p) {
        const at = grid.mapFromItem(null, p.x, p.y)
        const c = grid.childAt(at.x, at.y)
        return c && c.card ? c.card.target : null
    }
    function pick(target) {
        overview.jump(target)
        overview.requestClose()
    }

    Absorber {}

    Column {
        id: body
        x: Theme.panelPad * 2
        y: Theme.panelPad * 2
        spacing: Theme.spaceL

        FlyoutHeading {
            width: grid.width
            text: "WORKSPACES"
            hints: ["1-" + Math.min(9, root.overview.workspaceCount) + " jump", "Drag a window to move it", "Esc close"]
        }

        Grid {
            id: grid
            columns: root.strip ? root.cards.length : Math.min(3, root.cards.length)
            spacing: Theme.spaceL

            Repeater {
                model: root.cards

                Column {
                    id: cell
                    required property var modelData
                    readonly property var card: modelData
                    readonly property bool isFocused: root.overview.isFocused(card)
                    // a row of every miniature has to fit the screen
                    readonly property real shrink: root.strip
                        ? Math.min(1, (root.overview.width * 0.9 / root.cards.length - grid.spacing) / Theme.fs(260)) : 1
                    spacing: Theme.spaceS

                    OverviewThumb {
                        id: shot
                        width: Math.round(Theme.fs(260) * cell.shrink)
                        overview: root.overview
                        card: cell.card
                        current: cell.isFocused
                        movable: true
                        onPicked: root.pick(cell.card.target)
                    }

                    // the name and how many windows, under it
                    Text {
                        width: shot.width
                        elide: Text.ElideRight
                        text: cell.card.title + (cell.card.windows.length > 0
                            ? " · " + cell.card.windows.length + (cell.card.windows.length === 1 ? " window" : " windows") : "")
                        color: cell.isFocused ? Theme.textStrong : cell.card.windows.length > 0 ? Theme.text : Theme.subtext
                        font.family: Theme.textFont(QsWindow.window)
                        font.weight: cell.isFocused ? Theme.strongWeight(QsWindow.window) : Theme.bodyWeight(QsWindow.window)
                        font.pixelSize: Theme.fontSmall
                    }
                }
            }
        }
    }

    // the dragged window's icon under the pointer
    Rectangle {
        parent: root.parent
        visible: root.overview.dragging !== null
        x: root.overview.dragPoint.x - width / 2
        y: root.overview.dragPoint.y - height / 2
        width: Theme.fontTitle * 2
        height: width
        radius: Theme.radiusInner
        color: Theme.surface
        border.width: Theme.borderWidth
        border.color: Theme.accent

        OverviewIcon {
            anchors.centerIn: parent
            toplevel: root.overview.dragging
        }
    }
}
