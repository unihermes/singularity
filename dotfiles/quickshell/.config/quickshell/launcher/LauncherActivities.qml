// The Activities layout, after GNOME's overview: the desktop dimmed, the
// workspaces as miniatures (their windows drawn where they sit; click one
// to jump), a round search field, and the apps as large icons. Frequent
// shows two rows of the most used with the recent files and last copies
// under them; All every app, in pages with dots at the foot (the wheel
// turns them). Typing swaps them for the results of apps, files, clipboard
// and sums together, under their section titles (Launcher.blendedItems),
// in one card with the field, which stays where it was; Tab narrows to
// one kind.

import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../services"
import "../flyouts"

Item {
    id: view

    required property var launcher
    anchors.fill: parent

    // the grid shows with nothing typed in the apps mode; anything else is rows
    readonly property bool gridOn: launcher.mode === "apps" && launcher.query.trim() === ""
    property bool frequent: true
    readonly property var apps: frequent ? launcher.items.slice(0, columns * 2) : Apps.list("", true)

    // rows as { item, kind, section }, whatever the mode
    readonly property var rows: launcher.blended ? launcher.blendedItems
        : launcher.items.map(i => ({ item: i, kind: launcher.kind, section: "" }))

    // the column everything lines up in: the field, the results, the grid
    readonly property real contentW: Math.min(Theme.fs(1080), width - Theme.spaceXl * 4)
    readonly property real fieldW: Math.min(Theme.fs(760), contentW)

    // the grid's cells and how many fit a page
    readonly property real cellW: Theme.fs(150)
    readonly property real cellH: Theme.fs(140)
    readonly property int columns: Math.max(3, Math.min(7, Math.floor(contentW / cellW)))
    readonly property int pageRows: frequent ? 2 : Math.max(2, Math.min(4, Math.floor(area.height / cellH)))
    readonly property int pageSize: columns * pageRows
    readonly property int pages: Math.max(1, Math.ceil(apps.length / pageSize))
    property int sel: 0
    readonly property int page: Math.floor(sel / pageSize)

    readonly property int count: gridOn ? apps.length : list.count
    readonly property bool sideways: gridOn
    readonly property var chords: []
    function move(dx, dy) {
        if (gridOn) sel = Math.max(0, Math.min(apps.length - 1, sel + dy * columns + dx))
        else list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + dy))
    }
    function turn(by) {
        sel = Math.max(0, Math.min(apps.length - 1, sel + by * pageSize))
    }
    function current() {
        if (gridOn) return apps.length > 0 ? { item: apps[Math.min(sel, apps.length - 1)], kind: "app" } : null
        var r = rows[list.currentIndex]
        return list.count > 0 && r ? { item: r.item, kind: r.kind } : null
    }
    function chord(name) {}

    onFrequentChanged: sel = 0
    onPageSizeChanged: sel = Math.min(sel, Math.max(0, apps.length - 1))

    Connections {
        target: view.launcher
        function onWasReset() {
            view.sel = 0; list.currentIndex = 0; view.frequent = true
            Hyprland.refreshMonitors()
        }
        function onWasTyped() { view.sel = 0; list.currentIndex = 0 }
    }

    // a monitor's logical box, which window positions are in
    function monitorBox(ws) {
        const m = (ws && ws.monitor) || Hyprland.focusedMonitor
        const o = m && m.lastIpcObject
        if (!o || !o.width) return { x: 0, y: 0, w: 16, h: 9 }
        const turned = (o.transform || 0) % 2 === 1
        const w = (turned ? o.height : o.width) / (o.scale || 1)
        const h = (turned ? o.width : o.height) / (o.scale || 1)
        return { x: o.x, y: o.y, w: w, h: h }
    }

    // --- the workspaces -------------------------------------------------------

    Row {
        id: strip
        y: Math.round(view.height * 0.05)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.spaceL
        readonly property real cardW: Math.min(Theme.fs(230),
            (view.width * 0.8 - spacing * (Settings.workspaceCount - 1)) / Math.max(1, Settings.workspaceCount))

        Repeater {
            model: Settings.workspaceCount

            Column {
                id: card
                required property int index
                readonly property int id: index + 1
                readonly property var ws: Hyprland.workspaces.values.find(w => w.id === id) || null
                readonly property bool active: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === id
                readonly property var windows: ws && ws.toplevels
                    ? ws.toplevels.values.filter(tl => !Apps.isShellWindow(tl) && !Apps.isBackTabToplevel(tl)) : []
                readonly property var mon: view.monitorBox(ws)
                spacing: Theme.spaceS

                ClippingRectangle {
                    id: shot
                    width: Math.round(strip.cardW)
                    height: Math.round(width * card.mon.h / card.mon.w)
                    radius: Theme.radiusInner
                    color: Theme.base
                    border.width: card.active || cardMouse.containsMouse ? Theme.borderWidth * 2 : Theme.borderWidth
                    border.color: card.active ? Theme.accent : cardMouse.containsMouse ? Theme.strokeHover : Theme.stroke
                    readonly property real k: width / card.mon.w

                    Image {
                        anchors.fill: parent
                        source: Wallpaper.current !== "" ? "file://" + Wallpaper.current : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 320
                        opacity: card.active || cardMouse.containsMouse ? 0.55 : 0.35
                    }

                    Repeater {
                        model: card.windows

                        Rectangle {
                            id: win
                            required property var modelData
                            readonly property var ipc: modelData.lastIpcObject || {}
                            readonly property string cls: ipc.class || ""
                            readonly property string iconPath: Apps.iconForClass(cls)
                            readonly property var at: ipc.at || [card.mon.x, card.mon.y]
                            readonly property var size: ipc.size || [card.mon.w, card.mon.h]
                            x: Math.round((at[0] - card.mon.x) * shot.k)
                            y: Math.round((at[1] - card.mon.y) * shot.k)
                            width: Math.max(Theme.fs(18), Math.round(size[0] * shot.k))
                            height: Math.max(Theme.fs(18), Math.round(size[1] * shot.k))
                            z: ipc.floating ? 1 : 0
                            radius: Theme.radiusSmall
                            color: Theme.surface
                            border.width: Theme.borderWidth
                            border.color: Theme.stroke

                            Item {
                                anchors.centerIn: parent
                                width: Math.min(Theme.fontTitle, parent.width - 4, parent.height - 4)
                                height: width

                                IconImage {
                                    anchors.fill: parent
                                    visible: win.iconPath !== ""
                                    source: win.iconPath
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: win.iconPath === ""
                                    text: Apps.glyphForWindow(win.cls, win.modelData.title)
                                    color: Theme.subtext
                                    font.family: Theme.fontIcon
                                    font.pixelSize: Theme.fontIconSize
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        z: 2
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Hyprland.dispatch("hl.dsp.focus({workspace=" + card.id + "})")
                            view.launcher.requestClose()
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(card.id)
                    color: card.active ? Theme.textStrong : Theme.subtext
                    font.family: Theme.fontText
                    font.weight: Theme.weightStrong
                    font.pixelSize: Theme.fontSmall
                }
            }
        }
    }

    // --- the field, and the results in one card with it ------------------------

    PanelFrame {
        visible: !view.gridOn
        x: field.x - Theme.panelPad
        y: field.y - Theme.panelPad
        width: field.width + Theme.panelPad * 2
        height: field.height + Theme.panelPad * 2 + (list.height + Theme.spaceM)

        Absorber {}
    }

    LauncherField {
        id: field
        launcher: view.launcher
        view: view
        x: Math.round((parent.width - width) / 2)
        y: strip.y + strip.height + Theme.fs(36)
        width: view.fieldW
        height: Theme.fs(52)
        wellRadius: height / 2
        glyphSize: Theme.fontTitle
        textSize: Theme.fontHeadingSize + 2
        glyph: launcher.blended ? "󰍉" : launcher.glyphs[launcher.mode]
        hints: launcher.blended ? [] : [launcher.modeNames[launcher.mode]]
    }

    LauncherEmpty {
        launcher: view.launcher
        x: field.x + Theme.spaceL
        y: list.y
        visible: !view.gridOn && list.count === 0
        text: view.launcher.blended && Files.searching ? "Searching…" : view.launcher.emptyText
    }

    ListView {
        id: list
        visible: !view.gridOn
        x: field.x
        y: field.y + field.height + Theme.spaceM
        width: field.width
        // as tall as the rows, to the foot of the screen at most
        height: Math.max(list.count > 0 ? 0 : view.launcher.rowHeight,
            Math.min(contentHeight, view.height - y - Theme.fs(60)))
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: view.gridOn ? [] : view.rows
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        section.property: "section"
        section.delegate: Item {
            required property string section
            width: list.width
            height: section !== "" ? sectionLabel.implicitHeight + Theme.spaceL : 0
            Text {
                color: Theme.subtext
                font.family: Theme.fontText
                font.weight: Theme.weightStrong
                font.pixelSize: Theme.fontEyebrow
                font.letterSpacing: 1
                id: sectionLabel
                visible: parent.section !== ""
                x: Theme.spaceL
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spaceS
                text: parent.section.toUpperCase()
            }
        }

        delegate: LauncherRow {
            required property var modelData
            required property int index
            launcher: view.launcher
            item: modelData.item
            kind: modelData.kind
            large: modelData.section === "Top hit"
            current: ListView.isCurrentItem
            width: list.width
            onHovered: list.currentIndex = index
            onClicked: view.launcher.activate(modelData.item, modelData.kind)
        }
    }

    // --- the apps -------------------------------------------------------------

    Item {
        id: switcher
        visible: view.gridOn
        anchors.horizontalCenter: parent.horizontalCenter
        y: field.y + field.height + Theme.spaceXl
        width: Theme.fs(260)
        height: Theme.rowHeightTall

        FlyoutSegmented {
            model: [{ value: true, text: "Frequent" }, { value: false, text: "All" }]
            current: view.frequent
            onPicked: v => view.frequent = v
        }
    }

    Item {
        id: area
        visible: view.gridOn
        anchors.top: switcher.bottom
        anchors.topMargin: Theme.spaceXl
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.fs(80)
        width: parent.width

        WheelHandler {
            enabled: !view.frequent
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => view.turn(e.angleDelta.y > 0 ? -1 : 1)
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.fs(36)

            Grid {
                id: grid
                columns: view.columns

                Repeater {
                    model: view.gridOn ? view.apps.slice(view.page * view.pageSize, (view.page + 1) * view.pageSize) : []

                    LauncherTile {
                        required property var modelData
                        required property int index
                        launcher: view.launcher
                        entry: modelData
                        iconScale: 0.55
                        width: view.cellW
                        height: view.cellH
                        current: view.page * view.pageSize + index === view.sel
                        onHovered: view.sel = view.page * view.pageSize + index
                        onClicked: view.launcher.activate(modelData, "app")
                    }
                }
            }

            // Frequent: the recent files and the last copies under the apps
            Row {
                visible: view.frequent
                width: view.columns * view.cellW
                spacing: Theme.spaceXl * 2

                Repeater {
                    model: [
                        { label: "RECENT FILES", kind: "file", rows: Files.recent, empty: "No recent files" },
                        { label: "LAST COPIED", kind: "clip", rows: Clipboard.history, empty: "Clipboard history is empty" },
                    ]

                    Column {
                        id: part
                        required property var modelData
                        width: (parent.width - parent.spacing) / 2
                        spacing: 2

                        Text {
                color: Theme.subtext
                font.family: Theme.fontText
                font.weight: Theme.weightStrong
                font.pixelSize: Theme.fontEyebrow
                font.letterSpacing: 1
                            x: Theme.spaceL
                            bottomPadding: Theme.spaceS
                            text: part.modelData.label
                        }
                        Text {
                            visible: part.modelData.rows.length === 0
                            x: Theme.spaceL
                            text: part.modelData.empty
                            color: Theme.textDisabled
                            font.family: Theme.fontText
                            font.pixelSize: Theme.fontSmall
                        }
                        Repeater {
                            model: Math.max(0, Math.min(4, Math.floor((area.height - grid.height - Theme.fs(80))
                                / (view.launcher.rowHeight + 2))))

                            LauncherRow {
                                required property int index
                                readonly property var entry: part.modelData.rows[index]
                                visible: entry !== undefined
                                launcher: view.launcher
                                item: entry || {}
                                kind: part.modelData.kind
                                width: part.width
                                onClicked: view.launcher.activate(entry, part.modelData.kind)
                            }
                        }
                    }
                }
            }
        }
    }

    // the page dots
    Row {
        visible: view.gridOn && view.pages > 1
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.fs(36)
        spacing: Theme.spaceM

        Repeater {
            model: view.pages
            Rectangle {
                required property int index
                width: Theme.fs(10)
                height: width
                radius: width / 2
                color: index === view.page ? Theme.textStrong : Theme.muted
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -Theme.spaceS
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.sel = parent.index * view.pageSize
                }
            }
        }
    }
}
