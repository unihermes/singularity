// A Settings dropdown: a box with the current value and a DropdownMenu of
// every choice (above when near the bottom), in a window-wide overlay so
// the page's Flickable can't cut it off.
//
//   SettingsDropdown {
//       anchors.right: parent.right
//       model: ["a", "b"]
//       current: Settings.thing
//       labelFor: v => Settings.choiceLabel(v)
//       onPicked: v => Settings.set("thing", v)
//   }

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    property var model: []
    property var current
    // how a choice reads; also what the box shows for the current one
    property var labelFor: v => String(v)
    // a choice's font, for a list of fonts set in themselves
    property var fontFor: v => Theme.textFont(QsWindow.window)
    // draws a choice in place of its label; the Loader it's in holds `value`
    property Component labelItem: null
    // an image source before a choice and in the box (an app's icon)
    property var iconFor: v => ""
    // an icon-font glyph before a choice and in the box
    property var glyphFor: v => ""
    // a choice's colour strip (a look's palette), in the box and the list
    property var swatchesFor: v => []
    // what the box shows when nothing in the model is current
    property string placeholder: "Choose…"
    property int maxRows: 8
    property bool open: false

    signal picked(var value)

    readonly property int currentIndex: {
        for (var i = 0; i < model.length; i++)
            if (model[i] === current) return i
        return -1
    }

    implicitWidth: Theme.fit(240)
    width: implicitWidth
    height: box.height
    opacity: enabled ? 1 : 0.5

    onEnabledChanged: if (!enabled) open = false

    // the window's root item, which the overlay fills; null only while the
    // field is being built, before it belongs to a window
    readonly property var overlayHost: root.Window ? root.Window.contentItem : null

    property bool upward: false

    // Measured against the window, less its pads, so the list keeps the
    // same margin from the edge the window's own panel does.
    function place() {
        if (!overlayHost) return
        var p = root.mapToItem(overlayHost, 0, 0)
        var pad = Theme.windowPad + Theme.panelPad
        var below = (root.Window.height || 0) - (p.y + root.height) - pad
        var above = p.y - pad
        upward = below < menu.menuHeight && above > below
        menu.menuX = p.x
        menu.menuY = upward ? p.y - menu.menuHeight - Theme.spaceXs
                            : p.y + root.height + Theme.spaceXs
    }

    onOpenChanged: if (open) place()

    Rectangle {
        id: box
        width: parent.width
        height: Theme.rowHeight
        readonly property color edge: root.open ? Theme.strokeFocus
            : boxMouse.containsMouse ? Theme.strokeHover : Theme.stroke
        radius: Theme.radiusInner
        color: Theme.frameNone ? Theme.overlay : Theme.fieldFill
        border.width: Theme.controlBorder(edge)
        border.color: Theme.controlStroke(edge)

        ControlEdge { stroke: box.edge; sunken: true; radius: box.radius }

        Image {
            id: boxIcon
            readonly property string src: root.currentIndex >= 0 ? root.iconFor(root.current) || "" : ""
            visible: src !== ""
            x: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            width: visible ? Theme.fontBody : 0
            height: width
            sourceSize: Qt.size(Theme.fontBody * 2, Theme.fontBody * 2)
            source: src
        }

        Text {
            id: boxGlyph
            readonly property string g: root.currentIndex >= 0 ? root.glyphFor(root.current) || "" : ""
            visible: g !== ""
            x: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            width: visible ? Theme.fontIconSize : 0
            horizontalAlignment: Text.AlignHCenter
            text: g
            color: Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }

        Text {
            anchors.left: boxIcon.visible ? boxIcon.right : boxGlyph.visible ? boxGlyph.right : parent.left
            anchors.leftMargin: boxIcon.visible || boxGlyph.visible ? Theme.spaceM : Theme.spaceL
            anchors.right: boxSwatches.left
            anchors.rightMargin: Theme.spaceS
            anchors.verticalCenter: parent.verticalCenter
            visible: boxItem.sourceComponent === null
            elide: Text.ElideRight
            text: root.currentIndex >= 0 ? root.labelFor(root.current) : root.placeholder
            color: root.currentIndex >= 0 ? Theme.textStrong : Theme.subtext
            font.family: root.currentIndex >= 0 ? root.fontFor(root.current) : Theme.textFont(QsWindow.window)
            font.pixelSize: Theme.fontBody
        }

        Loader {
            id: boxItem
            readonly property var value: root.current
            anchors.left: parent.left
            anchors.leftMargin: Theme.spaceL
            anchors.right: boxSwatches.left
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: root.currentIndex >= 0 ? root.labelItem : null
        }

        Swatches {
            id: boxSwatches
            anchors.right: chevron.left
            anchors.rightMargin: width > 0 ? Theme.spaceM : 0
            anchors.verticalCenter: parent.verticalCenter
            colours: root.currentIndex >= 0 ? root.swatchesFor(root.current) : []
        }

        Text {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            text: root.open ? "󰅃" : "󰅀"
            color: Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }

        MouseArea {
            id: boxMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.open = !root.open
        }
    }

    DropdownMenu {
        id: menu
        owner: root
        overlayHost: root.overlayHost
        open: root.open
        model: root.model
        currentIndex: root.currentIndex
        labelFor: root.labelFor
        labelItem: root.labelItem
        fontFor: root.fontFor
        iconFor: root.iconFor
        glyphFor: root.glyphFor
        swatchesFor: root.swatchesFor
        maxRows: root.maxRows
        onPicked: v => root.picked(v)
        onDismissed: root.open = false
    }
}
