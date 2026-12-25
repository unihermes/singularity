// One conversation with Codex, the same shape as ClaudeSession so the
// sidebar draws either: `codex app-server` kept running (RpcSession). It
// starts on the first message (or a resume); a thread is made then and kept
// as sessionId, and turns go into it. Codex's approval
// requests for a command or a file change become asks, answered with
// accept, accept for the session or decline.
//
// The transcript rows are ClaudeSession's (kind, text, note, images, name,
// detail, body, result, toolId, phase, streaming, open), so AiTranscript
// reads both.
//
// mode, as the Code tab's chip sets it, picks the approval policy and the
// sandbox: default (and plan, which Codex lacks) asks before any write or
// command outside read-only, acceptEdits allows edits and asks for commands
// (all but the read-only ones Codex trusts: with full access "on-request"
// would never ask, so it's "untrusted", and its edits are accepted here),
// and auto allows both without asking. Write modes can access any folder and
// the network, including a project's git directory for commits and pushes.

import QtQuick

RpcSession {
    id: root

    label: "Codex"
    // The sidebar owns completion notifications and their Open action.
    program: ["codex", "app-server", "-c", "notify=[]"]
    initParams: ({ clientInfo: { name: "singularity", title: "Singularity", version: "1" }, capabilities: null })
    readyNotice: "initialized"

    property string turnId: ""
    // item id -> row
    property var itemRows: ({})
    property var reasoningSource: ({})

    readonly property string approval: mode === "auto" ? "never" : mode === "acceptEdits" ? "untrusted" : "on-request"
    readonly property bool writes: mode === "acceptEdits" || mode === "auto"
    readonly property string sandbox: writes ? "danger-full-access" : "read-only"
    readonly property var sandboxPolicy: sandbox === "read-only" ? { type: "readOnly" }
        : { type: "dangerFullAccess" }

    // --- sending ---------------------------------------------------------

    function send(text) {
        text = (text || "").trim()
        if (busy || resuming || commandRunning || (text === "" && attachments.length === 0)) return false
        if (text.startsWith("!")) return runCommand(text)
        if (text === "/compact" && attachments.length === 0) {
            if (sessionId === "") return false
            add({ kind: "note", text: "Summarising the conversation…" })
            // a turn of its own: turn/completed ends it
            busy = true
            activity = "Summarising"
            whenThread(() => call("thread/compact/start", { threadId: sessionId }, null, e => fail(e)))
            return true
        }
        var input = [], labels = [], images = []
        attachments.forEach(a => {
            if (a.kind === "image") {
                input.push({ type: "localImage", path: a.path })
                images.push(a.path)
            } else {
                input.push({ type: "text", text: a.label + ":\n```\n" + a.text + "\n```", text_elements: [] })
            }
            labels.push(a.label)
        })
        if (text !== "" || shellContext !== "") input.push({ type: "text", text: withCommandContext(text), text_elements: [] })
        add({ kind: "user", text: text, note: labels.join("  ·  "), images: images.join("\n"), timestamp: new Date().toISOString() })
        attachments = []
        busy = true
        activity = "Thinking"
        whenThread(() => call("turn/start", {
            threadId: sessionId, input: input, model: modelPick !== "" ? modelPick : null,
            effort: reasoningPick !== "" ? reasoningPick : null,
            approvalPolicy: approval, sandboxPolicy: sandboxPolicy
        }, r => { if (r && r.turn) turnId = r.turn.id }, e => fail(e)))
        return true
    }

    function stop() {
        if (stopCommand()) return
        if (!busy || sessionId === "" || turnId === "") return
        stopping = true
        call("turn/interrupt", { threadId: sessionId, turnId: turnId })
    }

    // how = "allow" | "always" | "deny"
    function answer(id, how) {
        var a = asks.find(x => x.id === id)
        if (!a) return
        reply(id, { decision: how === "deny" ? "decline" : how === "always" ? "acceptForSession" : "accept" })
        asks = asks.filter(x => x.id !== id)
        if (asks.length === 0 && busy) activity = "Working"
    }

    function clearThread() {
        itemRows = {}
        reasoningSource = {}
        turnId = ""
    }
    function settleTurn() { turnId = "" }

    // a past thread: thread/resume brings its turns back as rows
    function resume(id) {
        reset()
        sessionId = id
        resuming = true
        whenReady(() => call("thread/resume", threadArgs({ threadId: id }), r => {
            resuming = false
            threadReady = true
            var t = r && r.thread
            if (r && r.model) modelName = r.model
            ;((t && t.turns) || []).forEach(turn => {
                var start = rows.count
                ;(turn.items || []).forEach(it => item(it, true))
                if (turn.status === "completed" || !turn.status) markFinal(start)
            })
        }, e => { resuming = false; sessionId = ""; add({ kind: "error", text: "Couldn't load that Codex conversation" }) }))
    }

    // this folder's threads, newest first (listed)
    function listPast() {
        whenReady(() => call("thread/list", { cwd: cwd, sortKey: "updated_at", limit: 50, modelProviders: null },
            r => listed(((r && r.data) || []).map(t => ({
                id: t.id, title: t.name || t.preview || "Untitled", turns: -1, mtime: t.updatedAt || t.createdAt
            }))), () => listed([])))
    }

    function reasoningText(summary) {
        if (typeof summary === "string") return summary
        return (summary || []).map(x => typeof x === "string" ? x : x.text || "").filter(Boolean).join("\n\n")
    }

    // a thread to send into: the one there is, else a new one
    function whenThread(f) {
        whenReady(() => {
            if (sessionId !== "") {
                if (threadReady) f()
                else call("thread/resume", threadArgs({ threadId: sessionId }), r => {
                    threadReady = true
                    f()
                }, e => fail(e))
                return
            }
            call("thread/start", threadArgs({ developerInstructions: instructions || null }), r => {
                sessionId = r.thread.id
                threadReady = true
                if (r.model) modelName = r.model
                f()
            }, e => fail(e))
        })
    }
    function threadArgs(o) {
        o.cwd = cwd
        o.approvalPolicy = approval
        o.sandbox = sandbox
        if (modelPick !== "") o.model = modelPick
        return o
    }

    // --- reading ---------------------------------------------------------

    function notified(m) {
        var q = m.params || {}
        if (q.threadId && q.threadId !== sessionId) return
        switch (m.method) {
        case "turn/started":
            if (busy && q.turn) turnId = q.turn.id
            break
        case "item/started": item(q.item, false, true); break
        case "item/completed": item(q.item, false, false); break
        case "item/agentMessage/delta": {
            var r = itemRows[q.itemId]
            if (r !== undefined) setRow(r, { text: rows.get(r).text + q.delta })
            activity = "Writing"
            break
        }
        case "item/reasoning/summaryTextDelta":
        case "item/reasoning/textDelta": {
            var summary = m.method === "item/reasoning/summaryTextDelta"
            var source = reasoningSource[q.itemId] || ""
            if (summary && source !== "summary") {
                reasoningSource[q.itemId] = "summary"
                var previous = itemRows[q.itemId]
                if (previous !== undefined) setRow(previous, { text: "" })
            }
            if (!summary && source === "summary") break
            var reasonRow = itemRows[q.itemId]
            if (reasonRow === undefined) itemRows[q.itemId] = reasonRow = add({ kind: "reasoning", text: "", streaming: true })
            setRow(reasonRow, { text: rows.get(reasonRow).text + (q.delta || "") })
            activity = "Thinking"
            break
        }
        case "turn/plan/updated":
            plan(q)
            break
        case "thread/tokenUsage/updated":
            if (q.tokenUsage) {
                contextUsed = (q.tokenUsage.last || {}).totalTokens || 0
                contextWindow = q.tokenUsage.modelContextWindow || 0
            }
            break
        case "account/rateLimits/updated":
            rateLimit(q.rateLimits || {})
            break
        case "thread/compacted":
            add({ kind: "note", text: "Earlier messages summarised" })
            break
        case "turn/completed": {
            var t = q.turn || {}
            if (!stopping && t.status === "completed") markFinal()
            if (stopping || t.status === "interrupted") add({ kind: "note", text: "Stopped" })
            else if (t.status === "failed") add({ kind: "error", text: (t.error && t.error.message) || "Codex stopped with an error" })
            endTurn()
            break
        }
        case "error":
            if (q.error && !q.willRetry) add({ kind: "error", text: q.error.message || "Codex error" })
            break
        }
    }

    // approvals; anything else is declined
    function request(m) {
        var q = m.params || {}
        if (m.method !== "item/commandExecution/requestApproval" && m.method !== "item/fileChange/requestApproval") {
            refuse(m.id)
            return
        }
        var command = m.method.indexOf("commandExecution") !== -1
        if (!command && mode === "acceptEdits") {
            reply(m.id, { decision: "accept" })
            return
        }
        var r = itemRows[q.itemId]
        var row = r !== undefined ? rows.get(r) : null
        var title = command ? "Run " + oneLine(shortCommand(q.command || "", q.commandActions))
            : row ? row.detail : "Edit files"
        asks = asks.concat([{
            id: m.id, tool: command ? "Bash" : "Edit", input: {}, title: title,
            detail: command ? (q.reason ? q.reason + "\n" : "") + shortCommand(q.command || "", q.commandActions)
                : (q.reason || (row ? row.body : "")),
            suggestions: [{ type: "session" }]
        }])
        activity = "Waiting for you"
        unseen = true
        asked(title)
    }

    // `bash -lc 'touch x'` as `touch x`
    function shortCommand(c, actions) {
        if (actions && actions.length > 0) return actions.map(a => a.command).join(" && ")
        var m = String(c).match(/^\S*bash -lc '([\s\S]*)'$/)
        return m ? m[1] : String(c)
    }

    // a ThreadItem, started or finished, into its row
    function item(it, history, starting) {
        if (!it) return
        var r = itemRows[it.id]
        switch (it.type) {
        case "userMessage":
            if (history) {
                var c = it.content || []
                add({ kind: "user", text: c.filter(x => x.type === "text").map(x => x.text).join("\n"),
                      timestamp: typeof it.createdAt === "string" ? it.createdAt : "",
                      note: c.some(x => x.type === "localImage" || x.type === "image") ? "Image" : "" })
            }
            break
        case "agentMessage":
            if (r === undefined) {
                if (!starting && (it.text || "").trim() === "") break
                itemRows[it.id] = add({ kind: "assistant", text: it.text || "", streaming: !!starting })
            } else if (!starting) {
                setRow(r, { text: it.text || rows.get(r).text, streaming: false })
            }
            break
        case "reasoning":
            var reason = reasoningText(it.summary)
            if (r === undefined) {
                if (reason !== "") itemRows[it.id] = add({ kind: "reasoning", text: reason, streaming: !!starting })
            } else if (!starting) {
                setRow(r, { text: reason || rows.get(r).text, streaming: false })
            }
            if (!history) activity = "Thinking"
            break
        case "commandExecution": {
            var full = shortCommand(it.command, it.commandActions), cmd = oneLine(full)
            var phase = it.status === "inProgress" ? "running"
                : it.status === "completed" && (it.exitCode === 0 || it.exitCode === null) ? "done" : "error"
            var o = { phase: history && phase === "running" ? "done" : phase, result: clip(it.aggregatedOutput || "") }
            if (r === undefined) itemRows[it.id] = add(Object.assign({ kind: "tool", name: "Bash", toolId: it.id,
                detail: cmd, body: "$ " + full }, o))
            else setRow(r, o)
            if (!history && phase === "running") activity = cmd
            break
        }
        case "fileChange": {
            var ch = it.changes || []
            var detail = ch.length === 1 ? "Edit " + rel(ch[0].path) : "Edit " + ch.length + " files"
            var body = ch.map(x => (ch.length > 1 ? "@@ " + rel(x.path) + "\n" : "")
                + ((x.kind && x.kind.type === "add") ? String(x.diff || "").replace(/\n$/, "").split("\n").map(l => "+" + l).join("\n")
                    : String(x.diff || "").split("\n").filter(l => !/^(---|\+\+\+|diff |index )/.test(l)).join("\n"))).join("\n")
            var fphase = it.status === "inProgress" ? "running" : it.status === "completed" ? "done" : "error"
            if (history && fphase === "running") fphase = "done"
            if (r === undefined) itemRows[it.id] = add({ kind: "tool", name: "Edit", toolId: it.id, phase: fphase,
                detail: detail, body: body, result: it.status === "declined" ? "Declined" : "" })
            else setRow(r, { phase: fphase, body: body, result: it.status === "declined" ? "Declined" : "" })
            if (!history && fphase === "running") activity = detail
            break
        }
        case "webSearch":
        case "mcpToolCall":
        case "dynamicToolCall":
        case "imageView": {
            var d = it.type === "webSearch" ? "Search the web" + (it.query ? " for " + it.query : "")
                : it.type === "mcpToolCall" ? it.server + ": " + it.tool
                : it.type === "imageView" ? "View " + rel(it.path || "") : (it.tool || it.type)
            var st = starting ? "running" : (it.status === "failed" ? "error" : "done")
            if (history) st = "done"
            if (r === undefined) itemRows[it.id] = add({ kind: "tool", name: it.type, toolId: it.id, phase: st, detail: d })
            else setRow(r, { phase: st })
            if (!history && starting) activity = d
            break
        }
        case "contextCompaction":
            if (!starting) add({ kind: "note", text: "Earlier messages summarised" })
            break
        }
    }

    // the turn's plan, as one to-do row updated in place
    function plan(q) {
        var text = (q.plan || []).map(s => (s.status === "completed" ? "󰄬 " : s.status === "inProgress" ? "󰐊 " : "󰄱 ") + s.step).join("\n")
        var key = "plan:" + (q.turnId || "")
        var r = itemRows[key]
        if (r === undefined) itemRows[key] = add({ kind: "tool", name: "TodoWrite", toolId: key, phase: "running",
                                                   detail: "To-do list", body: text })
        else setRow(r, { body: text })
    }
}
