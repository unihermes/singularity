// The one on/off control (named choices are FlyoutSegmented).
//
// Each style draws its own (Theme.style):
//   channel    no knob: a dark well, filled with the accent inside its
//              groove when on
//   double     a stroked box with a square knob that turns accent
//   solid      a fat pill with a white knob
//   glass      a frosted track, the knob glowing when on
//   rail       a rule with an upright marker, accent when on
//   flat       a pill outlined in the text colour, round knob; on, the
//              accent with a white knob
//
// `interactive: false` for a switch inside a row that takes the click
// itself (FlyoutAction), so the whole row is the target.

import QtQuick
import Quickshell
import QtQuick.Effects
import "../services"

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    property bool interactive: true
    signal toggled()

    readonly property string kind: Theme.controlStyle
    readonly property bool hovered: mouse.containsMouse
    readonly property int h: Theme.switchHeight
    // the fill a lit switch takes
    readonly property color onFill: Theme.meterFill

    implicitWidth: kind === "pane" ? h : kind === "solid" ? Theme.row(34)
        : Theme.switchWidth
    implicitHeight: kind === "solid" ? Theme.row(20) : h
    opacity: enabled ? 1 : 0.5

    // --- tracks with a knob: every style but channel
    readonly property bool knobbed: ["channel", "rail", "pane", "bevel"].indexOf(kind) === -1

    // rail: its slider's rule and upright marker
    Item {
        visible: root.kind === "rail"
        anchors.fill: parent
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 2
            color: root.checked ? root.onFill : root.hovered ? Theme.strokeHover : Theme.muted
        }
        Rectangle {
            x: root.checked ? parent.width - width : 0
            width: 3
            height: parent.height
            color: root.checked ? Theme.textStrong : Theme.subtext
            Behavior on x { NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
        }
    }

    Rectangle {
        visible: root.kind === "pane" || root.kind === "bevel"
        anchors.fill: parent
        radius: root.kind === "pane" ? Theme.radiusSmall : 0
        color: root.checked ? root.onFill : Theme.meterTrack
        border.width: root.kind === "pane" ? Theme.borderWidth : 0
        border.color: root.hovered ? Theme.strokeHover : Theme.stroke

        StyleFrame {
            visible: root.kind !== "pane"
            control: true
            sunken: true
            stroke: root.checked ? root.onFill : root.hovered ? Theme.strokeHover : Theme.muted
        }

        Text {
            visible: root.kind === "pane" && root.checked
            anchors.centerIn: parent
            text: "󰄬"
            color: Theme.textOnMeter
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontSmall
            font.weight: Theme.bodyWeight(QsWindow.window)
        }
    }

    Rectangle {
        visible: root.knobbed
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: parent.height
        radius: root.kind === "double" ? Math.min(height / 2, Theme.radiusInner) : Theme.pill(height)
        color: {
            switch (root.kind) {
            case "double": return "transparent"
            case "glass": return root.checked ? Theme.alpha(Theme.accent, 0.6)
                : Theme.ink(0.05, 0.06)
            default: return root.checked ? root.onFill : Theme.overlay
            }
        }
        border.width: root.kind === "double" || root.kind === "glass" ? Theme.borderWidth : 0
        border.color: root.kind === "glass" ? Theme.stroke
            : root.checked ? Theme.accent : root.hovered ? Theme.strokeHover : Theme.stroke
        Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }

        RectangularShadow {
            visible: root.kind === "glass" && root.checked && Theme.glow
            anchors.fill: parent
            z: -1
            radius: parent.radius
            blur: Theme.sp(10)
            color: Theme.alpha(Theme.accent, 0.6)
        }
    }

    Rectangle {
        visible: root.knobbed
        readonly property int inset: root.kind === "solid" ? 2 : Math.max(2, Math.round(root.h / 5))
        width: root.height - inset * 2
        height: width
        radius: root.kind === "double" ? Math.min(width / 2, Theme.radiusSmall) : Theme.pill(width)
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - inset : inset
        color: {
            switch (root.kind) {
            case "double": return root.checked ? Theme.accent : Theme.muted
            case "solid": return Theme.knob
            default: return root.checked ? Theme.knob : Theme.muted
            }
        }
        Behavior on x { NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease } }

        RectangularShadow {
            visible: root.kind === "solid"
            anchors.fill: parent
            z: -1
            radius: parent.radius
            offset.y: 1
            blur: 3
            color: Qt.rgba(0, 0, 0, 0.35)
        }
    }

    // --- channel: no knob, the whole switch fills with the accent when on
    Rectangle {
        visible: root.kind === "channel"
        anchors.fill: parent
        radius: Math.min(height / 2, Theme.radius)
        color: root.checked ? Theme.accent : Theme.channelGroove
        border.width: Theme.borderWidth
        border.color: root.hovered ? Theme.subtext : Theme.channelOuter
        Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }

        // the inner line when off, a dark groove round the fill when on
        Rectangle {
            anchors.fill: parent
            anchors.margins: Theme.borderWidth
            radius: Math.max(0, parent.radius - Theme.borderWidth)
            color: "transparent"
            border.width: root.checked ? Theme.channelGrooveWidth : Theme.borderWidth
            border.color: root.checked ? Theme.channelGroove : Theme.channelInner
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        visible: root.interactive
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
