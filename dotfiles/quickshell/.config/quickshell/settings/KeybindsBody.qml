// The Keybinds editor: every hl.bind() in binds.lua, grouped by its
// `-- --- Section ---` markers, each opening in place to edit, with Add a
// bind… per group; then SUGGESTED, presets from HyprPresets.js to tick and
// write at once. One search covers both; Press keys finds a combo.
// What is open, being edited or ticked is held here; keybinds/ has the pieces
// that show it. Parsing/rewriting is HyprBinds.js, the safe write HyprLuaWrite.qml.
// Nothing is written if the file changed on disk since it was parsed.

import Quickshell
import Quickshell.Io
import QtQuick
import "../services/HyprBinds.js" as HyprBinds
import "../services/HyprPresets.js" as HyprPresets
import "../services/KeybindGroups.js" as KeybindGroups
import "../services"
import "../controls"
import "keybinds"

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: Theme.spaceM

    // the SettingsPage this sits on, for its toast
    required property var page

    readonly property string confPath: HyprLuaWrite.bindsPath
    readonly property string home: Quickshell.env("HOME")
    // "~/.config/hypr/binds.lua" reads better than the absolute path
    readonly property string shortConfPath: confPath.indexOf(home) === 0
        ? "~" + confPath.slice(home.length) : confPath

    // the line the path link opens at: the bind open in the list, if any
    readonly property int linkLine: editRow ? editRow.line : openRow ? openRow.line : 0

    // opens the config, at `line` in the editor, else via open-file.sh
    function openConf(line) {
        if (line > 0) Quickshell.execDetached([Settings.terminal, "-e", "nvim", "+" + line, confPath])
        else Quickshell.execDetached([home + "/.config/quickshell/scripts/open-file.sh", confPath])
    }

    // total height of the list, editor and preset bar together, so opening
    // either of the others shrinks the list
    property int bodyHeight: Theme.fit(520)

    property var model: null
    property string query: ""
    readonly property bool busy: HyprLuaWrite.busy
    // what the last write put on disk; undo only runs while the file still says it
    property string lastWritten: ""
    property string pendingMessage: ""

    // editor: one open at a time, under whatever opened it. editSlot names
    // that place -- "row:<callStart>", "add:<group>", "find", "preset:<id>" --
    // and the slot there loads the editor while it matches.
    property string editMode: ""     // "" | "add" | "edit"
    property string editSlot: ""
    property var editRow: null
    // a bind that can't be edited, opened to what it runs and why
    property var openRow: null
    property string editKeys: ""
    property string editCmd: ""
    property string editDesc: ""
    // a Lua action over several lines: kept as written, not shown in a field
    readonly property bool editCmdKept: editRow !== null && !editRow.isExec && editRow.cmdSrc.indexOf("\n") >= 0
    // the field the editor focuses when it opens: "keys", "cmd" or ""
    property string editFocus: ""
    property string editCategory: ""
    property string editKind: "exec" // "exec" | "lua"
    // the bind options being edited, as { locked: true, ... }
    property var editFlags: ({})
    // false when the call's options table holds more than plain `x = true`:
    // it's then kept exactly as written rather than rewritten from chips
    property bool editFlagsSimple: true
    property string editOptsSrc: ""
    property bool capturing: false
    property string captureMods: ""
    // Press keys: looking a combo up instead of typing it
    property bool finding: false
    property string findKeys: ""
    // the combo a conflict warning was shown for; saving it again goes ahead
    property string conflictAck: ""
    property string editError: ""

    // presets, and the packs opened to their binds (by name)
    property bool hideBound: true
    property var openPacks: ({})
    // id -> true, for the ones ticked
    property var selection: ({})
    readonly property int selectionCount: Object.keys(selection).length
    // set once the "some of these combos are taken" warning has been shown
    property bool presetAck: false
    // binaries a preset asked for that are actually installed
    property var present: ({})

    function say(msg, isError) { page.say(msg, isError) }

    function reparse(fromDisk) {
        var text = luaFile.text()
        if (model && text === model.src) return
        model = HyprBinds.parse(text)
        if (fromDisk && (editMode !== "" || openRow)) {
            closeEditor()
            say("binds.lua changed on disk, editor closed", true)
        }
    }

    FileView {
        id: luaFile
        path: root.confPath
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload()
            if (!root.busy) root.reparse(true)
        }
    }

    // which tools the presets need exist (one sweep; missing ones only grey out)
    Process {
        id: haveProc
        running: false
        command: ["sh", "-c", "for b in " + HyprPresets.neededBinaries().join(" ")
            + "; do command -v \"$b\" >/dev/null 2>&1 && echo \"$b\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var found = {}
                text.split("\n").forEach(n => { if (n !== "") found[n] = true })
                root.present = found
            }
        }
    }

    // the page is built each time it's shown, so this is a fresh load
    Component.onCompleted: {
        reparse(false)
        if (luaFile.text() === "") say("Couldn't read " + confPath, true)
        haveProc.running = true
        search.forceFocus()
    }

    readonly property var groups: KeybindGroups.groups(model, query, findKeys)
    readonly property int editableCount: model ? model.rows.filter(r => r.editable).length : 0
    readonly property var presetGroups: KeybindGroups.presetGroups(model, query, findKeys, hideBound, present)
    readonly property int presetTotal: KeybindGroups.presetTotal()
    readonly property int presetBound: KeybindGroups.presetBound(model)

    // --- selection -------------------------------------------------------

    function toggleSelect(item) {
        if (item.state === "bound") {
            say("Already in your config" + (item.other ? " on line " + item.other.line : ""), false)
            return
        }
        select([item], selection[item.id] !== true)
    }

    function select(items, on) {
        var next = Object.assign({}, selection)
        items.forEach(it => {
            if (on) next[it.id] = true
            else delete next[it.id]
        })
        selection = next
        presetAck = false
    }

    // a pack's presets that aren't in the config yet
    function addable(group) { return group.items.filter(it => it.state !== "bound") }
    function packFullySelected(group) {
        var items = addable(group)
        return items.length > 0 && items.every(it => selection[it.id] === true)
    }

    function clearSelection() {
        selection = ({})
        presetAck = false
    }

    // the ticked presets, in catalogue order
    function selectedPresets() {
        var out = []
        HyprPresets.PACKS.forEach(p => p.binds.forEach(b => {
            if (selection[HyprPresets.id(b)] === true) out.push(b)
        }))
        return out
    }

    // ticked presets whose combo is already used for something else, in the
    // file or by another ticked preset (the catalogue has a few on purpose:
    // the Focus pack's vim keys are other packs' launchers)
    readonly property int selectedTaken: {
        if (selectionCount === 0 || !model) return 0
        var picked = selectedPresets()
        var combos = {}
        picked.forEach(b => {
            var k = HyprBinds.normalizeKeys(b.keys)
            combos[k] = (combos[k] || 0) + 1
        })
        return picked.filter(b => combos[HyprBinds.normalizeKeys(b.keys)] > 1
            || HyprPresets.status(model, b).state === "taken").length
    }

    function addSelected() {
        if (busy || selectionCount === 0) return
        if (selectedTaken > 0 && !presetAck) {
            presetAck = true
            say(selectedTaken + " selected shortcuts conflict with existing shortcuts or other selections. Select Add anyway to continue.", true)
            return
        }
        var list = selectedPresets()
        commit(HyprBinds.addBinds(model, list.map(HyprPresets.fields)),
            "Added " + list.length + (list.length === 1 ? " bind" : " binds"))
    }

    // --- editor ----------------------------------------------------------

    // Opens the editor in `slot` on these edit* values, the rest blank; a
    // second click on what opened it closes it again.
    function openEditor(slot, values) {
        var again = editSlot === slot
        closeEditor()
        if (again) return
        captureMods = ""
        conflictAck = ""
        editError = ""
        var blank = { editMode: "", editRow: null, openRow: null, editKeys: "", editCmd: "", editDesc: "",
            editKind: "exec", editCategory: "", editFocus: "", editOptsSrc: "" }
        for (var k in blank) root[k] = k in values ? values[k] : blank[k]
        var o = HyprBinds.readOpts(editOptsSrc)
        editFlagsSimple = o.simple
        editFlags = o.flags
        // last: the slot builds its editor as soon as it matches
        editSlot = slot
        if (editMode === "add" && editKeys === "") startCapture()
    }

    // section: the file section it goes in; keys: a combo to start from
    function openAdd(slot, section, keys) {
        openEditor(slot, {
            editMode: "add", editKeys: keys, editFocus: keys === "" ? "" : "cmd",
            editCategory: section !== "" ? section
                : model && model.categories.length ? model.categories[0].name : "",
        })
    }

    // a bind's row: editable ones open the editor, the rest what they run
    function openBind(row) {
        openEditor("row:" + row.callStart, !row.editable ? { openRow: row } : {
            editMode: "edit", editRow: row, editKeys: row.keys, editFocus: "cmd",
            editKind: row.isExec ? "exec" : "lua",
            // a Lua action as the file has it, hl.dsp. and all
            editCmd: row.isExec ? row.command : row.cmdSrc,
            editDesc: row.comment, editCategory: row.category, editOptsSrc: row.optsSrc,
        })
    }

    // a preset, opened in the editor so the combo or command can be changed
    // before it is written
    function openPreset(item) {
        var p = item.preset
        openEditor("preset:" + item.id, {
            editMode: "add", editKeys: p.keys, editFocus: "keys",
            editKind: p.lua ? "lua" : "exec", editCmd: p.lua || p.cmd,
            editDesc: p.desc, editCategory: p.section, editOptsSrc: p.opts || "",
        })
    }

    function closeEditor() {
        editMode = ""
        editSlot = ""
        editRow = null
        openRow = null
        capturing = false
    }

    function toggleFlag(name) {
        var next = Object.assign({}, editFlags)
        if (next[name]) delete next[name]
        else next[name] = true
        editFlags = next
        editError = ""
    }

    // the sections to offer: the config's, plus one a preset brought with it
    readonly property var editCategories: {
        var names = model ? model.categories.map(c => c.name) : []
        if (editCategory !== "" && names.indexOf(editCategory) < 0) names = names.concat([editCategory])
        return names
    }

    readonly property var conflicts: editMode === "" || !model ? []
        : HyprBinds.conflictsFor(model, editKeys, editRow ? editRow.callStart : -1)

    function save() {
        var keys = HyprBinds.tidyKeys(editKeys)
        var cmd = editCmdKept ? editRow.cmdSrc : editCmd.trim()
        var isMouse = editFlags["mouse"] === true
        if (keys.keyCount === 0) { editError = "The combo needs a key, not just modifiers"; return }
        if (keys.keyCount > 1 && !isMouse) { editError = "One key per combo — join them with + only after modifiers"; return }
        if (cmd === "") {
            editError = editKind === "lua" ? "The action can't be empty" : "The command can't be empty"
            return
        }
        if (editKind === "lua" && cmd.indexOf("(") < 0) {
            editError = "A Lua action is a call, like hl.dsp.window.close()"
            return
        }

        var norm = HyprBinds.normalizeKeys(keys.text)
        if (conflicts.length > 0 && conflictAck !== norm) {
            conflictAck = norm
            editError = ""
            return
        }

        var fields = {
            keys: keys.text, desc: editDesc, category: editCategory,
            kind: editKind, command: cmd, src: cmd,
            opts: editFlagsSimple ? HyprBinds.optsSource(editFlags) : editOptsSrc,
        }
        if (editMode === "add") {
            commit(HyprBinds.addBind(model, fields), "Added " + keys.text)
        } else {
            commit(HyprBinds.editBind(model, editRow, fields), "Updated " + keys.text)
        }
    }

    function remove() {
        commit(HyprBinds.removeBind(model, editRow), "Deleted " + editRow.keys)
    }

    // --- writing ---------------------------------------------------------

    function commit(newText, message) {
        if (busy) return
        luaFile.reload()
        if (luaFile.text() !== model.src) {
            reparse(true)
            say("binds.lua changed on disk since it was read; nothing written", true)
            return
        }
        if (newText === model.src) { closeEditor(); return }
        pendingMessage = message
        lastWritten = newText
        HyprLuaWrite.write(newText, root.written)
    }

    function undo() {
        if (busy) return
        luaFile.reload()
        if (luaFile.text() !== lastWritten) {
            lastWritten = ""
            say("binds.lua has changed since the last write; not undoing over it", true)
            return
        }
        pendingMessage = "Undone"
        lastWritten = ""
        HyprLuaWrite.undo(root.written)
    }

    // HyprLuaWrite's result for a write or undo started here
    function written(status, detail) {
        luaFile.reload()
        reparse(false)

        if (status === "syntax") {
            lastWritten = ""
            editError = HyprLuaWrite.syntaxMessage(detail)
            if (editMode === "") say(HyprLuaWrite.syntaxMessage(detail), true)
            return
        }
        if (status !== "ok") {
            lastWritten = ""
            say("Couldn't write binds.lua" + (detail ? ": " + detail.split("\n")[0] : ""), true)
            return
        }
        closeEditor()
        clearSelection()
        var complaint = HyprLuaWrite.reloadComplaint(detail)
        if (complaint !== "") say("Written, but Hyprland reports: " + complaint, true)
        else say(pendingMessage, false)
    }

    // --- key capture -----------------------------------------------------

    // While recording or finding keys Hyprland sits in an empty submap, so
    // combos reach this page; Escape (non-consuming) always gets out.
    readonly property bool holdingKeys: capturing || finding
    readonly property string holdKeys: 'if not singularityCapture then '
        + 'hl.define_submap("singularity-capture", function() '
        + 'hl.bind("Escape", hl.dsp.submap("reset"), { non_consuming = true }) end) '
        + 'singularityCapture = true end '
        + 'hl.dispatch(hl.dsp.submap("singularity-capture"))'
    readonly property string releaseKeys: 'hl.dispatch(hl.dsp.submap("reset"))'
    onHoldingKeysChanged: Quickshell.execDetached(["hyprctl", "eval", holdingKeys ? holdKeys : releaseKeys])
    Component.onDestruction: if (holdingKeys) Quickshell.execDetached(["hyprctl", "eval", releaseKeys])

    // the editor's sink takes the keys once it sees capturing go true
    function startCapture() {
        captureMods = ""
        capturing = true
    }

    function startFind() {
        closeEditor()
        captureMods = ""
        finding = true
        findSink.forceActiveFocus()
    }
    function stopFind() {
        finding = false
        search.forceFocus()
    }

    // the keycaps column, in both lists
    readonly property int keysWidth: Theme.fit(150)

    // --- layout ----------------------------------------------------------

    function focusSearch() { search.forceFocus() }

    // search, or the combo being pressed, with Press keys beside it
    Item {
        width: parent.width
        height: Theme.rowHeightTall + Theme.spaceM

        FlyoutInput {
            id: search
            anchors.left: parent.left
            anchors.right: findChip.left
            anchors.rightMargin: Theme.spaceM
            height: parent.height
            visible: !root.finding
            glyph: "/"
            placeholder: "Search keys, descriptions, commands"
            echoPassword: false
            onTextChanged: root.query = text
            onEscapePressed: {
                if (text !== "") text = ""
                else if (root.findKeys !== "") root.findKeys = ""
                else if (root.selectionCount > 0) root.clearSelection()
            }
        }

        CaptureBox {
            body: root
            anchors.fill: search
            visible: root.finding
            prompt: "Press the keys to look up · Escape to stop"

            KeySink {
                id: findSink
                body: root
                active: root.finding
                onCancelled: root.stopFind()
                onChord: keys => {
                    search.text = ""
                    root.findKeys = keys
                    root.stopFind()
                }
            }
        }

        FlyoutChip {
            id: findChip
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.finding ? "Stop" : "Press keys"
            icon: "󰌌"
            selected: root.finding
            onClicked: root.finding ? root.stopFind() : root.startFind()
        }
    }

    // the combo being looked up, while there is one
    Item {
        visible: root.findKeys !== ""
        width: parent.width
        height: visible ? Theme.rowHeightTall : 0

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceM

            BindLabel {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.subtext
                font.pixelSize: Theme.fontSmall
                text: root.groups.length > 0 ? "The bind on" : "Nothing uses"
            }
            Keycaps { anchors.verticalCenter: parent.verticalCenter; keys: root.findKeys }
            FlyoutChip {
                anchors.verticalCenter: parent.verticalCenter
                text: "Show all"
                onClicked: root.findKeys = ""
            }
        }
    }

    // counts, Undo, and the file all of this is about: the path is a link,
    // and while a bind is open it opens on that bind's line
    Item {
        width: parent.width
        height: Theme.headingHeight

        BindLabel {
            anchors.left: parent.left
            anchors.right: undoChip.left
            anchors.rightMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Theme.fontSmall
            color: Theme.subtext
            text: root.busy ? "Writing…"
                : !root.model ? ""
                : root.model.rows.length + " binds · " + root.editableCount + " editable here"
                    + (root.editableCount < root.model.rows.length ? ", the rest open in the file" : "")
        }

        FlyoutChip {
            id: undoChip
            anchors.right: confLink.left
            anchors.rightMargin: root.lastWritten !== "" ? Theme.spaceL : 0
            anchors.verticalCenter: parent.verticalCenter
            width: visible ? implicitWidth : 0
            text: "Undo"
            visible: root.lastWritten !== ""
            enabled: !root.busy
            onClicked: root.undo()
        }

        BindLabel {
            id: confLink
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Theme.fontSmall
            font.underline: linkMouse.containsMouse
            color: linkMouse.containsMouse ? Theme.textStrong : Theme.subtext
            text: root.shortConfPath + (root.linkLine > 0 ? ":" + root.linkLine : "")

            MouseArea {
                id: linkMouse
                anchors.fill: parent
                anchors.margins: -Theme.spaceS
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openConf(root.linkLine)
            }
        }
    }

    // ---- the list: your binds, then the suggestions ----
    Item {
        width: parent.width
        height: root.bodyHeight
            - (root.findKeys !== "" ? Theme.rowHeightTall + Theme.spaceM : 0)
            - (selectionBar.visible ? selectionBar.height + Theme.spaceM : 0)

        Flickable {
            id: list
            anchors.fill: parent
            // room for the rows' hover fill, which bleeds past the column
            anchors.leftMargin: -Theme.spaceS
            anchors.rightMargin: -Theme.spaceS
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: listCol
                x: Theme.spaceS
                width: list.width - Theme.spaceS * 2
                spacing: Theme.spaceXs

                Repeater {
                    model: root.groups

                    Column {
                        id: group
                        required property var modelData
                        width: listCol.width
                        spacing: Theme.spaceXs

                        Item { width: 1; height: Theme.spaceS }
                        FlyoutHeading { text: group.modelData ? group.modelData.name.toUpperCase() + "  " + group.modelData.rows.length : "" }

                        Repeater {
                            model: group.modelData.rows

                            Column {
                                id: row
                                required property var modelData
                                readonly property string slot: "row:" + modelData.callStart
                                readonly property bool open: root.editSlot === slot
                                width: group.width

                                // keycaps and the description; the command shows
                                // once it's opened
                                Item {
                                    width: parent.width
                                    height: Theme.rowHeight + Theme.spaceXs

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.leftMargin: -Theme.spaceS
                                        anchors.rightMargin: -Theme.spaceS
                                        radius: Theme.radiusInner
                                        color: rowMouse.containsMouse ? Theme.hoverFill : "transparent"
                                        // the open one, as in every list that opens in place
                                        RowMark { on: row.open; radius: parent.radius }
                                    }

                                    Item {
                                        id: keysCell
                                        anchors.left: parent.left
                                        anchors.leftMargin: row.open ? Theme.spaceM : 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: root.keysWidth
                                        height: caps.height
                                        clip: true

                                        Keycaps {
                                            id: caps
                                            keys: row.modelData.keys
                                            alert: row.modelData.conflict === true
                                        }
                                    }

                                    BindLabel {
                                        anchors.left: keysCell.right
                                        anchors.leftMargin: Theme.spaceL
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, endCell.x - Theme.spaceM - x)
                                        text: row.modelData.desc
                                        color: row.open || rowMouse.containsMouse ? Theme.textStrong : Theme.text
                                    }

                                    // a lock on the ones that can't be edited
                                    // here; on hover, a pencil or their line
                                    BindLabel {
                                        id: endCell
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(Theme.fs(18), implicitWidth)
                                        horizontalAlignment: Text.AlignRight
                                        elide: Text.ElideNone
                                        readonly property bool hot: rowMouse.containsMouse || row.open
                                        text: row.modelData.editable ? (hot ? "󰏫" : "")
                                            : hot ? "line " + row.modelData.line + " 󰏌" : "󰌾"
                                        color: hot ? Theme.textStrong : Theme.muted
                                        font.family: row.modelData.editable || !hot ? Theme.fontIcon : Theme.textFont(QsWindow.window)
                                        font.pixelSize: row.modelData.editable || !hot ? Theme.fontIconSize : Theme.fontSmall
                                    }

                                    MouseArea {
                                        id: rowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (!root.busy) root.openBind(row.modelData)
                                    }
                                }

                                Loader {
                                    width: parent.width
                                    active: row.open
                                    visible: active
                                    sourceComponent: row.modelData.editable ? editorComp : readoutComp
                                    Component { id: editorComp; BindEditor { body: root } }
                                    Component { id: readoutComp; BindReadout { body: root; row: row.modelData } }
                                }
                            }
                        }

                        AddRow {
                            body: root
                            // the group can go before its rows do, on a re-sort
                            slot: group.modelData ? "add:" + group.modelData.name : ""
                            section: group.modelData ? group.modelData.section : ""
                        }
                    }
                }

                // nothing found
                BindLabel {
                    visible: root.model !== null && root.groups.length === 0 && root.findKeys === ""
                    width: parent.width
                    topPadding: Theme.spaceXl
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.subtext
                    text: root.query !== "" ? "No binds match \"" + root.query + "\"" : "No hl.bind() calls found"
                }
                // a combo nothing uses: offer it
                AddRow {
                    body: root
                    visible: root.model !== null && root.groups.length === 0 && root.findKeys !== ""
                    slot: "find"
                    keys: root.findKeys
                    label: "Add a bind on " + root.findKeys + "…"
                }

                PresetList { width: parent.width; body: root; keysWidth: root.keysWidth }
            }
        }

        // scroll indicator, out in the page's gutter where every other
        // page keeps its own
        ScrollBar {
            anchors.right: parent.right
            anchors.rightMargin: -(Theme.scrollGutter + Theme.spaceS)
            flickable: list
        }
    }

    // ---- what's ticked, and the one button that writes it ----
    ControlBox {
        id: selectionBar
        visible: root.selectionCount > 0
        width: parent.width
        height: visible ? Theme.rowHeightTall + Theme.panelPad * 2 : 0
        ground: Theme.fieldFill
        edge: root.selectedTaken > 0 ? Theme.alert : Theme.stroke

        BindLabel {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spaceXl
            anchors.right: selectionActions.left
            anchors.rightMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.textStrong
            text: root.selectionCount + (root.selectionCount === 1 ? " preset selected" : " presets selected")
                + (root.selectedTaken > 0
                    ? " · " + root.selectedTaken + " with conflicts"
                    : "")
        }

        Row {
            id: selectionActions
            anchors.right: parent.right
            anchors.rightMargin: Theme.spaceXl
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceM

            FlyoutChip { text: "Clear"; onClicked: root.clearSelection() }
            FlyoutChip {
                text: (root.selectedTaken > 0 && root.presetAck ? "Add anyway · " : "Add ") + root.selectionCount
                selected: true
                enabled: !root.busy && root.model !== null
                onClicked: root.addSelected()
            }
        }
    }
}
