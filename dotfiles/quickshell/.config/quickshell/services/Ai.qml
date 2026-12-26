// The Claude sidebar (SUPER+I): two conversations through the claude CLI
// on the user's own subscription, one a tab, both with tools.
//   Chat     in a folder of its own, asking before it acts
//   Code     Claude Code in a project folder, in the mode its chip sets
// Either can run on Codex (CodexSession), on a local Ollama model (Claude Code
// again, apart from the account and its limits), on Hermes Agent
// (HermesSession) or on Google Antigravity (AntigravitySession) instead, the engine chip, each engine keeping its own
// conversation.
// Screenshots, the clipboard, the selection and files dropped on the
// sidebar ride along with a message.
// The tab, the Code folder, each tab's model and mode and its conversation
// (resumed after a reload) live in ai.json.

pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // ai_host.py names the host by pid: anything started from a sidebar session
    // inherits the variable, a shell restarted from one included.
    readonly property bool hosted: Quickshell.env("SINGULARITY_AI_HOST") === String(Quickshell.processId)
    property var hostStatus: ({})
    readonly property bool available: antigravity(tab) ? antigravityAvailable : hermes(tab) ? hermesAvailable : codex(tab) ? codexAvailable : probe.found

    // the sidebar: on which screen, and whether it's out
    property bool shown: false
    // stays out when clicking elsewhere; for this run only
    property bool pinned: false
    property var screen: null
    onShownChanged: save()
    onScreenChanged: if (screen) save()
    // built on first open, then kept
    property bool used: false
    // hidden for a screenshot, so it isn't in it
    property bool capturing: false

    property string tab: "chat"
    readonly property var tabs: ["chat", "code"]
    readonly property var current: sessionFor(tab)
    function sessionFor(t) {
        if (hermes(t)) return t === "code" ? codeHermes : chatHermes
        if (antigravity(t)) return t === "code" ? codeAntigravity : chatAntigravity
        return ollama(t) ? (t === "code" ? codeOllama : chatOllama)
            : t === "code" ? (codex(t) ? codeCodex : code) : (codex(t) ? chatCodex : chat)
    }
    readonly property var all: [chat, code, chatCodex, codeCodex, chatOllama, codeOllama, chatHermes, codeHermes, chatAntigravity, codeAntigravity]

    // Each tab chooses Claude, Codex, the local Ollama provider, Hermes or
    // Antigravity.
    property var engines: ({ chat: "claude", code: "claude" })
    function codex(t) { return engines[t] === "codex" }
    function ollama(t) { return engines[t] === "ollama" }
    function hermes(t) { return engines[t] === "hermes" }
    function antigravity(t) { return engines[t] === "antigravity" }
    // the ones that list and load their own past conversations
    function ownPast(t) { return codex(t) || hermes(t) || antigravity(t) }
    readonly property bool codexAvailable: codexProbe.found
    readonly property bool hermesAvailable: hermesProbe.found
    readonly property bool antigravityAvailable: antigravityProbe.found
    // the engines a tab can switch to, as they're installed
    function enginesFor(t) {
        return ["claude"].concat(codexAvailable ? ["codex"] : [])
            .concat(antigravityAvailable ? ["antigravity"] : [])
            .concat(probe.found && ollamaCommand.found ? ["ollama"] : [])
            .concat(hermesAvailable ? ["hermes"] : [])
    }
    onCodexAvailableChanged: if (hosted && codexAvailable && shown) readUsage()
    onHermesAvailableChanged: if (hosted && tabs.some(t => hermes(t))) refreshHermes()
    onAntigravityAvailableChanged: if (hosted && antigravityAvailable) {
        refreshAntigravity()
        if (shown) readUsage()
    }
    function setEngine(t, e) {
        if (!(t in engines) || enginesFor(t).indexOf(e) === -1) return
        var o = Object.assign({}, engines)
        o[t] = e
        engines = o
        current.unseen = false
        if (hosted && e === "antigravity") readUsage()
        save()
    }

    // for the bar: working, waiting on a prompt, or something new to read
    readonly property bool busy: hosted ? all.some(s => s.busy) : !!hostStatus.busy
    readonly property bool asking: hosted ? all.some(s => s.asks.length > 0) : !!hostStatus.asking
    readonly property bool unseen: hosted ? all.some(s => s.unseen) : !!hostStatus.unseen

    // the subscription's usage, 0..1 (-1 until known) and when each window
    // resets (epoch seconds, 0 unknown): refreshed while the sidebar shows,
    // and from the CLI's rate-limit events between
    property real fiveHour: -1
    property real sevenDay: -1
    property int fiveHourResets: 0
    property int sevenDayResets: 0
    // Codex's primary and secondary windows, or null until read
    property var codexUsage: null
    // Antigravity's limits: [{ label, used, resets }]
    property var antigravityUsage: []

    function readUsage() {
        if (!usageProc.running) usageProc.running = true
        if (codexAvailable && !codexUsageProc.running) codexUsageProc.running = true
        // only while a tab is on it, since agy starts up for each reading
        if (antigravityAvailable && tabs.some(t => antigravity(t)) && !antigravityUsageProc.running) antigravityUsageProc.running = true
    }
    Process {
        id: antigravityUsageProc
        command: ["python3", root.agy, "usage"]
        stdout: StdioCollector {
            onStreamFinished: {
                var rows
                try { rows = JSON.parse(text) } catch (e) { return }
                if (rows.length > 0) root.antigravityUsage = rows
            }
        }
    }
    Process {
        id: usageProc
        command: [root.py, "usage"]
        stdout: StdioCollector {
            onStreamFinished: {
                var u
                try { u = JSON.parse(text) } catch (e) { return }
                if (u.five_hour) { root.fiveHour = u.five_hour.used; root.fiveHourResets = u.five_hour.resets }
                if (u.seven_day) { root.sevenDay = u.seven_day.used; root.sevenDayResets = u.seven_day.resets }
            }
        }
    }
    Process {
        id: codexUsageProc
        command: ["codex", "app-server"]
        stdinEnabled: true
        onStarted: {
            codexUsageProc.write(JSON.stringify({ id: 1, method: "initialize", params: {
                clientInfo: { name: "singularity", title: "Singularity", version: "1" }, capabilities: null
            } }) + "\n")
            codexUsageTimeout.restart()
        }
        stdout: SplitParser {
            onRead: line => {
                var m
                try { m = JSON.parse(line) } catch (e) { return }
                if (m.id === 1 && m.result) {
                    codexUsageProc.write(JSON.stringify({ method: "initialized", params: {} }) + "\n")
                    codexUsageProc.write(JSON.stringify({ id: 2, method: "account/rateLimits/read", params: {} }) + "\n")
                } else if (m.id === 2) {
                    if (m.result && m.result.rateLimits) root.noteCodexLimit(m.result.rateLimits)
                    codexUsageProc.running = false
                } else if (m.id === 1 && m.error) {
                    codexUsageProc.running = false
                }
            }
        }
        onExited: codexUsageTimeout.stop()
    }
    Timer {
        id: codexUsageTimeout
        interval: 15000
        onTriggered: codexUsageProc.running = false
    }
    Timer {
        interval: 120000
        repeat: true
        running: root.hosted && root.shown
        triggeredOnStart: true
        onTriggered: root.readUsage()
    }

    readonly property string home: Quickshell.env("HOME")
    readonly property string chatDir: Paths.chatDir
    readonly property string py: Quickshell.shellPath("scripts/ai.py")
    readonly property string agy: Quickshell.shellPath("scripts/antigravity.py")

    // saved; models by tab, and by tab + "Codex" for Codex's
    property string codeDir: home
    property var models: ({ chat: "", code: "", chatCodex: "", codeCodex: "" })
    property var reasoning: ({ chat: "", code: "", chatCodex: "", codeCodex: "" })
    function setReasoning(k, value) {
        var choices = Object.assign({}, reasoning)
        choices[k] = value
        reasoning = choices
        save()
    }
    property string codeMode: "default"

    // the composer's choices
    readonly property var modelChoices: [
        { value: "", text: "Default" }, { value: "opus", text: "Opus" },
        { value: "sonnet", text: "Sonnet" }, { value: "haiku", text: "Haiku" }]
    readonly property var modeChoices: [
        { value: "default", text: "Ask first" }, { value: "acceptEdits", text: "Accept edits" },
        { value: "plan", text: "Plan" }, { value: "auto", text: "Auto" }]
    // Codex and Hermes have no plan mode
    readonly property var codexModeChoices: modeChoices.filter(c => c.value !== "plan")
    function modesFor(t) {
        return ollama(t) ? modeChoices.filter(c => c.value !== "plan" && c.value !== "auto")
            : codex(t) || hermes(t) ? codexModeChoices : modeChoices
    }
    // A local model has no plan mode, and Auto's safety check only runs on
    // Anthropic's servers, so there it still asks before commands.
    readonly property string ollamaMode: codeMode === "plan" ? "default" : codeMode === "auto" ? "acceptEdits" : codeMode
    readonly property string shownMode: ollama("code") ? ollamaMode : codeMode

    // Codex models by power tier, newest first within each tier; Default stays first.
    property var codexModels: []
    FileView {
        path: root.home + "/.codex/models_cache.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.codexModels = (JSON.parse(text()).models || []).filter(m => m.visibility === "list")
                    .sort((a, b) => {
                        const tiers = ["astra", "sol", "terra", "luna"]
                        const tier = m => {
                            const index = tiers.indexOf(m.slug.split("-").pop())
                            return index < 0 ? tiers.length : index
                        }
                        const difference = tier(a) - tier(b)
                        if (difference !== 0) return difference
                        if (tier(a) === tiers.length) return 0
                        return b.slug.localeCompare(a.slug, undefined, { numeric: true })
                    })
                    .map(m => ({ value: m.slug, text: m.display_name || m.slug }))
            } catch (e) {}
        }
    }
    property var ollamaModels: []
    function refreshOllama() { if (!ollamaProbe.running) ollamaProbe.running = true }
    Process {
        id: ollamaProbe
        command: ["python3", Quickshell.shellPath("scripts/ollama-models.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.ollamaModels = JSON.parse(text).map(n => ({ value: n, text: n })) }
                catch (e) { root.ollamaModels = [] }
            }
        }
    }
    // Hermes's models: [{ value, text, short }]. The local ones join them when
    // Hermes is set up for a server of the user's own.
    property var hermesModels: []
    readonly property var hermesChoices: hermesModels.concat(!hermesModels.some(m => m.value.indexOf("custom:") === 0) ? []
        : ollamaModels.map(m => ({ value: "custom:" + m.value, text: "Ollama · " + m.text, short: m.text }))
            .filter(m => !hermesModels.some(h => h.value === m.value)))
    function refreshHermes() { if (hermesAvailable && !hermesModelsProc.running) hermesModelsProc.running = true }
    Process {
        id: hermesModelsProc
        command: ["python3", Quickshell.shellPath("scripts/hermes-models.py"), root.codeHermes.command]
        stdout: StdioCollector {
            onStreamFinished: {
                var list
                try { list = JSON.parse(text) } catch (e) { return }
                if (list.length > 0) root.hermesModels = list
            }
        }
    }
    // Antigravity's models: [{ value, text, levels }]
    property var antigravityModels: []
    function refreshAntigravity() { if (antigravityAvailable && !antigravityModelsProc.running) antigravityModelsProc.running = true }
    Process {
        id: antigravityModelsProc
        command: ["python3", root.agy, "models"]
        stdout: StdioCollector {
            onStreamFinished: {
                var list
                try { list = JSON.parse(text) } catch (e) { return }
                if (list.length > 0) root.antigravityModels = list
            }
        }
    }
    // the engine's lists, on the way to a tab that uses it
    function refreshModels(e) {
        if (e === "ollama" || e === "hermes") refreshOllama()
        if (e === "hermes") refreshHermes()
        if (e === "antigravity") refreshAntigravity()
    }
    // the reasoning levels a tab can pick; "" is the default
    function reasoningFor(t) {
        if (antigravity(t)) {
            var pick = models[modelKey(t)] || sessionFor(t).modelName
            var m = antigravityModels.find(c => c.value === pick) || antigravityModels[0]
            return [""].concat(m ? m.levels : [])
        }
        return ["", "low", "medium", "high", "xhigh", "max"].concat(codex(t) ? ["ultra"] : [])
    }
    function modelKey(t) { return antigravity(t) ? t + "Antigravity" : hermes(t) ? t + "Hermes" : ollama(t) ? t + "Ollama" : codex(t) ? t + "Codex" : t }
    function modelChoicesFor(t) {
        return antigravity(t) ? [{ value: "", text: "Default" }].concat(antigravityModels)
            : hermes(t) ? [{ value: "", text: "Default" }].concat(hermesChoices)
            : ollama(t) ? ollamaModels : codex(t) ? [{ value: "", text: "Default" }].concat(codexModels) : modelChoices
    }

    property real dismissedAt: 0
    function dismiss() {
        dismissedAt = Date.now()
        shown = false
    }

    function toggle(screen) {
        if (!hosted) {
            Notifications.shown = false
            Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/ai_host.py"), Quickshell.shellPath("AiHost.qml"), "toggle", screen ? screen.name : ""])
            return
        }
        if (capturing) {
            shotDelay.stop()
            if (shotProc.running) shotProc.signal(15)
            capturing = false
            root.screen = screen
            used = true
            shown = true
            return
        }
        // the press that closed it on the way to a toggle (the bar's module)
        if (!shown && Date.now() - dismissedAt < 500) return
        if (shown && root.screen === screen) { shown = false; return }
        root.screen = screen
        used = true
        shown = true
        current.unseen = false
    }

    function openConversation(t, engine) {
        if (tabs.indexOf(t) === -1) return
        if (!hosted) {
            Notifications.shown = false
            Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/ai_host.py"), Quickshell.shellPath("AiHost.qml"), "open", t, engine])
            return
        }
        setEngine(t, engine)
        setTab(t)
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        root.screen = Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
        used = true
        shown = true
    }

    function close() {
        if (hosted) shown = false
        else if (shown) Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/ai_host.py"), Quickshell.shellPath("AiHost.qml"), "close"])
    }

    function setTab(t) {
        if (tabs.indexOf(t) === -1) return
        tab = t
        current.unseen = false
        save()
    }

    function setModel(t, m) {
        var o = Object.assign({}, models)
        o[t] = m
        models = o
        save()
    }

    function cycleMode() {
        var list = modesFor("code")
        var i = list.findIndex(c => c.value === shownMode)
        setCodeMode(list[(i + 1) % list.length].value)
    }
    // Code's mode, shared by both engines (Codex reads plan as Ask first)
    function setCodeMode(m) {
        code.mode = m
        if (codeMode !== m) { codeMode = m; save() }
    }

    // the model chip: the pick, else the model the CLI says it runs
    // ("claude-opus-5-5" reads "Opus 5.5"), else Default till it starts
    function modelText(t) {
        var pick = models[modelKey(t)] || ""
        if (hermes(t)) {
            var id = pick || sessionFor(t).modelName
            var known = hermesChoices.find(c => c.value === id)
            return known ? known.short : id.slice(id.indexOf(":") + 1) || "Default"
        }
        if (pick !== "") return label(modelChoicesFor(t), pick)
        if (ollama(t)) return sessionFor(t).modelName || (ollamaModels.length ? ollamaModels[0].text : "No local models")
        if (antigravity(t)) return label(antigravityModels, sessionFor(t).modelName) || "Default"
        if (codex(t)) {
            var running = sessionFor(t).modelName
            return running !== "" ? label(codexModels, running) : "Default"
        }
        var m = sessionFor(t).modelName.match(/claude-([a-z]+)-(\d+)(?:-(\d{1,2}))?(?!\d)/)
        return m ? m[1][0].toUpperCase() + m[1].slice(1) + " " + m[2] + (m[3] ? "." + m[3] : "") : "Default"
    }

    function label(list, v) {
        var c = list.find(x => x.value === v)
        return c ? c.text : v
    }

    property var commandHistory: []

    function send(text) {
        if (!(current.busy ? current.enqueue(text) : current.send(text))) return false
        var command = text.trim()
        if (command[0] === "!" && command.slice(1).trim()) {
            command = command.slice(1).trim()
            commandHistory = [command].concat(commandHistory.filter(c => c !== command)).slice(0, 100)
            save()
        }
        return true
    }

    // --- attachments ---------------------------------------------------

    // area | window | screen | clipboard | selection, for this tab
    function capture(kind) {
        if (shotProc.running) return
        shotProc.target = current
        var shot = ["area", "window", "screen"].indexOf(kind) !== -1
        shotProc.command = shot
            ? [py, "shot", kind, screen ? screen.name : ""]
            : [py, "paste", kind]
        capturing = shot
        // a beat for the sidebar to leave the screen first
        if (shot) shotDelay.restart()
        else shotProc.running = true
    }

    Timer {
        id: shotDelay
        interval: 180
        onTriggered: shotProc.running = true
    }

    Process {
        id: shotProc
        property var target: null
        stdout: StdioCollector {
            onStreamFinished: {
                var a = null
                try { a = JSON.parse(text) } catch (e) {}
                if (a && shotProc.target) shotProc.target.attach(a)
            }
        }
        onExited: root.capturing = false
    }

    // files dropped on the sidebar, one at a time onto this tab
    property var dropQueue: []
    function attachFiles(urls) {
        var paths = urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\//, "")))
            .filter(p => p.indexOf("/") === 0)
        dropQueue = dropQueue.concat(paths.map(p => ({ target: current, path: p })))
        nextFile()
    }
    function nextFile() {
        if (!fileProc.collected || !fileProc.exited || dropQueue.length === 0) return
        var f = dropQueue[0]
        dropQueue = dropQueue.slice(1)
        fileProc.target = f.target
        fileProc.collected = false
        fileProc.exited = false
        fileProc.command = [py, "file", f.path]
        fileProc.running = true
    }
    Process {
        id: fileProc
        property var target: null
        // the next file waits for both, which end in either order
        property bool collected: true
        property bool exited: true
        stdout: StdioCollector {
            onStreamFinished: {
                var a = null
                try { a = JSON.parse(text) } catch (e) {}
                if (a && fileProc.target) fileProc.target.attach(a)
                fileProc.collected = true
                root.nextFile()
            }
        }
        onExited: {
            exited = true
            root.nextFile()
        }
    }

    // --- past sessions and projects ------------------------------------

    // this tab's earlier conversations: [{ id, title, last, turns, mtime }]
    property var past: []
    property bool pastLoading: false

    function listPast() {
        pastLoading = true
        if (ownPast(tab)) { past = []; current.listPast(); return }
        pastProc.command = [py, "sessions", current.cwd].concat(current.local ? ["local"] : [])
        pastProc.running = true
    }
    function tookPast(rows) {
        past = rows
        pastLoading = false
    }

    function resume(id) {
        if (ownPast(tab)) current.resume(id)
        else resumeIn(current, id)
    }

    // one at a time: a restart restores every tab at once
    property var resumeQueue: []
    function resumeIn(s, id) {
        s.reset()
        s.sessionId = id
        s.busy = true
        s.activity = "Loading conversation"
        resumeQueue = resumeQueue.concat([{ target: s, id: id, generation: s.generation }])
        nextResume()
    }
    function nextResume() {
        if (historyProc.running || historyProc.job !== null) return
        while (resumeQueue.length > 0) {
            var r = resumeQueue[0]
            resumeQueue = resumeQueue.slice(1)
            if (r.target.generation !== r.generation) continue
            historyProc.job = r
            historyProc.collected = false
            historyProc.exited = false
            historyProc.command = [py, "history", r.target.cwd, r.id].concat(r.target.local ? ["local"] : [])
            historyProc.running = true
            return
        }
    }
    function finishResume() {
        if (!historyProc.collected || !historyProc.exited) return
        historyProc.job = null
        nextResume()
    }

    // folders added by hand, kept until the state file is cleared
    property var pinnedDirs: []
    // folders taken off the list, until opened again
    property var hiddenDirs: []
    // the folders Claude Code has worked in: [{ path, name, used }]
    property var recentProjects: []
    // pinned folders first, then the recent ones
    readonly property var projects: {
        var seen = {}, rows = []
        pinnedDirs.forEach(p => {
            seen[p] = true
            rows.push({ path: p, name: p.split("/").pop() || p, used: 0, pinned: true })
        })
        recentProjects.forEach(r => { if (!seen[r.path] && hiddenDirs.indexOf(r.path) === -1) rows.push(r) })
        return rows
    }

    // "~", "~/x" and "~x" (a missed slash) are under home; a bare "x" is too
    function expandDir(dir, keepSlash) {
        var slash = keepSlash && /\/$/.test(dir.trim())
        dir = dir.trim().replace(/\/+$/, "")
        if (dir === "") return slash ? "/" : ""
        return expandBare(dir) + (slash ? "/" : "")
    }
    function expandBare(dir) {
        if (dir.charAt(0) === "~") dir = dir.slice(1).replace(/^\/+/, "")
        else if (dir.charAt(0) === "/") return dir
        return dir === "" ? home : home + "/" + dir
    }

    // Folder entry: the folders the typed text completes to, and the problem
    // with it as a whole ("" when it is a folder). dirQuery is the text asked
    // about, so a late answer for older text is dropped.
    property var dirMatches: []
    property string dirProblem: ""
    property string dirQuery: ""
    // set while Enter waits on the check
    property bool dirOpening: false

    function completeDir(text) {
        dirQuery = text
        dirOpening = false
        if (text.trim() === "") { dirMatches = []; dirProblem = ""; dirProc.running = false; return }
        dirProc.running = false
        dirProc.command = [py, "dirs", expandDir(text, true)]
        dirProc.running = true
    }

    // Enter: use the folder if it exists, else say what is wrong
    signal dirOpened()
    function openDir(text) {
        if (text.trim() === "") return
        dirOpening = true
        dirQuery = text
        dirProc.running = false
        dirProc.command = [py, "dirs", expandDir(text)]
        dirProc.running = true
    }

    Process {
        id: dirProc
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { return }
                var asked = root.expandDir(root.dirQuery, !root.dirOpening)
                if (r.query !== asked) return
                root.dirMatches = r.matches
                root.dirProblem = r.problem
                if (root.dirOpening) {
                    root.dirOpening = false
                    if (r.problem === "") {
                        root.pinDir(root.dirQuery)
                        root.setCodeDir(root.dirQuery)
                        root.dirOpened()
                    }
                }
            }
        }
    }

    function pinDir(dir) {
        dir = expandDir(dir)
        if (dir === "" || pinnedDirs.indexOf(dir) !== -1) return
        hiddenDirs = hiddenDirs.filter(p => p !== dir)
        pinnedDirs = pinnedDirs.concat([dir])
        save()
    }

    // off the list only: the folder and its conversations stay
    function removeDir(dir) {
        pinnedDirs = pinnedDirs.filter(p => p !== dir)
        if (hiddenDirs.indexOf(dir) === -1) hiddenDirs = hiddenDirs.concat([dir])
        save()
    }

    function listProjects() { projectsProc.running = true }

    function setCodeDir(dir) {
        dir = expandDir(dir)
        if (dir === "" || dir === codeDir) return
        code.reset()
        codeCodex.reset()
        codeOllama.reset()
        codeHermes.reset()
        codeAntigravity.reset()
        codeDir = dir
        save()
    }

    Process {
        id: pastProc
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.past = JSON.parse(text) || [] } catch (e) { root.past = [] }
                root.pastLoading = false
            }
        }
    }

    Process {
        id: historyProc
        property var job: null
        property bool collected: false
        property bool exited: false
        stdout: StdioCollector {
            onStreamFinished: {
                var r = historyProc.job
                var rows = []
                try { rows = JSON.parse(text) || [] } catch (e) {}
                if (r && r.target.generation === r.generation) r.target.resume(r.id, rows)
                historyProc.collected = true
                root.finishResume()
            }
        }
        onExited: {
            exited = true
            root.finishResume()
        }
    }

    Process {
        id: projectsProc
        command: [root.py, "projects"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.recentProjects = JSON.parse(text) || [] } catch (e) { root.recentProjects = [] }
            }
        }
    }

    // --- artifacts -----------------------------------------------------

    // A reply's artifact (Markdown.split) as a page in a viewer window of its
    // own, or the browser; artifact.py builds the page from its source on
    // stdin. Opens queue one at a time.
    readonly property string artifactPrompt: " To show something visual or interactive (a web page, "
        + "app, game, chart, diagram or long document), write it as an artifact: a fence of four "
        + "backticks whose info string is `artifact <type> <title>`, type one of html, react, svg, "
        + "mermaid or markdown, e.g. ````artifact html Pomodoro timer. The user sees a card and opens "
        + "it in a window of its own, so keep it self-contained. html is a whole page; scripts from "
        + "cdnjs or jsdelivr load. react is one component, the default export, which can import "
        + "react, recharts and lucide-react, with Tailwind classes available. Use artifacts for "
        + "substantial standalone content, not for snippets or code meant for a file. For mockups, "
        + "always use self-contained interactive HTML artifacts with working local controls. To change "
        + "one, write it again in full."
    // the live tokens a command away, for mockups
    readonly property string mockupPrompt: " For a mockup of the shell, first run `qs ipc call theme css` "
        + "and paste its :root block unchanged; use only those variables and its font."
    property var artifactQueue: []
    function openArtifact(part, browser) {
        artifactQueue = artifactQueue.concat([{ part: part, browser: browser }])
        nextArtifact()
    }
    function nextArtifact() {
        if (artifactProc.running || artifactQueue.length === 0) return
        var job = artifactQueue[0]
        artifactQueue = artifactQueue.slice(1)
        artifactProc.source = job.part.code
        artifactProc.command = ["python3", Quickshell.shellPath("scripts/artifact.py"),
            Quickshell.shellPath("scripts/ArtifactViewer.qml"), job.part.type, job.part.title,
            String(Theme.base), String(Theme.text), String(Theme.accent)].concat(job.browser ? ["browser"] : [])
        artifactProc.stdinEnabled = true
        artifactProc.running = true
    }
    Process {
        id: artifactProc
        property string source: ""
        // written whole, then stdin closed so the script sees the end
        onStarted: {
            write(source)
            source = ""
            stdinEnabled = false
        }
        onRunningChanged: if (!running) root.nextArtifact()
    }

    // --- the conversations ---------------------------------------

    function noteLimit(info) {
        var w = info.unifiedWindows || {}
        if (w.five_hour) fiveHour = w.five_hour.utilization
        if (w.seven_day) sevenDay = w.seven_day.utilization
        readUsage()
    }

    ClaudeSession {
        id: chatSession
        cwd: root.chatDir
        modelPick: root.models.chat || ""
        reasoningPick: root.reasoning.chat || ""
        appendPrompt: "You are the chat in the sidebar of the user's Linux desktop (Arch, Hyprland, "
            + "a Quickshell shell called Singularity). Permission prompts appear as cards. Your "
            + "replies are rendered as markdown in a narrow panel, so keep tables small. "
            + "Screenshots, the clipboard or the selected text may come attached to a message." + root.artifactPrompt
        onRateLimit: info => root.noteLimit(info)
    }

    ClaudeSession {
        id: codeSession
        cwd: root.codeDir
        mode: root.codeMode
        modelPick: root.models.code || ""
        reasoningPick: root.reasoning.code || ""
        appendPrompt: "You are running in the Code tab of the Claude sidebar on the user's desktop, "
            + "a narrow panel that renders markdown. Permission prompts appear there as cards." + root.artifactPrompt
        onRateLimit: info => root.noteLimit(info)
        onModeChanged: if (mode !== root.codeMode) { root.codeMode = mode; root.save() }
    }

    CodexSession {
        id: chatCodexSession
        cwd: root.chatDir
        modelPick: root.models.chatCodex || ""
        reasoningPick: root.reasoning.chatCodex || ""
        instructions: "You are the chat in the sidebar of the user's Linux desktop (Arch, Hyprland, "
            + "a Quickshell shell called Singularity), run through Codex. Approval requests appear "
            + "as cards. Your replies are rendered as markdown in a narrow panel, so keep "
            + "tables small. Screenshots, the clipboard or the selected text may come attached." + root.artifactPrompt
        onRateLimit: info => root.noteCodexLimit(info)
        onListed: rows => root.tookPast(rows)
    }

    CodexSession {
        id: codeCodexSession
        cwd: root.codeDir
        mode: root.codeMode
        modelPick: root.models.codeCodex || ""
        reasoningPick: root.reasoning.codeCodex || ""
        instructions: "You are running in the Code tab of a sidebar on the user's desktop, a narrow "
            + "panel that renders markdown. Approval requests appear there as cards." + root.artifactPrompt
        onRateLimit: info => root.noteCodexLimit(info)
        onListed: rows => root.tookPast(rows)
    }

    ClaudeSession {
        id: chatOllamaSession
        cwd: root.chatDir
        local: true
        modelPick: root.models.chatOllama || (root.ollamaModels.length ? root.ollamaModels[0].value : "")
        appendPrompt: "You are the chat in the user's desktop sidebar. Replies are markdown in a narrow panel." + root.artifactPrompt + root.mockupPrompt
    }
    ClaudeSession {
        id: codeOllamaSession
        cwd: root.codeDir
        local: true
        mode: root.ollamaMode
        modelPick: root.models.codeOllama || (root.ollamaModels.length ? root.ollamaModels[0].value : "")
        appendPrompt: "You are the coding agent in the user's desktop sidebar. Replies are markdown in a narrow panel." + root.artifactPrompt + root.mockupPrompt
    }

    HermesSession {
        id: chatHermesSession
        cwd: root.chatDir
        modelPick: root.models.chatHermes || ""
        instructions: "You are the chat in the user's desktop sidebar. Replies are markdown in a narrow panel. "
            + "Approval requests appear there as cards." + root.artifactPrompt + root.mockupPrompt
        onListed: rows => root.tookPast(rows)
    }
    HermesSession {
        id: codeHermesSession
        cwd: root.codeDir
        mode: root.codeMode
        modelPick: root.models.codeHermes || ""
        instructions: "You are running in the Code tab of a sidebar on the user's desktop, a narrow "
            + "panel that renders markdown. Approval requests appear there as cards." + root.artifactPrompt + root.mockupPrompt
        onListed: rows => root.tookPast(rows)
    }

    // Antigravity reads AGENTS.md itself, and not CLAUDE.md
    readonly property string antigravityPrompt: " sudo works in a command: it asks the user for the password in a "
        + "window, so give such a command time to finish. In Auto mode commands run in a sandbox where sudo "
        + "can't work; ask the user to switch the mode to Accept edits for it."
    AntigravitySession {
        id: chatAntigravitySession
        cwd: root.chatDir
        modelPick: root.models.chatAntigravity || ""
        reasoningPick: root.reasoning.chatAntigravity || ""
        instructions: "You are the chat in the sidebar of the user's Linux desktop (Arch, Hyprland, "
            + "a Quickshell shell called Singularity). Permission requests appear as cards. Your "
            + "replies are rendered as markdown in a narrow panel, so keep tables small. "
            + "Screenshots, the clipboard or the selected text may come attached to a message."
            + root.antigravityPrompt + root.artifactPrompt + root.mockupPrompt
        onListed: rows => root.tookPast(rows)
        onTurnEnded: root.readUsage()
    }
    AntigravitySession {
        id: codeAntigravitySession
        cwd: root.codeDir
        mode: root.codeMode
        modelPick: root.models.codeAntigravity || ""
        reasoningPick: root.reasoning.codeAntigravity || ""
        instructions: "You are running in the Code tab of a sidebar on the user's desktop, a narrow "
            + "panel that renders markdown. Permission requests appear there as cards. If the project has "
            + "a CLAUDE.md, read it before your first change and follow it as you would AGENTS.md."
            + root.antigravityPrompt + root.artifactPrompt + root.mockupPrompt
        onListed: rows => root.tookPast(rows)
        onTurnEnded: root.readUsage()
    }

    // Codex's own limit, as it reports it after each reply
    function noteCodexLimit(r) {
        function window(w) {
            return w && w.usedPercent !== undefined && w.usedPercent !== null
                ? { used: w.usedPercent / 100, resets: w.resetsAt || 0 } : null
        }
        var primary = window(r.primary), secondary = window(r.secondary)
        if (primary || secondary) codexUsage = { primary: primary, secondary: secondary }
    }

    readonly property alias chatOllama: chatOllamaSession
    readonly property alias codeOllama: codeOllamaSession
    readonly property alias chatHermes: chatHermesSession
    readonly property alias codeHermes: codeHermesSession
    readonly property alias chatAntigravity: chatAntigravitySession
    readonly property alias codeAntigravity: codeAntigravitySession
    readonly property alias chatCodex: chatCodexSession
    readonly property alias codeCodex: codeCodexSession
    readonly property alias chat: chatSession
    readonly property alias code: codeSession

    CommandProbe { id: probe; name: "claude" }
    CommandProbe { id: codexProbe; name: "codex" }
    CommandProbe { id: ollamaCommand; name: "ollama" }
    CommandProbe { id: antigravityProbe; name: "agy" }
    // installed per user, off the shell's PATH
    CommandProbe { id: hermesProbe; name: root.codeHermes.command }

    // each tab's conversation is picked up again after a reload or restart
    function restore(ids) {
        if (ids.chat) resumeIn(chat, ids.chat)
        if (ids.code) resumeIn(code, ids.code)
        if (ids.chatOllama) resumeIn(chatOllama, ids.chatOllama)
        if (ids.codeOllama) resumeIn(codeOllama, ids.codeOllama)
        // Codex's come back through its own app-server, started for it
        if (ids.chatCodex) chatCodex.resume(ids.chatCodex)
        if (ids.codeCodex) codeCodex.resume(ids.codeCodex)
        if (ids.chatHermes) chatHermes.resume(ids.chatHermes)
        if (ids.codeHermes) codeHermes.resume(ids.codeHermes)
        if (ids.chatAntigravity) chatAntigravity.resume(ids.chatAntigravity)
        if (ids.codeAntigravity) codeAntigravity.resume(ids.codeAntigravity)
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", chatDir])
        if (hosted) refreshOllama()
        if (!hosted) Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/ai_host.py"), Quickshell.shellPath("AiHost.qml")])
    }
    FileView {
        path: root.hosted ? "" : Quickshell.env("XDG_RUNTIME_DIR") + "/singularity-ai-status.json"
        watchChanges: !root.hosted
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (root.hosted) return
            try { root.hostStatus = JSON.parse(text()) } catch (e) { return }
            root.screen = Quickshell.screens.find(s => s.name === root.hostStatus.screen) || null
            root.shown = !!root.hostStatus.shown
        }
    }

    // --- notifications while the sidebar is away --------------------------

    // A reply done or a prompt waiting, as a notification with Open, which
    // brings the sidebar out on that tab on the focused screen. One a tab;
    // a newer one takes over its Open.
    readonly property var tabNames: ({ chat: "Chat", code: "Code" })
    function notify(t, engine, title, body) {
        if (shown) {
            // you're looking at it: no popup, no sound
            return
        }
        var p = t === "code" ? codeNote : chatNote
        // the prose only (no code or tables), markdown marks and line
        // breaks out, a couple of lines kept
        body = String(body || "").replace(/```[\s\S]*?(```|$)/g, "")
            .split("\n").filter(l => !/^\s*\|/.test(l)).join(" ")
            .replace(/[*_`#>]/g, "").replace(/\s+/g, " ").trim()
        if (body.length > 160) body = body.slice(0, 157) + "…"
        p.running = false
        p.engine = engine
        const service = ({ ollama: "Ollama", codex: "Codex", hermes: "Hermes", antigravity: "Antigravity" })[engine] || "Claude"
        const icon = Quickshell.shellPath("sidebar/icons/" + engine + ".svg")
        p.command = ["notify-send", "-a", service, "-i", icon, "-A", "default=Open",
                     "-h", "string:desktop-entry:singularity-sidebar-" + t + "-" + engine,
                     service + " · " + tabNames[t] + ": " + title, body]
        p.running = true
    }
    function openFromNote(t, engine, text) {
        if (text.trim() !== "default") return
        openConversation(t, engine)
    }
    Process {
        id: chatNote
        property string engine: "claude"
        stdout: StdioCollector { onStreamFinished: root.openFromNote("chat", chatNote.engine, text) }
    }
    Process {
        id: codeNote
        property string engine: "claude"
        stdout: StdioCollector { onStreamFinished: root.openFromNote("code", codeNote.engine, text) }
    }
    Connections {
        target: root.chat
        function onTurnEnded() { root.notify("chat", "claude", "replied", root.chat.lastReply()) }
        function onAsked(title) { root.notify("chat", "claude", "waiting for you", title) }
    }
    Connections {
        target: root.code
        function onTurnEnded() { root.notify("code", "claude", "done", root.code.lastReply()) }
        function onAsked(title) { root.notify("code", "claude", "waiting for you", title) }
    }

    Connections {
        target: root.chatCodex
        function onTurnEnded() { root.notify("chat", "codex", "replied", root.chatCodex.lastReply()) }
        function onAsked(title) { root.notify("chat", "codex", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections {
        target: root.codeCodex
        function onTurnEnded() { root.notify("code", "codex", "done", root.codeCodex.lastReply()) }
        function onAsked(title) { root.notify("code", "codex", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }

    Connections {
        target: root.chatOllama
        function onTurnEnded() { root.notify("chat", "ollama", "replied", root.chatOllama.lastReply()) }
        function onAsked(title) { root.notify("chat", "ollama", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections {
        target: root.codeOllama
        function onTurnEnded() { root.notify("code", "ollama", "done", root.codeOllama.lastReply()) }
        function onAsked(title) { root.notify("code", "ollama", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections {
        target: root.chatHermes
        function onTurnEnded() { root.notify("chat", "hermes", "replied", root.chatHermes.lastReply()) }
        function onAsked(title) { root.notify("chat", "hermes", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections {
        target: root.codeHermes
        function onTurnEnded() { root.notify("code", "hermes", "done", root.codeHermes.lastReply()) }
        function onAsked(title) { root.notify("code", "hermes", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections {
        target: root.chatAntigravity
        function onTurnEnded() { root.notify("chat", "antigravity", "replied", root.chatAntigravity.lastReply()) }
        function onAsked(title) { root.notify("chat", "antigravity", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections {
        target: root.codeAntigravity
        function onTurnEnded() { root.notify("code", "antigravity", "done", root.codeAntigravity.lastReply()) }
        function onAsked(title) { root.notify("code", "antigravity", "waiting for you", title) }
        function onSessionIdChanged() { root.save() }
    }
    Connections { target: root.chat; function onSessionIdChanged() { root.save() } }
    Connections { target: root.code; function onSessionIdChanged() { root.save() } }

    // --- ai.json -------------------------------------------------------

    function save() { if (hosted) saveTimer.restart() }

    function writeState() {
        view.setText(JSON.stringify({
            tab: root.tab, codeDir: root.codeDir, pinnedDirs: root.pinnedDirs, hiddenDirs: root.hiddenDirs, models: root.models, reasoning: root.reasoning, codeMode: root.codeMode,
            engines: root.engines, commandHistory: root.commandHistory, shown: root.shown, screen: root.screen ? root.screen.name : "",
            sessions: { chat: root.chat.sessionId, code: root.code.sessionId,
                        chatCodex: root.chatCodex.sessionId, codeCodex: root.codeCodex.sessionId,
                        chatOllama: root.chatOllama.sessionId, codeOllama: root.codeOllama.sessionId,
                        chatHermes: root.chatHermes.sessionId, codeHermes: root.codeHermes.sessionId,
                        chatAntigravity: root.chatAntigravity.sessionId, codeAntigravity: root.codeAntigravity.sessionId }
        }, null, 2) + "\n")
    }

    function reloadSidebar() {
        if (!hosted || busy || asking) return
        saveTimer.stop()
        view.waitForJob()
        stateWriteFailed = false
        writeState()
        view.waitForJob()
        if (!stateWriteFailed) Quickshell.reload(true)
    }

    property bool stateWriteFailed: false

    Timer {
        id: saveTimer
        interval: 300
        onTriggered: root.writeState()
    }

    FileView {
        id: view
        path: Settings.stateDir + "/ai.json"
        preload: true
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => {
            root.stateWriteFailed = true
            console.warn("Could not save sidebar state:", error)
        }

        onLoaded: {
            if (!root.hosted) return
            var d
            try { d = JSON.parse(text()) } catch (e) { return }
            if (root.tabs.indexOf(d.tab) !== -1) root.tab = d.tab
            if (typeof d.codeDir === "string" && d.codeDir !== "") root.codeDir = d.codeDir
            if (Array.isArray(d.pinnedDirs))
                root.pinnedDirs = d.pinnedDirs.filter(p => typeof p === "string" && p !== "")
            if (Array.isArray(d.hiddenDirs))
                root.hiddenDirs = d.hiddenDirs.filter(p => typeof p === "string" && p !== "")
            if (Array.isArray(d.commandHistory))
                root.commandHistory = d.commandHistory.filter(c => typeof c === "string" && c.trim() !== "").slice(0, 100)
            if (d.models && typeof d.models === "object")
                root.models = Object.assign({ chat: "", code: "", chatCodex: "", codeCodex: "" }, d.models)
            if (d.reasoning && typeof d.reasoning === "object")
                root.reasoning = Object.assign({ chat: "", code: "", chatCodex: "", codeCodex: "" }, d.reasoning)
            if (d.engines && typeof d.engines === "object")
                root.engines = Object.assign({ chat: "claude", code: "claude" }, d.engines)
            if (root.modeChoices.some(c => c.value === d.codeMode)) root.codeMode = d.codeMode
            if (d.sessions && typeof d.sessions === "object") root.restore(d.sessions)
            if (d.shown === true) {
                root.screen = Quickshell.screens.find(s => s.name === d.screen) || Quickshell.screens[0] || null
                root.used = true
                root.shown = true
            }
        }
    }
}
