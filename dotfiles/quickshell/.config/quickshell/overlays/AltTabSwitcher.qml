// The ALT+Tab switcher: the open windows, most recently used first. The
// selection lives here, so nothing is focused until ALT comes up. Tab and
// SHIFT+Tab arrive over IPC (Hyprland's binds win); the ALT release and
// Escape through this window's keyboard grab. Cards per
// Theme.altTabStyle: icon, icon and title, or a still of the window.

import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../services"
import "../controls"

OverlayWindow {
    id: root

    // the ShellRoot, whose altTab* signals carry the binds
    required property var shellRoot

    readonly property bool open: scope.openFlyout === "alttab"

    // captured once by begin(): live focus history would reshuffle the row
    // mid-cycle
    property var windows: []

    property int selected: 0

    // the gesture this switcher belongs to (alttab.lua's altTabWatchGen),
    // -1 when none was sent. By it a release that beats its switcher applies to
    // that gesture only.
    property int gen: -1
    // the gesture the open switcher belongs to; -1 when none
    property int openGen: -1
    // a gesture whose ALT release arrived before its switcher opened;
    // no switcher opens for it. -1 for none.
    property int pendingCommitGen: -1
    // the last gesture committed, to drop duplicate releases
    property int committedGen: -1

    // -1 when unparseable (a hand-run `qs ipc call`)
    function parseGen(raw) {
        const n = parseInt(raw)
        return isNaN(n) ? -1 : n
    }

    // a Hyprland reload restarts ids at 1: forget the old numbering
    function checkEpoch(g) {
        if (g < 0 || g >= committedGen) return
        committedGen = -1
        pendingCommitGen = -1
    }

    // ALT+Tab on the focused monitor: the first Tab opens the switcher,
    // later ones step it.
    Connections {
        target: root.shellRoot

        // the focus test is in each handler: an `enabled` binding
        // re-evaluated mid-dispatch missed signals
        function onAltTabTab(clientsJson) {
            if (!root.scope.isFocusedScreen()) return
            if (root.open) {
                root.step(1)
                return
            }
            root.begin(clientsJson)
            if (root.windows.length <= 1) return

            root.checkEpoch(root.gen)
            root.openGen = root.gen

            // its release already came: commit (a fast tap's swap)
            // instead of opening. `>=`: the release carries the last Tab's id.
            if (root.gen >= 0 && root.pendingCommitGen >= root.gen) {
                root.pendingCommitGen = -1
                root.commit()
                return
            }
            root.scope.openFlyout = "alttab"
        }
        function onAltTabStep(delta, gen) {
            if (root.open) root.step(delta)
        }
        function onAltTabCommit(gen) {
            const g = root.parseGen(gen)
            if (!root.open) {
                root.checkEpoch(g)
                // remembered for the case above (focused screen,
                // gestures not yet committed)
                if (root.scope.isFocusedScreen() && g > root.committedGen)
                    root.pendingCommitGen = Math.max(root.pendingCommitGen, g)
                return
            }
            // any release closes an open switcher
            root.pendingCommitGen = -1
            root.commit()
        }
        function onAltTabCancel() {
            root.pendingCommitGen = -1
            if (root.open) root.cancel()
        }
    }

    // MRU order, starting on 1 so a tap swaps back and forth. `clientsJson`
    // is {"gen": N, "clients": <hyprctl clients -j>} (an object: `qs ipc call`
    // splits a top-level array), read fresh each gesture since Quickshell's
    // cached focusHistoryID is stale.
    function begin(clientsJson) {
        let clients
        let parsed
        try { parsed = JSON.parse(clientsJson) } catch (e) { parsed = {} }
        clients = parsed.clients
        gen = parsed.gen === undefined ? -1 : parsed.gen

        // the shell's own windows count like any other
        const cs = (clients || []).filter(c => c.class)

        // the focused window's workspace, or with altTabScope "all" every
        // regular workspace
        const current = cs.find(c => c.focusHistoryID === 0)
        const all = Theme.altTabScope === "all"
        const onWs = current
            ? cs.filter(c => c.workspace && (c.workspace.name === current.workspace.name
                                             || (all && !c.workspace.name.startsWith("special:"))))
            : cs
        onWs.sort((a, b) => a.focusHistoryID - b.focusHistoryID)
        const listed = onWs.filter(c => !Apps.isBackTab(c, onWs))

        const byAddr = {}
        for (const tl of Hyprland.toplevels.values) {
            const o = tl.lastIpcObject
            if (o && o.class) byAddr["0x" + tl.address] = tl
        }

        const out = []
        for (const c of listed) if (byAddr[c.address]) out.push(byAddr[c.address])

        windows = out
        selected = out.length > 1 ? 1 : 0
    }

    function step(delta) {
        const n = windows.length
        if (n === 0) return
        selected = ((selected + delta) % n + n) % n
    }

    // Focuses the highlighted window: close first (releasing the grab hands
    // focus back), then focus, repeated once shortly after (retryTimer) as
    // the bounce can land late.
    function commit() {
        const win = windows[selected]
        scope.openFlyout = ""
        // marks the gesture done, so the other release route is dropped
        committedGen = Math.max(committedGen, openGen)
        openGen = -1
        if (win) {
            const addr = win.address
            const addr_str = "address:0x" + addr
            const refocus = () => {
                Hyprland.dispatch("hl.dsp.focus({window=\"" + addr_str + "\"})")
            }
            const bringToTop = () => {
                Hyprland.dispatch("hl.dsp.window.bring_to_top()")
            }
            Qt.callLater(refocus)
            Qt.callLater(bringToTop)
            retryTimer.action = refocus
            retryTimer.restart()
        }
    }

    Timer {
        id: retryTimer
        interval: 150
        property var action: null
        onTriggered: if (action) action()
    }

    // Escape. Marks the gesture committed too, so the ALT release still to
    // come isn't kept as one waiting for a switcher.
    function cancel() {
        scope.openFlyout = ""
        committedGen = Math.max(committedGen, openGen)
        openGen = -1
    }

    visible: open && windows.length > 0
    // Exclusive: only a focused client sees a modifier release.
    // alttab.lua's key-state poll catches a release before the grab.
    focusMode: WlrKeyboardFocus.Exclusive
    layerNamespace: "singularity-alttab"
    // The optional full-screen frost matches the power menu on every display.
    WlrLayershell.namespace: (unblurred && !Settings.altTabBlur ? "unblurred-" : "") + layerNamespace

    Rectangle {
        anchors.fill: parent
        visible: Settings.altTabBlur
        color: Theme.scrim
    }

    // focus the item once the window is up, or the grab does nothing
    onVisibleChanged: if (visible) keyHandler.forceActiveFocus()

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: true

        // Only Escape: Tab, SHIFT+Tab and grave are bound in binds.lua and
        // never reach this window.
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.cancel()
                event.accepted = true
            }
        }

        // The ALT release commits: ALT itself coming up, or any other key
        // coming up once ALT is no longer held (Tab released after ALT).
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt || !(event.modifiers & Qt.AltModifier)) {
                root.commit()
                event.accepted = true
            }
        }
    }

    // cards wrap once a row would be wider than the screen; the highlighted
    // window's app and title are the caption under them
    readonly property bool previews: Theme.altTabStyle === "previews"
    readonly property bool titled: Theme.altTabStyle === "titled"
    readonly property bool iconsOnly: Theme.altTabStyle === "icons"
    readonly property int cardW: previews ? Theme.fs(220) : titled ? Theme.fs(120) : Theme.fs(80)
    readonly property int cardH: previews ? Theme.fs(140) : Theme.fs(80) + (titled ? Theme.fs(22) : 0)
    // the launcher's padding inside the frame, and as much again outside it
    readonly property int pad: Theme.panelPad * 2
    readonly property int maxColumns: Math.max(1, Math.floor((width - pad * 6 + list.spacing) / (cardW + list.spacing)))
    // the caption may widen the frame past a short row, up to this
    readonly property int captionMax: Math.min(Theme.fs(560), width - pad * 6)

    function titleOf(win) {
        const o = win ? win.lastIpcObject : null
        return o ? (o.title || o.class || "") : ""
    }

    // Sized for the longest title, not the highlighted one, so the frame
    // holds still while Tab walks the row.
    FontMetrics {
        id: captionMetrics
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontBody
    }
    FontMetrics {
        id: eyebrowMetrics
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontCaption
    }
    readonly property int captionW: {
        let w = 0
        for (const win of windows) w = Math.max(w, captionMetrics.advanceWidth(titleOf(win)))
        return Math.ceil(w)
    }

    PanelFrame {
        anchors.centerIn: parent
        width: body.width + root.pad * 2
        height: Math.min(root.height - root.pad * 4, body.height + root.pad * 2)
        // cuts off rows past what even a wrapped grid shows
        clip: true

        Column {
            id: body
            anchors.centerIn: parent
            spacing: Theme.spaceXl
            // the icons style is the icons alone, without the caption
            width: root.iconsOnly ? list.width : Math.max(list.width, Math.min(root.captionW, root.captionMax))

            Grid {
                id: list
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spaceL
                columns: Math.min(root.windows.length, root.maxColumns)

                Repeater {
                    model: root.windows

                    ControlBox {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool active: index === root.selected
                        readonly property var ipc: modelData.lastIpcObject || ({})
                        readonly property string cls: ipc.class || ""

                        width: root.cardW
                        height: root.cardH
                        on: active
                        ground: active ? Theme.selectedSolid : Theme.surface

                        // No Behavior on colour here: the highlight has to keep up
                        // with held-Tab autorepeat, and a fade would smear it.

                        // previews: one frame of the window, fitted inside the card
                        ScreencopyView {
                            visible: root.previews
                            anchors.fill: parent
                            anchors.margins: Theme.spaceS
                            captureSource: root.previews && root.open && card.modelData.wayland ? card.modelData.wayland : null
                            live: false
                            constraintSize: Qt.size(width, height)
                            opacity: card.active ? 1 : 0.7
                        }

                        Item {
                            id: ico
                            // centred, higher up over a title, or small in a
                            // preview's corner
                            x: root.previews ? Theme.spaceM : (parent.width - width) / 2
                            y: root.previews ? parent.height - height - Theme.spaceM
                                : root.titled ? Theme.spaceL : (parent.height - height) / 2
                            implicitWidth: root.previews ? Theme.fs(28) : Theme.fs(48)
                            implicitHeight: implicitWidth
                            opacity: card.active || root.previews ? 1 : 0.55

                            readonly property string iconPath: Apps.iconForClass(card.cls, card.ipc.title)

                            IconImage {
                                anchors.fill: parent
                                visible: ico.iconPath !== ""
                                source: ico.iconPath
                            }

                            // the shell's own windows, and anything else with no
                            // themed icon: a glyph rather than an empty card
                            Text {
                                anchors.centerIn: parent
                                visible: ico.iconPath === ""
                                text: Apps.glyphForWindow(card.cls, card.ipc.title)
                                color: Theme.text
                                font.family: Theme.fontIcon
                                font.pixelSize: Theme.fs(40)
                            }
                        }

                        Text {
                            visible: root.titled
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Theme.spaceS
                            x: Theme.spaceS
                            width: parent.width - Theme.spaceS * 2
                            horizontalAlignment: Text.AlignHCenter
                            text: card.ipc.title || ""
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            color: card.active ? Theme.textStrong : Theme.subtext
                            font.family: Theme.textFont(QsWindow.window)
                            font.weight: Theme.bodyWeight(QsWindow.window)
                            font.pixelSize: Theme.fontCaption
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selected = card.index
                                root.commit()
                            }
                        }
                    }
                }
            }

            // each line held to its font's line height, so a fallback glyph
            // can't make it taller
            Column {
                visible: !root.iconsOnly
                width: parent.width
                spacing: Theme.spaceXs

                Text {
                    width: parent.width
                    height: Math.ceil(eyebrowMetrics.height)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    readonly property var ipc: root.windows[root.selected] ? root.windows[root.selected].lastIpcObject : null
                    text: ipc ? Apps.nameForWindow(ipc.class, ipc.title) : ""
                    color: Theme.textDisabled
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontCaption
                }

                Text {
                    width: parent.width
                    height: Math.ceil(captionMetrics.height)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideMiddle
                    maximumLineCount: 1
                    text: root.titleOf(root.windows[root.selected])
                    color: Theme.text
                    font.family: Theme.textFont(QsWindow.window)
                    font.weight: Theme.bodyWeight(QsWindow.window)
                    font.pixelSize: Theme.fontBody
                }
            }
        }
    }
}
