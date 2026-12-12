// One conversation with Hermes Agent, the same shape as CodexSession so the
// sidebar draws either: `hermes acp` kept running, ACP (JSON-RPC a line each
// way). It starts on the first message (or a resume); a session is made then
// and kept as sessionId, and prompts go into it. Hermes's permission requests
// (file edits, risky commands) become asks.
//
// mode, as the Code tab's chip sets it, is Hermes's edit mode: default asks
// before edits, acceptEdits allows workspace edits, auto allows all but
// sensitive paths. Hermes asks for risky commands in every mode.
//
// The model comes from ~/.hermes/config.yaml unless one is picked here; a
// pick switches the running session to that Ollama model.

import Quickshell
import Quickshell.Io
import QtQuick

AiSession {
    id: root

    // sent ahead of the first message of a new session
    property string instructions: ""
    readonly property string command: Quickshell.env("HOME") + "/.local/bin/hermes"

    signal listed(var threads)

    readonly property var rows: transcript
    readonly property string hermesMode: mode === "auto" ? "dont_ask" : mode === "acceptEdits" ? "accept_edits" : "default"
    onHermesModeChanged: if (sessionReady) call("session/set_mode", { sessionId: sessionId, modeId: hermesMode })
    onModelPickChanged: if (sessionReady && !busy) applyModel()

    // --- sending ---------------------------------------------------------

    function send(text) {
        text = (text || "").trim()
        if (busy || resuming || commandRunning || (text === "" && attachments.length === 0)) return false
        if (text.startsWith("!")) return runCommand(text)
        if (text === "/compact" && attachments.length === 0) text = "/compress"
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
        if (text !== "" || shellContext !== "") prompt.push({ type: "text", text: withCommandContext(text) })
        add({ kind: "user", text: text, note: labels.join("  ·  "), images: images.join("\n"), timestamp: new Date().toISOString() })
        attachments = []
        busy = true
        activity = "Thinking"
        var fresh = sessionId === ""
        whenSession(() => {
            // after the message, so Hermes titles the session from what was asked
            if (fresh && instructions !== "" && !text.startsWith("/"))
                prompt.push({ type: "text", text: "[Context from the sidebar, not the user]\n" + instructions })
            turnStart = rows.count
            call("session/prompt", { sessionId: sessionId, prompt: prompt }, r => {
                var reason = (r && r.stopReason) || "end_turn"
                if (reason === "cancelled" || stopping) add({ kind: "note", text: "Stopped" })
                else {
                    markFinal(turnStart)
                    if (reason === "refusal") add({ kind: "error", text: "Hermes refused this request" })
                    else if (reason === "max_tokens") add({ kind: "note", text: "Reply cut off at the token limit" })
                }
                endTurn()
            }, e => fail(e))
        })
        return true
    }

    function stop() {
        if (stopCommand()) return
        if (!busy || sessionId === "") return
        stopping = true
        asks.forEach(a => reply(a.id, { outcome: { outcome: "cancelled" } }))
        asks = []
        write({ jsonrpc: "2.0", method: "session/cancel", params: { sessionId: sessionId } })
    }

    // how = "allow" | "always" | "deny"
    function answer(id, how) {
        var a = asks.find(x => x.id === id)
        if (!a) return
        var option = how === "deny" ? a.deny : how === "always" && a.always ? a.always : a.allow
        reply(id, { outcome: { outcome: "selected", optionId: option } })
        asks = asks.filter(x => x.id !== id)
        if (asks.length === 0 && busy) activity = "Working"
    }

    function reset() {
        resetCommands()
        if (proc.running) {
            killing = true
            proc.signal(15)
        }
        pending = ({})
        waiting = []
        resuming = false
        replaying = false
        initialized = false
        sessionReady = false
        rows.clear()
        callRows = {}
        textRow = -1
        textKind = ""
        sessionId = ""
        busy = false
        stopping = false
        activity = ""
        asks = []
        attachments = []
        contextUsed = 0
        contextWindow = 0
        modelName = ""
        slashCommands = []
        unseen = false
    }

    // a past session: session/load streams its turns back before answering
    function resume(id) {
        reset()
        sessionId = id
        resuming = true
        replaying = true
        whenReady(() => call("session/load", { sessionId: id, cwd: cwd, mcpServers: [] }, r => {
            replaying = false
            breakText()
            if (!r) {
                resuming = false
                sessionId = ""
                add({ kind: "error", text: "Couldn't find that Hermes conversation" })
                return
            }
            // each turn's last reply is its answer
            var last = -1
            for (var i = 0; i <= rows.count; i++) {
                var row = i < rows.count ? rows.get(i) : null
                if ((!row || row.kind === "user") && last >= 0) { setRow(last, { final: true }); last = -1 }
                if (row && row.kind === "assistant" && row.text.trim() !== "") last = i
            }
            sessionReady = true
            settle(r, () => {})
            resuming = false
        }, e => { resuming = false; replaying = false; sessionId = ""; add({ kind: "error", text: "Couldn't load that Hermes conversation" }) }))
    }

    // this folder's sessions, newest first (listed)
    function listPast() {
        whenReady(() => call("session/list", { cwd: cwd }, r => listed(((r && r.sessions) || []).map(s => ({
            id: s.sessionId, title: s.title || "Untitled", turns: -1,
            mtime: s.updatedAt ? Math.round(Date.parse(s.updatedAt) / 1000) : 0
        }))), () => listed([])))
    }

    // --- JSON-RPC ----------------------------------------------------------

    property bool killing: false
    property bool stopping: false
    property bool resuming: false
    // session/load's replay: rows come in as history
    property bool replaying: false
    // session/resume after a restart replays what the rows already hold
    property bool skipping: false
    property bool initialized: false
    property bool sessionReady: false
    property int turnStart: 0
    property int nextId: 0
    // request id -> { ok, fail }
    property var pending: ({})
    property var waiting: []
    // toolCallId -> row
    property var callRows: ({})
    // the row text chunks go into while they keep coming, and its kind
    property int textRow: -1
    property string textKind: ""

    function write(obj) { proc.write(JSON.stringify(obj) + "\n") }
    function call(method, params, ok, bad) {
        var id = ++nextId
        pending[id] = { ok: ok || null, fail: bad || null }
        write({ jsonrpc: "2.0", id: id, method: method, params: params })
    }
    function reply(id, result) { write({ jsonrpc: "2.0", id: id, result: result }) }

    function whenReady(f) {
        if (proc.running && initialized && !killing) { f(); return }
        waiting = waiting.concat([f])
        if (!proc.running && !killing) start()
    }
    // a session to prompt: the one there is, else a new one
    function whenSession(f) {
        whenReady(() => {
            if (sessionId !== "") {
                if (sessionReady) { f(); return }
                skipping = true
                call("session/resume", { sessionId: sessionId, cwd: cwd, mcpServers: [] }, r => {
                    skipping = false
                    if (r && r.sessionId && r.sessionId !== sessionId) sessionId = r.sessionId
                    sessionReady = true
                    settle(r, f)
                }, e => { skipping = false; fail(e) })
                return
            }
            call("session/new", { cwd: cwd, mcpServers: [] }, r => {
                sessionId = r.sessionId
                sessionReady = true
                settle(r, f)
            }, e => fail(e))
        })
    }
    // a session's answer: its model, then this tab's mode and model set on it
    // before f, since Hermes runs requests concurrently
    function settle(r, f) {
        var m = r && r.models
        if (m && m.currentModelId) modelName = shortModel(m.currentModelId)
        var then = () => applyModel(f)
        if (hermesMode === "default") then()
        else call("session/set_mode", { sessionId: sessionId, modeId: hermesMode }, then, then)
    }
    function applyModel(f) {
        f = f || (() => {})
        if (modelPick === "" || modelPick === modelName) { f(); return }
        var pick = modelPick
        call("session/set_model", { sessionId: sessionId, modelId: "custom:" + pick }, () => {
            modelName = pick
            f()
        }, e => {
            add({ kind: "error", text: "Couldn't switch Hermes to " + pick + ((e && (e.data && e.data.details || e.message)) ? ": " + (e.data && e.data.details || e.message) : "") })
            f()
        })
    }
    function shortModel(id) { return String(id).replace(/^custom:/, "") }

    function start() {
        initialized = false
        sessionReady = false
        proc.running = true
    }

    function fail(e) {
        resuming = false
        add({ kind: "error", text: (e && (e.data && e.data.details || e.message)) || "Hermes stopped with an error" })
        endTurn()
    }

    Process {
        id: proc
        stdinEnabled: true
        workingDirectory: root.cwd
        command: [root.command, "acp"]

        onStarted: {
            if (root.killing) return
            root.call("initialize", {
                protocolVersion: 1,
                clientCapabilities: { fs: { readTextFile: false, writeTextFile: false }, terminal: false },
                clientInfo: { name: "singularity", title: "Singularity", version: "1" }
            }, () => {
                root.initialized = true
                var w = root.waiting
                root.waiting = []
                w.forEach(f => f())
            }, e => {
                root.waiting = []
                root.pending = ({})
                root.killing = true
                proc.signal(15)
                root.fail(e)
            })
        }

        stdout: SplitParser {
            onRead: line => {
                if (root.killing) return
                var m
                try { m = JSON.parse(line) } catch (e) { return }
                root.handle(m)
            }
        }
        stderr: StdioCollector { id: errors }

        onExited: code => {
            root.initialized = false
            root.sessionReady = false
            if (root.killing) {
                root.killing = false
                if (root.waiting.length > 0) root.start()
                return
            }
            var interrupted = root.busy || root.resuming
            root.pending = ({})
            root.waiting = []
            root.resuming = false
            root.replaying = false
            root.skipping = false
            if (interrupted) {
                root.add({ kind: "error", text: errors.text.trim().split("\n").slice(-3).join("\n")
                    || "hermes stopped (exit code " + code + ")" })
                root.endTurn()
            }
        }
    }

    // --- reading ---------------------------------------------------------

    function handle(m) {
        if (m.id !== undefined && m.method === undefined) {
            var p = pending[m.id]
            delete pending[m.id]
            if (!p) return
            if (m.error) { if (p.fail) p.fail(m.error) }
            else if (p.ok) p.ok(m.result)
            return
        }
        if (m.id !== undefined) {
            request(m)
            return
        }
        if (m.method !== "session/update") return
        var q = m.params || {}
        if (q.sessionId !== sessionId || skipping) return
        update(q.update || {})
    }

    // the agent's requests: permission; anything else is declined
    function request(m) {
        if (m.method !== "session/request_permission") {
            write({ jsonrpc: "2.0", id: m.id, error: { code: -32601, message: "Not supported here" } })
            return
        }
        var q = m.params || {}, tc = q.toolCall || {}, options = q.options || []
        var pick = kind => (options.find(o => o.kind === kind) || {}).optionId
        var session = options.find(o => o.optionId === "allow_session") || options.find(o => o.kind === "allow_always")
        var edit = tc.kind === "edit"
        var title = String(tc.title || (edit ? "Edit files" : "Run a command")).replace(/^Approve edit: /, "Edit ")
        if (edit) title = "Edit " + rel(title.replace(/^Edit /, ""))
        asks = asks.concat([{
            id: m.id, tool: edit ? "Edit" : "Bash", input: {}, title: title,
            detail: contentText(tc.content),
            allow: pick("allow_once") || (options[0] || {}).optionId, always: session ? session.optionId : "",
            deny: pick("reject_once") || "deny",
            suggestions: session ? [{ type: "session" }] : []
        }])
        activity = "Waiting for you"
        unseen = true
        asked(title)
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
        case "config_option_update": {
            var model = (u.configOptions || []).find(o => o.category === "model" || o.id === "model")
            if (model && model.currentValue) modelName = shortModel(model.currentValue)
            break
        }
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
            callRows[u.toolCallId] = add({ kind: "tool", name: kindNames[kind] || kind, toolId: u.toolCallId, phase: phase,
                detail: detail, body: contentText(u.content) })
            if (!replaying && phase === "running") activity = oneLine(detail)
            return
        }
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
            return c.content && c.content.type === "text" ? c.content.text || "" : ""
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

    function endTurn() {
        breakText()
        for (var i = 0; i < rows.count; i++) {
            var r = rows.get(i)
            if (r.kind === "tool" && r.phase === "running") setRow(i, { phase: r.name === "TodoWrite" ? "done" : "stopped" })
            if (r.streaming) setRow(i, { streaming: false })
        }
        delete callRows["plan"]
        var wasStopped = stopping
        busy = false
        stopping = false
        activity = ""
        asks = []
        unseen = true
        if (!wasStopped) turnEnded()
    }
}
