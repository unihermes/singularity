// SUGGESTED: the presets (HyprPresets.js) in packs that open to their binds,
// each ticked to be written with the rest, or opened in the editor.
import QtQuick
import "../../services"
import "../../controls"
import ".."

Column {
    id: list

    // KeybindsBody, which holds what is being edited or recorded
    required property var body
    // the keycaps column, as in the binds above
    required property int keysWidth

    spacing: Theme.spaceXs

    Item { width: 1; height: Theme.spaceL }
    PackHeading {
        text: "SUGGESTED"
        note: list.body.presetBound + " of " + list.body.presetTotal + " already added"
        allText: list.body.hideBound ? "Show added" : "Hide added"
        onAllClicked: list.body.hideBound = !list.body.hideBound
    }

    Repeater {
        model: list.body.presetGroups

        // a pack: one row (what it's for, how many are left to
        // add) that opens to its binds; a search opens them all
        Column {
            id: pack
            required property var modelData
            readonly property bool open: list.body.openPacks[modelData.name] === true
                || list.body.query.trim() !== "" || list.body.findKeys !== ""
            width: list.width
            spacing: Theme.spaceXs

            FlyoutRow {
                label: pack.modelData.name
                note: pack.modelData.note
                highlighted: pack.open
                trailing: (pack.modelData.bound === pack.modelData.total ? "all " + pack.modelData.total + " added"
                    : (pack.modelData.total - pack.modelData.bound) + " of " + pack.modelData.total + " to add")
                    + "  " + (pack.open ? "󰅀" : "󰅂")
                onActivated: {
                    var o = Object.assign({}, list.body.openPacks)
                    o[pack.modelData.name] = !pack.open
                    list.body.openPacks = o
                }
            }

            Item {
                visible: pack.open
                width: parent.width
                height: packAll.height

                FlyoutChip {
                    id: packAll
                    anchors.right: parent.right
                    text: list.body.packFullySelected(pack.modelData) ? "Deselect all" : "Select all"
                    onClicked: list.body.select(list.body.addable(pack.modelData), !list.body.packFullySelected(pack.modelData))
                }
            }

            Repeater {
                model: pack.open ? pack.modelData.items : []

                Column {
                    id: pItem
                    required property var modelData
                    readonly property bool open: list.body.editSlot === "preset:" + modelData.id
                    width: pack.width

                Item {
                    id: pRow
                    readonly property var modelData: pItem.modelData
                    readonly property bool ticked: list.body.selection[modelData.id] === true
                    readonly property bool done: modelData.state === "bound"
                    readonly property bool unavailable: modelData.missing.length > 0

                    width: pack.width
                    height: Theme.rowHeight + Theme.spaceXs

                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: -Theme.spaceS
                        anchors.rightMargin: -Theme.spaceS
                        radius: Theme.radiusInner
                        color: pRow.ticked ? Theme.selectedFill
                            : pMouse.containsMouse ? Theme.hoverFill : "transparent"
                        border.width: pRow.ticked ? Theme.controlBorder(Theme.selectedStroke) : 0
                        border.color: Theme.selectedStroke
                    }

                    // first, so the pencil's own area below sits
                    // above it and gets the click
                    MouseArea {
                        id: pMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (list.body.busy) return
                            list.body.toggleSelect(pRow.modelData)
                        }
                    }

                    // tick box, or a check for what's already there
                    Text {
                        id: mark
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.fs(20)
                        horizontalAlignment: Text.AlignHCenter
                        text: pRow.done ? "󰄬" : pRow.ticked ? "󰄲" : "󰄱"
                        color: pRow.done ? Theme.good
                            : pRow.ticked ? Theme.textStrong : Theme.muted
                        font.family: Theme.fontIcon
                        font.pixelSize: Theme.fontIconSize
                    }

                    Item {
                        id: pKeys
                        anchors.left: mark.right
                        anchors.leftMargin: Theme.spaceM
                        anchors.verticalCenter: parent.verticalCenter
                        width: list.keysWidth - mark.width - Theme.spaceM
                        height: pCaps.height
                        clip: true

                        Keycaps {
                            id: pCaps
                            keys: pRow.modelData.keys
                            dim: pRow.done
                            alert: pRow.modelData.state === "taken"
                        }
                    }

                    BindLabel {
                        id: pDesc
                        anchors.left: pKeys.right
                        anchors.leftMargin: Theme.spaceL
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, (pState.x - x) * 0.6)
                        text: pRow.modelData.desc
                        color: pRow.unavailable ? Theme.textDisabled : Theme.text
                    }
                    BindLabel {
                        anchors.left: pDesc.right
                        anchors.leftMargin: Theme.spaceM
                        anchors.right: pState.left
                        anchors.rightMargin: Theme.spaceM
                        anchors.baseline: pDesc.baseline
                        text: pRow.modelData.action
                        color: Theme.subtext
                        font.pixelSize: Theme.fontCaption
                    }

                    // what the config already says about it
                    BindLabel {
                        id: pState
                        anchors.right: pEdit.left
                        anchors.rightMargin: Theme.spaceL
                        anchors.verticalCenter: parent.verticalCenter
                        // capped, so a long "taken by" doesn't
                        // squeeze the rest out of the line
                        width: Math.min(implicitWidth, Theme.fs(200))
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Theme.fontSmall
                        color: pRow.unavailable || pRow.modelData.state === "taken"
                            ? Theme.alert : Theme.subtext
                        text: pRow.unavailable ? "needs " + pRow.modelData.missing.join(", ")
                            : pRow.modelData.state === "bound" ? "added"
                            : pRow.modelData.state === "taken"
                                ? "taken: " + pRow.modelData.other.desc.toLowerCase()
                            : pRow.modelData.state === "elsewhere"
                                ? "already on " + pRow.modelData.other.keys
                            // the ordinary case, only while pointed at
                            : pMouse.containsMouse || editMouse.containsMouse
                                ? "goes in " + pRow.modelData.section : ""
                    }

                    // open it in the editor instead of ticking it
                    Text {
                        id: pEdit
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.fs(18)
                        horizontalAlignment: Text.AlignHCenter
                        text: "󰏫"
                        visible: !pRow.done && (pMouse.containsMouse || editMouse.containsMouse || pItem.open)
                        color: editMouse.containsMouse || pItem.open ? Theme.textStrong : Theme.subtext
                        font.family: Theme.fontIcon
                        font.pixelSize: Theme.fontIconSize

                        MouseArea {
                            id: editMouse
                            anchors.fill: parent
                            anchors.margins: -Theme.spaceS
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!list.body.busy) list.body.openPreset(pRow.modelData)
                        }
                    }
                }

                Loader {
                    width: parent.width
                    active: pItem.open
                    visible: active
                    sourceComponent: Component { BindEditor { body: list.body } }
                }
                }
            }
        }
    }

    BindLabel {
        visible: list.body.model !== null && list.body.presetGroups.length === 0
        width: parent.width
        topPadding: Theme.spaceM
        bottomPadding: Theme.spaceXl
        horizontalAlignment: Text.AlignHCenter
        color: Theme.subtext
        text: list.body.query !== "" || list.body.findKeys !== "" ? "No presets match"
            : list.body.hideBound ? "Every preset here is already in your config · Show added to see them"
            : "No presets"
    }
}
