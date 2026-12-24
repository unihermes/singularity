// One frame around the whole set, with visible workspaces
// shown as widened pills rather than numbers.
// Three states read by size and weight alone: current is a
// long bright bar, occupied a short one, empty a dim stub --
// the same language as the gauges on the right, where how
// much space a thing takes up is the information.

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../services"

ModuleFrame {
    id: wsFrame
    required property var host
    visible: Settings.widgetVisible("workspaces")
    anchors.verticalCenter: parent.verticalCenter
    spacing: Theme.textBar ? 0 : Theme.spaceS
    // Glass lifts marks for contrast over wallpaper; other styles keep the palette.
    readonly property color activeMark: Theme.glass
        ? Qt.tint(Theme.accent, Theme.alpha(Theme.textStrong, 0.35)) : Theme.accent
    readonly property color emptyMark: Theme.glass
        ? Qt.tint(Theme.muted, Theme.alpha(Theme.text, 0.25)) : Theme.muted
    readonly property color occupiedMark: Theme.glass ? Theme.text : Theme.subtext
    // each mark already sits in a slot 2px wider on either side
    padH: Theme.modulePadH - 2

    readonly property bool textual: ["numbers", "roman", "names"].includes(Theme.workspaceStyle)

    // 1..workspaceCount, and any workspace past those while it exists
    // (opened by hyprctl or a script, as the binds stop at the count)
    readonly property var ids: {
        const n = Settings.workspaceCount
        const extra = Hyprland.workspaces.values.map(w => w.id).filter(id => id > n)
        return Array.from({ length: n }, (_, i) => i + 1).concat(extra.sort((a, b) => a - b))
    }
    readonly property var visibleIds: Hyprland.monitors.values
        .filter(m => m.activeWorkspace)
        .map(m => m.activeWorkspace.id)

    // the scroll wheel over the marks steps through the workspaces, a
    // notch at a time, wrapping at the ends
    property real wheelAccum: 0
    function wheelStep(dy) {
        wheelAccum += dy
        if (Math.abs(wheelAccum) < 120) return
        const d = wheelAccum > 0 ? -1 : 1
        wheelAccum = 0
        const cur = Hyprland.focusedWorkspace ? ids.indexOf(Hyprland.focusedWorkspace.id) : -1
        const next = ids[((cur < 0 ? 0 : cur) + d + ids.length) % ids.length]
        Hyprland.dispatch("hl.dsp.focus({workspace=" + next + "})")
    }

    Repeater {
        id: marks
        // a ScriptModel, so a workspace appearing doesn't rebuild the
        // others mid-animation
        model: ScriptModel { values: wsFrame.ids }

        Item {
            required property int modelData
            readonly property int wsId: modelData
            readonly property bool current: wsFrame.visibleIds.includes(wsId)
            readonly property bool joinsNext: current && wsFrame.visibleIds.includes(
                wsFrame.ids[wsFrame.ids.indexOf(wsId) + 1])
            readonly property bool joinsPrevious: current && wsFrame.visibleIds.includes(
                wsFrame.ids[wsFrame.ids.indexOf(wsId) - 1])
            readonly property bool occupied: host.bar.workspaceHasWindows(wsId)

            anchors.verticalCenter: parent.verticalCenter
            // a little wider than the mark so an empty
            // workspace is still a comfortable click target
            readonly property bool textual: wsFrame.textual
            // the apps style: an app open there, or null when it's empty
            readonly property var app: Theme.workspaceStyle === "apps" ? host.bar.workspaceApp(wsId) : null
            readonly property bool appMark: Theme.workspaceStyle === "apps" && app !== null
            // the room a number's slot leaves on either side of it
            readonly property real slack: textual ? Math.max(0, num.width - num.contentWidth) / 2 : 0
            implicitWidth: (appMark ? appBox.width : textual ? num.width : pip.width) + (Theme.textBar ? Theme.modulePadH * 2 : 4)
            implicitHeight: Theme.textBar ? Theme.moduleHeight : Theme.moduleHeight - 8

            // Terminal: the current one on an accent block, neighbouring
            // blocks (the scratchpad's too) running together as one
            Rectangle {
                readonly property bool runsOn: parent.joinsNext || (parent.current && scratchMark.lit
                    && parent.wsId === wsFrame.ids[wsFrame.ids.length - 1])
                visible: Theme.textBar && parent.textual && (parent.current || wsMouse.containsMouse)
                anchors.verticalCenter: parent.verticalCenter
                // overlapping the next block, so no seam shows between them
                width: parent.width + (runsOn ? 1 : 0)
                height: Theme.blockHeight
                radius: Theme.radius
                topLeftRadius: parent.joinsPrevious ? 0 : radius
                bottomLeftRadius: topLeftRadius
                topRightRadius: runsOn ? 0 : radius
                bottomRightRadius: topRightRadius
                color: parent.current ? Theme.accent : Theme.overlay
            }

            // Join adjacent visible marks without covering other workspaces.
            Rectangle {
                visible: parent.joinsNext && !parent.textual && !parent.appMark
                    && Theme.workspaceStyle !== "apps"
                x: parent.width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width / 2 + wsFrame.spacing + 6
                height: pip.height
                color: wsFrame.activeMark
            }

            // pills, dots, lines and blocks: the same three states,
            // drawn as a pill that stretches, a dot or a short rule
            // that lights, or a square that fills
            Rectangle {
                id: pip
                readonly property bool blocks: Theme.workspaceStyle === "blocks"
                readonly property bool lines: Theme.workspaceStyle === "lines"
                visible: !parent.textual && !parent.appMark
                anchors.centerIn: parent
                height: blocks ? 10 : lines ? 3 : Theme.workspaceStyle === "dots" && (parent.current || parent.occupied) ? 9 : 7
                width: blocks ? 10 : lines ? 14 : Theme.workspaceStyle === "dots" ? height : Theme.workspaceStyle === "apps" ? 7
                    : parent.current && !parent.joinsPrevious ? 22 : (parent.occupied ? 11 : 7)
                // fully rounded: half the height makes a pill
                // at any width, and a circle at the stub size
                radius: blocks ? Math.min(2, Theme.radiusSmall) : Theme.pill(height)
                color: parent.current ? wsFrame.activeMark
                    : blocks ? (parent.occupied ? wsFrame.occupiedMark : "transparent")
                    : (parent.occupied ? wsFrame.occupiedMark : wsFrame.emptyMark)
                border.width: blocks && !parent.current && !parent.occupied ? Theme.borderWidth : 0
                border.color: wsFrame.emptyMark

                Behavior on width {
                    NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease }
                }
                Behavior on height {
                    NumberAnimation { duration: Theme.durFast; easing.type: Theme.ease }
                }
                Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
            }

            Text {
                id: num
                visible: parent.textual
                anchors.centerIn: parent
                // a touch wider than a digit, so the row doesn't
                // shift as the current one turns bold
                width: Math.max(implicitWidth, Theme.barFs(12))
                horizontalAlignment: Text.AlignHCenter
                text: Theme.workspaceStyle === "roman"
                    ? ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][parent.wsId - 1] || parent.wsId
                    : Theme.workspaceStyle === "names" ? Theme.workspaceNames[parent.wsId - 1] || parent.wsId
                    : parent.wsId
                color: parent.current ? (Theme.textBar ? Theme.textOnAccent : wsFrame.activeMark)
                    : parent.occupied ? Theme.text : Theme.textBar ? Theme.subtext : wsFrame.emptyMark
                font.family: Theme.fontText
                font.pixelSize: Theme.barLabelSize
                font.weight: parent.current ? Theme.weightStrong : Theme.weightBody
            }

            // the apps style: the app's icon, an accent rule under the
            // current workspace's
            Item {
                id: appBox
                visible: parent.appMark
                anchors.centerIn: parent
                width: Theme.barFs(15)
                height: Theme.barFs(15)
                opacity: parent.current ? 1 : Theme.glass ? 0.85 : 0.6

                TintedIcon {
                    anchors.fill: parent
                    visible: !!parent.parent.app && parent.parent.app.source !== ""
                    source: parent.parent.app ? parent.parent.app.source : ""
                }
                Text {
                    anchors.centerIn: parent
                    visible: !!parent.parent.app && parent.parent.app.source === ""
                    text: parent.parent.app ? parent.parent.app.glyph : ""
                    color: Theme.text
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.barFs(14)
                }
                Rectangle {
                    visible: appBox.parent.current
                    anchors.top: parent.bottom
                    anchors.topMargin: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    height: Theme.indicatorWidth
                    radius: Theme.pill(height)
                    color: wsFrame.activeMark
                }
            }

            MouseArea {
                id: wsMouse
                anchors.fill: parent
                hoverEnabled: Theme.textBar
                cursorShape: Qt.PointingHandCursor
                onClicked: Hyprland.dispatch("hl.dsp.focus({workspace=" + parent.wsId + "})")
                onWheel: wheel => wsFrame.wheelStep(wheel.angleDelta.y)
            }
        }
    }

    // The scratchpad (SUPER+grave), only while something is in it: lit
    // when it's shown on this monitor, with a count past one window
    Item {
        id: scratchMark
        readonly property var ws: Hyprland.workspaces.values.find(w => w.name === "special:scratchpad") || null
        readonly property int count: ws
            ? ws.toplevels.values.filter(t => !Apps.isShellWindow(t)).length : 0
        readonly property var monitor: Hyprland.monitorFor(host.screenScope.modelData)
        // the monitor's own report until the first activespecial event
        readonly property bool shown: {
            const name = monitor ? monitor.name : ""
            if (name in host.shellRoot.specialShown)
                return host.shellRoot.specialShown[name] === "special:scratchpad"
            const sp = monitor && monitor.lastIpcObject && monitor.lastIpcObject.specialWorkspace
            return !!sp && sp.name === "special:scratchpad"
        }

        visible: count > 0
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: scratchRow.implicitWidth + (Theme.textBar ? Theme.modulePadH * 2 : 4)
        implicitHeight: Theme.textBar ? Theme.moduleHeight : Theme.moduleHeight - 8
        readonly property bool lit: visible && shown
        // its block continues the last workspace's
        readonly property bool joinsPrevious: lit && wsFrame.textual
            && wsFrame.visibleIds.includes(wsFrame.ids[wsFrame.ids.length - 1])
        readonly property color shownMark: Theme.textBar ? Theme.textOnAccent : Theme.accent

        // Terminal: on an accent block while shown, as the current workspace
        Rectangle {
            visible: Theme.textBar && (scratchMark.shown || scratchMouse.containsMouse)
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: Theme.blockHeight
            radius: Theme.radius
            topLeftRadius: scratchMark.joinsPrevious ? 0 : radius
            bottomLeftRadius: topLeftRadius
            color: scratchMark.shown ? Theme.accent : Theme.overlay
        }

        Row {
            id: scratchRow
            anchors.centerIn: parent
            spacing: Theme.spaceXs

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰆍"
                color: scratchMark.shown ? scratchMark.shownMark
                    : scratchMouse.containsMouse ? Theme.text : Theme.subtext
                font.family: Theme.fontIcon
                font.pixelSize: Theme.barFs(15)
                Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
            }

            Text {
                visible: scratchMark.count > 1
                anchors.verticalCenter: parent.verticalCenter
                text: scratchMark.count
                color: scratchMark.shown ? scratchMark.shownMark : Theme.subtext
                font.family: Theme.fontText
                font.weight: Theme.weightBody
                font.pixelSize: Theme.barFs(11)
            }
        }

        MouseArea {
            id: scratchMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Hyprland.dispatch("hl.dsp.workspace.toggle_special('scratchpad')")
        }
    }

    // the overview of every window on every workspace, as the
    // chip's last mark after a divider: the selector and the
    // pips it expands on read as one control
    Rectangle {
        visible: !Theme.moduleTaskbar && !Theme.glass && !Theme.textBar
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.borderWidth
        height: Theme.moduleHeight - 12
        color: Theme.stroke
    }

    Item {
        id: wsOverviewBtn
        // the taskbar has Task View; Glass uses the focused app name
        visible: !Theme.moduleTaskbar && !Theme.glass
        readonly property bool open: host.screenScope.openFlyout === "workspaces"
        anchors.verticalCenter: parent.verticalCenter
        // Terminal: as far from the scratchpad as the last number is
        readonly property int lead: {
            const last = Theme.textBar && scratchMark.visible ? marks.itemAt(marks.count - 1) : null
            return last ? Math.round(last.slack) : 0
        }
        implicitWidth: lead + overviewGlyph.implicitWidth + (Theme.textBar ? Theme.modulePadH * 2 : 4)
        implicitHeight: Theme.moduleHeight - 8

        Text {
            id: overviewGlyph
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: wsOverviewBtn.lead / 2
            text: "󰕰"
            color: wsOverviewBtn.open ? Theme.accent
                : overviewMouse.containsMouse ? Theme.text : Theme.subtext
            font.family: Theme.fontIcon
            font.pixelSize: Theme.barFs(15)
            Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Theme.ease } }
        }

        MouseArea {
            id: overviewMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: host.screenScope.toggleFlyout("workspaces", wsOverviewBtn)
        }
    }
}
