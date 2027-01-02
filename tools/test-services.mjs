// The shell's services: functions taken from the QML as it is, with stand-ins
// for what they read.
//
// Run: python3 tools/check.py services

import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { spawnSync } from "node:child_process"
import { source as qmlSource, functions } from "./qml-harness.mjs"
import { services, load } from "./js-harness.mjs"

test('Lightweight CPU sampling skips cores and full sampling primes fresh deltas', () => {
    let tick = 0
    const s = functions(qmlSource('SystemStats.qml'), {
        sampling: false, cpuPrev: null, corePrev: [], cores: [], cpuHistory: [],
        recent: {}, smoothLength: 5, historyLength: 60,
        statFile: { reload() { tick++ }, text() {
            return `cpu ${tick * 20} 0 0 ${tick * 80} 0 0 0 0\n`
                + `cpu0 ${tick * 20} 0 0 ${tick * 80} 0 0 0 0\nintr 999\n`
        } },
    })
    s.sampleCpu()
    s.sampleCpu()
    assert.ok(Math.abs(s.cpu - 0.2) < 1e-10)
    assert.equal(s.corePrev.length, 0)
    assert.equal(s.recent.cpu0, undefined)
    s.sampling = true
    s.sampleCpu()
    assert.equal(s.corePrev.length, 1)
    assert.equal(s.cores.length, 0)
    s.sampleCpu()
    assert.equal(s.cores.length, 1)
    assert.ok(Math.abs(s.cores[0] - 0.2) < 1e-10, 'the first sample, with nothing to compare, stays out of the mean')
    s.sampling = false
    s.sampleCpu()
    assert.equal(s.corePrev.length, 0)
})

test('Filesystems keep a mount point or share with spaces whole', () => {
    const s = functions(qmlSource('SystemStats.qml'), {})
    const list = s.parseDf('/dev/sda1 /run/media/u/My Passport exfat 2000 500\n'
        + '/dev/nvme0n1p2 / ext4 1000 400\n//nas/My Files /mnt/nas cifs 500 1\n\n')
    assert.deepEqual(JSON.parse(JSON.stringify(list)), [
        { source: '/dev/sda1', target: '/run/media/u/My Passport', fstype: 'exfat', size: 2000, used: 500 },
        { source: '/dev/nvme0n1p2', target: '/', fstype: 'ext4', size: 1000, used: 400 },
        { source: '//nas/My Files', target: '/mnt/nas', fstype: 'cifs', size: 500, used: 1 },
    ])
})

test('The gateway and DNS are read with no default route, or one without a gateway', () => {
    const text = qmlSource('SystemStats.qml')
    const awk = text.match(/ip route show default 2>\/dev\/null \| awk '(.*?)'\\n"/)[1].replaceAll('\\"', '"')
    const split = vm.runInNewContext(text.match(/text\.split\((\/\^---.*?)\)/)[1])
    for (const [route, gateway] of [
        ['', ''], ['default dev proton scope link\n', ''],
        ['default via 192.168.1.1 dev wlan0 metric 600\ndefault via 10.0.0.1 dev eth0\n', '192.168.1.1'],
    ]) {
        const out = spawnSync('awk', [awk], { input: route, encoding: 'utf8' }).stdout
        const parts = `[]\n---\n${out}---\n127.0.0.53\n---\n`.split(split)
        assert.equal(parts[1].trim(), gateway)
        assert.equal(parts[2].trim(), '127.0.0.53')
    }
})

test("Recorder groups Minecraft versions under Minecraft", () => {
    const source = fs.readFileSync(path.join(services, "Recorder.qml"), "utf8")
    const ctx = { Apps: { byClass: () => ({ entry: null }) } }
    vm.createContext(ctx)
    for (const name of ["isGame", "folderFor"]) {
        const match = source.match(new RegExp(`    function ${name}\\(t\\) \\{[\\s\\S]*?\\n    \\}`))
        assert.ok(match, `${name} exists`)
        vm.runInContext(match[0], ctx)
    }
    for (const cls of ["Minecraft* 26.1.2", "Minecraft 1.21.4", "minecraft 1.8.9"]) {
        const window = { title: cls, lastIpcObject: { class: cls } }
        assert.equal(ctx.isGame(window), true)
        assert.equal(ctx.folderFor(window), "Minecraft")
    }
    assert.equal(ctx.folderFor({ title: "Overwatch", lastIpcObject: { class: "steam_app_2357570" } }), "Overwatch")
})

test("Terminal reads back the aliases it writes, quotes included", () => {
    const p = functions(qmlSource("../settings/SettingsPageShell.qml"), {})
    for (const value of ["ls -A", "awk '{print $1}' f", "it's", 'say "hi" $HOME', "a\\b"]) {
        const [a] = p.parseAliases("alias x=" + p.shQuote(value))
        assert.equal(a && a.value, value)
    }
    assert.equal(p.parseAliases('alias x="a \\"b\\" \\$c"')[0].value, 'a "b" $c')
    assert.equal(p.parseAliases("alias x=ls\\ -l")[0].value, "ls -l")
    assert.equal(p.parseAliases("alias x='unclosed").length, 0)
})

test("Display puts back every setting changed during one trial", () => {
    const HyprTables = load("HyprTables.js")
    let src = 'hl.monitor({\n    output = "DP-1",\n    mode = "preferred",\n    scale = 1,\n})\n'
    const mon = { name: "DP-1", short: "Dell" }
    const p = functions(qmlSource("../settings/SettingsPageDisplay.qml"), {
        HyprTables, monitors: [mon], rules: HyprTables.readMonitors(src), trial: null, trialLeft: 0, revertSecs: 15,
        trialTimer: { restart() {}, stop() {} }, say() {},
        drawKeys: ["mode", "scale", "transform"], drawDefaults: { mode: "preferred", scale: 1, transform: 0 },
    })
    p.patchLua = (transform, message, refusal, then) => {
        src = transform(src)
        p.rules = HyprTables.readMonitors(src)
        if (then) then(true)
    }
    const now = key => p.fieldValue(p.rules[0], key)
    p.setField(mon, p.rules[0], "scale", 1.5, "")
    p.setField(mon, p.rules[0], "transform", 1, "")
    p.setField(mon, p.rules[0], "scale", 2, "")
    assert.deepEqual([now("scale"), now("transform")], [2, 1])
    p.revertTrial()
    assert.deepEqual([now("mode"), now("scale"), now("transform")], ["preferred", 1, 0])
    assert.equal(p.trial, null)
})

test("turning a startup entry on also turns GNOME's own key on", () => {
    const a = functions(qmlSource("Autostart.qml"), {})
    a.root = a
    const off = "[Desktop Entry]\nName=X\nX-GNOME-Autostart-enabled=false\n"
    assert.match(a.withEnabled(off, true), /^Hidden=false$/m)
    assert.match(a.withEnabled(off, true), /^X-GNOME-Autostart-enabled=true$/m)
    assert.doesNotMatch(a.withEnabled("[Desktop Entry]\nName=X\n", false), /GNOME/)
    assert.equal(a.withEnabled("Name=X\n", true), null)
})

test('File ranking preserves embedded newlines, directory flags, limits and home boundaries', () => {
    const s = functions(qmlSource('Files.qml'), { home: '/home/me', maxResults: 3 })
    s.root = s
    const rows = s.rankResults('/home/me/.cache/report\0/home/me/docs/report\0/home/me/report\0/home/me/report\nnotes/\0', 'report')
    assert.deepEqual(Array.from(rows, e => e.path), ['/home/me/report', '/home/me/docs/report', '/home/me/report\nnotes'])
    assert.equal(rows[2].isDir, true)
    assert.equal(s.pretty('/home/me'), '~')
    assert.equal(s.pretty('/home/me/docs'), '~/docs')
    assert.equal(s.pretty('/home/medusa/docs'), '/home/medusa/docs')
})

test('Sensor sweep reads labels, fallback labels and stopped fans without child commands', () => {
    const text = qmlSource('SystemStats.qml').split('id: sensorProc')[1]
    const command = vm.runInNewContext(text.match(/command: (\[[\s\S]*?\])\s+stdout:/)[1])
    const dir = fs.mkdtempSync('/tmp/singularity-sensors-')
    try {
        const chip = path.join(dir, 'hwmon0')
        fs.mkdirSync(chip)
        for (const [name, value] of Object.entries({ name: 'coretemp', temp1_input: '42000',
            temp1_label: 'Package id 0', temp2_input: '38000', fan1_input: '0' }))
            fs.writeFileSync(path.join(chip, name), value + '\n')
        const run = spawnSync('/bin/sh', ['-c', command[2].replace('/sys/class/hwmon', dir)],
            { encoding: 'utf8', env: { PATH: '/nonexistent' } })
        assert.equal(run.status, 0, run.stderr)
        assert.equal(run.stderr, '')
        assert.deepEqual(run.stdout.trim().split('\n'), [
            'T|coretemp|Package id 0|42000', 'T|coretemp|temp2|38000', 'F|coretemp|fan1|0'])
    } finally { fs.rmSync(dir, { recursive: true, force: true }) }
})

test('Recent-file XML accepts attribute order and decodes URI and XML in the right order', () => {
    const s = functions(qmlSource('Files.qml'), {})
    const rows = s.recentEntries(`<xbel>
<bookmark modified='2026-11-12' href='file:///home/me/%26amp%3B.txt'/>
<bookmark href="file://localhost/home/me/A&amp;B.txt" modified="2026-11-11"/>
<bookmark href="file:///home/me/%26amp%3B.txt" modified="2026-11-10"/>
<bookmark href="file://remote/home/me/wrong" modified="2026-11-13"/>
<bookmark href="file:///bad%escape" modified="2026-11-13"/>
</xbel>`)
    assert.deepEqual(Array.from(rows, e => e.path), ['/home/me/&amp;.txt', '/home/me/A&B.txt'])
})

test('Media caches release departed streams and players while preserving recent/live tracks', () => {
    const s = functions(qmlSource('Media.qml'), { outStreams: [{id: 7}], seenTracks: [{title: 'recent'}],
        tabTrack: {7: {title: 'playing'}, 8: {title: 'gone'}}, startedAt: {7: 1, 8: 2},
        trackPos: {recent: {pos: 1}, playing: {pos: 2}, gone: {pos: 3}},
        players: [{dbusName: 'live'}], knownLength: {live: {length: 10}, dead: {length: 20}},
        picked: {dbusName: 'dead'}, lastPlaying: {dbusName: 'dead'} })
    s.pruneTracks()
    assert.deepEqual(Object.keys(s.tabTrack), ['7'])
    assert.deepEqual(Object.keys(s.startedAt), ['7'])
    assert.deepEqual(Object.keys(s.trackPos), ['recent', 'playing'])
    s.prunePlayers()
    assert.deepEqual(Object.keys(s.knownLength), ['live'])
    assert.equal(s.picked, null)
    assert.equal(s.lastPlaying, null)
    for (let i = 0; i < 500; i++) {
        s.trackPos['track'+i] = {pos: 0}
        s.rememberTrack({trackTitle: 'track'+i, metadata: {}})
    }
    assert.equal(s.seenTracks.length, 20)
    assert.equal(Object.keys(s.trackPos).length, 21) // 20 recent plus still-playing stream
    s.outStreams = []
    s.pruneTracks()
    assert.equal(Object.keys(s.tabTrack).length, 0)
    assert.equal(Object.keys(s.startedAt).length, 0)
    assert.equal(Object.keys(s.trackPos).length, 20)
})
