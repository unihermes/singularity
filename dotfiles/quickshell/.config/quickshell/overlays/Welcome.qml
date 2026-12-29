// The first login's welcome, centred on the focused screen: pick a look,
// four keys to know, where to go next. shell.qml opens it once, on a machine
// with no saved settings. Skip, Done or Escape close it for good; a press
// outside doesn't, so a stray click can't lose it. Enter goes on while
// nothing is ringed (KeyNav).

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../services"
import "../settings"
import "../controls"
import "../services/HyprBinds.js" as HyprBinds
import "../services/Looks.js" as Looks

OverlayWindow {
    id: root

    readonly property bool open: scope.openFlyout === "welcome"
    readonly property int lastStep: 2
    property int step: 0

    function close() { scope.openFlyout = "" }
    function next() {
        if (step === lastStep) close()
        else step++
    }

    visible: open
    focusMode: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    layerNamespace: "singularity-overlay"

    // the keys as they are in binds.lua; one that isn't bound is left out
    FileView {
        id: binds
        path: HyprLuaWrite.bindsPath
        blockLoading: true
        printErrors: false
    }
    readonly property var keys: {
        var rows = []
        try { rows = HyprBinds.parse(binds.text()).rows } catch (e) {}
        return [
            { label: "Open an app", command: /launcher toggle apps/ },
            { label: "Open a terminal", command: /terminal\.sh/ },
            { label: "Settings", command: /settings open/ },
            { label: "Every shortcut", command: /keybinds open/ },
        ].map(k => {
            var row = rows.find(r => r.isExec && r.keys && k.command.test(r.command))
            return row ? { label: k.label, keys: row.keys } : null
        }).filter(k => k !== null)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.backdrop
        Absorber {}
    }

    KeyNav {
        id: keyNav
        scope: card
        sink: keySink
        live: root.open
    }

    Item {
        id: keySink
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.close()
        Keys.onPressed: event => {
            event.accepted = keyNav.handle(event)
            if (!event.accepted && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                root.next()
                event.accepted = true
            }
        }
    }

    component Line: Text {
        color: Theme.subtext
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontSmall
    }

    PanelFrame {
        id: card
        anchors.centerIn: parent
        width: Math.min(Theme.fs(540), root.width - Theme.panelPad * 4)
        height: body.implicitHeight + Theme.panelPad * 4

        Column {
            id: body
            x: Theme.panelPad * 2
            y: Theme.panelPad * 2
            width: parent.width - x * 2
            spacing: Theme.spaceL

            Text {
                text: "Welcome to Singularity"
                color: Theme.textStrong
                font.family: Theme.fontText
                font.weight: Theme.weightStrong
                font.pixelSize: Theme.fontTitle
            }

            // as tall as its tallest step, so the buttons stay put
            Item {
                width: parent.width
                height: Math.max(lookStep.implicitHeight, keyStep.implicitHeight, nextStep.implicitHeight)

                Column {
                    id: lookStep
                    visible: root.step === 0
                    width: parent.width
                    spacing: Theme.spaceM

                    FlyoutHeading { width: parent.width; text: "LOOK" }

                    Grid {
                        id: looks
                        width: parent.width
                        columns: 3
                        spacing: Theme.spaceM

                        Repeater {
                            model: Looks.order

                            ControlBox {
                                id: tile
                                required property string modelData
                                readonly property var look: Looks.shade(modelData, Settings.colourVariant)
                                width: (looks.width - looks.spacing * 2) / 3
                                height: tileCol.implicitHeight + Theme.spaceM * 2
                                on: Settings.look === modelData
                                hot: tileMouse.containsMouse

                                Column {
                                    id: tileCol
                                    x: Theme.spaceL
                                    y: Theme.spaceM
                                    width: parent.width - x * 2
                                    spacing: Theme.spaceXs

                                    Swatches {
                                        colours: ["base", "panel", "overlay", "muted", "subtext", "text", "bright"]
                                            .map(r => tile.look.palette[r]).concat([tile.look.accent])
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: tile.look.name
                                        color: tile.on || tile.hot ? Theme.textStrong : Theme.text
                                        font.family: Theme.fontText
                                        font.weight: Theme.weightBody
                                        font.pixelSize: Theme.fontBody
                                    }
                                }
                                MouseArea {
                                    id: tileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Settings.set("look", tile.modelData)
                                }
                            }
                        }
                    }

                    FlyoutSegmented {
                        label: "Shade"
                        model: [{ value: "dark", text: "Dark" }, { value: "light", text: "Light" }]
                        current: Settings.colourVariant
                        onPicked: v => Settings.set("colourVariant", v)
                    }
                }

                Column {
                    id: keyStep
                    visible: root.step === 1
                    width: parent.width
                    spacing: Theme.spaceM

                    FlyoutHeading { width: parent.width; text: "KEYS" }

                    Repeater {
                        model: root.keys

                        Item {
                            id: keyRow
                            required property var modelData
                            width: keyStep.width
                            height: Theme.rowHeightTall

                            Line {
                                anchors.verticalCenter: parent.verticalCenter
                                text: keyRow.modelData.label
                                color: Theme.text
                                font.pixelSize: Theme.fontBody
                            }
                            Keycaps {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                keys: keyRow.modelData.keys
                            }
                        }
                    }
                }

                Column {
                    id: nextStep
                    visible: root.step === 2
                    width: parent.width
                    spacing: Theme.spaceXs

                    FlyoutHeading { width: parent.width; text: "NEXT" }

                    Repeater {
                        model: [
                            { label: "Wi-Fi", page: "network" },
                            { label: "Sound", page: "audio" },
                            { label: "Displays", page: "display" },
                            { label: "What sits on the bar", page: "bar" },
                        ]
                        FlyoutRow {
                            required property var modelData
                            label: modelData.label
                            trailing: "󰁔"
                            onActivated: root.scope.openSettings(modelData.page)
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: Theme.chipHeight

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spaceM
                    Repeater {
                        model: root.lastStep + 1
                        Rectangle {
                            required property int index
                            width: Theme.fs(7)
                            height: width
                            radius: Theme.pill(width)
                            color: index === root.step ? Theme.accent : Theme.muted
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: Theme.spaceM
                    FlyoutChip {
                        text: root.step === 0 ? "Skip" : "Back"
                        onClicked: if (root.step === 0) root.close(); else root.step--
                    }
                    FlyoutChip {
                        text: root.step === root.lastStep ? "Done" : "Next"
                        selected: true
                        onClicked: root.next()
                    }
                }
            }
        }
    }
}
