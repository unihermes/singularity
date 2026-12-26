// One conversation with Google Antigravity: its CLI's ACP server kept running
// (AcpSession), through scripts/antigravity.py, which gives it settings that
// ask before every edit and a sudo that asks for the password in a window.
//
// mode, as the Code tab's chip sets it, is Antigravity's own. The edits
// Accept edits and Auto allow are accepted here, inside the folder and away
// from files that run or unlock things; the rest are asked about. Auto runs
// commands in Antigravity's sandbox, where sudo can't work.
//
// The model and reasoning picked here are set before each message; without a
// pick, what the first session started with.

import Quickshell
import QtQuick

AcpSession {
    id: root

    label: "Antigravity"
    signInHint: "Antigravity isn't signed in. Run `agy login` in a terminal, then send this again."
    program: ["python3", Quickshell.shellPath("scripts/antigravity.py"), "acp"]
    sessionMeta: instructions === "" ? null : { antigravity: { systemPrompt: { append: instructions } } }

    readonly property string ownFiles: Quickshell.env("HOME") + "/.gemini/antigravity-cli/brain/"
    readonly property string agentMode: mode === "acceptEdits" ? "accept-edits" : mode
    onAgentModeChanged: if (threadReady) setMode(() => {})

    // what the session runs with, and what it started with
    property string effort: ""
    property string firstModel: ""
    property string firstEffort: ""

    function parts(text, fresh) { return text !== "" ? [text] : [] }

    function opening(r, f) {
        optioned((r && r.configOptions) || [])
        if (firstModel === "") firstModel = modelName
        if (firstEffort === "") firstEffort = effort
        var now = r && r.modes ? r.modes.currentModeId : "default"
        if (now === agentMode) f()
        else setMode(f)
    }
    function setMode(f) {
        call("session/set_mode", { sessionId: sessionId, modeId: agentMode }, f, e => {
            add({ kind: "error", text: "Couldn't change Antigravity's mode" + (errorText(e) ? ": " + errorText(e) : "") })
            f()
        })
    }
    function optioned(options) {
        options.forEach(o => {
            if (!o.currentValue) return
            if (o.id === "model") modelName = o.currentValue
            else if (o.id === "thought_level") effort = o.currentValue
        })
    }
    function beforePrompt(f) {
        setOption("model", modelPick || firstModel, () => modelName,
            () => setOption("thought_level", reasoningPick || firstEffort, () => effort, f))
    }
    function setOption(id, value, running, f) {
        if (value === "" || value === running()) { f(); return }
        call("session/set_config_option", { sessionId: sessionId, configId: id, value: value }, r => {
            optioned((r && r.configOptions) || [])
            f()
        }, e => {
            add({ kind: "error", text: "Couldn't switch Antigravity to " + value + (errorText(e) ? ": " + errorText(e) : "") })
            f()
        })
    }

    // a plan is a markdown file of its own, shown as a reply
    function planned(u) {
        var input = u.rawInput || {}
        return input.ArtifactMetadata && input.ArtifactMetadata.UserFacing && /\.md$/.test(input.Path || "")
            ? String(input.Content || "") : ""
    }

    // files that run by themselves, hold keys or steer an agent
    readonly property var guarded: /(^|\/)(\.(git|ssh|gnupg|agents|gemini|claude|codex)(\/|$)|\.(bashrc|bash_profile|bash_login|profile|zshrc|zprofile|zshenv|gitconfig)$)/

    function editAllowed(path) {
        if (/(^|\/)\.\.(\/|$)/.test(path)) return false
        if (sessionId !== "" && path.indexOf(ownFiles + sessionId + "/") === 0) return true
        return path.indexOf(cwd + "/") === 0 && !guarded.test(path.slice(cwd.length + 1))
            && (mode === "acceptEdits" || mode === "auto" || !!granted.edits)
    }

    function askFor(q) {
        var tc = q.toolCall || {}, input = tc.rawInput || {}, options = q.options || []
        var pick = kind => (options.find(o => o.kind === kind) || {}).optionId
        var allow = pick("allow_once") || "allow", deny = pick("reject_once") || "deny"
        var ask = { input: {}, allow: allow, always: allow, deny: deny, grant: "", suggestions: [] }
        if (tc.kind === "edit") {
            var paths = (tc.locations || []).map(l => String(l.path || ""))
            if (paths.length > 0 && paths.every(p => editAllowed(p))) return allow
            ask.tool = "Edit"
            ask.title = "Edit " + (paths.length ? paths.map(p => rel(p)).join(", ") : "files")
            ask.detail = contentText(tc.content)
            // offered where it would hold
            if (!granted.edits && paths.length > 0 && paths.every(p => p.indexOf(cwd + "/") === 0 && !guarded.test(rel(p)))) ask.grant = "edits"
        } else if (tc.kind === "execute") {
            var command = String(input.CommandLine || tc.title || "")
            if (granted["run " + command]) return allow
            ask.tool = "Bash"
            ask.title = oneLine(command) || "Run a command"
            ask.detail = command
            if (command !== "") ask.grant = "run " + command
        } else {
            ask.tool = kindNames[tc.kind] || tc.name || "Tool"
            ask.title = String(tc.title || tc.name || "Use a tool")
            ask.detail = contentText(tc.content) || JSON.stringify(input, null, 2)
        }
        if (ask.grant !== "") ask.suggestions = [{ type: "session" }]
        return ask
    }
}
