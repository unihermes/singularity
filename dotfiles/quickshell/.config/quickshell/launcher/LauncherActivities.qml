// The Activities layout, after GNOME's overview: the desktop dimmed, a
// strip of the workspaces (click one to jump), a round search field, and
// the apps as large icons in pages. Frequent shows the most used, All every
// app, a few pages of it with dots at the foot (the wheel turns them). Typing swaps the grid for the results of apps, files,
// clipboard and sums together, under their section titles
// (Launcher.blendedItems); Tab narrows to one kind.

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
    readonly property var apps: frequent ? launcher.items.slice(0, 14) : Apps.list("", true)

    // rows as { item, kind, section }, whatever the mode
    readonly property var rows: launcher.blended ? launcher.blendedItems
        : launcher.items.map(i => ({ item: i, kind: launcher.kind, section: "" }))

    // the grid's cells and how many fit a page
    readonly property real cellW: Theme.fs(150)
    readonly property real cellH: Theme.fs(140)
    readonly property int columns: Math.max(3, Math.min(7, Math.floor((width - Theme.fs(120)) / cellW)))
    readonly property int pageRows: Math.max(2, Math.min(4, Math.floor(area.height / cellH)))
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
        function onWasReset() { view.sel = 0; list.currentIndex = 0; view.frequent = true }
        function onWasTyped() { view.sel = 0; list.currentIndex = 0 }
    }

    // the workspaces and the fields, centred above the grid
    Column {
        id: head
        y: Math.round(view.height * 0.07)
        width: parent.width
        spacing: Theme.spaceXl

        Row {
            visible: view.gridOn
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spaceL

            Repeater {
                model: Settings.workspaceCount

                Rectangle {
                    id: card
                    required property int index
                    readonly property int id: index + 1
                    readonly property var ws: Hyprland.workspaces.values.find(w => w.id === id) || null
                    readonly property bool active: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === id
                    readonly property var windows: ws && ws.toplevels
                        ? ws.toplevels.values.filter(tl => !Apps.isShellWindow(tl) && !Apps.isBackTabToplevel(tl)) : []
                    width: Theme.fs(190)
                    height: Theme.fs(110)
                    radius: Theme.radiusInner
                    color: Theme.panel
                    border.width: card.active || cardMouse.containsMouse ? Theme.borderWidth * 2 : Theme.borderWidth
                    border.color: card.active ? Theme.accent : cardMouse.containsMouse ? Theme.strokeHover : Theme.stroke

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spaceS
                        Repeater {
                            model: card.windows.slice(0, 4)
                            IconImage {
                                required property var modelData
                                implicitSize: Theme.fs(34)
                                source: Apps.iconForClass((modelData.lastIpcObject || {}).class || "")
                            }
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: Theme.spaceM
                        text: String(card.id)
                        color: card.active ? Theme.textStrong : Theme.subtext
                        font.family: Theme.fontText
                        font.weight: Theme.weightStrong
                        font.pixelSize: Theme.fontSmall
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Hyprland.dispatch("hl.dsp.focus({workspace=" + card.id + "})")
                            view.launcher.requestClose()
                        }
                    }
                }
            }
        }

        LauncherField {
            launcher: view.launcher
            view: view
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(Theme.fs(560), parent.width - Theme.spaceXl * 2)
            height: Theme.fs(46)
            wellRadius: height / 2
            glyph: launcher.blended ? "󰍉" : launcher.glyphs[launcher.mode]
            hints: launcher.blended ? [] : [launcher.modeNames[launcher.mode]]
        }

        Item {
            visible: view.gridOn
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.fs(260)
            height: Theme.rowHeightTall

            FlyoutSegmented {
                model: [{ value: true, text: "Frequent" }, { value: false, text: "All" }]
                current: view.frequent
                onPicked: v => view.frequent = v
            }
        }
    }

    // --- the apps -------------------------------------------------------------

    Item {
        id: area
        visible: view.gridOn
        anchors.top: head.bottom
        anchors.topMargin: Theme.spaceXl
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.fs(80)
        width: parent.width

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => view.turn(e.angleDelta.y > 0 ? -1 : 1)
        }

        Grid {
            anchors.horizontalCenter: parent.horizontalCenter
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

    // --- the results ---------------------------------------------------------

    PanelFrame {
        visible: !view.gridOn
        anchors.top: head.bottom
        anchors.topMargin: Theme.spaceXl
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(Theme.fit(780), parent.width - Theme.spaceXl * 2)
        height: Math.max(list.count > 0 ? 0 : view.launcher.rowHeight,
            Math.min(list.contentHeight, (Settings.launcherRows + 3) * view.launcher.lineHeight)) + Theme.spaceM * 2

        Absorber {}

        LauncherEmpty {
            launcher: view.launcher
            x: Theme.spaceM + Theme.spaceL
            y: Theme.spaceM
            visible: list.count === 0
            text: view.launcher.blended && Files.searching ? "Searching…" : view.launcher.emptyText
        }

        ListView {
            id: list
            x: Theme.spaceM
            y: Theme.spaceM
            width: parent.width - Theme.spaceM * 2
            height: parent.height - Theme.spaceM * 2
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: view.gridOn ? [] : view.rows
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

            section.property: "section"
            section.delegate: Item {
                required property string section
                width: list.width
                height: section !== "" ? sectionLabel.implicitHeight + Theme.spaceM : 0
                Text {
                    id: sectionLabel
                    visible: parent.section !== ""
                    x: Theme.spaceL
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Theme.spaceXs
                    text: parent.section
                    color: Theme.subtext
                    font.family: Theme.fontText
                    font.weight: Theme.weightStrong
                    font.pixelSize: Theme.fontCaption
                }
            }

            delegate: LauncherRow {
                required property var modelData
                required property int index
                launcher: view.launcher
                item: modelData.item
                kind: modelData.kind
                current: ListView.isCurrentItem
                width: list.width
                onHovered: list.currentIndex = index
                onClicked: view.launcher.activate(modelData.item, modelData.kind)
            }
        }
    }
}
