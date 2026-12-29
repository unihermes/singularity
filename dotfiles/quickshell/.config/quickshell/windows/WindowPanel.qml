// One framed panel inside a standalone window: the sections list or the
// open page in Settings and System. A faint surface tint over the window's
// ground, edged in the frame style like every other panel (PanelFrame),
// rounded like the sections it holds: inside the window's corner, never
// rounder than it.

import QtQuick
import "../services"
import "../controls"

PanelFrame {
    ground: Theme.panelTint
    section: true
    radius: Theme.sectionRadius
    // see-through, and inside a window that has its own
    shadowed: false
}
