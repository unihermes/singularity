// A miniature of one workspace in the overview: its windows drawn where they
// sit on its monitor, as an icon each or (`previews`) their pictures. A
// click on it is `picked`; with `movable` its windows take clicks and drags
// of their own.

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../services"

ClippingRectangle {
    id: root

    // WorkspaceOverlay, and which of its cards this is
    required property var overview
    required property var card
    property bool current: false
    property bool previews: false
    property bool movable: false
    signal picked()

    readonly property var mon: overview.monitorBox(card.ws)
    readonly property real k: width / mon.w
    readonly property bool isDropTarget: overview.dropTarget !== null && overview.dropTarget === card.target

    height: Math.round(width * mon.h / mon.w)
    radius: Theme.radiusInner
    color: Theme.base

    // the wallpaper, quietened under icons so they read over it
    Image {
        anchors.fill: parent
        source: Wallpaper.current !== "" ? "file://" + Wallpaper.current : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 320
        opacity: root.previews ? 1 : 0.35
    }

    // behind the windows, so a click on a movable one focuses it instead
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked()
    }

    Repeater {
        model: ScriptModel { values: root.card.windows }

        Rectangle {
            id: win
            required property var modelData
            readonly property string cls: (modelData.lastIpcObject || {}).class || ""
            readonly property var place: root.overview.placeOf(modelData, root.mon)
            readonly property bool lit: drag.item !== null && drag.item.containsMouse
            x: Math.round(place.x * root.k)
            y: Math.round(place.y * root.k)
            z: place.stack
            width: Math.max(Theme.fs(18), Math.round(place.w * root.k))
            height: Math.max(Theme.fs(18), Math.round(place.h * root.k))
            radius: Theme.radiusSmall
            opacity: root.overview.dragging === modelData || place.hidden ? 0.4 : 1
            color: lit ? Theme.overlay : Theme.surface
            border.width: Theme.borderWidth
            border.color: lit ? Theme.strokeHover : Theme.stroke

            OverviewIcon {
                anchors.centerIn: parent
                visible: !shot.hasContent
                toplevel: win.modelData
            }

            ScreencopyView {
                id: shot
                anchors.fill: parent
                captureSource: root.previews && win.modelData.wayland ? win.modelData.wayland : null
                live: false
                constraintSize: Qt.size(width, height)
                // shrunk in steps, or fine text breaks up into specks
                layer.enabled: hasContent
                layer.smooth: true
                layer.mipmap: true
                layer.textureSize: Qt.size(Math.ceil(width * 4), Math.ceil(height * 4))
            }

            Loader {
                id: drag
                anchors.fill: parent
                active: root.movable
                sourceComponent: OverviewDrag {
                    overview: root.overview
                    toplevel: win.modelData
                    home: root.card.target
                }
            }
        }
    }

    // the current one and a drop target light; hover outlines
    Rectangle {
        anchors.fill: parent
        z: 10000
        radius: root.radius
        color: "transparent"
        border.width: root.isDropTarget || root.current ? 2 : Theme.borderWidth
        border.color: root.isDropTarget ? (root.previews ? Theme.bright : Theme.accent)
            : root.current ? Theme.selectedStroke
            : mouse.containsMouse ? Theme.strokeHover : Theme.border
    }
}
