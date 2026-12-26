// A conversation with an agent that speaks the Agent Client Protocol
// (HermesSession, AntigravitySession): sessions, prompts, permission requests
// and the updates that become transcript rows, over RpcSession. The agent
// starts on the first message (or a resume); a session is made then and kept
// as sessionId, and prompts go into it.
//
// The adapter sets `label` and `program`, and defines
//   parts(text, fresh)  the text blocks for a message; fresh starts a session
//   opening(r, f)       a session opened (r, its answer): set it up, then f
//   beforePrompt(f)     bring its options up to date, then f
//   askFor(q)           a permission request's ask, or the id of the option
//                       that answers it without one
//   optioned(options)   its options changed: keep the model in modelName
//   planned(u)          a tool call that is the agent's plan: its markdown

import QtQuick

RpcSession {
    id: root

    envelope: ({ jsonrpc: "2.0" })
    initParams: ({
        protocolVersion: 1,
        clientCapabilities: { fs: { readTextFile: false, writeTextFile: false }, terminal: false },
        clientInfo: { name: "singularity", title: "Singularity", version: "1" }
    })

    // sent as _meta with a session that is made or opened
    property var sessionMeta: null
    function sessionParams(o) {
        return Object.assign({ cwd: cwd, mcpServers: [] }, sessionMeta ? { _meta: sessionMeta } : {}, o || {})
    }

    // --- sending ---------------------------------------------------------

    function send(text) {
        text = (text || "").trim()
        if (busy || resuming || commandRunning || (text === "" && attachments.length === 0)) return false
        if (text.startsWith("!")) return runCommand(text)
        var prompt = [], labels = [], images = []
        attachments.forEach(a => {
            if (a.kind === "image") {
                prompt.push({ type: "image", mimeType: a.media, data: a.data })
                images.push(a.path)
            } else {
                prompt.push({ type: "text", text: a.label + ":\n```\n" + a.text + "\n```" })
            }
            labels.push(a.label)
        })
        var said = text !== "" || shellContext !== "" ? withCommandContext(text) : ""
        add({ kind: "user", text: text, note: labels.join("  ·  "), images: images.join("\n"), timestamp: new Date().toISOString() })
        attachments = []
        busy = true
        activity = "Thinking"
        var fresh = sessionId === ""
        whenSession(() => beforePrompt(() => {
            if (stopping) {
                add({ kind: "note", text: "Stopped" })
                endTurn()
                return
            }
            prompt = prompt.concat(parts(said, fresh).map(t => ({ type: "text", text: t })))
            turnStart = rows.count
            call("session/prompt", { sessionId: sessionId, prompt: prompt }, r => {
                var reason = (r && r.stopReason) || "end_turn"
                if (reason === "cancelled" || stopping) add({ kind: "note", text: "Stopped" })
                else {
                    markFinal(turnStart)
                    if (reason === "refusal") add({ kind: "error", text: label + " refused this request" })
                    else if (reason === "max_tokens") add({ kind: "note", text: "Reply cut off at the token limit" })
                }
                endTurn()
            }, e => fail(e))
        }))
        return true
    }

    function stop() {
        if (stopCommand()) return
        if (!busy || sessionId === "") return
        stopping = true
        asks.forEach(a => reply(a.id, { outcome: { outcome: "cancelled" } }))
        asks = []
        notify("session/cancel", { sessionId: sessionId })
    }

    // how = "allow" | "always" | "deny"
    function answer(id, how) {
        var a = asks.find(x => x.id === id)
        if (!a) return
        if (how === "always" && a.grant) granted[a.grant] = true
        var option = how === "deny" ? a.deny : how === "always" && a.always ? a.always : a.allow
        reply(id, { outcome: { outcome: "selected", optionId: option } })
        asks = asks.filter(x => x.id !== id)
        if (asks.length === 0 && busy) activity = "Working"
    }

    function clearThread() {
        firstModel = ""
        firstEffort = ""
        granted = {}
        replaying = false
        skipping = false
        callRows = {}
        textRow = -1
        textKind = ""
    }
    function settleTurn() {
        breakText()
        replaying = false
        skipping = false
        delete callRows["plan"]
    }

    // a past session: session/load streams its turns back before answering
    function resume(id) {
        reset()
        sessionId = id
        resuming = true
        replaying = true
        whenReady(() => call("session/load", sessionParams({ sessionId: id }), r => {
            replaying = false
            breakText()
            if (!r) {
                resuming = false
                sessionId = ""
                add({ kind: "error", text: "Couldn't find that " + label + " conversation" })
                return
            }
            // each turn's last reply is its answer
            var last = -1
            for (var i = 0; i <= rows.count; i++) {
                var row = i < rows.count ? rows.get(i) : null
                if ((!row || row.kind === "user") && last >= 0) { setRow(last, { final: true }); last = -1 }
                if (row && row.kind === "assistant" && row.text.trim() !== "") last = i
            }
            threadReady = true
            opening(r, () => {})
            resuming = false
        }, e => { resuming = false; replaying = false; sessionId = ""; add({ kind: "error", text: "Couldn't load that " + label + " conversation" }) }))
    }

    // this folder's sessions, newest first (listed)
    function listPast() {
        whenReady(() => call("session/list", { cwd: cwd }, r => listed(((r && r.sessions) || []).map(s => ({
            id: s.sessionId, title: s.title || "Untitled", turns: -1,
            mtime: s.updatedAt ? Math.round(Date.parse(s.updatedAt) / 1000) : 0
        }))), () => listed([])))
    }

    // --- the session -------------------------------------------------------

    // session/load's replay: rows come in as history
    property bool replaying: false
    // session/resume after a restart replays what the rows already hold
    property bool skipping: false
    property int turnStart: 0
    // what "Allow for this session" covers, for an agent that doesn't keep
    // that itself: an ask's grant -> true
    property var granted: ({})
    // what the conversation opened with, for a pick put back to Default
    property string firstModel: ""
    property string firstEffort: ""
    // toolCallId -> row
    property var callRows: ({})
    // the row text chunks go into while they keep coming, and its kind
    property int textRow: -1
    property string textKind: ""

    // a session to prompt: the one there is, else a new one
    function whenSession(f) {
        whenReady(() => {
            if (sessionId !== "") {
                if (threadReady) { f(); return }
                skipping = true
                call("session/resume", sessionParams({ sessionId: sessionId }), r => {
                    skipping = false
                    if (r && r.sessionId && r.sessionId !== sessionId) sessionId = r.sessionId
                    threadReady = true
                    opening(r, f)
                }, e => { skipping = false; fail(e) })
                return
            }
            call("session/new", sessionParams(), r => {
                sessionId = r.sessionId
                threadReady = true
                opening(r, f)
            }, e => fail(e))
        })
    }

    // --- reading ---------------------------------------------------------

    function notified(m) {
        if (m.method !== "session/update") return
        var q = m.params || {}
        if (q.sessionId !== sessionId || skipping) return
        update(q.update || {})
    }

    // the agent's requests: permission; anything else is declined
    function request(m) {
        if (m.method !== "session/request_permission") {
            refuse(m.id)
            return
        }
        var ask = askFor(m.params || {})
        if (typeof ask === "string") {
            reply(m.id, { outcome: { outcome: "selected", optionId: ask } })
            return
        }
        ask.id = m.id
        asks = asks.concat([ask])
        activity = "Waiting for you"
        unseen = true
        asked(ask.title)
    }

    function update(u) {
        switch (u.sessionUpdate) {
        case "user_message_chunk":
            chunk("user", u.content)
            break
        case "agent_message_chunk":
            chunk("assistant", u.content)
            if (!replaying) activity = "Writing"
            break
        case "agent_thought_chunk":
            chunk("reasoning", u.content)
            if (!replaying) activity = "Thinking"
            break
        case "tool_call":
            toolCall(u, true)
            break
        case "tool_call_update":
            toolCall(u, false)
            break
        case "plan":
            plan(u.entries || [])
            break
        case "usage_update":
            contextUsed = u.used || 0
            contextWindow = u.size || 0
            break
        case "available_commands_update":
            slashCommands = (u.availableCommands || []).map(c => c.name)
            break
        case "config_option_update":
            optioned(u.configOptions || [])
            break
        }
    }

    // text chunks of one kind run into one row until something else comes
    function chunk(kind, content) {
        var text = content && content.type === "text" ? content.text || "" : ""
        if (content && content.type === "image" && kind === "user") text = ""
        if (textRow < 0 || textKind !== kind) {
            if (text.trim() === "" && kind !== "user") return
            textKind = kind
            textRow = add({ kind: kind, text: kind === "user" ? withoutContext(text) : text, streaming: !replaying && kind !== "user",
                            note: content && content.type === "image" ? "Image" : "" })
            return
        }
        setRow(textRow, { text: withoutContext(rows.get(textRow).text + text) })
    }
    function withoutContext(t) {
        var at = t.indexOf("[Context from the sidebar, not the user]")
        return at < 0 ? t : t.slice(0, at).trim()
    }
    function breakText() {
        if (textRow >= 0 && textKind !== "user") setRow(textRow, { streaming: false })
        textRow = -1
        textKind = ""
    }

    readonly property var kindNames: ({ execute: "Bash", edit: "Edit", read: "Read", search: "Grep", fetch: "WebFetch", delete: "Edit", move: "Edit" })

    function toolCall(u, starting) {
        var r = callRows[u.toolCallId]
        if (r === undefined && !starting) return
        var status = u.status || (starting ? "in_progress" : "")
        var phase = status === "completed" ? "done" : status === "failed" ? "error" : "running"
        if (replaying && phase === "running") phase = "done"
        if (r === undefined) {
            breakText()
            var kind = u.kind || "other"
            var title = String(u.title || kind)
            var path = u.locations && u.locations.length ? rel(u.locations[0].path) : ""
            var detail = kind === "execute" ? title.replace(/^terminal: /, "")
                : kind === "edit" && path ? "Edit " + path
                : kind === "read" && path ? "Read " + path : title
            var draft = planned(u)
            if (draft !== "") {
                callRows[u.toolCallId] = add({ kind: "assistant", text: draft })
                return
            }
            callRows[u.toolCallId] = add({ kind: "tool", name: kindNames[kind] || kind, toolId: u.toolCallId, phase: phase,
                detail: detail, body: contentText(u.content) })
            if (!replaying && phase === "running") activity = oneLine(detail)
            return
        }
        if (rows.get(r).kind !== "tool") return
        var o = {}
        if (status) o.phase = phase
        if (u.content && u.content.length) {
            var text = contentText(u.content)
            if (rows.get(r).name === "Edit" && /^[+-]/m.test(text)) o.body = text
            else o.result = clip(text)
        }
        setRow(r, o)
    }

    // ACP tool content as text: text blocks as they are, diffs as -/+ lines
    function contentText(content) {
        return (content || []).map(c => {
            if (c.type === "diff") {
                var old = c.oldText ? String(c.oldText).split("\n").map(l => "-" + l) : []
                var now = String(c.newText || "").split("\n").map(l => "+" + l)
                return (c.path ? "@@ " + rel(c.path) + "\n" : "") + old.concat(now).join("\n")
            }
            return c.content && c.content.type === "text" ? String(c.content.text || "").replace(/\r\n/g, "\n") : ""
        }).filter(Boolean).join("\n")
    }

    // the plan, as one to-do row updated in place
    function plan(entries) {
        var text = entries.map(s => (s.status === "completed" ? "󰄬 " : s.status === "in_progress" ? "󰐊 " : "󰄱 ") + s.content).join("\n")
        var r = callRows["plan"]
        if (r === undefined) {
            breakText()
            callRows["plan"] = add({ kind: "tool", name: "TodoWrite", toolId: "plan", phase: replaying ? "done" : "running",
                                     detail: "To-do list", body: text })
        } else setRow(r, { body: text })
    }
}
