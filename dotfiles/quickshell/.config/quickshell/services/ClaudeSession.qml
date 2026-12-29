// One conversation with Claude Code: `claude -p` kept running with
// stream-json both ways, so follow-ups, Stop, a model or mode change and the
// answers to its permission prompts all go in over stdin. It starts on the
// first message; if it dies, the next one resumes the session. A local one
// runs on an Ollama model instead, apart from the Claude account
// (scripts/ollama-claude.py).
//
// The transcript is a ListModel whose rows are only ever appended, so a
// row's index stays its id. Every row has every role:
//   kind     user | reasoning | assistant | tool | error | note
//   text     what was said (markdown for the assistant)
//   note     a user row's attachments
//   images   a user row's screenshots, one path a line
//   name     a tool's name; detail its one-line summary; body its input
//            (a diff for edits); result what came back
//   toolId   the tool call's id
//   phase    a tool's: running | done | error | stopped
//   streaming  an assistant row still being written
//   open     a tool row unfolded in the sidebar

import Quickshell
import Quickshell.Io
import QtQuick

AiSession {
    id: root

    // how it runs; a change applies from the next start, but for the model
    // and the mode, which a running session takes at once
    // --tools: null for Claude Code's own, "" for none
    property var tools: null
    property string appendPrompt: ""
    property var extraArgs: []
    property var env: ({})
    property bool local: false
    readonly property string name: local ? "Ollama" : "Claude"
    readonly property var rows: transcript

    // --- sending ---------------------------------------------------------

    function send(text) {
        text = (text || "").trim()
        if (busy || commandRunning || (text === "" && attachments.length === 0)) return false
        if (text.startsWith("!")) return runCommand(text)
        if (root.local && modelPick === "") {
            add({ kind: "error", text: "No Ollama models found. Start Ollama and download a model, then switch engines to refresh." })
            return false
        }
        var content = [], labels = [], images = []
        attachments.forEach(a => {
            if (a.kind === "image") {
                content.push({ type: "image", source: { type: "base64", media_type: a.media, data: a.data } })
                images.push(a.path)
            } else {
                content.push({ type: "text", text: a.label + ":\n```\n" + a.text + "\n```" })
            }
            labels.push(a.label)
        })
        if (text !== "" || shellContext !== "") content.push({ type: "text", text: withCommandContext(text) })
        add({ kind: "user", text: text, note: labels.join("  ·  "), images: images.join("\n"), timestamp: new Date().toISOString() })
        attachments = []
        busy = true
        activity = "Thinking"
        write({ type: "user", message: { role: "user", content: content },
                parent_tool_use_id: null, session_id: "" })
        return true
    }

    // Stop: the turn ends with its result, like any other
    function stop() {
        if (stopCommand()) return
        if (!busy || !proc.running) return
        stopping = true
        control({ subtype: "interrupt" })
    }

    // how = "allow" | "always" | "deny"; `input` replaces the tool's own
    // (AskUserQuestion's answers), `message` is what a deny tells Claude
    function answer(id, how, input, message) {
        var a = asks.find(x => x.id === id)
        if (!a) return
        var r = how === "deny"
            ? { behavior: "deny", message: message || "The user said no." }
            : { behavior: "allow", updatedInput: input || a.input }
        if (how === "always" && a.suggestions.length > 0) r.updatedPermissions = a.suggestions
        write({ type: "control_response", response: { subtype: "success", request_id: id, response: r } })
        asks = asks.filter(x => x.id !== id)
        if (asks.length === 0 && busy) activity = "Working"
    }

    // A fresh conversation: the process goes, and the next message starts
    // a new one.
    function reset() {
        resetCommands()
        if (proc.running) {
            killing = true
            proc.signal(15)
        }
        queue = []
        rows.clear()
        toolRows = {}
        streamed = {}
        streamMsg = ""
        streamIndex = {}
        thinkingRows = []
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

    // A past session, shown from its saved rows (ai.py history); the next
    // message resumes it. What was written while they loaded is kept, and sent.
    function resume(id, saved) {
        var written = queued, staged = attachments
        reset()
        sessionId = id
        ;(saved || []).forEach(r => {
            if (r.kind === "user") {
                markFinal()
                add({ kind: "user", text: r.text, note: r.note || "", timestamp: r.timestamp || "" })
            }
            else if (r.kind === "reasoning") add({ kind: "reasoning", text: r.text })
            else if (r.kind === "assistant") add({ kind: "assistant", text: r.text })
            else if (r.kind === "tool") addTool(r.toolId, r.name, r.input, true)
            else if (r.kind === "result") toolResult(r.toolId, r.content, r.isError)
        })
        markFinal()
        for (var i = 0; i < rows.count; i++)
            if (rows.get(i).phase === "running") setRow(i, { phase: "done" })
        attachments = staged
        queued = written
        if (queued.length > 0) Qt.callLater(sendQueued)
    }

    // --- the process -----------------------------------------------------

    // lines waiting for the process to start
    property var queue: []
    property bool killing: false
    property bool stopping: false
    // tool id -> row
    property var toolRows: ({})
    // message id -> the rows its text streamed into, oldest first
    property var streamed: ({})
    // the mode as the CLI last reported it; a change from there isn't sent back
    property string cliMode: ""
    property int nextRequest: 0

    function write(obj) {
        var line = JSON.stringify(obj) + "\n"
        if (proc.running && proc.ready && !killing) proc.write(line)
        else {
            queue = queue.concat([line])
            // one on its way out starts again once it's gone
            if (!proc.running && !killing) start()
        }
    }

    function control(request) {
        if (!proc.running) return
        write({ type: "control_request", request_id: "sb" + (++nextRequest), request: request })
    }

    function start() {
        var c = (root.local ? ["python3", Quickshell.shellPath("scripts/ollama-claude.py")] : ["claude"]).concat(["-p", "--input-format", "stream-json", "--output-format", "stream-json",
                 "--verbose", "--include-partial-messages", "--permission-prompt-tool", "stdio",
                 "--permission-mode", mode])
        if (modelPick !== "") c.push("--model", modelPick)
        if (reasoningPick !== "") c.push("--effort", reasoningPick)
        if (tools !== null) c.push("--tools", tools)
        if (appendPrompt !== "") c.push("--append-system-prompt", appendPrompt)
        if (sessionId !== "") c.push("--resume", sessionId)
        proc.command = c.concat(extraArgs)
        proc.ready = false
        restartDue = false
        proc.running = true
    }

    onModelPickChanged: if (proc.running) control({ subtype: "set_model", model: modelPick || "default" })
    // the effort is fixed at the start: a new one takes a restart, after the
    // turn when one is running
    property bool restartDue: false
    onReasoningPickChanged: { restartDue = true; restartIfDue() }
    function restartIfDue() {
        if (!restartDue || busy || killing || !proc.running) return
        restartDue = false
        killing = true
        proc.signal(15)
    }
    onModeChanged: if (proc.running && mode !== cliMode) control({ subtype: "set_permission_mode", mode: mode })

    Process {
        id: proc
        property bool ready: false
        stdinEnabled: true
        workingDirectory: root.cwd
        environment: root.env

        onStarted: {
            if (root.killing) return
            ready = true
            var q = root.queue
            root.queue = []
            q.forEach(l => proc.write(l))
        }

        stdout: SplitParser {
            onRead: line => {
                // what a process on its way out still says belongs to the
                // conversation just dropped
                if (root.killing) return
                var ev
                try { ev = JSON.parse(line) } catch (e) { return }
                root.handle(ev)
            }
        }
        stderr: StdioCollector { id: errors }

        onExited: code => {
            ready = false
            if (root.killing) {
                root.killing = false
                if (root.queue.length > 0) root.start()
                return
            }
            if (root.busy) {
                root.add({ kind: "error", text: errors.text.trim().split("\n").slice(-3).join("\n")
                    || "claude stopped (exit code " + code + ")" })
                root.endTurn()
            }
        }
    }

    // --- reading ---------------------------------------------------------

    function handle(ev) {
        switch (ev.type) {
        case "system":
            if (ev.session_id) sessionId = ev.session_id
            if (ev.subtype === "init") {
                modelName = ev.model || ""
                slashCommands = ev.slash_commands || []
                takeMode(ev.permissionMode)
            } else if (ev.subtype === "status" && ev.permissionMode) {
                takeMode(ev.permissionMode)
            } else if (ev.subtype === "compact_boundary") {
                add({ kind: "note", text: "Earlier messages summarised" })
            }
            break
        case "stream_event":
            if (!ev.parent_tool_use_id) stream(ev.event)
            break
        case "assistant":
            if (ev.parent_tool_use_id) activity = "A subagent is working"
            else assistant(ev.message)
            break
        case "user":
            if (ev.parent_tool_use_id || !ev.message || typeof ev.message.content === "string") break
            ev.message.content.forEach(b => {
                if (b.type === "tool_result") toolResult(b.tool_use_id, b.content, b.is_error)
            })
            break
        case "control_request":
            request(ev)
            break
        case "result":
            result(ev)
            break
        case "rate_limit_event":
            rateLimit(ev.rate_limit_info || {})
            break
        }
    }

    function takeMode(m) {
        if (!m) return
        cliMode = m
        // a local one follows the Code tab's mode
        if (!local) mode = m
    }

    function stream(e) {
        if (e.type === "message_start") {
            streamed[e.message.id] = []
            streamMsg = e.message.id
            streamIndex = {}
            thinkingRows = []
        } else if (e.type === "content_block_start") {
            var b = e.content_block
            if (b.type === "text") {
                var row = add({ kind: "assistant", text: "", streaming: true })
                streamIndex[e.index] = row
                streamed[streamMsg].push(row)
            } else if (b.type === "thinking") {
                var thought = add({ kind: "reasoning", text: "", streaming: true })
                streamIndex[e.index] = thought
                thinkingRows.push(thought)
                activity = "Thinking"
            } else if (b.type === "tool_use") {
                activity = describe(b.name, {})
            }
        } else if (e.type === "content_block_delta" && (e.delta.type === "text_delta" || e.delta.type === "thinking_delta")) {
            var r = streamIndex[e.index]
            if (r === undefined) return
            setRow(r, { text: rows.get(r).text + (e.delta.text || e.delta.thinking || "") })
            activity = e.delta.type === "thinking_delta" ? "Thinking" : "Writing"
        } else if (e.type === "content_block_stop") {
            var finished = streamIndex[e.index]
            if (finished !== undefined) setRow(finished, { streaming: false })
        }
    }
    property string streamMsg: ""
    property var streamIndex: ({})
    // the rows its thinking streamed into, oldest first, until the whole text comes
    property var thinkingRows: []

    function assistant(msg) {
        var u = msg.usage
        if (u) contextUsed = (u.input_tokens || 0) + (u.cache_read_input_tokens || 0)
            + (u.cache_creation_input_tokens || 0) + (u.output_tokens || 0)
        ;(msg.content || []).forEach(b => {
            if (b.type === "text") {
                // the whole text, over what streamed in
                var q = streamed[msg.id] || []
                if (q.length > 0) setRow(q.shift(), { text: b.text, streaming: false })
                else if (b.text.trim() !== "") add({ kind: "assistant", text: b.text })
            } else if (b.type === "thinking") {
                var thinkingRow = thinkingRows.shift()
                if (thinkingRow !== undefined) setRow(thinkingRow, { text: b.thinking || rows.get(thinkingRow).text, streaming: false })
                else if ((b.thinking || "").trim() !== "") add({ kind: "reasoning", text: b.thinking })
            } else if (b.type === "tool_use") {
                addTool(b.id, b.name, b.input, false)
            }
        })
    }

    function request(ev) {
        var r = ev.request || {}
        if (r.subtype !== "can_use_tool") {
            write({ type: "control_response",
                    response: { subtype: "error", request_id: ev.request_id, error: "Not supported" } })
            return
        }
        asks = asks.concat([{
            id: ev.request_id, tool: r.tool_name, input: r.input || {},
            title: describe(r.tool_name, r.input || {}),
            detail: askDetail(r.tool_name, r.input || {}, r.description || ""),
            suggestions: r.permission_suggestions || []
        }])
        activity = "Waiting for you"
        unseen = true
        asked(describe(r.tool_name, r.input || {}))
    }

    function result(ev) {
        var mu = ev.modelUsage || {}
        Object.keys(mu).forEach(k => { if (mu[k].contextWindow) contextWindow = mu[k].contextWindow })
        if (!stopping && !ev.is_error && (!ev.subtype || ev.subtype === "success")) markFinal()
        if (stopping) add({ kind: "note", text: "Stopped" })
        else if (ev.is_error || (ev.subtype && ev.subtype !== "success"))
            add({ kind: "error", text: ev.result || errorText(ev.subtype) })
        endTurn()
    }

    function errorText(subtype) {
        return subtype === "error_max_turns" ? "Stopped at the turn limit"
            : subtype === "error_during_execution" ? name + " stopped with an error"
            : String(subtype || name + " stopped with an error")
    }

    function endTurn() {
        for (var i = 0; i < rows.count; i++) {
            var r = rows.get(i)
            if (r.kind === "tool" && r.phase === "running") setRow(i, { phase: "stopped" })
            if (r.streaming) setRow(i, { streaming: false })
        }
        var wasStopped = stopping
        busy = false
        stopping = false
        activity = ""
        asks = []
        unseen = true
        restartIfDue()
        if (!wasStopped) turnEnded()
    }

    function addTool(id, name, input, quiet) {
        input = input || {}
        if (toolRows[id] !== undefined) return
        if (name === "TodoWrite") {
            toolRows[id] = add({ kind: "tool", name: name, toolId: id, phase: "running",
                                 detail: "To-do list", body: todos(input.todos) })
            return
        }
        toolRows[id] = add({ kind: "tool", name: name, toolId: id, phase: "running",
                             detail: describe(name, input), body: bodyOf(name, input) })
        if (!quiet) activity = describe(name, input)
    }

    function toolResult(id, content, isError) {
        var i = toolRows[id]
        if (i === undefined) return
        var text = typeof content === "string" ? content
            : (content || []).map(b => b.type === "text" ? b.text : b.type === "image" ? "[image]" : "").join("\n")
        text = clip(text)
        setRow(i, { result: text, phase: isError ? "error" : "done" })
    }

    function describe(name, input) {
        input = input || {}
        switch (name) {
        case "Read":         return "Read " + rel(input.file_path)
        case "Edit":
        case "MultiEdit":    return "Edit " + rel(input.file_path)
        case "Write":        return "Write " + rel(input.file_path)
        case "NotebookEdit": return "Edit " + rel(input.notebook_path)
        case "Glob":         return "Find " + (input.pattern || "")
        case "Grep":         return "Search for " + (input.pattern || "")
        case "Bash":         return input.description || input.command || "Run a command"
        case "WebFetch":     return "Fetch " + (input.url || "")
        case "WebSearch":    return "Search the web for " + (input.query || "")
        case "Task":
        case "Agent":        return "Agent: " + (input.description || "")
        case "ExitPlanMode": return "The plan"
        case "AskUserQuestion": return "A question for you"
        default:             return name
        }
    }

    // the input worth reading: a diff for an edit, the command for Bash
    function bodyOf(name, input) {
        function lines(s, mark) {
            return String(s || "").split("\n").map(l => mark + l).join("\n")
        }
        switch (name) {
        case "Edit":
            return lines(input.old_string, "-") + "\n" + lines(input.new_string, "+")
        case "MultiEdit":
            return (input.edits || []).map(e => lines(e.old_string, "-") + "\n" + lines(e.new_string, "+")).join("\n@@\n")
        case "Write": {
            var w = String(input.content || "").replace(/\n$/, "").split("\n")
            return w.slice(0, 60).map(l => "+" + l).join("\n") + (w.length > 60 ? "\n… " + (w.length - 60) + " more lines" : "")
        }
        case "Bash":         return "$ " + (input.command || "")
        case "ExitPlanMode": return input.plan || ""
        case "Task":
        case "Agent":        return input.prompt || ""
        default: {
            var s = JSON.stringify(input, null, 2)
            return s === "{}" ? "" : s
        }
        }
    }

    function askDetail(name, input, description) {
        if (name === "Bash") return input.command || description
        if (name === "ExitPlanMode") return input.plan || ""
        return description !== rel(input.file_path) ? description : ""
    }

    function todos(list) {
        return (list || []).map(t => (t.status === "completed" ? "󰄬 " : t.status === "in_progress" ? "󰐊 " : "󰄱 ")
            + (t.status === "in_progress" && t.activeForm ? t.activeForm : t.content)).join("\n")
    }
}
