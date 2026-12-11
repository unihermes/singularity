// A rounded card holding a list of flat QuickRows; hidden while it has none.

import QtQuick
import "../services"

Rectangle {
    default property alias content: list.data

    width: parent ? parent.width : implicitWidth
    height: list.height
    visible: list.height > 0
    radius: Theme.fs(16)
    color: Theme.overlay
    clip: true

    Column {
        id: list
        width: parent.width
    }
}
