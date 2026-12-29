// The rest of the shell's plain-JS modules: the calculator, time windows, number
// formats, outlines, layouts, Markdown.
//
// Run: python3 tools/check.py js

import { test } from "node:test"
import assert from "node:assert/strict"
import { load } from "./js-harness.mjs"

test("Calc evaluates arithmetic, functions and units", () => {
    const Calc = load("Calc.js")
    const v = (s) => Calc.evaluate(s)
    assert.equal(v("2 + 2 * 3").value, 8)
    assert.equal(v("(2 + 2) * 3").value, 12)
    assert.equal(v("2 ^ 10").value, 1024)
    assert.equal(v("-3 + 5").value, 2)
    assert.equal(v("10 mod 3").value, 1)
    assert.equal(v("50%").value, 0.5)
    assert.equal(v("0x1f").value, 31)
    assert.equal(v("0b1011").value, 11)
    assert.equal(v("1_000 + 1").value, 1001)
    assert.equal(v("sqrt(16)").value, 4)
    assert.ok(Math.abs(v("pi").value - Math.PI) < 1e-12)
    assert.equal(v("2 + 2 =").value, 4)
})

test("Calc refuses anything it doesn't understand", () => {
    const Calc = load("Calc.js")
    for (const s of ["alert(1)", "2 +", "this.x = 1", "Math.max(1,2)", "1 +* 2"])
        assert.equal(Calc.evaluate(s).ok, false, s)
    assert.equal(Calc.evaluate("").ok, false)
})

test("TimeWindow handles plain and overnight windows", () => {
    const TW = load("TimeWindow.js")
    const at = (h, m) => { const d = new Date(2026, 0, 1, h, m); return d }
    assert.equal(TW.contains(9 * 60, 17 * 60, at(12, 0)), true)
    assert.equal(TW.contains(9 * 60, 17 * 60, at(17, 0)), false)
    assert.equal(TW.contains(22 * 60, 7 * 60, at(23, 30)), true)
    assert.equal(TW.contains(22 * 60, 7 * 60, at(6, 59)), true)
    assert.equal(TW.contains(22 * 60, 7 * 60, at(12, 0)), false)
    assert.equal(TW.contains(600, 600, at(10, 0)), false)
})

test("Format picks units from the number", () => {
    const F = load("Format.js")
    assert.equal(F.bytes(250 * 1048576), "250M")
    assert.equal(F.bytes(1.5 * 1073741824), "1.5G")
    assert.equal(F.bytes(512 * 1073741824), "512G")
    assert.equal(F.bytes(-1), "—")
    assert.equal(F.rate(2048), "2 KB/s")
    assert.equal(F.duration(90061), "1d 1h")
    assert.equal(F.duration(3700), "1h 1m")
    assert.equal(F.pct(0.456), "46%")
})

test("ChannelPath snaps near edges and closes its outline", () => {
    const C = load("ChannelPath.js")
    const g = { x0: 100, x1: 300, y0: 0, y1: 30, r: 8 }
    const s = C.snapTo({ x0: 102, x1: 290, y0: 30, y1: 200, r: 8 }, g, 3)
    assert.equal(s.x0, 100)
    assert.equal(s.x1, 290)
    const d = C.outline([g, { x0: 80, x1: 320, y0: 30, y1: 200, r: 10 }], 7, 0)
    assert.match(d, /^M/)
    assert.match(d.trim(), /Z$/)
    assert.doesNotMatch(d, /NaN/)
})

test("Glass tabs: rounded body, rounded neck and connectors, square at a screen edge", () => {
    const G = load("GlassFlyout.js")
    const neck = { x0: 150, x1: 190, top: -20, radius: 8 }
    const mid = G.attachment(360, 240, 100, 1920, 130, 18, false, neck)
    assert.equal(mid.originY, 0)
    assert.equal(mid.cornerLeft, 18)
    assert.equal(mid.cornerRight, 18)
    assert.equal(mid.neck.flareLeft, 18)
    assert.equal(mid.neck.radius, 8)
    const edge = G.attachment(360, 240, 0, 1920, 30, 18, true, { x0: 0, x1: 40, top: -20, radius: 8 })
    assert.equal(edge.cornerLeft, 0)
    assert.equal(edge.originY, 240)
    assert.equal(edge.neck.flareLeft, 0)
    const far = G.attachment(360, 240, 1560, 1920, 330, 18, false, { x0: 320, x1: 360, top: -20, radius: 8 })
    assert.equal(far.cornerRight, 0)
    assert.equal(far.neck.flareRight, 0)
    for (const a of [mid, edge, far, G.attachment(360, 240, 100, 1920, 130, 18, false, null)]) {
        for (const closed of [true, false]) assert.doesNotMatch(G.path(a, closed), /NaN|Infinity|undefined/)
        assert.match(G.path(a, true), / Z$/)
        assert.match(G.path(a, false), / Z$/)
    }
    assert.match(G.path(mid, false), /^M150 -12 /)
    assert.equal(G.attachment(40, 20, 0, 400, 20, 18, false, null).radius, 10)
})

test("VpnConf reads a Proton WireGuard file", () => {
    const V = load("VpnConf.js")
    const conf = "[Interface]\n# NAT-PMP (Port Forwarding) = on\nPrivateKey = k=\nAddress = 10.2.0.2/32\nDNS = 10.2.0.1\n\n"
        + "[Peer]\n# NL#245\nPublicKey = p=\nAllowedIPs = 0.0.0.0/0\nEndpoint = 1.2.3.4:51820\n"
    const s = V.parse("wg-NL-245", conf)
    assert.equal(s.name, "NL#245")
    assert.equal(s.country, "Netherlands")
    assert.equal(s.pf, true)
    assert.equal(s.gateway, "10.2.0.1")
    assert.equal(V.parse("x", conf.replace("# NAT-PMP (Port Forwarding) = on\n", "").replace("# NL#245\n", "")).pf, null)
    assert.equal(V.parse("sc", conf.replace("NL#245", "CH-US#1")).country, "United States")
    assert.equal(V.parse("x", "[Interface]\nPrivateKey = k\n"), null)
})

test("VpnConf.iniSet sets, adds and drops keys", () => {
    const V = load("VpnConf.js")
    const ini = "[BitTorrent]\nSession\\Port=6881\n\n[Preferences]\nGeneral\\Locale=en\n"
    let t = V.iniSet(ini, "BitTorrent", "Session\\Port", "51234")
    assert.match(t, /^Session\\Port=51234$/m)
    t = V.iniSet(t, "BitTorrent", "Session\\Interface", "proton")
    assert.match(t, /\[BitTorrent\]\nSession\\Port=51234\nSession\\Interface=proton\n\n\[Preferences\]/)
    t = V.iniSet(t, "LegalNotice", "Accepted", "true")
    assert.match(t, /\n\n\[LegalNotice\]\nAccepted=true\n$/)
    t = V.iniSet(t, "BitTorrent", "Session\\Interface", null)
    assert.doesNotMatch(t, /Interface/)
    assert.equal(V.iniSet("", "A", "k", "v"), "[A]\nk=v\n")
    assert.equal(V.iniSet(ini, "BitTorrent", "Session\\Port", "6881"), ini)
})

test("WidgetPlacement places, stores and snaps the desktop widgets", () => {
    const P = load("WidgetPlacement.js")
    const a = P.area(2560, 1440, 44, false)
    assert.deepEqual({ ...a }, { x: 0, y: 44, w: 2560, h: 1396 })
    assert.equal(P.area(2560, 1440, 44, true).y, 0)
    const sizes = { clock: { w: 300, h: 150 }, weather: { w: 300, h: 200 }, stats: { w: 300, h: 250 }, music: { w: 300, h: 180 } }
    const none = { fx: -1, fy: -1 }
    // where they start out
    const clock = P.rectOf("clock", none, sizes, a, 48, 16)
    assert.equal(clock.x, 48)
    assert.equal(clock.y + clock.h, 1440 - 48)
    const weather = P.rectOf("weather", none, sizes, a, 48, 16)
    assert.equal(weather.x, 48 + 300 + 16)
    assert.equal(weather.y + weather.h, 1440 - 48)
    const stats = P.rectOf("stats", none, sizes, a, 48, 16)
    assert.equal(stats.x + stats.w, 2560 - 48)
    assert.equal(stats.y, 44 + 48)
    // the note a gap under the stats
    const note = P.rectOf("note", none, { ...sizes, note: { w: 300, h: 150 } }, a, 48, 16)
    assert.equal(note.y, 44 + 48 + 250 + 16)
    assert.equal(note.x + note.w, 2560 - 48)
    // stored as fractions, and back
    const r = { x: 1130, y: 600, w: 300, h: 150 }
    const f = P.fractionsOf(r, a)
    const back = P.rectOf("clock", f, sizes, a, 48, 16)
    assert.equal(back.x, 1130)
    assert.equal(back.y, 600)
    // the far edge stays on the far edge on a smaller screen
    const edge = P.fractionsOf({ x: 2260, y: 1290, w: 300, h: 150 }, a)
    const small = P.rectOf("clock", edge, sizes, P.area(1920, 1080, 44, false), 48, 16)
    assert.equal(small.x + small.w, 1920)
    assert.equal(small.y + small.h, 1080)
    // the middle snaps to the middle line, within reach only
    const s = P.snap({ x: 1135, y: 700, w: 300, h: 150 }, a, 48, 10)
    assert.equal(s.x, 1130)
    assert.deepEqual(JSON.parse(JSON.stringify(s.guides)), [{ dir: "v", at: 1280 }])
    assert.equal(P.snap({ x: 1100, y: 500, w: 300, h: 150 }, a, 48, 10).x, 1100)
    // the margin in from an edge, and never out of the area
    assert.equal(P.snap({ x: 2215, y: 500, w: 300, h: 150 }, a, 48, 10).x, 2212)
    const out = P.snap({ x: -50, y: 10, w: 300, h: 150 }, a, 48, 10)
    assert.equal(out.x, 0)
    assert.equal(out.y, 44)
    // a gap beside another widget, and in line with its top
    const other = [{ x: 400, y: 600, w: 300, h: 150 }]
    const by = P.snap({ x: 712, y: 603, w: 300, h: 150 }, a, 48, 10, other, 16)
    assert.equal(by.x, 716)
    assert.equal(by.y, 600)
})

test("Markdown: fences split out, prose to rich text", () => {
    const M = load("Markdown.js")
    const ink = { text: "#t", strong: "#s", muted: "#m", accent: "#a", codeFill: "#f", codeInk: "#c", rule: "#r" }
    const parts = M.split("Hi\n\n```bash\nls -la\n```\nafter\n```py\nunclosed")
    assert.equal(parts.map(p => p.kind).join(","), "text,code,text,code")
    assert.equal(parts[1].lang, "bash")
    assert.equal(parts[1].code, "ls -la")
    assert.equal(parts[3].code, "unclosed")
    const art = M.split("Look:\n````artifact html My page\n```js\nx\n```\n````\n\n````artifact react Live")
    assert.equal(art.map(p => p.kind).join(","), "text,artifact,artifact")
    assert.deepEqual([art[1].type, art[1].title, art[1].code, art[1].done], ["html", "My page", "```js\nx\n```", true])
    assert.deepEqual([art[2].type, art[2].title, art[2].done], ["react", "Live", false])
    const h = M.html("# Title\n- **a** `x<y`\n  - nested\n1. one\n\n| a | b |\n|---|---|\n| 1 | 2 |", ink)
    assert.match(h, /<b style="color:#s">Title<\/b>/)
    assert.match(h, /<ul><li><b style="color:#s">a<\/b> <span[^>]*background-color:#f[^>]*>&nbsp;x&lt;y&nbsp;<\/span><\/li><ul><li>nested<\/li><\/ul><\/ul><ol><li>one<\/li><\/ol>/)
    assert.match(h, /<th align="left">a<\/th>/)
    assert.match(h, /<td>2<\/td>/)
    assert.match(M.html("see [docs](https://x.y) and *it*", ink), /<a href="https:\/\/x.y" style="color:#a">docs<\/a> and <i>it<\/i>/)
})

test("Mosaic packs tiles densely and walks them with the arrows", () => {
    const M = load("Mosaic.js")
    const r = M.pack([[2, 2], [2, 2], [2, 1], [2, 1], [1, 1], [1, 1], [1, 1]], 6)
    assert.deepEqual(JSON.parse(JSON.stringify(r)), [
        { x: 0, y: 0, w: 2, h: 2 }, { x: 2, y: 0, w: 2, h: 2 }, { x: 4, y: 0, w: 2, h: 1 },
        { x: 4, y: 1, w: 2, h: 1 }, { x: 0, y: 2, w: 1, h: 1 }, { x: 1, y: 2, w: 1, h: 1 }, { x: 2, y: 2, w: 1, h: 1 },
    ])
    // a tile wider than the grid is cut to fit
    assert.equal(M.pack([[9, 1]], 4)[0].w, 4)
    assert.equal(M.step(r, 0, 1, 0), 1)
    assert.equal(M.step(r, 1, 1, 0), 2)
    assert.equal(M.step(r, 2, 0, 1), 3)
    assert.equal(M.step(r, 0, 0, 1), 4)
    // nothing that way: stays put; a tile ok() refuses is passed over
    assert.equal(M.step(r, 0, -1, 0), 0)
    assert.equal(M.step(r, 0, 0, 1, (i) => i !== 4), 5)
})

test("An arrow key goes to the nearest control that way", () => {
    const K = load("KeyMoves.js")
    const r = (x, y, w, h) => ({ x, y, w, h })
    // two tabs, a row with a button in it, a row, and a list off to the side
    const all = [r(0, 0, 50, 20), r(50, 0, 50, 20), r(0, 30, 100, 20), r(80, 32, 16, 16), r(0, 60, 100, 20), r(200, 30, 50, 20)]
    const go = (i, dir) => K.pick(all, all[i], dir)
    assert.equal(go(0, "right"), 1)
    assert.equal(go(1, "left"), 0)
    assert.equal(go(0, "left"), -1)
    assert.equal(go(0, "down"), 2)
    assert.equal(go(1, "down"), 2)
    assert.equal(go(2, "right"), 3)
    assert.equal(go(3, "left"), 2)
    assert.equal(go(3, "down"), 4)
    assert.equal(go(3, "right"), 5)
    assert.equal(go(4, "up"), 2)
    assert.equal(go(4, "down"), -1)
    // the next line, though the one after it is straight below
    assert.equal(K.pick([r(400, 40, 50, 20), r(0, 90, 50, 20)], r(0, 0, 50, 20), "down"), 0)
    assert.equal(K.nearest(all, r(0, 58, 100, 20)), 4)
})

test("process memory and CPU belong to the helper's actual browser", () => {
    const P = load("ProcessGroups.js")
    const rows = P.memoryRows(`10 1 100 zen-bin
11 10 20 forkserver
12 11 600 Isolated Web Co
20 1 200 floorp
21 20 300 WebExtensions
30 1 50 firefox
31 30 70 GPU Process
40 999 40 Isolated Web Co
50 51 5 Web Content
51 50 5 forkserver
12|user|50|600|Isolated Web Co`)
    assert.equal(rows.length, 10)
    const groups = P.group(rows, "memKb")
    const memory = Object.fromEntries(groups.map(r => [r.name, r.memKb]))
    assert.equal(memory.zen, 720)
    assert.equal(memory.floorp, 500)
    assert.equal(memory.firefox, 120)
    assert.equal(memory["Isolated Web Co"], 40)
    assert.equal(memory["Web Content"], 5)
    assert.equal(groups[0].pid, 12)
    // Closing Floorp must remove its group even while Zen keeps running.
    const zenOnly = rows.filter(r => r.pid !== 20 && r.pid !== 21)
    assert.equal(P.group(zenOnly, "memKb").some(r => r.name === "floorp"), false)
    const floorpOnly = rows.filter(r => r.pid === 20 || r.pid === 21)
    assert.equal(P.group(floorpOnly, "memKb")[0].memKb, 500)
    // top's CPU sample uses the separate ps ancestry, including forkservers.
    const sample = [{ pid: 12, user: "user", name: "Isolated Web Co", memKb: 650, cpu: 42 },
        { pid: 21, user: "user", name: "WebExtensions", memKb: 310, cpu: 7 }]
    const cpu = P.group(sample, "cpu", rows)
    assert.equal(cpu[0].name, "zen")
    assert.equal(cpu[0].cpu, 42)
    assert.equal(cpu[0].memKb, 650)
    assert.equal(cpu[1].name, "floorp")
    // A vanished parent must leave an honest helper label, not guess a browser.
    assert.equal(P.group(sample, "cpu", [rows[2]])[0].name, "Isolated Web Co")
})

test('App search preserves prefix priority, usage order, metadata matches and hidden entries', () => {
    const S = load('AppSearch.js')
    const entries = [
        { id: 'b', name: 'Beta', keywords: ['EDITOR'] },
        { id: 'a', name: 'Alpha', genericName: 'Editor' },
        { id: 'e', name: 'Editor', startupClass: 'Code' },
        { id: 'hide', name: 'Hidden' }, { id: 'nodisplay', name: 'Hidden too', noDisplay: true }
    ]
    const index = S.index(entries, ['hide'])
    const frequent = S.order(index, { b: 20, a: 10 })
    const ids = (rows, query) => Array.from(S.search(rows, query), e => e.id)
    assert.deepEqual(ids(frequent, ''), ['b', 'a', 'e'])
    assert.deepEqual(ids(frequent, ' EDIT '), ['e', 'b', 'a'])
    assert.deepEqual(ids(frequent, 'code'), ['e'])
    assert.deepEqual(ids(S.order(index, null), ''), ['a', 'b', 'e'])
    assert.deepEqual(ids(S.order(index, { e: 99 }), ''), ['e', 'a', 'b'])
    assert.deepEqual(ids(frequent, 'hidden'), [])
    assert.equal(S.search(frequent, 'beta')[0], entries[0])
})

test('Browser app labels omit the trailing browser description', () => {
    const S = load('AppSearch.js')
    assert.equal(S.displayName('Zen Browser'), 'Zen')
    assert.equal(S.displayName('Helium Web Browser'), 'Helium')
    assert.equal(S.displayName('Browser'), 'Browser')
    assert.equal(S.displayName('Browser Tools'), 'Browser Tools')
    const entry = { id: 'zen', name: 'Zen Browser' }
    assert.equal(S.search(S.index([entry], []), 'browser')[0], entry)
})

test('Process grouping handles prototype-like names and shared deep ancestry', () => {
    const P = load('ProcessGroups.js')
    const rows = P.memoryRows('1 0 10 constructor\n2 0 10 toString\n3 0 10 __proto__')
    assert.deepEqual(Array.from(P.group(rows, 'memKb'), r => r.name), ['constructor', 'toString', '__proto__'])
    const chain = [{ pid: 1, ppid: 0, name: 'zen', cpu: 0, memKb: 1 }]
    for (let i = 2; i <= 1000; i++) chain.push({ pid: i, ppid: i - 1, name: 'Web Content', cpu: 1, memKb: 1 })
    const groups = P.group(chain.slice().reverse(), 'cpu')
    assert.equal(groups.length, 1)
    assert.equal(groups[0].name, 'zen')
    assert.equal(groups[0].memKb, 1000)
    assert.equal(groups[0].cpu, 999)
})

test("Spread puts windows side by side, inside the area, at one scale", () => {
    const S = load("Spread.js")
    const area = { x: 50, y: 200, w: 1800, h: 900 }
    assert.equal(S.layout([], area, 40, 0.8).length, 0)
    const boxes = [
        { x: 0, y: 0, w: 1920, h: 1200 }, { x: 0, y: 0, w: 1920, h: 1200 }, { x: 900, y: 40, w: 600, h: 900 },
        { x: 100, y: 700, w: 800, h: 300 }, { x: 1400, y: 600, w: 300, h: 500 },
    ]
    for (let n = 1; n <= boxes.length; n++) {
        const at = S.layout(boxes.slice(0, n), area, 40, 0.8)
            .map((s, i) => ({ ...s, r: s.x + boxes[i].w * s.k, b: s.y + boxes[i].h * s.k }))
        assert.equal(at.length, n)
        at.forEach((a, i) => {
            assert.ok(a.k === at[0].k && a.k <= 0.8)
            assert.ok(a.x >= 49.9 && a.y >= 199.9 && a.r <= 1850.1 && a.b <= 1100.1)
            at.slice(i + 1).forEach(b => assert.ok(a.r <= b.x || b.r <= a.x || a.b <= b.y || b.b <= a.y))
        })
    }
    // left stays left
    const two = S.layout([{ x: 960, y: 0, w: 900, h: 1000 }, { x: 0, y: 0, w: 900, h: 1000 }], area, 40, 0.8)
    assert.ok(two[1].x < two[0].x)
})

test("the sidebar's steps run from the first note to the last tool call", () => {
    const S = load("ai/AiSteps.js")
    const row = (kind, o = {}) => Object.assign({ kind, toolId: "", final: false, detail: "" }, o)
    const runs = rows => Array.from(S.find(i => rows[i], rows.length), r => r ? [r.start, r.end, r.steps, r.last, r.done] : null)
    const turn = [row("user"), row("reasoning"), row("assistant"), row("tool", { toolId: "a", detail: "ls" }),
        row("reasoning"), row("tool", { toolId: "b", detail: "pwd" })]
    const working = [2, 5, 3, "pwd", false], done = [2, 5, 3, "pwd", true]
    assert.deepEqual(runs(turn), [null, null, working, working, working, working])
    // text after the last call may be the reply: outside until another call follows
    assert.deepEqual(runs([...turn, row("assistant")])[6], null)
    assert.deepEqual(runs([...turn, row("reasoning"), row("assistant", { final: true })]), [null, null, done, done, done, done, null, null])
    // a stopped turn isn't done, whatever the next one brings
    assert.deepEqual(runs([...turn, row("note"), row("user"), row("assistant", { final: true })])[2], working)
    // a reply alone, or the user's own command, makes no box
    assert.deepEqual(runs([row("user"), row("assistant"), row("tool")]), [null, null, null])
})
