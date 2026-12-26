// A conversation with an agent kept running as a server that speaks
// JSON-RPC, a line each way (CodexSession, AcpSession). It holds the
// process, the requests waiting for an answer and the end of a turn. The
// server starts on the first whenReady().
//
// The adapter sets `label`, `program`, `initParams`, `envelope` and
// `readyNotice`, and defines
//   notified(m)    a notification from the server
//   request(m)     a request from the server, answered with reply() or refuse()
//   settleTurn()   a turn is over: finish the rows and drop what it kept
//   clearThread()  the conversation is replaced: drop all it kept

import Quickshell
import Quickshell.Io
import QtQuick

AiSession {
    id: root

    // the agent's name, for messages
    property string label: ""
    // said when it answers that nobody is signed in (ACP's -32000)
    property string signInHint: ""
    property var program: []
    // initialize's params
    property var initParams: ({})
    // the fields every message carries
    property var envelope: ({})
    // the notification that follows initialize's answer, if it wants one
    property string readyNotice: ""

    // given to the agent with a new conversation
    property string instructions: ""

    // the past conversations of this folder, for the sessions list
    signal listed(var threads)

    readonly property var rows: transcript

    // told to end; what it still says is ignored
    property bool killing: false
    property bool stopping: false
    property bool resuming: false
    property bool initialized: false
    // the running server has sessionId's conversation open
    property bool threadReady: false
    property int nextId: 0
    // request id -> { ok, fail }
    property var pending: ({})
    // what waits for the server to be up
    property var waiting: []

    // --- messages ----------------------------------------------------------

    function write(obj) { proc.write(JSON.stringify(Object.assign({}, envelope, obj)) + "\n") }
    function call(method, params, ok, bad) {
        var id = ++nextId
        pending[id] = { ok: ok || null, fail: bad || null }
        write({ id: id, method: method, params: params })
    }
    function notify(method, params) { write({ method: method, params: params }) }
    function reply(id, result) { write({ id: id, result: result }) }
    function refuse(id) { write({ id: id, error: { code: -32601, message: "Not supported here" } }) }

    function handle(m) {
        // an answer to one of ours
        if (m.id !== undefined && m.method === undefined) {
            var p = pending[m.id]
            delete pending[m.id]
            if (!p) return
            if (m.error) { if (p.fail) p.fail(m.error) }
            else if (p.ok) p.ok(m.result)
            return
        }
        if (m.id !== undefined) request(m)
        else notified(m)
    }

    // --- the server --------------------------------------------------------

    function whenReady(f) {
        if (proc.running && initialized && !killing) { f(); return }
        waiting = waiting.concat([f])
        if (!proc.running && !killing) start()
    }

    function start() {
        initialized = false
        threadReady = false
        proc.running = true
    }

    function kill() {
        killing = true
        proc.signal(15)
    }

    Process {
        id: proc
        stdinEnabled: true
        workingDirectory: root.cwd
        command: root.program

        onStarted: {
            if (root.killing) return
            root.call("initialize", root.initParams, () => {
                if (root.readyNotice !== "") root.notify(root.readyNotice, {})
                root.initialized = true
                var w = root.waiting
                root.waiting = []
                w.forEach(f => f())
            }, e => {
                root.waiting = []
                root.pending = ({})
                root.kill()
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
            root.threadReady = false
            if (root.killing) {
                root.killing = false
                if (root.waiting.length > 0) root.start()
                return
            }
            var interrupted = root.busy || root.resuming
            root.pending = ({})
            root.waiting = []
            root.resuming = false
            if (interrupted) {
                root.add({ kind: "error", text: errors.text.trim().split("\n").slice(-3).join("\n")
                    || root.label + " stopped (exit code " + code + ")" })
                root.endTurn()
            }
        }
    }

    // --- the conversation --------------------------------------------------

    function reset() {
        resetCommands()
        if (proc.running) kill()
        pending = ({})
        waiting = []
        resuming = false
        initialized = false
        threadReady = false
        rows.clear()
        clearThread()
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

    function errorText(e) { return signInHint !== "" && e && e.code === -32000 ? signInHint : (e && (e.data && e.data.details || e.message)) || "" }

    function fail(e) {
        resuming = false
        add({ kind: "error", text: errorText(e) || label + " stopped with an error" })
        endTurn()
    }

    function endTurn() {
        settleTurn()
        for (var i = 0; i < rows.count; i++) {
            var r = rows.get(i)
            if (r.kind === "tool" && r.phase === "running") setRow(i, { phase: r.name === "TodoWrite" ? "done" : "stopped" })
            if (r.streaming) setRow(i, { streaming: false })
        }
        var wasStopped = stopping
        busy = false
        stopping = false
        activity = ""
        asks = []
        unseen = true
        if (!wasStopped) turnEnded()
    }
}
