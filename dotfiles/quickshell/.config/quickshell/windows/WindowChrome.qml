// The ground of a standalone window (Settings, System), Escape to go
// back or close it, and the arrow keys (KeyNav). Declared first in the window so the content draws over it; the title
// row is WindowHeader.qml.

import QtQuick
import "../controls"

Item {
    id: root

    // the FloatingWindow this dresses; needs close()
    required property var window
    // takes Escape; focus it after anything else in the window had focus
    readonly property alias keySink: keySink
    // asked first on Escape (back to Home from a page); true if it took it
    property var goBack: null
    // where the arrow keys start: the page, not the pages beside it
    property alias keyHome: keyNav.home

    anchors.fill: parent

    // Hyprland shadows the window itself
    PanelFrame { anchors.fill: parent; shadowed: false }

    // Escape anywhere in the window. A text field with focus takes Escape
    // itself (to clear, or to close an editor), so this only fires when
    // nothing more local wanted it.
    Item {
        id: keySink
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: event => {
            if (!keyNav.handle(event) && (!root.goBack || !root.goBack())) root.window.close()
        }
        Keys.onPressed: event => event.accepted = keyNav.handle(event)
    }

    KeyNav {
        id: keyNav
        parent: root.parent
        scope: root.parent
        sink: keySink
        live: root.window.visible
    }
}
