// This tab's earlier conversations: a search over them, then the matches by
// day. Arrows and Enter open one. Claude Code's (Ollama's too) can be deleted,
// in two clicks, to the trash; the one that's open can't.
import QtQuick
import "../services"
import "../controls"
import "../services/ai"

Column {
    id: root

    property string current: ""
    signal opened(string id)
    signal closed()
    readonly property alias typing: search.focused
    readonly property var matches: {
        var words = search.text.toLowerCase().split(/\s+/).filter(w => w !== "")
        return Ai.past.filter(p => {
            var t = (p.title + " " + (p.last || "")).toLowerCase()
            return words.every(w => t.indexOf(w) !== -1)
        })
    }
    property int pick: 0

    function focusSearch() { if (!search.focused) search.forceFocus() }
    function clear() { search.text = ""; pick = 0 }
    function move(d) {
        if (matches.length === 0) return
        pick = (pick + d + matches.length) % matches.length
        list.positionViewAtIndex(pick, ListView.Contain)
    }
    function day(t) {
        var then = new Date(t * 1000), now = new Date()
        var days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate())
            - new Date(then.getFullYear(), then.getMonth(), then.getDate())) / 86400000)
        return days <= 0 ? "TODAY" : days === 1 ? "YESTERDAY" : days < 7 ? "THIS WEEK" : days < 31 ? "THIS MONTH" : "OLDER"
    }
    function when(t) {
        var d = new Date(t * 1000), name = day(t)
        return name === "TODAY" || name === "YESTERDAY" ? Qt.formatTime(d, "h:mm AP")
            : name === "THIS WEEK" ? Qt.formatDate(d, "ddd") : Qt.formatDate(d, "MMM d")
    }

    spacing: Theme.flyoutSpacing

    FlyoutInput {
        id: search
        bleed: true
        echoPassword: false
        glyph: "󰍉"
        placeholder: "Search conversations"
        onTextChanged: root.pick = 0
        onUpPressed: root.move(-1)
        onDownPressed: root.move(1)
        onAccepted: if (root.matches[root.pick]) root.opened(root.matches[root.pick].id)
        onEscapePressed: root.closed()
    }

    FlyoutRow {
        visible: root.matches.length === 0
        label: Ai.pastLoading ? "Looking…" : Ai.past.length === 0 ? "No earlier conversations here" : "Nothing matches"
        enabled: false
    }

    ListView {
        id: list
        width: parent.width
        height: Math.max(0, parent.height - y)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.matches
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            readonly property string day: root.day(modelData.mtime)
            readonly property bool opensDay: index === 0 || !root.matches[index - 1] || root.day(root.matches[index - 1].mtime) !== day
            width: list.width - Theme.scrollGutter

            AiCaption {
                visible: entry.opensDay
                topPadding: entry.index === 0 ? 0 : Theme.spaceM
                bottomPadding: Theme.spaceXs
                text: entry.day
            }
            FlyoutRow {
                label: entry.modelData.title || "Untitled"
                note: entry.modelData.turns + (entry.modelData.turns === 1 ? " message" : " messages")
                trailing: root.when(entry.modelData.mtime)
                highlighted: entry.index === root.pick
                tag: entry.modelData.id === root.current ? "Open" : ""
                actionIcon: Ai.canForget(entry.modelData.id) ? "󰩺" : ""
                actionHint: "Delete this conversation?"
                onAction: Ai.forget(entry.modelData.id)
                onActivated: root.opened(entry.modelData.id)
            }
        }
        ScrollBar { flickable: list; anchors.right: parent.right }
    }
}
