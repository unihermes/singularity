// A permission prompt from Claude Code or Codex (their sessions' asks):
// what it wants to do and the command or plan in full, then Allow, the
// CLI's own "don't ask again" (all edits, that command, or Codex's for this
// session), and Deny. A plan is approved or sent back; a question is answered
// by picking an option or typing an answer. Alt and a choice's number picks
// it, Alt+Enter is the first button.

import QtQuick
import "../services"
import "../controls"
import "../services/ai"

Column {
    id: root

    property var ask: null
    required property var session

    readonly property string tool: ask ? ask.tool : ""
    readonly property bool plan: tool === "ExitPlanMode"
    readonly property bool question: tool === "AskUserQuestion"
    // set once a prompt, so another arriving behind it leaves a half-typed answer be
    property var questions: []

    // the sidebar is out, so the keys are for this
    property bool active: false
    // an answer is being typed here
    property bool typing: false
    // the keys belong in the message box again
    signal done()
    readonly property string engine: Ai.engineNames[Ai.engines[Ai.tab]]

    // question -> the picked labels, and what was typed for it
    property var picks: ({})
    property var typed: ({})
    readonly property string askId: ask ? String(ask.id) : ""
    onAskIdChanged: {
        picks = ({})
        typed = ({})
        questions = askId !== "" && question && ask.input.questions ? ask.input.questions : []
    }
    function answerTo(q) {
        var own = (typed[q.question] || "").trim()
        return (picks[q.question] || []).concat(own !== "" ? [own] : []).join(", ")
    }
    readonly property bool answered: questions.every(q => answerTo(q) !== "")
    // the question the number keys pick for: the first without an answer
    readonly property int asking: {
        var i = questions.findIndex(q => answerTo(q) === "")
        return i === -1 ? questions.length - 1 : i
    }

    function pick(q, label) {
        var p = Object.assign({}, picks), have = p[q.question] || []
        p[q.question] = have.indexOf(label) !== -1 ? have.filter(l => l !== label)
            : q.multiSelect ? have.concat([label]) : [label]
        picks = p
        if (!q.multiSelect && typed[q.question]) type(q, "")
    }
    function type(q, text) {
        var t = Object.assign({}, typed)
        t[q.question] = text
        typed = t
        if (!q.multiSelect && text.trim() !== "" && (picks[q.question] || []).length > 0) {
            var p = Object.assign({}, picks)
            p[q.question] = []
            picks = p
        }
    }

    function accept() {
        if (!ask || (question && !answered)) return
        if (question) {
            var answers = {}
            questions.forEach(q => answers[q.question] = answerTo(q))
            session.answer(ask.id, "allow", Object.assign({}, ask.input, { answers: answers }))
        } else session.answer(ask.id, "allow")
        done()
    }
    function always() { session.answer(ask.id, "always"); done() }
    function refuse() {
        session.answer(ask.id, "deny", null,
            plan ? "The user wants to keep planning. Ask what to change, or refine the plan."
            : question ? "The user skipped the question. Carry on with your best judgement."
            : "The user said no to this. Ask before trying something else.")
        done()
    }
    readonly property bool hasAlways: !plan && !question && alwaysText !== ""
    function choose(n) {
        if (!ask) return
        if (question) {
            var q = questions[asking], o = q && (q.options || [])[n - 1]
            if (o) pick(q, o.label)
        } else if (n === 1) accept()
        else if (n === 2 && hasAlways) always()
        else if (n === (hasAlways ? 3 : 2)) refuse()
    }

    Instantiator {
        model: 9
        Shortcut {
            required property int index
            sequence: "Alt+" + (index + 1)
            context: Qt.WindowShortcut
            enabled: root.active && root.ask !== null
            onActivated: root.choose(index + 1)
        }
    }
    Shortcut {
        sequences: ["Alt+Return", "Alt+Enter"]
        context: Qt.WindowShortcut
        enabled: root.active && root.ask !== null
        onActivated: root.accept()
    }

    // the CLI's suggestion, in words
    readonly property string alwaysText: {
        var s = ask && ask.suggestions.length > 0 ? ask.suggestions[0] : null
        if (!s) return ""
        if (s.type === "setMode" && s.mode === "acceptEdits") return "Allow all edits"
        if (s.type === "session") return "Allow for this session"
        if (s.type === "addRules") return "Always allow"
        return "Don't ask again"
    }

    width: parent ? parent.width : 0
    spacing: Theme.spaceM

    Row {
        width: parent.width
        spacing: Theme.spaceM

        Text {
            text: root.plan ? "󰙅" : root.question ? "󰘥" : "󰒃"
            color: Theme.accent
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontIconSize
        }
        Text {
            width: parent.width - Theme.iconCell - parent.spacing - (more.visible ? more.width + parent.spacing : 0)
            elide: Text.ElideMiddle
            text: root.plan ? root.engine + " has a plan" : root.question ? root.engine + " asks"
                : root.ask ? "Allow: " + root.ask.title : ""
            color: Theme.textStrong
            font.family: Theme.fontText
            font.weight: Theme.weightStrong
            font.pixelSize: Theme.fontBody
        }
        AiCaption {
            id: more
            anchors.verticalCenter: parent.verticalCenter
            visible: root.session.asks.length > 1
            text: "1 of " + root.session.asks.length
        }
    }

    // the command, or the plan, in full
    Rectangle {
        visible: !root.question && root.ask !== null && root.ask.detail !== ""
        width: parent.width
        height: Math.min(detailText.implicitHeight + Theme.spaceM * 2, Theme.fit(root.plan ? 260 : 120))
        radius: Theme.radiusInner
        color: Theme.fieldFill
        clip: true

        Flickable {
            id: detailFlick
            anchors.fill: parent
            anchors.margins: Theme.spaceM
            contentHeight: detailText.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            TextEdit {
                id: detailText
                width: detailFlick.width
                readOnly: true
                selectByMouse: true
                wrapMode: root.plan ? TextEdit.Wrap : TextEdit.WrapAnywhere
                textFormat: root.plan ? TextEdit.MarkdownText : TextEdit.PlainText
                text: root.ask ? root.ask.detail : ""
                color: Theme.text
                selectionColor: Theme.selectedStroke
                font.family: Theme.fontText
                font.weight: Theme.weightBody
                font.pixelSize: root.plan ? Theme.fontSmall : Theme.fontCaption
            }
        }

        ScrollBar { flickable: detailFlick; anchors.right: parent.right; anchors.rightMargin: Theme.spaceXs }
    }

    // AskUserQuestion: each question, its options with what they mean, and a
    // field for another answer. Many or long ones scroll.
    Flickable {
        id: questionFlick
        visible: root.question
        width: parent.width
        height: Math.min(questionCol.implicitHeight, Theme.fit(360))
        contentHeight: questionCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        clip: true

        Column {
            id: questionCol
            width: parent.width - (questionFlick.interactive ? Theme.scrollGutter : 0)
            spacing: Theme.spaceM

            Repeater {
                model: root.questions

                Column {
                    id: q
                    required property var modelData
                    required property int index
                    width: questionCol.width
                    spacing: Theme.spaceS

                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: q.modelData.question
                        color: Theme.text
                        font.family: Theme.fontText
                        font.weight: Theme.weightBody
                        font.pixelSize: Theme.fontSmall
                    }

                    Repeater {
                        model: q.modelData.options || []

                        ControlBox {
                            id: option
                            required property var modelData
                            required property int index
                            readonly property bool picked: (root.picks[q.modelData.question] || []).indexOf(modelData.label) !== -1
                            width: q.width
                            height: words.implicitHeight + Theme.spaceS * 2
                            hot: optionMouse.containsMouse
                            ground: picked ? Theme.alpha(Theme.accent, 0.24) : hot ? Theme.hoverSolid : Theme.fieldFill

                            AiCaption {
                                id: number
                                x: Theme.spaceM
                                y: Theme.spaceS + (label.height / Math.max(1, label.lineCount) - height) / 2
                                width: Theme.iconCell
                                // numbered while the number keys pick here
                                text: option.picked ? "󰄬" : q.index === root.asking && option.index < 9 ? option.index + 1 : ""
                                color: option.picked ? Theme.accent : Theme.subtext
                            }
                            Column {
                                id: words
                                anchors.left: number.right
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.spaceM
                                y: Theme.spaceS

                                Text {
                                    id: label
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    text: option.modelData.label
                                    color: Theme.textStrong
                                    font.family: Theme.fontText
                                    font.weight: Theme.weightBody
                                    font.pixelSize: Theme.fontBody
                                }
                                AiCaption {
                                    visible: text !== ""
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    text: option.modelData.description || ""
                                }
                            }
                            MouseArea {
                                id: optionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.pick(q.modelData, option.modelData.label)
                            }
                        }
                    }

                    FlyoutInput {
                        id: own
                        echoPassword: false
                        placeholder: "Or type an answer"
                        // cleared when an option is picked instead
                        readonly property string kept: root.typed[q.modelData.question] || ""
                        onKeptChanged: if (text !== kept) text = kept
                        onTextChanged: if (text !== kept) root.type(q.modelData, text)
                        onFocusedChanged: root.typing = focused
                        Component.onDestruction: if (focused) root.typing = false
                        onAccepted: root.accept()
                        onEscapePressed: root.done()
                    }
                }
            }
        }

        ScrollBar { flickable: questionFlick; anchors.right: parent.right }
    }

    Flow {
        width: parent.width
        spacing: Theme.spaceM

        FlyoutChip {
            icon: "󰄬"
            text: root.plan ? "Approve  1" : root.question ? "Answer" : "Allow  1"
            enabled: !root.question || root.answered
            onClicked: root.accept()
        }
        FlyoutChip {
            visible: root.hasAlways
            text: root.alwaysText + "  2"
            onClicked: root.always()
        }
        FlyoutChip {
            icon: "󰅖"
            text: root.question ? "Skip" : (root.plan ? "Keep planning" : "Deny") + (root.hasAlways ? "  3" : "  2")
            onClicked: root.refuse()
        }
        AiCaption {
            height: Theme.chipHeight
            verticalAlignment: Text.AlignVCenter
            text: root.question ? "Alt+number, Alt+Enter" : "Alt+number"
        }
    }
}
