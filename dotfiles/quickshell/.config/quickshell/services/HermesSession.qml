// One conversation with Hermes Agent: `hermes acp` kept running (AcpSession).
// Its permission requests (file edits, risky commands) become asks.
//
// mode, as the Code tab's chip sets it, is Hermes's edit mode: default asks
// before edits, acceptEdits allows workspace edits, auto allows all but
// sensitive paths. Hermes asks for risky commands in every mode.
//
// The model comes from ~/.hermes/config.yaml unless one is picked here, by
// Hermes's own name for it ("provider:model"); a pick switches the running
// session.

import Quickshell
import QtQuick

AcpSession {
    id: root

    label: "Hermes"
    program: [command, "acp"]

    readonly property string command: Quickshell.env("HOME") + "/.local/bin/hermes"

    readonly property string hermesMode: mode === "auto" ? "dont_ask" : mode === "acceptEdits" ? "accept_edits" : "default"
    onHermesModeChanged: if (threadReady) call("session/set_mode", { sessionId: sessionId, modeId: hermesMode })
    onModelPickChanged: if (threadReady && !busy) applyModel()

    // the instructions come after the message, so Hermes titles the session
    // from what was asked
    function parts(text, fresh) {
        if (text === "/compact") return ["/compress"]
        var list = text !== "" ? [text] : []
        if (fresh && instructions !== "" && !text.startsWith("/"))
            list.push("[Context from the sidebar, not the user]\n" + instructions)
        return list
    }
    function beforePrompt(f) { f() }
    function planned(u) { return "" }

    // a session's answer: its model, then this tab's mode and model set on it
    // before f, since Hermes runs requests concurrently
    function opening(r, f) {
        var m = (r && r.models) || {}, now = m.currentModelId || ""
        if (now.indexOf("auto:") === 0) {
            // its default, which it can only be put back to by the full name
            autoModel = now
            var full = (m.availableModels || []).map(o => o.modelId)
                .find(id => id !== now && id.slice(id.indexOf(":")) === now.slice(4))
            autoFull = full || now
        }
        if (now !== "") modelName = fullModel(now)
        if (firstModel === "") firstModel = modelName
        var then = () => applyModel(f)
        if (hermesMode === "default") then()
        else call("session/set_mode", { sessionId: sessionId, modeId: hermesMode }, then, then)
    }
    property string autoModel: ""
    property string autoFull: ""
    function fullModel(id) { return id === autoModel ? autoFull : id }

    function applyModel(f) {
        f = f || (() => {})
        var pick = modelPick || firstModel
        if (pick === "" || pick === modelName) { f(); return }
        call("session/set_model", { sessionId: sessionId, modelId: pick }, () => {
            modelName = pick
            f()
        }, e => {
            add({ kind: "error", text: "Couldn't switch Hermes to " + pick + (errorText(e) ? ": " + errorText(e) : "") })
            f()
        })
    }
    function optioned(options) {
        var model = options.find(o => o.category === "model" || o.id === "model")
        if (model && model.currentValue) modelName = fullModel(model.currentValue)
    }

    function askFor(q) {
        var tc = q.toolCall || {}, options = q.options || []
        var pick = kind => (options.find(o => o.kind === kind) || {}).optionId
        var session = options.find(o => o.optionId === "allow_session") || options.find(o => o.kind === "allow_always")
        var edit = tc.kind === "edit"
        var title = String(tc.title || (edit ? "Edit files" : "Run a command")).replace(/^Approve edit: /, "Edit ")
        if (edit) title = "Edit " + rel(title.replace(/^Edit /, ""))
        return {
            tool: edit ? "Edit" : "Bash", input: {}, title: title,
            detail: contentText(tc.content),
            allow: pick("allow_once") || (options[0] || {}).optionId, always: session ? session.optionId : "",
            deny: pick("reject_once") || "deny",
            suggestions: session ? [{ type: "session" }] : []
        }
    }
}
