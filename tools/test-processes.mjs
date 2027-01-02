import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import vm from 'node:vm'
import { spawnSync } from 'node:child_process'
import { source, functions, handler } from './qml-harness.mjs'

test('Sidebar yields the keyboard to activated windows and scratchpad without closing', () => {
    const text = fs.readFileSync(new URL('../dotfiles/quickshell/.config/quickshell/sidebar/AiSidebar.qml', import.meta.url), 'utf8')
    for (const open of [true, false]) {
        for (const holdsKeys of [true, false]) {
            for (const [name, data, yieldsKeys] of [
                ['activewindowv2', 'abc123', true],
                ['activewindowv2', '', false],
                ['activespecial', 'special:scratchpad,DP-2', true],
                ['activespecial', ',DP-2', false],
                ['openwindow', 'abc123,1,app,title', true],
                ['openwindow', 'abc123,2,app,title', false],
                ['openwindow', 'invalid,1,app,title', false],
                ['custom', 'singularity-click', false],
            ]) {
                let released = 0, clicks = 0
                const root = { open, holdsKeys, giveKeysBack(address) {
                    released++
                    this.holdsKeys = false
                    assert.equal(address, name === 'openwindow' ? 'abc123' : undefined)
                } }
                const s = functions(text, { root, Hyprland: { focusedWorkspace: { id: 1, name: "1" } },
                    afterClick: { restart() { clicks++ } } })
                s.handleHyprEvent({ name, data })
                assert.equal(released, Number(open && holdsKeys && yieldsKeys), `${name}: ${data}`)
                assert.equal(clicks, Number(name === 'custom'))
                assert.equal(root.open, open)
            }
        }
    }
})

test('Sidebar releases its layer before focusing a new window and cancels stale handoffs', () => {
    const text = fs.readFileSync(new URL('../dotfiles/quickshell/.config/quickshell/sidebar/AiSidebar.qml', import.meta.url), 'utf8')
    let pending = false, command = '', fields = 0
    const giveTimer = { address: '', restart() { pending = true }, stop() { pending = false } }
    const s = functions(text, { holdsKeys: true, takingKeys: true, giveTimer,
        takeTimer: { restart() {} }, view: 'talk', composer: { focusInput() { fields++ } },
        Hyprland: { dispatch(value) { command = value } } })
    s.giveKeysBack('abc123')
    assert.equal(s.holdsKeys, false)
    assert.equal(s.takingKeys, false)
    assert.equal(pending, true)
    assert.equal(command, '')
    s.address = giveTimer.address
    handler(text.split('id: giveTimer')[1], 'onTriggered', s)()
    assert.match(command, /hl\.get_window\("address:0xabc123"\)/)
    s.takeKeys()
    assert.equal(pending, false)
    assert.equal(s.holdsKeys, true)
    assert.equal(fields, 1)
})

test('Sidebar reload waits for saved state and excludes active sessions and failed writes', () => {
    for (const blocked of ['busy', 'asking', 'unhosted', 'write failure', '']) {
        const events = []
        let saved
        const s = functions(source('ai/Ai.qml'), {
            hosted: blocked !== 'unhosted', busy: blocked === 'busy', asking: blocked === 'asking',
            stateWriteFailed: false,
            tab: 'code', codeDir: '/project', models: { codeCodex: 'gpt-6-astra' }, reasoning: {},
            codeMode: 'auto', engines: { code: 'codex' }, shown: true, screen: { name: 'DP-1' },
            sessions: { chat: { sessionId: 'chat' }, codeCodex: { sessionId: 'codeCodex' } },
            saveTimer: { stop() { events.push('stop timer') } },
            view: {
                waitForJob() { events.push('wait') },
                setText(text) {
                    events.push('write')
                    saved = JSON.parse(text)
                    if (blocked === 'write failure') s.stateWriteFailed = true
                }
            },
            Quickshell: { reload(hard) { assert.equal(hard, true); events.push('reload') } }
        })
        s.root = s
        s.reloadSidebar()
        if (['busy', 'asking', 'unhosted'].includes(blocked)) {
            assert.deepEqual(events, [])
        } else {
            assert.deepEqual(events, ['stop timer', 'wait', 'write', 'wait',
                ...(blocked === 'write failure' ? [] : ['reload'])])
            assert.equal(saved.tab, 'code')
            assert.equal(saved.shown, true)
            assert.equal(saved.screen, 'DP-1')
            assert.equal(saved.models.codeCodex, 'gpt-6-astra')
            assert.deepEqual(saved.sessions, { chat: 'chat', codeCodex: 'codeCodex' })
        }
    }
})

test('Each tab and engine keeps a session, model and saved id under its own key', () => {
    const text = source('ai/Ai.qml')
    const table = name => vm.runInNewContext('(' + text.split(`readonly property var ${name}: (`)[1].split(/\)\n/)[0] + ')',
        new Proxy({}, { has: () => true, get: (_, id) => typeof id === 'string' ? { id, resumed: [], resume(v) { this.resumed.push(v) } } : undefined }))
    const engineNames = table('engineNames'), sessions = table('sessions'), tabs = ['chat', 'code'], loaded = []
    const s = functions(text, { engineNames, sessions, tabs, engines: {}, ownPastEngines: ['codex', 'hermes', 'antigravity'] })
    const seen = new Set()
    for (const t of tabs) for (const e of Object.keys(engineNames)) {
        s.engines = { [t]: e }
        const found = s.sessionFor(t)
        assert.ok(found.id.toLowerCase().startsWith(t + (e === 'claude' ? '' : e)), `${t} ${e}: ${found.id}`)
        seen.add(found.id)
    }
    assert.equal(seen.size, 10)
    s.resumeIn = (target, id) => loaded.push([target.id, id])
    s.restore({ chat: 'a', codeOllama: 'b', chatCodex: 'c', codeAntigravity: 'd' })
    assert.deepEqual(loaded, [['chatSession', 'a'], ['codeOllamaSession', 'b']])
    assert.deepEqual([sessions.chatCodex.resumed, sessions.codeAntigravity.resumed, sessions.codeHermes.resumed], [['c'], ['d'], []])
})

test('A removed Code folder stays off the list until it is opened again', () => {
    const list = source('ai/Ai.qml').split('readonly property var projects: {')[1].split('\n    }')[0]
    const s = functions(source('ai/Ai.qml'), { home: '/home/u', hosted: false,
        pinnedDirs: ['/home/u/pinned'], hiddenDirs: [], recentProjects: [{ path: '/home/u/recent' }, { path: '/home/u/pinned' }] })
    const paths = () => Array.from(vm.runInContext(`(() => {${list}})()`, s), r => r.path)
    s.removeDir('/home/u/pinned')
    assert.deepEqual(paths(), ['/home/u/recent'])
    s.removeDir('/home/u/recent')
    assert.deepEqual(paths(), [])
    s.pinDir('~/recent')
    assert.deepEqual(paths(), ['/home/u/recent'])
    assert.deepEqual(Array.from(s.hiddenDirs), ['/home/u/pinned'])
})

function writer() {
    const files = new Map(), results = [], sent = []
    const reader = { path: '', reload() {}, waitForJob() {}, text() { return files.get(this.path) || '' } }
    const proc = { running: false, write: value => sent.push(value) }
    const s = functions(source('AtomicFileWrite.qml'), { queue: [], current: null, advancing: false,
        pendingText: '', reader, proc, script: 'script', console: { warn() {} } })
    s.root = s
    // The real signal handlers read implicit properties from their owning object.
    s.writeStdin = proc.write
    const startedSource = source('AtomicFileWrite.qml').split('    Process {')[1]
        .replace('            write(root.pendingText)', '            writeStdin(root.pendingText)')
    const started = handler(startedSource, 'onStarted', s)
    const collected = handler(startedSource, 'onStreamFinished', s)
    function job(name, transform, done) {
        return { path: name, transform, done: done || ((status, detail) => results.push([name, status, detail])) }
    }
    function output(status = 'ok', detail = '') {
        s.text = `${status}\n${detail}`
        collected()
    }
    function exit() { proc.running = false; s.next() }
    return { s, files, results, sent, proc, started, job, output, exit }
}

test('Queued config writes reread the latest file and wait for exit and output in either order', () => {
    for (const first of ['exit', 'output']) {
        const w = writer()
        w.files.set('config', 'old')
        w.s.write(w.job('config', text => text + ' first'))
        w.s.write(w.job('config', text => text + ' second'))
        w.started()
        assert.deepEqual(w.sent, ['old first'])
        w.files.set('config', 'hand edited')
        if (first === 'exit') {
            w.exit()
            assert.equal(w.s.current.path, 'config')
            assert.equal(w.s.pendingText, '')
            w.output()
        } else {
            w.output()
            assert.equal(w.s.current, null)
            assert.equal(w.s.queue.length, 1)
            w.exit()
        }
        assert.equal(w.s.pendingText, 'hand edited second')
        w.started()
        w.output('syntax', 'bad config')
        w.exit()
        assert.equal(w.s.current, null)
        assert.equal(w.s.queue.length, 0)
        assert.deepEqual(w.results.map(row => row[1]), ['ok', 'syntax'])
    }
})

test('Refused and unchanged writes, thrown transforms and dead callbacks cannot stall or overlap writes', () => {
    const w = writer()
    w.s.write(w.job('blocker', () => 'blocker'))
    w.s.write(w.job('refused', () => null, () => {
        w.s.write(w.job('nested', () => 'nested'))
    }))
    w.s.write(w.job('next', () => 'next'))
    w.s.write(w.job('last', () => 'last'))
    w.output(); w.exit()
    assert.equal(w.s.current.path, 'next')
    assert.equal(w.s.pendingText, 'next')
    assert.deepEqual(Array.from(w.s.queue, job => job.path), ['last', 'nested'])
    for (let i = 0; i < 3; i++) { w.output(); w.exit() }
    w.s.write(w.job('throw', () => { throw Error('transform') }))
    w.s.write(w.job('unchanged', text => text, () => { throw Error('closed page') }))
    w.s.write(w.job('after', () => 'still runs'))
    assert.equal(w.s.current.path, 'after')
    assert.ok(w.results.some(row => row[0] === 'throw' && row[1] === 'refused'))
})

test('Atomic writer script preserves symlinks, permissions and backups, and refuses invalid shell syntax', () => {
    const text = source('AtomicFileWrite.qml').match(/readonly property string script: (`[^]*?`)\n/)[1]
    const script = vm.runInNewContext(text)
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'singularity-write-'))
    try {
        const target = path.join(dir, 'target'), link = path.join(dir, 'link'), backup = path.join(dir, 'backup')
        fs.writeFileSync(target, 'old\n', { mode: 0o600 })
        fs.symlinkSync(target, link)
        const write = (input, check = '', after = '') => spawnSync('sh', ['-c', script, 'sh', link, check, backup, after], { input, encoding: 'utf8' })
        assert.equal(write('new\n', 'bash', 'printf after').stdout, 'ok\nafter')
        assert.equal(fs.readFileSync(backup, 'utf8'), 'old\n')
        assert.equal(fs.readFileSync(target, 'utf8'), 'new\n')
        assert.equal(fs.statSync(target).mode & 0o777, 0o600)
        assert.equal(fs.readlinkSync(link), target)
        assert.ok(write('if then\n', 'bash').stdout.startsWith('syntax\n'))
        assert.equal(fs.readFileSync(target, 'utf8'), 'new\n')
        assert.equal(fs.existsSync(target + '.new'), false)
    } finally { fs.rmSync(dir, { recursive: true, force: true }) }
})

function session(engine) {
    const data = [], writes = [], signals = [], events = [], later = []
    const rows = { get count() { return data.length }, append: row => data.push(row),
        clear: () => { data.length = 0 }, get: i => {
            assert.ok(i >= 0 && i < data.length, `invalid transcript row ${i}`)
            return data[i]
        }, setProperty: (i, key, value) => { rows.get(i)[key] = value } }
    const proc = { running: false, ready: false, write: line => writes.push(JSON.parse(line)), signal: n => signals.push(n) }
    // the others keep their process in RpcSession
    const server = source(engine === 'Claude' ? 'ai/ClaudeSession.qml' : 'ai/RpcSession.qml')
    const acp = ['Hermes', 'Antigravity'].includes(engine)
    const s = functions([source('ai/AiSession.qml'), server, acp ? source('ai/AcpSession.qml') : '', source(`ai/${engine}Session.qml`)].join('\n'), {
        rows, transcript: rows, proc, errors: { text: '' }, console: { warn() {} },
        queue: [], killing: false, stopping: false, initialized: false, resuming: false, threadReady: false,
        pending: {}, waiting: [], itemRows: {}, reasoningSource: {}, toolRows: {}, streamed: {}, streamIndex: {}, streamMsg: '', thinkingRows: [],
        queued: [], Qt: { callLater: f => later.push(f) },
        sessionId: '', turnId: '', busy: false, activity: '', asks: [], attachments: [],
        cwd: '/project', modelPick: '', reasoningPick: '', mode: 'default',
        modelName: '', slashCommands: [], contextUsed: 0, contextWindow: 0, unseen: false,
        tools: null, appendPrompt: '', extraArgs: [], nextId: 0, nextRequest: 0, cliMode: '',
        commandRunning: false, commandRow: -1, commandOutput: '', commandStopped: false, shellContext: '', generation: 0,
        commandProc: { running: false }, restartDue: false,
        label: engine, envelope: acp ? { jsonrpc: '2.0' } : {}, initParams: {},
        readyNotice: engine === 'Codex' ? 'initialized' : '',
        signInHint: '', sessionMeta: null, granted: {}, agentMode: 'default', effort: '', firstModel: '', firstEffort: '',
        ownFiles: '/home/me/.gemini/antigravity-cli/brain/', guarded: new RegExp(source('ai/AntigravitySession.qml').match(/guarded: \/(.+)\/\n/)[1]),
        hermesMode: 'default', autoModel: '', autoFull: '', replaying: false, skipping: false, callRows: {}, textRow: -1, textKind: '', turnStart: 0,
        kindNames: { execute: 'Bash', edit: 'Edit' },
        approval: 'never', sandbox: 'workspace-write', sandboxPolicy: {}, instructions: '',
        turnEnded: () => events.push('end'), rateLimit: () => events.push('limit'), asked: () => events.push('ask'),
    })
    s.root = s
    const process = server.split('        id: proc')[1]
    const read = handler(process, 'onRead', s)
    const exit = handler(process, 'onExited', s)
    // onStarted uses Process.ready through unqualified names in Claude.
    const started = handler(process, 'onStarted', s)
    return { s, data, writes, signals, events, later, proc, read: value => read(JSON.stringify(value)), exit, started }
}

test('Ollama refuses to start a turn without an installed model', () => {
    const c = session('Claude')
    c.s.local = true
    assert.equal(c.s.send('hello'), false)
    assert.match(c.data[0].text, /No Ollama models found/)
    assert.equal(c.proc.running, false)
})

test('Claude reset/resume ignores late output and old startup, then sends queued input to the resumed process', () => {
    const c = session('Claude')
    c.proc.running = true
    c.proc.ready = true
    c.s.sessionId = 'old'
    c.read({ type: 'stream_event', event: { type: 'message_start', message: { id: 'm' } } })
    c.read({ type: 'stream_event', event: { type: 'content_block_start', index: 0, content_block: { type: 'text' } } })
    c.s.resume('saved', [{ kind: 'assistant', text: 'saved answer' }])
    assert.equal(c.s.sessionId, 'saved')
    c.read({ type: 'system', session_id: 'old' })
    c.read({ type: 'assistant', message: { content: [{ type: 'text', text: 'late' }] } })
    assert.equal(c.s.sessionId, 'saved')
    assert.deepEqual(c.data.map(row => row.text), ['saved answer'])
    c.s.send('new question')
    c.started() // an old delayed start signal must not drain new input
    assert.equal(c.writes.length, 0)
    assert.equal(c.s.queue.length, 1)
    c.proc.running = false
    c.exit(0)
    assert.equal(c.proc.running, true)
    assert.ok(c.proc.command.includes('--resume'))
    c.started()
    assert.equal(c.writes.length, 1)
    assert.equal(c.writes[0].message.content[0].text, 'new question')
    assert.deepEqual(Object.keys(c.s.streamIndex), [])
    assert.equal(c.s.streamMsg, '')
    assert.deepEqual(c.events, [])
})

test('Messages queued while a past conversation loads are kept and sent', () => {
    const c = session('Claude')
    c.s.busy = true
    c.s.attachments = [{ kind: 'text', label: 'Clipboard', text: 'x' }]
    assert.equal(c.s.enqueue('first'), true)
    c.s.attachments = [{ kind: 'text', label: 'Later', text: 'y' }]
    c.s.resume('saved', [{ kind: 'assistant', text: 'saved answer' }])
    assert.deepEqual(c.s.attachments.map(a => a.label), ['Later'])
    assert.equal(c.later.length, 1)
    c.later[0]()
    assert.deepEqual(c.data.map(row => row.text), ['saved answer', 'first'])
    assert.equal(c.s.queued.length, 0)
    assert.deepEqual(c.s.attachments.map(a => a.label), ['Later'])
})

test('Each thinking block sent on its own fills the row it streamed into', () => {
    const c = session('Claude')
    c.read({ type: 'stream_event', event: { type: 'message_start', message: { id: 'm' } } })
    for (const [index, thinking] of ['one', 'two'].entries()) {
        c.read({ type: 'stream_event', event: { type: 'content_block_start', index, content_block: { type: 'thinking' } } })
        c.read({ type: 'assistant', message: { id: 'm', content: [{ type: 'thinking', thinking }] } })
    }
    assert.deepEqual(c.data.map(row => row.text), ['one', 'two'])
})

test('Codex /compact is a turn: it holds the queue until it completes, and starts a server that is gone', () => {
    const c = session('Codex')
    c.s.sessionId = 'thread'
    assert.equal(c.s.send('/compact'), true)
    assert.equal(c.s.busy, true)
    assert.equal(c.proc.running, true)
    c.started()
    c.read({ id: c.writes.at(-1).id, result: {} })
    c.read({ id: c.writes.at(-1).id, result: {} })
    assert.equal(c.writes.at(-1).method, 'thread/compact/start')
    c.read({ method: 'turn/started', params: { threadId: 'thread', turn: { id: 't' } } })
    assert.equal(c.s.turnId, 't')
    c.read({ method: 'turn/completed', params: { threadId: 'thread', turn: { id: 't', status: 'completed' } } })
    assert.equal(c.s.busy, false)
})

test('Claude keeps streamed reasoning before the final reply', () => {
    const c = session('Claude')
    c.read({ type: 'stream_event', event: { type: 'message_start', message: { id: 'm' } } })
    c.read({ type: 'stream_event', event: { type: 'content_block_start', index: 0, content_block: { type: 'thinking' } } })
    c.read({ type: 'stream_event', event: { type: 'content_block_delta', index: 0, delta: { type: 'thinking_delta', thinking: 'Check the layout.' } } })
    c.read({ type: 'stream_event', event: { type: 'content_block_start', index: 1, content_block: { type: 'text' } } })
    c.read({ type: 'assistant', message: { id: 'm', content: [{ type: 'thinking', thinking: 'Check the layout.' }, { type: 'text', text: 'Done.' }] } })
    assert.deepEqual(c.data.map(row => [row.kind, row.text]), [['reasoning', 'Check the layout.'], ['assistant', 'Done.']])
    assert.equal(c.data[0].streaming, false)
})

test('Codex shows reasoning summaries once and restores them from history', () => {
    const c = session('Codex')
    c.read({ method: 'item/started', params: { item: { id: 'r', type: 'reasoning' } } })
    c.read({ method: 'item/reasoning/textDelta', params: { itemId: 'r', delta: 'Raw text' } })
    c.read({ method: 'item/reasoning/summaryTextDelta', params: { itemId: 'r', delta: 'Summary' } })
    c.read({ method: 'item/reasoning/textDelta', params: { itemId: 'r', delta: ' ignored' } })
    c.read({ method: 'item/completed', params: { item: { id: 'r', type: 'reasoning', summary: ['Summary'] } } })
    assert.deepEqual(c.data.map(row => [row.kind, row.text, row.streaming]), [['reasoning', 'Summary', false]])
    c.s.item({ id: 'past', type: 'reasoning', summary: ['Earlier summary'] }, true)
    assert.equal(c.data[1].text, 'Earlier summary')
})

test('Only the last assistant message of a completed prompt is final', () => {
    for (const engine of ['Claude', 'Codex']) {
        const c = session(engine)
        c.s.sessionId = 'thread'
        c.s.add({ kind: 'user', text: 'First prompt' })
        c.s.add({ kind: 'assistant', text: 'Working update' })
        c.s.add({ kind: 'tool', name: 'Bash', phase: 'done' })
        c.s.add({ kind: 'assistant', text: 'Final answer' })
        if (engine === 'Claude') c.read({ type: 'result', subtype: 'success' })
        else c.read({ method: 'turn/completed', params: { threadId: 'thread', turn: { status: 'completed' } } })
        assert.deepEqual(c.data.filter(row => row.kind === 'assistant').map(row => row.final), [false, true])
        c.s.add({ kind: 'user', text: 'Second prompt' })
        c.s.add({ kind: 'assistant', text: 'Still working' })
        assert.equal(c.data.at(-1).final, false)
    }
})

test('Codex accepts file edits itself under Accept edits, and still asks for commands', () => {
    const c = session('Codex')
    c.proc.running = true
    c.s.mode = 'acceptEdits'
    c.read({ id: 7, method: 'item/fileChange/requestApproval', params: {} })
    assert.deepEqual(c.writes.at(-1), { id: 7, result: { decision: 'accept' } })
    c.read({ id: 8, method: 'item/commandExecution/requestApproval', params: { command: 'rm x' } })
    assert.deepEqual(c.s.asks.map(a => a.id), [8])
    c.s.mode = 'default'
    c.read({ id: 9, method: 'item/fileChange/requestApproval', params: {} })
    assert.deepEqual(c.s.asks.map(a => a.id), [8, 9])
    // "on-request" never asks once the sandbox is off
    assert.match(source('ai/CodexSession.qml'), /"acceptEdits" \? "untrusted"/)
})
test('Claude restarts for a new effort once the running turn is over', () => {
    const c = session('Claude')
    c.proc.running = true
    c.s.busy = true
    c.s.restartDue = true
    c.s.restartIfDue()
    assert.equal(c.signals.length, 0)
    c.read({ type: 'result', subtype: 'success' })
    assert.equal(c.signals.length, 1)
    assert.equal(c.s.restartDue, false)
})
test('Codex reset/resume drops old responses, clears canceled resume state and waits for history before send', () => {
    const c = session('Codex')
    c.proc.running = true
    c.s.initialized = true
    c.s.sessionId = 'old'
    let staleCalled = false
    c.s.call('old/request', {}, () => { staleCalled = true })
    const old = c.writes[0].id
    c.s.resume('saved')
    c.read({ id: old, result: {} })
    c.read({ method: 'item/completed', params: { threadId: 'old', item: { type: 'agentMessage', id: 'old', text: 'late' } } })
    assert.equal(staleCalled, false)
    assert.equal(c.data.length, 0)
    assert.equal(c.s.send('too early'), false)
    const count = c.writes.length
    c.started()
    assert.equal(c.writes.length, count)
    c.proc.running = false
    c.exit(0)
    c.started()
    const init = c.writes.at(-1)
    assert.equal(init.method, 'initialize')
    c.read({ id: init.id, result: {} })
    const resume = c.writes.at(-1)
    assert.equal(resume.method, 'thread/resume')
    assert.equal(resume.params.threadId, 'saved')
    c.read({ id: resume.id, result: { thread: { turns: [{ items: [{ type: 'agentMessage', id: 'saved-message', text: 'history' }] }] } } })
    assert.equal(c.s.resuming, false)
    assert.deepEqual(c.data.map(row => row.text), ['history'])
    assert.equal(c.s.send('follow-up'), true)
    assert.equal(c.writes.at(-1).method, 'turn/start')
    c.s.resuming = true
    c.s.reset()
    assert.equal(c.s.resuming, false)
    assert.equal(c.s.initialized, false)
})

test('Claude queued history keeps its target through either event order and discards canceled requests', () => {
    for (const order of ['output-first', 'exit-first']) {
        const historyProc = { job: null, running: false, collected: false, exited: false }
        const s = functions(source('ai/Ai.qml'), { resumeQueue: [], historyProc, py: 'ai.py' })
        s.root = s
        const history = source('ai/Ai.qml').split('        id: historyProc')[1].split('    Process {')[0]
        const output = handler(history, 'onStreamFinished', s)
        // Model unqualified Process properties in the real exit handler.
        Object.defineProperty(s, 'exited', { get: () => historyProc.exited, set: v => { historyProc.exited = v } })
        const exited = handler(history, 'onExited', s)
        const a = session('Claude'), b = session('Claude')
        s.resumeIn(a.s, 'a')
        s.resumeIn(b.s, 'b')
        assert.equal(a.s.busy, true)
        assert.equal(a.s.send('during history load'), false)
        if (order === 'exit-first') {
            historyProc.running = false
            exited()
            assert.equal(historyProc.job.id, 'a')
        }
        s.text = JSON.stringify([{ kind: 'assistant', text: 'a history' }])
        output()
        assert.deepEqual(a.data.map(row => row.text), ['a history'])
        assert.equal(b.data.length, 0)
        if (order === 'output-first') {
            assert.equal(historyProc.job.id, 'a')
            historyProc.running = false
            exited()
        }
        assert.equal(historyProc.job.id, 'b')
        b.s.reset()
        s.text = JSON.stringify([{ kind: 'assistant', text: 'obsolete' }])
        output()
        historyProc.running = false
        exited()
        assert.equal(historyProc.job, null)
        assert.equal(b.data.length, 0)
        assert.equal(b.s.sessionId, '')
    }
})

test('User shell commands start open and agent tool rows start closed', () => {
    for (const engine of ['Claude', 'Codex']) {
        const c = session(engine)
        c.s.Quickshell = { shellPath: p => p }
        c.s.attachments = [{ kind: 'text', text: 'queued', label: 'attachment' }]
        assert.equal(c.s.send('!pwd'), true)
        assert.equal(c.data[0].open, true)
        assert.equal(c.s.attachments.length, 1)
        assert.equal(c.proc.running, false)
        assert.equal(c.s.commandProc.running, true)
        c.s.commandLine('/project')
        assert.equal(c.data[0].open, true)
        c.s.add({ kind: 'tool', name: 'Bash' })
        assert.equal(c.data[1].open, false)
    }
})

test('Session reset excludes late shell-command output from the next conversation', () => {
    for (const engine of ['Claude', 'Codex']) {
        const c = session(engine)
        c.s.commandRow = c.s.add({ kind: 'tool', name: 'Bash', phase: 'running' })
        c.s.shellContext = 'old context'
        c.s.reset()
        c.s.commandLine('late command output')
        const command = source('ai/AiSession.qml').split('        id: commandProc')[1]
        handler(command, 'onExited', c.s)(0, 0)
        assert.equal(c.data.length, 0)
        assert.equal(c.s.shellContext, '')
        assert.equal(c.s.busy, false)
        assert.deepEqual(c.events, [])
    }
})

test('Writer launch failures report write errors and leave the queue usable', () => {
    const w = writer()
    w.s.write(w.job('first', () => 'new'))
    w.s.write(w.job('second', () => 'next'))
    w.output('shell failed before status')
    w.exit()
    assert.equal(w.results[0][1], 'write')
    assert.match(w.results[0][2], /shell failed/)
    assert.equal(w.s.current.path, 'second')
})

test('Codex failed resume exits release pending requests; the next send restores the saved thread', () => {
    const c = session('Codex')
    c.s.resume('saved')
    c.started()
    const init = c.writes.at(-1)
    c.read({ id: init.id, result: {} })
    const resume = c.writes.at(-1)
    assert.equal(resume.method, 'thread/resume')
    c.proc.running = false
    c.exit(1)
    assert.equal(c.s.resuming, false)
    assert.equal(c.s.busy, false)
    assert.deepEqual(Object.keys(c.s.pending), [])
    c.s.send('retry')
    c.started()
    c.read({ id: c.writes.at(-1).id, result: {} })
    assert.equal(c.writes.at(-1).method, 'thread/resume')
    c.read({ id: c.writes.at(-1).id, result: { thread: { id: 'saved' } } })
    assert.equal(c.writes.at(-1).method, 'turn/start')
    assert.equal(c.writes.at(-1).params.threadId, 'saved')
})

test('Normal completion notifies once and interruption completes without notifying in both adapters', () => {
    for (const engine of ['Claude', 'Codex']) for (const stop of [false, true]) {
        const c = session(engine)
        c.s.busy = true
        c.s.stopping = stop
        c.s.sessionId = 'thread'
        c.s.add({ kind: 'tool', phase: 'running', name: 'Bash' })
        if (engine === 'Claude') c.read({ type: 'result', subtype: 'success' })
        else c.read({ method: 'turn/completed', params: { threadId: 'thread', turn: { status: stop ? 'interrupted' : 'completed' } } })
        assert.equal(c.s.busy, false)
        assert.equal(c.s.stopping, false)
        assert.equal(c.s.unseen, true)
        assert.equal(c.data[0].phase, 'stopped')
        assert.equal(c.events.length, stop ? 0 : 1)
    }
})

test('Native Quickshell loads the adapters and completes chained atomic writes', {
    skip: spawnSync('qs', ['--version'], { encoding: 'utf8' }).error?.code === 'ENOENT'
}, () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'singularity-qml-'))
    try {
        for (const name of ['AiSession.qml', 'RpcSession.qml', 'ClaudeSession.qml', 'CodexSession.qml', 'AcpSession.qml', 'HermesSession.qml',
            'AntigravitySession.qml', 'AtomicFileWrite.qml']) {
            fs.writeFileSync(path.join(dir, name), source(name === 'AtomicFileWrite.qml' ? name : `ai/${name}`))
        }
        fs.writeFileSync(path.join(dir, 'qmldir'), [
            'singleton AtomicFileWrite 1.0 AtomicFileWrite.qml',
            'AiSession 1.0 AiSession.qml', 'ClaudeSession 1.0 ClaudeSession.qml',
            'RpcSession 1.0 RpcSession.qml',
            'AcpSession 1.0 AcpSession.qml', 'AntigravitySession 1.0 AntigravitySession.qml',
            'CodexSession 1.0 CodexSession.qml', 'HermesSession 1.0 HermesSession.qml', ''
        ].join('\n'))
        const target = JSON.stringify(path.join(dir, 'config')), agent = JSON.stringify(path.join(dir, 'agent.mjs'))
        // an agent for both dialects: starts a conversation, says hello, ends the turn
        fs.writeFileSync(path.join(dir, 'agent.mjs'), `import readline from 'node:readline'
const say = o => console.log(JSON.stringify(o))
const answers = {
    initialize: {}, 'thread/start': { thread: { id: 't' }, model: 'm' }, 'turn/start': { turn: { id: 'u' } },
    'session/new': { sessionId: 't', models: { currentModelId: 'm' }, configOptions: [{ id: 'model', currentValue: 'm' }] }
}
for await (const line of readline.createInterface({ input: process.stdin })) {
    const m = JSON.parse(line)
    if (m.method === 'session/prompt') {
        say({ method: 'session/update', params: { sessionId: 't', update: { sessionUpdate: 'agent_message_chunk', content: { type: 'text', text: 'hello' } } } })
        say({ id: m.id, result: { stopReason: 'end_turn' } })
    } else if (m.id !== undefined) say({ id: m.id, result: answers[m.method] })
    if (m.method === 'turn/start') {
        say({ method: 'item/completed', params: { threadId: 't', item: { id: 'i', type: 'agentMessage', text: 'hello' } } })
        say({ method: 'turn/completed', params: { threadId: 't', turn: { status: 'completed' } } })
    }
}`)
        fs.writeFileSync(path.join(dir, 'shell.qml'), `import Quickshell
import QtQuick
import "."
ShellRoot {
    ClaudeSession { id: claude }
    id: shell
    property int ended: 0
    property bool written: false
    function check(s) {
        var last = s.transcript.get(s.transcript.count - 1)
        if (last.text !== "hello" || !last.final || s.sessionId !== "t" || s.modelName !== "m") throw Error(s.label + " turn: " + JSON.stringify(last))
        if (++ended === 3) console.log("NATIVE_AGENT_CHECK_PASSED")
        finish()
    }
    function finish() { if (ended === 3 && written) Qt.quit() }
    CodexSession { id: codex; cwd: "/"; program: ["node", ${agent}]; onTurnEnded: shell.check(codex) }
    HermesSession { id: hermes; cwd: "/"; program: ["node", ${agent}]; onTurnEnded: shell.check(hermes) }
    AntigravitySession { id: antigravity; cwd: "/"; program: ["node", ${agent}]; onTurnEnded: shell.check(antigravity) }
    Component.onCompleted: {
        claude.resume("saved", [{kind: "assistant", text: "history"}])
        if (claude.transcript.count !== 1) throw Error("resume failed")
        codex.reset()
        codex.send("hi")
        hermes.send("hi")
        antigravity.send("hi")
        AtomicFileWrite.write({path: ${target}, transform: t => "one", done: (status, detail) => {
            if (status !== "ok") throw Error(status + detail)
            AtomicFileWrite.write({path: ${target}, transform: t => t + " two", done: status => {
                if (status !== "ok") throw Error(status)
                console.log("NATIVE_PROCESS_CHECK_PASSED")
                written = true
                finish()
            }})
        }})
    }
}`)
        fs.mkdirSync(path.join(dir, 'runtime'), { mode: 0o700 })
        const env = { ...process.env, QT_QPA_PLATFORM: 'offscreen', XDG_CACHE_HOME: path.join(dir, 'cache'),
            XDG_RUNTIME_DIR: path.join(dir, 'runtime') }
        delete env.WAYLAND_DISPLAY
        const run = spawnSync('qs', ['-p', dir, '--no-color'], { env, encoding: 'utf8', timeout: 5000 })
        assert.equal(run.status, 0, run.stdout + run.stderr)
        assert.match(run.stdout + run.stderr, /NATIVE_PROCESS_CHECK_PASSED/)
        assert.match(run.stdout + run.stderr, /NATIVE_AGENT_CHECK_PASSED/)
        assert.equal(fs.readFileSync(path.join(dir, 'config'), 'utf8'), 'one two')
    } finally { fs.rmSync(dir, { recursive: true, force: true }) }
})

test('Codex initialization failure clears old work and restarts for the next send', () => {
    const c = session('Codex')
    c.s.resume('saved')
    c.started()
    c.read({ id: c.writes.at(-1).id, error: { message: 'initialization failed' } })
    assert.equal(c.s.killing, true)
    assert.equal(c.s.resuming, false)
    assert.equal(c.s.waiting.length, 0)
    assert.deepEqual(Object.keys(c.s.pending), [])
    c.s.send('retry')
    c.proc.running = false
    c.exit(0)
    assert.equal(c.proc.running, true)
    c.started()
    c.read({ id: c.writes.at(-1).id, result: {} })
    assert.equal(c.writes.at(-1).method, 'thread/resume')
})

test('Hermes replays a past session, drops what a reset interrupts and declines unknown requests', () => {
    const c = session('Hermes')
    const chunk = (kind, text) => c.read({ jsonrpc: '2.0', method: 'session/update', params: { sessionId: c.s.sessionId,
        update: { sessionUpdate: kind, content: { type: 'text', text } } } })
    const ready = () => { c.started(); c.read({ id: c.writes.at(-1).id, result: {} }) }
    c.s.resume('saved')
    ready()
    assert.ok(c.writes.every(m => m.jsonrpc === '2.0'))
    assert.equal(c.writes.at(-1).method, 'session/load')
    chunk('user_message_chunk', 'question')
    chunk('agent_message_chunk', 'ans')
    chunk('agent_message_chunk', 'wer')
    c.read({ id: c.writes.at(-1).id, result: {} })
    assert.deepEqual(c.data.map(row => [row.kind, row.text, row.final]), [['user', 'question', false], ['assistant', 'answer', true]])
    assert.equal(c.s.replaying, false)
    assert.equal(c.s.threadReady, true)
    c.read({ id: 'x', method: 'fs/read_text_file', params: {} })
    assert.equal(c.writes.at(-1).id, 'x')
    assert.equal(c.writes.at(-1).error.code, -32601)

    // the server dies; the next prompt resumes, and a reset comes in the middle of it
    c.proc.running = false
    c.exit(1)
    assert.equal(c.s.send('more'), true)
    ready()
    assert.equal(c.writes.at(-1).method, 'session/resume')
    chunk('agent_message_chunk', 'already here')
    assert.equal(c.data.at(-1).text, 'more')
    c.s.reset()
    c.proc.running = false
    c.exit(0)
    assert.equal(c.s.send('fresh'), true)
    ready()
    c.read({ id: c.writes.at(-1).id, result: { sessionId: 'new' } })
    assert.equal(c.writes.at(-1).method, 'session/prompt')
    chunk('agent_message_chunk', 'reply')
    c.read({ id: c.writes.at(-1).id, result: { stopReason: 'end_turn' } })
    assert.deepEqual(c.data.map(row => [row.text, row.final]), [['fresh', false], ['reply', true]])
    assert.equal(c.s.busy, false)
    assert.deepEqual(c.events, ['end'])
})

test('Hermes goes back to its default model by the name it can switch to', () => {
    const c = session('Hermes')
    const answer = result => c.read({ id: c.writes.at(-1).id, result })
    c.s.send('hi')
    c.started()
    answer({})
    answer({ sessionId: 't', models: { currentModelId: 'auto:nous/x', availableModels: [
        { modelId: 'auto:nous/x' }, { modelId: 'other:y' }, { modelId: 'nous:nous/x' }] } })
    assert.equal(c.writes.at(-1).method, 'session/prompt')
    c.s.modelPick = 'other:y'
    c.s.applyModel()
    assert.equal(c.writes.at(-1).params.modelId, 'other:y')
    answer({})
    c.s.modelPick = ''
    c.s.applyModel()
    assert.equal(c.writes.at(-1).params.modelId, 'nous:nous/x')
    c.s.clearThread()
    assert.equal(c.s.firstModel, '')
})

test('Antigravity sets its picks before a message and asks for edits only where its mode does not cover them', () => {
    const c = session('Antigravity')
    const answer = result => c.read({ id: c.writes.at(-1).id, result })
    const options = (model, level) => ({ configOptions: [{ id: 'model', currentValue: model }, { id: 'thought_level', currentValue: level }] })
    c.s.modelPick = 'hydrogen'
    c.s.send('hi')
    c.started()
    answer({})
    answer({ sessionId: 't', ...options('helium', 'high') })
    assert.deepEqual([c.writes.at(-1).params.configId, c.writes.at(-1).params.value], ['model', 'hydrogen'])
    // the new model came with another level: back to the one it started with
    answer(options('hydrogen', 'low'))
    assert.deepEqual([c.writes.at(-1).params.configId, c.writes.at(-1).params.value], ['thought_level', 'high'])
    answer(options('hydrogen', 'high'))
    assert.equal(c.writes.at(-1).method, 'session/prompt')

    let id = 100
    const ask = toolCall => {
        c.read({ id: ++id, method: 'session/request_permission', params: { sessionId: 't', toolCall,
            options: [{ optionId: 'yes', kind: 'allow_once' }, { optionId: 'no', kind: 'reject_once' }] } })
        const last = c.writes.at(-1)
        return last.id === id ? last.result.outcome.optionId : 'asked'
    }
    const edit = path => ask({ kind: 'edit', locations: [{ path }], content: [] })
    const run = CommandLine => ask({ kind: 'execute', rawInput: { CommandLine } })
    assert.equal(edit('/home/me/.gemini/antigravity-cli/brain/t/plan.md'), 'yes')
    assert.equal(edit('/project/a.txt'), 'asked')
    c.s.answer(id, 'always')
    assert.equal(c.writes.at(-1).result.outcome.optionId, 'yes')
    assert.equal(edit('/project/b.txt'), 'yes')
    for (const path of ['/etc/hosts', '/project/../x', '/project/.git/hooks/pre-commit', '/projects/a', '/project/.bashrc'])
        assert.equal(edit(path), 'asked', path)
    assert.equal(run('ls'), 'asked')
    assert.equal(c.s.asks.at(-1).title, 'ls')
    c.s.answer(id, 'always')
    assert.equal(run('ls'), 'yes')
    assert.equal(run('ls; rm x'), 'asked')

    c.s.asks = []
    c.s.clearThread()
    assert.equal(edit('/project/a.txt'), 'asked')
    c.s.mode = 'acceptEdits'
    assert.equal(edit('/project/a.txt'), 'yes')
    assert.equal(run('ls'), 'asked')
})

test('Antigravity says how to sign in', () => {
    const c = session('Antigravity')
    c.s.signInHint = 'sign in'
    c.s.send('hi')
    c.started()
    c.read({ id: c.writes.at(-1).id, result: {} })
    c.read({ id: c.writes.at(-1).id, error: { code: -32000, message: 'Authentication required' } })
    assert.equal(c.data.at(-1).text, 'sign in')
    assert.equal(c.s.busy, false)
})

test('An agent that dies in a turn ends it with an error', () => {
    for (const engine of ['Codex', 'Hermes', 'Antigravity']) {
        const c = session(engine)
        c.s.send('hi')
        c.started()
        c.read({ id: c.writes.at(-1).id, result: {} })
        c.proc.running = false
        c.exit(3)
        assert.equal(c.data.at(-1).text, engine + ' stopped (exit code 3)')
        assert.equal(c.s.busy, false)
        assert.equal(c.s.threadReady, false)
        assert.deepEqual(Object.keys(c.s.pending), [])
    }
})

test('File search waits for exit and stdout, rejects stale results and stays cleared', () => {
    for (const outputFirst of [true, false]) {
        const finder = { running: false, awaitingOutput: false }
        const debounce = { running: false, restart() { this.running = true }, stop() { this.running = false } }
        const s = functions(source('Files.qml'), { finder, debounce, home: '/home/me', maxResults: 60,
            fetchLimit: 400, excludes: ['.git'], results: [] })
        s.search('old'); debounce.running = false; s.startSearch()
        assert.equal(finder.running, true)
        assert.ok(finder.command.includes('--print0'))
        s.search('new'); debounce.running = false; s.startSearch()
        assert.equal(finder.searchQuery, 'old')
        // Model the two independent signals, including both delivery orders.
        finder.running = outputFirst
        if (outputFirst) {
            s.finishSearch('/home/me/old\0')
            assert.equal(finder.searchQuery, 'old')
            finder.running = false; s.startSearch()
        } else {
            s.startSearch()
            assert.equal(finder.searchQuery, 'old')
            s.finishSearch('/home/me/old\0')
        }
        assert.equal(finder.searchQuery, 'new')
        assert.equal(s.results.length, 0)
        assert.equal(s.searching, true)
        s.clear()
        s.finishSearch('/home/me/new\0')
        assert.equal(s.results.length, 0)
        assert.equal(s.searching, false)
        assert.equal(finder.running, false)
    }
})

test('Native Qt updates cached app ordering and publishes host status only on changes', {
    skip: spawnSync('qs', ['--version']).error?.code === 'ENOENT'
}, () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'singularity-overhead-'))
    try {
        const host = fs.readFileSync(new URL('../dotfiles/quickshell/.config/quickshell/AiHost.qml', import.meta.url), 'utf8')
        const statusBindings = host.slice(host.indexOf('    readonly property string statusText:'), host.indexOf('    Component.onCompleted:')).replaceAll('Ai.', 'ai.')
        const publisher = host.slice(host.indexOf('    Timer {'), host.lastIndexOf('}'))
        const apps = source('Apps.qml')
        const appBindings = apps.slice(apps.indexOf('    readonly property var searchIndex:'), apps.indexOf('    // --- pinned'))
            .replace('DesktopEntries.applications.values', 'entries')
        fs.writeFileSync(path.join(dir, 'AppSearch.js'), source('AppSearch.js'))
        fs.writeFileSync(path.join(dir, 'Files.qml'), source('Files.qml'))
        fs.writeFileSync(path.join(dir, 'qmldir'), 'singleton Files 1.0 Files.qml\n')
        fs.writeFileSync(path.join(dir, 'report\nnotes'), 'fixture')
        fs.writeFileSync(path.join(dir, 'shell.qml'), `import Quickshell
import QtQuick
import "AppSearch.js" as AppSearch
import "."
ShellRoot {
    id: root
    Component.onCompleted: Files.search("report")
    ${statusBindings}
    ${publisher}
    QtObject { id: ai
        property bool shown: false
        property var screen: null
        property bool busy: false
        property bool asking: false
        property bool unseen: false
    }
    QtObject { id: status
        property int writes: 0
        property string value: ""
        function setText(text) { value = text; writes++ }
    }
    QtObject { id: apps
        property var entries: [{id: "b", name: "Beta"}, {id: "a", name: "Alpha"}]
        property var hidden: []
        property var counts: ({b: 10})
        ${appBindings}
    }
    Timer { interval: 450; running: true; onTriggered: {
        if (status.writes !== 1 || apps.list("")[0].id !== "b") throw Error("initial state")
        if (Files.searching || Files.results.length !== 1 || Files.results[0].name !== "report\\nnotes") throw Error("file search")
        Files.clear()
        apps.counts = {a: 20}
        ai.shown = true; ai.busy = true
    }}
    Timer { interval: 900; running: true; onTriggered: {
        if (status.writes !== 2 || !JSON.parse(status.value).busy) throw Error("status updates")
        if (apps.list("")[0].id !== "a") throw Error("stale usage order")
        apps.entries = [{id: "c", name: "Code"}]
    }}
    Timer { interval: 1200; running: true; onTriggered: {
        if (status.writes !== 2 || apps.list("code")[0].id !== "c") throw Error("stale entries or idle write")
        console.log("NATIVE_OVERHEAD_CHECK_PASSED"); Qt.quit()
    }}
}`)
        fs.mkdirSync(path.join(dir, 'runtime'), { mode: 0o700 })
        const env = { ...process.env, HOME: dir, QT_QPA_PLATFORM: 'offscreen', XDG_CACHE_HOME: path.join(dir, 'cache'), XDG_RUNTIME_DIR: path.join(dir, 'runtime') }
        delete env.WAYLAND_DISPLAY
        const run = spawnSync('qs', ['-p', dir, '--no-color'], { env, encoding: 'utf8', timeout: 5000 })
        assert.equal(run.status, 0, run.stdout + run.stderr)
        assert.match(run.stdout + run.stderr, /NATIVE_OVERHEAD_CHECK_PASSED/)
    } finally { fs.rmSync(dir, { recursive: true, force: true }) }
})

test('A kept process outlives the shell, and the next one hears it end', {
    skip: spawnSync('qs', ['--version']).error?.code === 'ENOENT'
}, () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'singularity-kept-'))
    try {
        for (const name of ['KeptProcess.qml', 'Paths.qml']) fs.writeFileSync(path.join(dir, name), source(name))
        fs.writeFileSync(path.join(dir, 'qmldir'), 'singleton Paths 1.0 Paths.qml\nKeptProcess 1.0 KeptProcess.qml\n')
        fs.mkdirSync(path.join(dir, 'scripts'))
        fs.copyFileSync(new URL('../dotfiles/quickshell/.config/quickshell/scripts/kept-run.sh', import.meta.url), path.join(dir, 'scripts/kept-run.sh'))
        fs.writeFileSync(path.join(dir, 'shell.qml'), `import Quickshell
import QtQuick
import "."
ShellRoot {
    KeptProcess {
        name: "test"
        follow: true
        onReadyChanged: {
            console.log("READY", running, JSON.stringify(info))
            if (!running) start(["sh", "-c", "trap 'echo told; echo why >&2; exit 3' USR1; while :; do sleep 0.05; done"], { file: "a b" })
            else kill(10)
        }
        onLine: text => console.log("LINE", text)
        onEnded: (info, code, errors) => { console.log("ENDED", JSON.stringify(info), code, errors); Qt.quit() }
    }
}`)
        fs.mkdirSync(path.join(dir, 'runtime'), { mode: 0o700 })
        const env = { ...process.env, HOME: dir, QT_QPA_PLATFORM: 'offscreen', XDG_CACHE_HOME: path.join(dir, 'cache'), XDG_RUNTIME_DIR: path.join(dir, 'runtime') }
        delete env.WAYLAND_DISPLAY
        const shell = timeout => {
            const run = spawnSync('qs', ['-p', dir, '--no-color'], { env, encoding: 'utf8', timeout, killSignal: 'SIGKILL' })
            return run.stdout + run.stderr
        }
        assert.match(shell(1500), /READY false \{\}/)
        const second = shell(5000)
        assert.match(second, /READY true \{"file":"a b"\}/)
        assert.match(second, /ENDED \{"file":"a b"\} 3 why/)
        assert.deepEqual(fs.readdirSync(path.join(dir, 'cache/singularity/jobs/test')).sort(), ['err', 'lock', 'out'])
    } finally { fs.rmSync(dir, { recursive: true, force: true }) }
})

test('Notification scene unload waits for close and cancels when reopened', () => {
    const text = fs.readFileSync(new URL('../dotfiles/quickshell/.config/quickshell/sidebar/NotificationSidebar.qml', import.meta.url), 'utf8')
    for (const reopen of [true, false]) {
        const callbacks = []
        const root = { open: false, visible: false }
        const notifications = { used: true }
        const ctx = vm.createContext({root, open: false, visible: false, Notifications: notifications,
            Qt: { callLater: fn => callbacks.push(fn) }})
        // Statement handler: run it once as the visibility signal would.
        vm.runInContext(text.match(/onVisibleChanged: ([\s\S]*?\n    \}\))/)[1], ctx)
        assert.equal(notifications.used, true)
        root.open = root.visible = reopen
        callbacks.forEach(fn => fn())
        assert.equal(notifications.used, reopen)
    }
})
