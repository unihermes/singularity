// A conversation's rows (ClaudeSession.entries): what you sent in a tinted
// bubble at the right with its attachments under it, thinking in dim italics,
// the steps of a turn in one box that folds when it's done (AiSteps.js), and
// under the engine's name its replies as markdown you can
// select (Markdown.js; fenced code in a box of its own with Copy, an
// artifact as a card that opens it in a window), each
// tool call as a line (a click opens what it did), errors and notes.
// Follows the end while it's in view; scrolling up stops that.

import Quickshell
import QtQuick
import "../services"
import "../services/Markdown.js" as Markdown
import "../services/ai/AiSteps.js" as Steps
import "../controls"
import "../services/ai"

Item {
    id: root

    required property var session
    property bool available: true
    property string tab: "chat"
    // Edit on the last message sent
    signal editRequested(string text, string images)
    readonly property int lastStep: {
        for (var i = runs.length - 1; i >= 0; i--) if (runs[i]) return i
        return -1
    }
    readonly property int lastSent: {
        for (var i = root.session.entries.count - 1; i >= 0; i--)
            if (root.session.entries.get(i).kind === "user") return i
        return -1
    }

    // the kind of the row above, past thinking without text
    function kindBefore(index) {
        for (var i = index - 1; i >= 0; i--) {
            var e = root.session.entries.get(i)
            if (e.kind !== "reasoning" || e.text.trim() !== "") return e.kind
        }
        return ""
    }

    // each row's run of steps, or null (AiSteps.js)
    property var runs: []
    // the runs folded or unfolded by hand, by their first row
    property var folds: ({})
    function findRuns() { runs = Steps.find(i => root.session.entries.get(i), root.session.entries.count) }
    function runOpen(run) { return folds[run.start] !== undefined ? folds[run.start] : !run.done }
    function toggleRun(run) {
        var f = Object.assign({}, folds)
        f[run.start] = !runOpen(run)
        folds = f
    }
    onSessionChanged: { folds = ({}); findRuns() }
    Connections {
        target: root.session
        function onBusyChanged() { Qt.callLater(root.findRuns) }
        function onGenerationChanged() { root.folds = ({}) }
    }
    Connections {
        target: root.session.entries
        function onCountChanged() { Qt.callLater(root.findRuns) }
    }

    // a tool's input and output as styled text, a diff's lines coloured
    function styled(body, result) {
        var out = []
        String(body || "").split("\n").slice(0, 200).forEach(l => {
            var c = l[0] === "+" ? Theme.good : l[0] === "-" ? Theme.alert
                : l.indexOf("@@") === 0 ? Theme.subtext : Theme.text
            out.push("<font color='" + c + "'>" + (Markdown.esc(l) || "&nbsp;") + "</font>")
        })
        if (result) {
            if (out.length > 0) out.push("<font color='" + Theme.muted + "'>──</font>")
            String(result).split("\n").slice(0, 60).forEach(l => out.push(Markdown.esc(l) || "&nbsp;"))
        }
        return out.join("<br>")
    }

    readonly property string emptyText: !available ? (Ai.antigravity(tab) ? "Antigravity's CLI isn't installed. Install it (the antigravity-cli package) and sign in with `agy login`."
            : Ai.hermes(tab) ? "Hermes Agent isn't installed (~/.local/bin/hermes)."
            : Ai.codex(tab) ? "Codex is required for this engine." : "Claude Code isn't installed. Install it (the claude-code package) and sign in with `claude` once.")
        : tab === "chat" ? (Ai.engines.chat === "claude" ? "Ask anything" : "Ask " + Ai.engineNames[Ai.engines.chat] + " anything") + ". Attach a screenshot, the clipboard or the selected text with 󰐕 below. Ctrl+/ lists the shortcuts."
        : Ai.hermes("code") ? "Hermes Agent in the folder above. It asks before it edits a file, unless you change that under the box, and before risky commands."
        : (Ai.engines.code === "claude" ? "Claude Code" : Ai.engineNames[Ai.engines.code]) + " in the folder above. It asks before it runs a command or edits a file, unless you change that under the box."

    Text {
        visible: root.session.empty
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.emptyText
        color: Theme.subtext
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontSmall
    }

    // the colours the markdown's rich text is drawn in
    readonly property var ink: ({
        text: String(Theme.text), strong: String(Theme.textStrong), muted: String(Theme.subtext),
        accent: String(Theme.accent), codeFill: String(Theme.overlay), codeInk: String(Theme.textStrong),
        rule: String(Theme.stroke)
    })
    // a finished reply's, brighter than the notes on the way to it
    readonly property var replyInk: Object.assign({}, ink, { text: ink.strong })

    // a reply's prose
    Component {
        id: textPart
        AiSelectable {
            textFormat: TextEdit.RichText
            text: Markdown.html(parent.part.text, parent.bright ? root.replyInk : root.ink)
            onLinkActivated: link => Qt.openUrlExternally(link)

            HoverHandler {
                cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
            }
        }
    }

    // a reply's fenced code: its language and Copy over it, in a box of its own
    Component {
        id: codePart
        ControlBox {
            id: block
            readonly property var part: parent.part
            height: codeHead.height + codeText.implicitHeight + Theme.spaceS + Theme.spaceM
            sunken: true
            ground: Theme.meterTrack

            Item {
                id: codeHead
                width: parent.width
                height: Theme.rowHeightDense
                AiCaption {
                    x: Theme.spaceM
                    anchors.verticalCenter: parent.verticalCenter
                    text: block.part.lang || "code"
                }
                AiAction {
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceM
                    anchors.verticalCenter: parent.verticalCenter
                    label: "󰆏 Copy"
                    copies: block.part.code
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Theme.borderWidth
                    color: Theme.stroke
                }
            }

            AiSelectable {
                id: codeText
                x: Theme.spaceM
                y: codeHead.height + Theme.spaceS
                width: parent.width - Theme.spaceM * 2
                wrapMode: TextEdit.WrapAnywhere
                textFormat: TextEdit.PlainText
                text: block.part.code
                color: Theme.textStrong
                font.pixelSize: Theme.fontSmall
            }
        }
    }

    // a reply's artifact: a card that opens it in a window (Ai.openArtifact),
    // in the browser, or copies its source; "Writing" until its fence closes
    Component {
        id: artifactPart
        ControlBox {
            id: card
            readonly property var part: parent.part
            readonly property var kinds: ({
                html: ["󰌝", "HTML"], react: ["󰜈", "React"], svg: ["󰜡", "SVG"],
                mermaid: ["󰙅", "Diagram"], markdown: ["󰍔", "Document"], md: ["󰍔", "Document"]
            })
            readonly property var kind: kinds[part.type] || ["󰈔", part.type]
            height: Theme.spaceM * 2 + Theme.rowHeightDense * 2 + Theme.spaceS
            sunken: true
            ground: Theme.meterTrack

            Text {
                id: kindGlyph
                x: Theme.spaceM
                y: Theme.spaceM
                width: Theme.iconCell
                height: Theme.rowHeightDense
                verticalAlignment: Text.AlignVCenter
                text: card.kind[0]
                color: Theme.accent
                font.family: Theme.fontIcon
                font.pixelSize: Theme.fontBody
            }
            AiCaption {
                anchors.left: kindGlyph.right
                anchors.leftMargin: Theme.spaceS
                anchors.right: parent.right
                anchors.rightMargin: Theme.spaceM
                y: Theme.spaceM
                height: Theme.rowHeightDense
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: card.part.title || "Artifact"
                color: Theme.textStrong
                font.pixelSize: Theme.fontBody
            }

            AiCaption {
                x: Theme.spaceM
                y: Theme.spaceM + Theme.rowHeightDense + Theme.spaceS
                height: Theme.rowHeightDense
                verticalAlignment: Text.AlignVCenter
                text: card.part.done ? card.kind[1] : card.kind[1] + " · Writing…"
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: Theme.spaceM
                y: Theme.spaceM + Theme.rowHeightDense + Theme.spaceS
                height: Theme.rowHeightDense
                spacing: Theme.spaceL
                visible: card.part.done

                Repeater {
                    model: [
                        { label: "󰏌 Open", act: "open" },
                        { label: "󰖟 Browser", act: "browser" },
                        { label: "󰆏 Copy", act: "copy" }
                    ]
                    AiAction {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        label: modelData.label
                        copies: modelData.act === "copy" ? card.part.code : ""
                        onClicked: if (modelData.act !== "copy") Ai.openArtifact(card.part, modelData.act === "browser")
                    }
                }
            }
        }
    }

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // a drag selects text instead of flicking; the wheel scrolls below
        interactive: false
        model: root.session.entries

        property bool follow: true

        // the end by the last row that has a height: put at an empty one, the
        // list takes every row for empty and shows none
        function toEnd() {
            for (var i = count - 1; i > 0; i--) {
                var e = root.session.entries.get(i), run = root.runs[i]
                if (run && run.start !== i && !root.runOpen(run)) continue
                if (e.kind !== "reasoning" || e.streaming || e.text.trim() !== "") break
            }
            if (i >= 0) positionViewAtIndex(i, ListView.End)
        }

        // a wheel notch moves a fixed step, a touchpad twice its own distance
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y * 2
                    : event.angleDelta.y / 120 * Theme.sp(160)
                const top = list.originY
                const bottom = Math.max(top, list.originY + list.contentHeight - list.height)
                list.contentY = Math.max(top, Math.min(bottom, list.contentY - dy))
                list.follow = list.contentY >= bottom - 1
            }
        }
        onMovementEnded: follow = atYEnd
        onCountChanged: if (follow) Qt.callLater(toEnd)
        onContentHeightChanged: if (follow && !moving) Qt.callLater(toEnd)
        // a fresh conversation starts at the end again
        Connections {
            target: root.session
            function onSessionIdChanged() { list.follow = true }
        }

        delegate: Item {
            id: entry
            required property int index
            required property string kind
            required property string text
            required property string timestamp
            required property string note
            required property string images
            required property string name
            required property string detail
            required property string body
            required property string result
            required property string phase
            required property bool streaming
            required property bool final
            required property bool open

            readonly property var run: root.runs[index] || null
            readonly property bool opensRun: run !== null && run.start === index
            readonly property bool closesRun: run !== null && (run.end === index || !shown)
            readonly property bool shown: run === null || root.runOpen(run)
            // the last step's room above the box's edge
            readonly property real foot: run !== null && closesRun ? Theme.spaceM : 0

            // a run of tool calls sits close together; anything else gets room
            readonly property real gap: index === 0 ? 0
                : run !== null && !opensRun && kind !== "tool" ? Theme.spaceM
                : kind === "tool" && root.kindBefore(index) === "tool" ? Theme.spaceXs : Theme.spaceL
            // thinking that came without its text: a label while it lasts,
            // then no row at all
            readonly property bool wordless: kind === "reasoning" && text.trim() === ""
            readonly property bool breakBefore: kind === "user" && index > 0

            width: list.width - Theme.scrollGutter
            // not read back from `visible`, which is also false while the sidebar is hidden
            readonly property bool present: (shown || opensRun) && !(wordless && !streaming)
            visible: present
            height: !present ? 0 : gap + turnDivider.height + (opensRun ? runHead.height : 0)
                + (shown ? loader.height + foot : 0)

            // this row's part of the box round its run
            Item {
                visible: entry.run !== null
                y: entry.opensRun ? entry.gap : 0
                width: parent.width
                height: parent.height - y
                clip: true
                Rectangle {
                    readonly property real past: radius + border.width
                    y: entry.opensRun ? 0 : -past
                    width: parent.width
                    height: parent.height - y + (entry.closesRun ? 0 : past)
                    radius: Theme.radiusInner
                    color: "transparent"
                    border.width: Theme.borderWidth
                    border.color: Theme.stroke
                }
            }

            // the run's line: how many steps and the last one, a click folds it
            Item {
                id: runHead
                visible: entry.opensRun
                y: entry.gap
                width: parent.width
                height: Theme.rowHeightDense + Theme.spaceS
                readonly property bool live: visible && root.session.busy && !entry.run.done && entry.run.end === root.lastStep

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.borderWidth
                    radius: Theme.radiusInner
                    color: runMouse.containsMouse ? Theme.hoverFill : "transparent"
                }
                Text {
                    id: runGlyph
                    x: Theme.spaceM
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.iconCell
                    text: runHead.live ? "󰔟" : "󰄬"
                    color: runHead.live ? Theme.accent : Theme.subtext
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontSmall
                }
                AiCaption {
                    anchors.left: runGlyph.right
                    anchors.right: runChevron.left
                    anchors.rightMargin: Theme.spaceS
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: !entry.opensRun ? "" : entry.run.steps + (entry.run.steps === 1 ? " step" : " steps")
                        + (entry.shown || !entry.run.last ? "" : " · " + root.session.oneLine(entry.run.last))
                    color: runMouse.containsMouse ? Theme.textStrong : Theme.subtext
                    font.pixelSize: Theme.fontSmall
                }
                Text {
                    id: runChevron
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spaceM
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.shown ? "󰅀" : "󰅂"
                    color: Theme.subtext
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontSmall
                }
                MouseArea {
                    id: runMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleRun(entry.run)
                }
            }

            Item {
                id: turnDivider
                y: entry.gap
                width: parent.width
                height: entry.breakBefore ? Theme.rowHeightDense + Theme.spaceM : 0
                visible: entry.breakBefore

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: dividerText.left
                    anchors.rightMargin: Theme.spaceL
                    height: Theme.sp(1)
                    color: Theme.strokeHover
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: dividerText.right
                    anchors.leftMargin: Theme.spaceL
                    anchors.right: parent.right
                    height: Theme.sp(1)
                    color: Theme.strokeHover
                }
                AiCaption {
                    id: dividerText
                    anchors.centerIn: parent
                    text: {
                        if (!entry.timestamp) return ""
                        var time = new Date(entry.timestamp)
                        return isNaN(time.getTime()) ? "" : Qt.formatTime(time, "h:mm AP")
                    }
                }
            }

            Loader {
                id: loader
                active: entry.shown
                x: entry.run !== null ? Theme.spaceM : 0
                y: entry.gap + turnDivider.height + (entry.opensRun ? runHead.height : 0)
                width: parent.width - x * 2
                sourceComponent: entry.kind === "user" ? userRow
                    : entry.kind === "reasoning" ? reasoningRow
                    : entry.kind === "assistant" ? replyRow
                    : entry.kind === "tool" ? toolRow
                    : noteRow
            }

            Component {
                id: userRow
                Item {
                    width: loader.width
                    height: bubble.height
                    ControlBox {
                        id: bubble
                        anchors.right: parent.right
                        width: Math.round(parent.width * 0.86)
                        height: userCol.implicitHeight + Theme.spaceM * 2
                        ground: Theme.alpha(Theme.accent, 0.2)
                        edge: Theme.alpha(Theme.accent, 0.6)

                        // the bubble's accent edge
                        Rectangle {
                            x: bubble.border.width
                            y: bubble.radius
                            width: Theme.indicatorWidth
                            height: parent.height - bubble.radius * 2
                            color: Theme.accent
                        }

                        Column {
                            id: userCol
                            x: Theme.spaceL
                            y: Theme.spaceM
                            width: parent.width - Theme.spaceL * 2
                            spacing: Theme.spaceS

                            AiCaption {
                                text: "YOU"
                                color: Theme.headingMarkColor
                                width: parent.width

                                AiAction {
                                    anchors.right: parent.right
                                    visible: entry.index === root.lastSent && !root.session.busy
                                    label: "󰏫 Edit"
                                    onClicked: root.editRequested(entry.text, entry.images)
                                }
                            }

                            AiSelectable {
                                visible: entry.text !== ""
                                width: parent.width
                                text: entry.text
                                color: Theme.textStrong
                            }

                            Row {
                                visible: entry.images !== ""
                                spacing: Theme.spaceS
                                Repeater {
                                    model: entry.images === "" ? [] : entry.images.split("\n")
                                    Image {
                                        required property string modelData
                                        height: Theme.fit(56)
                                        width: Math.min(Theme.fit(120), implicitWidth * height / Math.max(1, implicitHeight))
                                        fillMode: Image.PreserveAspectCrop
                                        source: "file://" + modelData
                                        asynchronous: true
                                        sourceSize.height: Theme.fit(112)
                                    }
                                }
                            }

                            AiCaption {
                                visible: entry.note !== ""
                                width: parent.width
                                elide: Text.ElideRight
                                text: "󰁦 " + entry.note
                            }
                        }
                    }
                }
            }

            Component {
                id: reasoningRow
                Column {
                    width: loader.width
                    spacing: Theme.spaceS

                    AiCaption {
                        text: "THINKING"
                    }

                    Item {
                        visible: !entry.wordless
                        width: parent.width
                        height: reasoningText.implicitHeight

                        Rectangle {
                            width: Theme.borderWidth
                            height: parent.height
                            color: Theme.muted
                        }
                        AiSelectable {
                            id: reasoningText
                            x: Theme.spaceL
                            width: parent.width - x
                            textFormat: TextEdit.PlainText
                            // no blank lines between its paragraphs or after them
                            text: entry.text.trim().replace(/\n\s*\n/g, "\n")
                            color: Theme.subtext
                            font.italic: true
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                }
            }

            Component {
                id: replyRow
                Column {
                    width: loader.width
                    spacing: Theme.spaceS

                    AiCaption {
                        visible: !entry.final && entry.run === null
                        text: "WORKING"
                    }

                    // whose reply it is, and a rule where it starts
                    Item {
                        visible: entry.final
                        width: parent.width
                        height: engineName.implicitHeight

                        Image {
                            id: engineIcon
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.fontCaption
                            height: width
                            sourceSize: Qt.size(width * 2, height * 2)
                            source: Qt.resolvedUrl("icons/" + Ai.engines[root.tab] + ".svg")
                        }
                        AiCaption {
                            id: engineName
                            anchors.left: engineIcon.right
                            anchors.leftMargin: Theme.spaceS
                            text: Ai.engineNames[Ai.engines[root.tab]].toUpperCase()
                            color: Theme.textStrong
                        }
                        Rectangle {
                            anchors.left: engineName.right
                            anchors.leftMargin: Theme.spaceM
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: Theme.borderWidth
                            color: Theme.strokeHover
                        }
                    }

                    Item {
                        width: parent.width
                        height: replyContent.implicitHeight

                        Rectangle {
                            visible: !entry.final
                            width: Theme.borderWidth
                            height: parent.height
                            color: Theme.muted
                        }
                        Column {
                            id: replyContent
                            x: entry.final ? 0 : Theme.spaceL
                            width: parent.width - x
                            spacing: Theme.spaceM
                            Repeater {
                                model: Markdown.split(entry.text)
                                Loader {
                                    required property var modelData
                                    width: parent.width
                                    sourceComponent: modelData.kind === "code" ? codePart
                                        : modelData.kind === "artifact" ? artifactPart : textPart
                                    property var part: modelData
                                    property bool bright: entry.final
                                }
                            }
                        }
                    }

                    AiAction {
                        visible: entry.final
                        label: "󰆏 Copy reply"
                        copies: entry.text
                    }
                }
            }

            Component {
                id: toolRow
                Column {
                    width: loader.width
                    spacing: Theme.spaceXs

                    Item {
                        width: parent.width
                        height: Theme.rowHeightDense

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: -Theme.spaceS
                            radius: Theme.radiusInner
                            color: toolMouse.containsMouse ? Theme.hoverFill : "transparent"
                        }

                        Text {
                            id: stateGlyph
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.iconCell
                            text: entry.phase === "running" ? spinner.frames[spinner.frame]
                                : entry.phase === "error" ? "󰅖"
                                : entry.phase === "stopped" ? "󰓛"
                                : entry.name === "TodoWrite" ? "󰄵" : "󰄬"
                            color: entry.phase === "error" ? Theme.alert
                                : entry.phase === "running" ? Theme.accent : Theme.subtext
                            font.family: Theme.fontIcon
                            font.pixelSize: Theme.fontSmall
                        }

                        AiCaption {
                            anchors.left: stateGlyph.right
                            anchors.right: chev.left
                            anchors.rightMargin: Theme.spaceS
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideMiddle
                            text: root.session.oneLine(entry.detail)
                            color: toolMouse.containsMouse ? Theme.textStrong : Theme.subtext
                            font.pixelSize: Theme.fontSmall
                        }

                        Text {
                            id: chev
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: entry.body !== "" || entry.result !== ""
                            text: entry.open ? "󰅀" : "󰅂"
                            color: Theme.subtext
                            font.family: Theme.fontIcon
                            font.pixelSize: Theme.fontSmall
                        }

                        MouseArea {
                            id: toolMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: chev.visible
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.session.entries.setProperty(entry.index, "open", !entry.open)
                        }

                        Timer {
                            id: spinner
                            readonly property var frames: ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]
                            property int frame: 0
                            interval: 90
                            repeat: true
                            running: entry.phase === "running"
                            onTriggered: frame = (frame + 1) % frames.length
                        }
                    }

                    // what it did, open
                    Rectangle {
                        visible: entry.open
                        width: parent.width
                        height: visible ? detailText.implicitHeight + Theme.spaceM * 2 : 0
                        radius: Theme.radiusInner
                        color: Theme.fieldFill

                        AiSelectable {
                            id: detailText
                            x: Theme.spaceM
                            y: Theme.spaceM
                            width: parent.width - Theme.spaceM * 2
                            wrapMode: TextEdit.WrapAnywhere
                            textFormat: TextEdit.RichText
                            text: entry.open ? root.styled(entry.body, entry.result) : ""
                            font.pixelSize: Theme.fontCaption
                        }
                    }
                }
            }

            Component {
                id: noteRow
                AiCaption {
                    width: loader.width
                    wrapMode: Text.Wrap
                    horizontalAlignment: entry.kind === "note" ? Text.AlignHCenter : Text.AlignLeft
                    text: (entry.kind === "error" ? "󰀦  " : "") + entry.text
                    color: entry.kind === "error" ? Theme.alert : Theme.subtext
                    font.pixelSize: Theme.fontSmall
                }
            }
        }
    }

    FlyoutChip {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spaceM
        visible: !root.session.empty && !list.follow && !list.atYEnd
        text: "Latest"
        icon: "󰅀"
        onClicked: {
            autoscroll.stop()
            list.follow = true
            list.toEnd()
        }
    }

    ScrollBar {
        flickable: list
        anchors.right: parent.right
    }

    // whether a click should leave the focus where it put it: on a reply's
    // text, which it is selecting, or while the middle button scrolls
    function holdsClick() {
        if (autoscroll.active) return true
        var f = root.Window.activeFocusItem
        if (!f || f.readOnly !== true || f.selectByMouse !== true) return false
        for (var i = f; i; i = i.parent) if (i === root) return true
        return false
    }

    // the middle button scrolls: hold and move away from where it was
    // pressed, faster the further; a click without moving keeps it scrolling
    // until the next click
    MouseArea {
        id: autoscroll
        anchors.fill: list
        acceptedButtons: sticky ? Qt.AllButtons : Qt.MiddleButton
        hoverEnabled: active
        cursorShape: active ? Qt.SizeVerCursor : Qt.ArrowCursor
        enabled: list.contentHeight > list.height || active

        property bool active: false
        property bool sticky: false
        property bool moved: false
        property real originX: 0
        property real originY: 0

        function stop() { active = false; sticky = false }

        onPressed: mouse => {
            if (active) { stop(); return }
            active = true
            moved = false
            originX = mouse.x
            originY = mouse.y
        }
        onPositionChanged: mouse => {
            if (Math.abs(mouse.y - originY) > Theme.spaceM) moved = true
        }
        onReleased: {
            if (!active) return
            if (moved) stop()
            else sticky = true
        }
        onCanceled: stop()

        Timer {
            interval: 16
            repeat: true
            running: autoscroll.active
            onTriggered: {
                var d = autoscroll.mouseY - autoscroll.originY
                var dead = Theme.spaceM
                if (Math.abs(d) <= dead) return
                var step = Math.pow(Math.abs(d) - dead, 1.3) * 0.06 * Math.sign(d)
                var top = list.originY
                var bottom = Math.max(top, list.originY + list.contentHeight - list.height)
                list.contentY = Math.max(top, Math.min(bottom, list.contentY + step))
                list.follow = list.contentY >= bottom - 1
            }
        }

        // where it was pressed: scrolling is still within this ring
        Rectangle {
            visible: autoscroll.active
            x: autoscroll.originX - width / 2
            y: autoscroll.originY - height / 2
            width: Theme.sp(22)
            height: width
            radius: width / 2
            color: Theme.surface
            border.width: Theme.borderWidth
            border.color: Theme.stroke

            Rectangle {
                anchors.centerIn: parent
                width: Theme.sp(6)
                height: width
                radius: width / 2
                color: Theme.accent
            }
        }
    }
}
