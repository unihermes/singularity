// A window's app icon in the workspace overview, or a glyph for one with none.

import Quickshell.Widgets
import QtQuick
import "../services"

Item {
    id: root
    required property var toplevel
    readonly property string cls: toplevel && toplevel.lastIpcObject ? toplevel.lastIpcObject.class || "" : ""
    readonly property string path: Apps.iconForClass(cls)

    implicitWidth: Theme.fontTitle
    implicitHeight: Theme.fontTitle

    IconImage {
        anchors.fill: parent
        visible: root.path !== ""
        source: root.path
    }
    Text {
        anchors.centerIn: parent
        visible: root.path === ""
        text: Apps.glyphForWindow(root.cls, root.toplevel ? root.toplevel.title : "")
        color: Theme.subtext
        font.family: Theme.fontIcon
        font.pixelSize: Theme.fontIconSize
    }
}
