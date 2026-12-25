// A window in the workspace overview: a click focuses it, a drag onto a
// miniature moves it there (hand-rolled).

import QtQuick

MouseArea {
    id: root
    // WorkspaceOverlay
    required property var overview
    // the window, and the workspace it is on
    required property var toplevel
    required property var home

    readonly property bool dragging: overview.dragging === toplevel

    anchors.fill: parent
    hoverEnabled: true
    preventStealing: true
    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

    property real pressX: 0
    property real pressY: 0

    onPressed: mouse => {
        pressX = mouse.x
        pressY = mouse.y
    }

    onPositionChanged: mouse => {
        if (!pressed) return
        // A few pixels of slop so a click with a shaky hand stays a click.
        if (overview.dragging === null
            && Math.abs(mouse.x - pressX) < 6
            && Math.abs(mouse.y - pressY) < 6) return
        const p = mapToItem(null, mouse.x, mouse.y)
        const target = overview.targetAt(p)
        overview.dragPoint = p
        overview.dragging = toplevel
        overview.dropTarget = target === home ? null : target
    }

    onReleased: {
        const dragged = dragging, target = overview.dropTarget
        overview.dropTarget = null
        overview.dragging = null
        if (!dragged) overview.focusWindow(toplevel)
        else if (target !== null) overview.moveWindow(toplevel, target)
    }

    onCanceled: {
        overview.dragging = null
        overview.dropTarget = null
    }
}
