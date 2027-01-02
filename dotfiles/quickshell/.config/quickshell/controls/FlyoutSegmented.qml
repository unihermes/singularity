// Two to five short choices as one joined strip, the current one lit; in
// the windows, five become a dropdown.
//
//   FlyoutSegmented {
//       label: "Position"
//       model: [{ value: "top", text: "Top" }, { value: "bottom", text: "Bottom" }]
//       current: Settings.barPosition
//       onPicked: v => Settings.set("barPosition", v)
//   }

import QtQuick
import Quickshell
import "../services"

Item {
    id: root

    property string label: ""
    // [{ value, text, icon, count }] (icon: an optional icon-font glyph before
    // the text; count: quieter after it, none for 0 or ""), or plain values
    // named by labelFor
    property var model: []
    property var labelFor: v => String(v)
    property var current
    property bool enabled: true
    // equal segments across the row when there's no label; else they hug
    // their text at the right (a Settings field)
    property bool fill: label === ""

    // a flyout's tabs: in a sectioned flyout a frame of their own, as wide as
    // the others
    property bool tabs: false
    readonly property bool isSectionBreak: tabs
    readonly property bool sectioned: {
        for (var p = parent; p; p = p.parent)
            if (p.sectioned !== undefined) return p.sectioned === true
        return false
    }
    readonly property bool framed: tabs && sectioned && Theme.sectionFramed
    // how far a section's frame goes past its rows (FlyoutPanel)
    readonly property int bleedX: framed ? Theme.channelWidth + Theme.spaceM : 0
    readonly property int bleedY: framed ? Theme.channelWidth + Theme.spaceXs : 0
    // the room over (-1) or under (1) the strip: a heading leaves a frame's
    // room itself, another frame needs it
    function roomAt(step) {
        var kids = parent ? parent.children : []
        var at = -1
        for (var i = 0; i < kids.length; i++) if (kids[i] === root) at = i
        for (var j = at + step; at >= 0 && j >= 0 && j < kids.length; j += step)
            if (kids[j].visible && kids[j].height > 0)
                return kids[j].isFlyoutHeading === true ? -bleedY : bleedY
        return -bleedY
    }
    readonly property int roomOver: framed ? roomAt(-1) : 0
    readonly property int roomUnder: framed ? roomAt(1) : 0
    readonly property Item keyBox: framed ? strip : null
    // the chosen one's fill covers the strip's line, top to bottom
    property bool flush: tabs

    signal picked(var value)
    // Left and Right (KeyNav); as a dropdown it's pressed instead
    readonly property bool keySteps: !asDropdown
    function keyStep(delta) {
        var i = model.findIndex(m => valueOf(m) === current) + delta
        if (i >= 0 && i < model.length) picked(valueOf(model[i]))
    }

    function valueOf(m) { return m !== null && typeof m === "object" && "value" in m ? m.value : m }
    function textOf(m) { return m !== null && typeof m === "object" && "text" in m ? m.text : labelFor(m) }
    function countOf(m) { return m !== null && typeof m === "object" && m.count ? String(m.count) : "" }
    function iconOf(m) { return m !== null && typeof m === "object" && m.icon ? m.icon : "" }

    // in the windows, more than four choices are a dropdown instead
    readonly property bool asDropdown: Theme.isUi(QsWindow.window) && model.length > 4
    function entryFor(v) {
        for (var i = 0; i < model.length; i++) if (valueOf(model[i]) === v) return model[i]
        return v
    }

    width: (fill || label !== "") && parent ? parent.width : implicitWidth
    implicitWidth: asDropdown ? dropdown.implicitWidth : segs.implicitWidth + root.edge * 2
    implicitHeight: framed ? Theme.rowHeight + roomOver + roomUnder : Theme.rowHeightTall
    opacity: enabled ? 1 : 0.5

    Text {
        anchors.left: parent.left
        anchors.right: strip.left
        anchors.rightMargin: Theme.spaceL
        anchors.verticalCenter: parent.verticalCenter
        visible: root.label !== ""
        text: root.label
        elide: Text.ElideRight
        color: Theme.text
        font.family: Theme.textFont(QsWindow.window)
        font.weight: Theme.bodyWeight(QsWindow.window)
        font.pixelSize: Theme.fontBody
    }

    // How the strip is drawn is the style's (Theme.style):
    //   channel    a strip with one line round it; the chosen one accent
    //   double     a stroked strip; the chosen one ringed in accent
    //   solid      a sunken track with a raised accent pill
    //   glass      a frosted strip
    //   pane       a ruled box (Windows, Terminal)
    readonly property string kind: Theme.controlStyle
    // no frame round them: Ruled underlines each, the rules meeting as one
    readonly property bool loose: kind === "rail"
    readonly property int edge: loose ? 0
        : kind === "solid" || kind === "glass" ? Theme.spaceXs : Theme.borderWidth
    // how far the chosen fill reaches past its segment, over the strip's line
    readonly property int reach: flush && !loose && kind !== "solid" && kind !== "glass" ? edge : 0

    SettingsDropdown {
        id: dropdown
        visible: root.asDropdown
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.enabled
        model: root.asDropdown ? root.model.map(m => root.valueOf(m)) : []
        current: root.current
        labelFor: v => root.textOf(root.entryFor(v))
        glyphFor: v => root.iconOf(root.entryFor(v))
        onPicked: v => root.picked(v)
    }

    Rectangle {
        id: strip
        visible: !root.asDropdown
        anchors.right: parent.right
        anchors.rightMargin: -root.bleedX
        y: root.framed ? root.roomOver : Math.round((parent.height - height) / 2)
        width: root.fill ? parent.width + root.bleedX * 2 : segs.implicitWidth + root.edge * 2
        height: Theme.rowHeight
        radius: root.framed ? Theme.sectionRadius : root.kind === "solid" || root.kind === "glass" ? Theme.radius : Theme.radiusInner
        color: root.loose ? "transparent"
            : root.kind === "solid" ? Theme.meterTrack
            : root.kind === "glass" ? Theme.ink(0.05, 0.06)
            : Theme.controlFill("transparent")
        border.width: root.loose || root.kind === "solid" ? 0
            : Theme.controlBorder(Theme.stroke)
        border.color: root.kind === "glass" ? Theme.stroke : Theme.controlStroke(Theme.stroke)

        ControlEdge {
            visible: !root.loose && root.kind !== "solid" && root.kind !== "glass"
            sunken: true; radius: strip.radius
        }

        Row {
            id: segs
            x: root.edge
            y: root.edge
            height: parent.height - root.edge * 2

            Repeater {
                id: rep
                model: root.model

                Item {
                    id: seg
                    required property var modelData
                    required property int index
                    readonly property bool on: root.valueOf(modelData) === root.current
                    readonly property bool hot: segMouse.containsMouse

                    height: segs.height
                    implicitWidth: segFace.implicitWidth + Theme.spaceL * 2
                    // shared out evenly when the strip is stretched
                    width: root.fill
                        ? (strip.width - root.edge * 2) / rep.count : implicitWidth

                    ChoiceFace {
                        id: face
                        anchors.fill: parent
                        anchors.margins: root.reach > 0 ? -root.reach : root.loose || root.edge === 0 || root.kind === "channel" || root.kind === "solid" || root.kind === "glass" ? 0 : 1
                        radius: root.loose ? Theme.radiusSmall : Theme.inside(strip.radius, root.edge + anchors.margins)
                        on: seg.on
                        hot: seg.hot
                        edged: true
                    }

                    // the hairline between joined segments
                    Rectangle {
                        visible: seg.index > 0 && !root.loose
                            && !(root.flush && (seg.on || root.valueOf(root.model[seg.index - 1]) === root.current))
                            && root.kind !== "solid" && root.kind !== "glass"
                        width: Theme.borderWidth
                        height: parent.height - Theme.spaceS * 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.stroke
                    }

                    Row {
                        id: segFace
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round((parent.width - width) / 2)
                        spacing: Theme.spaceS

                        Text {
                            visible: text !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.iconOf(seg.modelData)
                            color: face.ink
                            font.family: Theme.textFont(QsWindow.window)
                            font.pixelSize: Theme.fontIconSize
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.textOf(seg.modelData)
                            color: face.ink
                            font.family: Theme.textFont(QsWindow.window)
                            font.weight: Theme.bodyWeight(QsWindow.window)
                            font.pixelSize: Theme.fontSmall
                        }
                        Text {
                            visible: text !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.countOf(seg.modelData)
                            color: seg.on || seg.hot ? face.ink : Theme.subtext
                            font.family: Theme.textFont(QsWindow.window)
                            font.weight: Theme.bodyWeight(QsWindow.window)
                            font.pixelSize: Theme.fontSmall
                        }
                    }

                    MouseArea {
                        id: segMouse
                        anchors.fill: parent
                        enabled: root.enabled
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (!seg.on) root.picked(root.valueOf(seg.modelData))
                    }
                }
            }
        }
    }
}
