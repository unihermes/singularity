// The editor, in the slot of whatever opened it; its fields hold body's
// edit* values, so a rebuild keeps what was typed.
import QtQuick
import "../../services"
import "../../controls"
import ".."
import "../../services/HyprBinds.js" as HyprBinds

SettingsIndent {
    id: root

    // KeybindsBody, which holds what is being edited or recorded
    required property var body

    // narrower than a page's: its controls are text fields that want the room
    readonly property int labelWidth: Theme.fit(170)

    // hl.bind options, as a person would say them
    readonly property var flagLabels: ({
        locked: "works when locked", repeating: "repeats when held", mouse: "mouse",
        release: "on release", long_press: "hold", non_consuming: "passes key on",
    })
    // the ones the editor offers as toggles, in the order they're written
    readonly property var flagOrder: ["locked", "repeating", "mouse", "release", "long_press", "non_consuming"]

    // combo: typed, or recorded from the keyboard
    SettingsField {
        labelWidth: root.labelWidth
        label: "Keys"
        hint: root.body.capturing ? "Escape to type it instead" : ""
        searchable: false

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            height: Theme.rowHeightTall

            FlyoutInput {
                id: keysInput
                anchors.left: parent.left
                anchors.right: recordChip.left
                anchors.rightMargin: Theme.spaceM
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.body.capturing
                echoPassword: false
                placeholder: "SUPER + SHIFT + T"
                text: root.body.editKeys
                onTextChanged: { root.body.editKeys = text; root.body.editError = "" }
                onAccepted: cmdInput.forceFocus()
                onEscapePressed: root.body.closeEditor()
            }

            // stands in for the field while recording
            CaptureBox {
                body: root.body
                anchors.fill: keysInput
                visible: root.body.capturing
                prompt: "Press a combination"
            }

            KeySink {
                id: captureSink
                body: root.body
                active: root.body.capturing
                onCancelled: {
                    root.body.capturing = false
                    keysInput.forceFocus()
                }
                onChord: keys => {
                    root.body.editKeys = keys
                    root.body.capturing = false
                    if (cmdInput.visible) cmdInput.forceFocus()
                    else descInput.forceFocus()
                }
            }

            Connections {
                target: root.body
                function onCapturingChanged() { if (root.body.capturing) captureSink.forceActiveFocus() }
            }

            FlyoutChip {
                id: recordChip
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.body.capturing ? "Stop" : "Record"
                selected: root.body.capturing
                onClicked: {
                    if (root.body.capturing) { root.body.capturing = false; keysInput.forceFocus() }
                    else root.body.startCapture()
                }
            }
        }
    }

    // what it does: a shell command, or a Lua action (a dispatcher, a
    // function from the config); one spread over lines is kept as written
    SettingsField {
        labelWidth: root.labelWidth
        label: "Does"
        hint: root.body.editCmdKept ? "Kept as written" : ""
        searchable: false

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.body.editCmdKept ? keptText.implicitHeight : Theme.rowHeightTall

            BindLabel {
                id: keptText
                anchors.left: parent.left
                anchors.right: parent.right
                visible: root.body.editCmdKept
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                maximumLineCount: 4
                color: Theme.subtext
                font.pixelSize: Theme.fontSmall
                text: root.body.editRow ? root.body.editRow.cmdSrc : ""
            }

            FlyoutInput {
                id: cmdInput
                anchors.left: parent.left
                anchors.right: kindPick.left
                anchors.rightMargin: Theme.spaceM
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.body.editCmdKept
                echoPassword: false
                placeholder: root.body.editKind === "lua" ? "hl.dsp.window.close()" : "alacritty -e btop"
                text: root.body.editCmd
                onTextChanged: { root.body.editCmd = text; root.body.editError = "" }
                onAccepted: descInput.forceFocus()
                onEscapePressed: root.body.closeEditor()
            }

            // a shell command run through hl.dsp.exec_cmd(), or Lua
            FlyoutSegmented {
                id: kindPick
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.body.editCmdKept
                fill: false
                model: [{ value: "exec", text: "Command" }, { value: "lua", text: "Lua" }]
                current: root.body.editKind
                onPicked: v => { root.body.editKind = v; root.body.editError = "" }
            }
        }
    }

    SettingsField {
        labelWidth: root.labelWidth
        label: "Description"
        searchable: false

        FlyoutInput {
            id: descInput
            anchors.left: parent.left
            anchors.right: parent.right
            echoPassword: false
            // what the list shows when there's no comment
            placeholder: (root.body.editRow ? root.body.editRow.autoDesc : "What it does") + " · saved as a comment"
            text: root.body.editDesc
            onTextChanged: root.body.editDesc = text
            onAccepted: root.body.save()
            onEscapePressed: root.body.closeEditor()
        }
    }

    // hl.bind's options, as toggles -- unless the call's table holds
    // something these chips can't say, in which case it's left alone
    SettingsField {
        labelWidth: root.labelWidth
        label: "Options"
        hint: root.body.editFlagsSimple ? "" : "Kept as written"
        searchable: false

        Flow {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Theme.spaceS
            visible: root.body.editFlagsSimple

            Repeater {
                model: root.flagOrder
                FlyoutChip {
                    required property var modelData
                    text: root.flagLabels[modelData] || modelData
                    selected: root.body.editFlags[modelData] === true
                    onClicked: root.body.toggleFlag(modelData)
                }
            }
        }

        BindLabel {
            anchors.left: parent.left
            anchors.right: parent.right
            visible: !root.body.editFlagsSimple
            color: Theme.subtext
            font.pixelSize: Theme.fontSmall
            text: root.body.editOptsSrc
        }
    }

    SettingsField {
        labelWidth: root.labelWidth
        label: "Section"
        searchable: false

        SettingsDropdown {
            anchors.left: parent.left
            width: Theme.fit(260)
            model: root.body.editCategories
            current: root.body.editCategory
            onPicked: v => root.body.editCategory = v
        }
    }

    // conflict warning, validation, luac's complaint
    BindLabel {
        width: parent.width
        visible: text !== ""
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        color: Theme.alert
        font.pixelSize: Theme.fontSmall
        text: {
            if (root.body.editError !== "") return root.body.editError
            if (root.body.conflicts.length === 0) return ""
            var c = root.body.conflicts[0]
            return HyprBinds.normalizeKeys(root.body.editKeys) + " is already bound: " + c.desc
                + " (line " + c.line + ")"
                + (root.body.conflicts.length > 1 ? " and " + (root.body.conflicts.length - 1) + " more" : "")
                + (root.body.conflictAck !== "" ? " · Save again to bind it anyway" : "")
        }
    }

    Item {
        width: parent.width
        height: Theme.rowHeightTall

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceM

            FlyoutChip {
                visible: root.body.editMode === "edit"
                text: "Delete"
                confirmText: "Delete this bind?"
                enabled: !root.body.busy
                onClicked: root.body.remove()
            }
            FlyoutChip { text: "Cancel"; onClicked: root.body.closeEditor() }
            FlyoutChip {
                text: root.body.conflicts.length > 0
                    && root.body.conflictAck === HyprBinds.normalizeKeys(root.body.editKeys)
                    ? "Save anyway" : root.body.editMode === "add" ? "Add" : "Save"
                enabled: !root.body.busy
                selected: true
                onClicked: root.body.save()
            }
        }
    }

    // a Timer rather than Qt.callLater: a save rebuilds the list, and an
    // editor made and dropped in that rebuild takes its timer with it
    Timer {
        running: true
        interval: 0
        onTriggered: {
            if (root.body.capturing) captureSink.forceActiveFocus()
            else if (root.body.editFocus === "keys") keysInput.forceFocus()
            else if (root.body.editFocus === "cmd" && cmdInput.visible) cmdInput.forceFocus()
            else descInput.forceFocus()
        }
    }
}
