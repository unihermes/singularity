// Tests for the shell's plain-JS modules (services/): the calculator,
// time windows, the app themes, number formats, style resolution, the channel
// outline, and the readers/writers of the Hyprland config's tables and binds.
//
// load() runs each QML JS module as the engine would: pragma stripped,
// imports first, own context, a minimal `Qt` stub.
//
// Run: python3 tools/check.py js

import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import vm from "node:vm"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import { source as qmlSource, functions } from './qml-harness.mjs'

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
    assert.ok(s.cores[0] > 0)
    s.sampling = false
    s.sampleCpu()
    assert.equal(s.corePrev.length, 0)
})

const repo = path.join(path.dirname(fileURLToPath(import.meta.url)), "..")
const services = path.join(repo, "dotfiles/quickshell/.config/quickshell/services")
const hypr = (name) => fs.readFileSync(path.join(repo, "dotfiles/hypr/.config/hypr", name), "utf8")
const looks = hypr("looks.lua"), input = hypr("input.lua")
const binds = fs.readFileSync(path.join(repo, "dotfiles/singularity/.config/singularity/binds.defaults.lua"), "utf8")

// a colour as QML's: channels 0..1, and its hex as a string
const colour = (r, g, b, a = 1) => ({ r, g, b, a, toString: () =>
    "#" + (a < 1 ? [a, r, g, b] : [r, g, b]).map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") })
const Qt = { formatDateTime: (d) => d.toISOString(), rgba: colour,
    lighter: (c, by) => colour(...[c.r, c.g, c.b].map(v => Math.min(1, v * by))),
    darker: (c, by) => colour(...[c.r, c.g, c.b].map(v => v / by)) }
const loaded = {}

function load(name) {
    if (loaded[name]) return loaded[name]
    let src = fs.readFileSync(path.join(services, name), "utf8")
    const ctx = { Qt, Math, Number, String, JSON, Date, Array, Object, RegExp, isFinite, parseInt, parseFloat }
    src = src.replace(/^\.pragma library\s*$/m, "")
    src = src.replace(/^\.import "([^"]+)" as (\w+)\s*$/mg, (_, file, as) => {
        ctx[as] = load(path.join(path.dirname(name), file))
        return ""
    })
    vm.createContext(ctx)
    vm.runInContext(src, ctx, { filename: name })
    return (loaded[name] = ctx)
}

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

test("Styles: leaving Pane puts the bar back at the top", () => {
    const S = load("Styles.js")
    assert.equal(S.stockOf("pane").barPosition, "bottom")
    for (const name of S.order.filter(n => n !== "pane")) {
        assert.equal(S.stockOf(name).barPosition, "top", name)
        assert.equal(S.finish(name).heavyLines, false, name)
    }
    assert.equal(S.finish("glass").shadows, true)
    // a style takes back every part drawn its own way
    for (const name of S.order) {
        assert.equal(S.finish(name).barChips, "auto", name)
        assert.equal(S.finish(name).flyoutAnim, "auto", name)
    }
})

test("SettingsUse hides what a style or another choice leaves idle", () => {
    const S = load("Styles.js"), U = load("SettingsUse.js"), V = load("SettingsValues.js"), I = load("SettingsIndex.js")
    // Settings as picking the style leaves it, with every module but `off` on the bar
    const as = (style, over = {}, off = [], centre = ["clock"]) => {
        const s = { ...V.defaults, ...S.stockOf(style), trayHidden: [], ...over }
        s.widgetVisible = k => !off.includes(k)
        s.widgetOrder = () => centre
        s.dockOn = s.styleOptions.split(",").includes("dock")
        s.islandActive = s.clockIsland && !off.includes("clock")
        return U.unused(s)
    }
    for (const name of S.order) {
        const st = S.get(name), u = as(name)
        assert.equal(!!u.radius, !!st.square, name)
        assert.equal(!!u.shadows, st.shadow === "none", name)
        assert.equal(!!u.heavyLines, !st.lines, name)
        assert.equal(!!u.gradient, !!st.glass, name)
        assert.equal(!!u.dockPosition, !["glass", "ubuntu"].includes(name), name)
        // a style never offers an option that does nothing on its own stock
        for (const o of st.options) assert.ok(!u[o.key || o.id], `${name}: ${o.key || o.id}`)
        // Plain strips every style's
        const p = as(name, { plain: true })
        for (const k of ["shadows", "heavyLines", "gradient", "barStyle"]) assert.ok(p[k], `${name}: ${k}`)
        assert.equal(!!p.levelNumbers, !st.textBar, name)
    }
    assert.ok(as("glass", { styleOptions: "menubar" }).autohide)
    assert.ok(as("channel", {}, ["windows"]).windowStyle)
    assert.ok(as("channel").clockFormat && !as("channel", { clockStyle: "custom" }).clockFormat)
    assert.ok(as("channel").centreAnchor && !as("channel", {}, [], ["clock", "weather"]).centreAnchor)
    assert.ok(as("channel").levelStyle && !as("channel", { clockIsland: false }).levelStyle)
    assert.ok(as("channel", { colourMode: "wallpaper" }).accent && !as("channel").accent)
    // every key is a setting or a style's option, and search skips the idle ones
    const known = new Set([...Object.keys(V.defaults), "trayHidden", ...S.order.flatMap(n => S.get(n).options.map(o => o.key || o.id))])
    const source = fs.readFileSync(path.join(services, "SettingsUse.js"), "utf8")
    const keys = [...source.matchAll(/idle\([^\[]*(?:\["volume"[^\]]*\][^\[]*)?\[([^\]]*)\]\)/g)].flatMap(m => [...m[1].matchAll(/"(\w+)"/g)].map(x => x[1]))
    assert.ok(keys.length > 40)
    for (const k of keys) assert.ok(known.has(k), k)
    for (const e of I.entries) if (e.key) assert.ok(keys.includes(e.key), e.key)
    const pages = [{ id: "appearance", label: "Appearance" }]
    const has = u => I.build(pages, {}, u).some(e => e.label === "Roundness")
    assert.ok(has({}) && !has(as("pane")))
})

test("KeybindGroups keeps sections, action clusters and search filters", () => {
    const B = load("HyprBinds.js"), G = load("KeybindGroups.js")
    const row = (keys, desc, category) => ({ keys, desc, category, command: "cmd", norm: B.normalizeKeys(keys) })
    const a = row("SUPER + A", "Launch", "Launchers")
    const b = row("SUPER + B", "Other", "Launchers")
    const c = row("SUPER + C", "Launch", "Launchers")
    const custom = row("SUPER + D", "Custom", "My section")
    const model = { rows: [a, b, c, custom], categories: [{ name: "Launchers" }, { name: "My section" }] }
    const groups = G.groups(model, "", "")
    assert.deepEqual(Array.from(groups, g => g.name), ["Apps", "My section"])
    assert.deepEqual(Array.from(groups[0].rows, r => r.keys), [a.keys, c.keys, b.keys])
    assert.equal(groups[0].section, "Launchers")
    assert.equal(G.groups(model, "apps", "")[0].rows.length, 3)
    assert.equal(G.groups(model, "", "WIN + A")[0].rows[0], a)
    assert.equal(G.groups(model, "no match", "").length, 0)
    assert.equal(G.groups(null, "", "").length, 0)
})

test("KeybindGroups filters bound presets and reports missing tools", () => {
    const B = load("HyprBinds.js"), P = load("HyprPresets.js"), G = load("KeybindGroups.js")
    const model = B.parse(binds)
    const visible = G.presetGroups(model, "", "", true, {})
    assert.ok(visible.length > 0)
    assert.ok(visible.every(g => g.items.every(i => i.state !== "bound")))
    const all = G.presetGroups(model, "", "", false, {})
    assert.equal(all.reduce((n, g) => n + g.items.length, 0), G.presetTotal())
    assert.equal(all.reduce((n, g) => n + g.bound, 0), G.presetBound(model))
    const item = all.flatMap(g => Array.from(g.items)).find(i => (i.preset.needs || []).length)
    assert.ok(item)
    assert.deepEqual(Array.from(item.missing), Array.from(item.preset.needs))
    const present = Object.fromEntries(P.neededBinaries().map(n => [n, true]))
    assert.ok(G.presetGroups(model, "", "", false, present).every(g => g.items.every(i => !i.missing.length)))
    assert.equal(G.presetGroups(null, "", "", true, {}).length, 0)
})

test("Styles resolve every style, and Pane is square", () => {
    const S = load("Styles.js")
    const base = { radius: 6, barStyle: "full", barHeight: 32, spacing: 100, seeThrough: 100, shadows: true, heavyLines: false }
    for (const name of S.order) {
        const r = S.resolve(Object.assign({ style: name }, base))
        assert.ok(r.frameStyle && r.moduleStyle, name)
        assert.equal(r.barHeight, 32, name)
    }
    assert.equal(S.resolve(Object.assign({ style: "pane" }, base)).radius, 0)
    assert.equal(S.resolve(Object.assign({ style: "channel" }, base)).radius, 6)
    assert.equal(S.resolve(Object.assign({ style: "double" }, base)).flyoutAttach, "flush")
    assert.equal(S.resolve(Object.assign({ style: "double" }, base, { barStyle: "floating" })).flyoutAttach, "floating")
    assert.equal(S.resolve(Object.assign({ style: "glass" }, base)).opacity, 70)
})

test("Ubuntu's dock goes down the left, the rest keep it at the bottom", () => {
    const S = load("Styles.js")
    assert.equal(S.stockOf("ubuntu").dockPosition, "left")
    assert.equal(S.stockOf("glass").dockPosition, "bottom")
    assert.equal(S.finish("ubuntu").styleOptions, "topbar,dock,panel,statuspill,clockpill,corners")
})

test("All styles default to window previews across workspaces", () => {
    const S = load("Styles.js"), V = load("SettingsValues.js")
    assert.equal(V.defaults.altTabStyle, "previews")
    assert.equal(V.defaults.altTabScope, "all")
    for (const name of S.order) {
        assert.equal(S.stockOf(name).altTabStyle, "previews", name)
        assert.equal(S.stockOf(name).altTabScope, "all", name)
    }
})

test("Styles: new defaults reset layout and retain their frame and control families", () => {
    const S = load("Styles.js")
    const expected = { rail: ["ruled", "outline"],
        capsule: ["none", "bare"], bevel: ["bevel", "outline"] }
    for (const [name, [frame, modules]] of Object.entries(expected)) {
        assert.ok(S.order.includes(name), name)
        const stock = S.stockOf(name), resolved = S.resolve(stock)
        assert.equal(resolved.frameStyle, frame, name)
        assert.equal(resolved.moduleStyle, modules, name)
        assert.equal(resolved.controlStyle, name === "capsule" ? "solid" : name, name)
        assert.equal(stock.barStyle, name === "capsule" ? "islands" : "full", name)
        assert.equal(stock.edgeGap, name === "capsule" ? 10 : 0, name)
        assert.equal(stock.barPosition, "top", name)
        assert.equal(stock.styleOptions, "order", name)
        const plain = S.resolve({ ...stock, plain: true })
        assert.equal(plain.shadow, "none", name)
        assert.equal(plain.moduleStyle, "bare", name)
        assert.equal(plain.flyoutAttach, "flush", name)
        const overridden = S.resolve({ ...stock, barChips: "outline", flyoutAnim: "fade", shadows: false })
        assert.equal(overridden.moduleStyle, "outline", name)
        assert.equal(overridden.flyoutAnim, "fade", name)
        assert.equal(overridden.shadow, "none", name)
    }
    // Terminal: slightly rounded all over, Pane's controls, nothing animated
    const term = S.stockOf("terminal"), tui = S.resolve(term)
    assert.equal(tui.radius, 4)
    assert.equal(tui.evenCorners, true)
    assert.equal(tui.controlStyle, "pane")
    assert.equal(tui.flyoutAnim, "none")
    assert.equal(tui.shadow, "none")
    assert.equal(term.headingMark, "shape-brackets")
    assert.equal(term.windowAnim, "none")
    assert.ok(!S.order.includes("notch"))
    // Pane is the Windows 10 take: a square taskbar along the bottom
    const pane = S.stockOf("pane"), win10 = S.resolve(pane)
    assert.equal(win10.radius, 0)
    assert.equal(win10.moduleStyle, "taskbar")
    assert.equal(pane.barPosition, "bottom")
    assert.equal(pane.styleOptions, "taskbar")
    // Glass is the macOS take: a menu bar with a Dock
    const mac = S.stockOf("glass")
    assert.equal(S.resolve(mac).moduleStyle, "bare")
    assert.equal(mac.styleOptions.split(",").includes("dock"), true)
    assert.equal(mac.styleOptions.split(",").includes("menubar"), true)
    assert.equal(S.resolve(S.stockOf("bevel")).shadow, "hard")
    // Moving away from Capsule restores a full bar with no island gap.
    assert.equal(S.stockOf("channel").barStyle, "full")
    assert.equal(S.stockOf("channel").edgeGap, 0)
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

test("HyprTables reads hl.config fields", () => {
    const T = load("HyprTables.js")
    const deco = T.readConfig(looks, ["decoration"])
    assert.ok(deco && deco.dim_strength && deco.dim_strength.editable)
    assert.equal(T.readInput(input).fields.kb_layout.value, "us")
    assert.equal(T.readConfig(looks, ["no_such_table"]), null)
})

test("HyprBinds parses the real config and round-trips an edit", () => {
    const B = load("HyprBinds.js")
    const model = B.parse(binds)
    assert.ok(model.rows.length > 20)
    assert.ok(model.rows.some((r) => r.editable))
    const row = model.rows.find((r) => r.editable && r.isExec)
    const removed = B.removeBind(model, row)
    assert.equal(B.parse(removed).rows.length, model.rows.length - 1)
})

test("HyprBinds.mergeDefaults adds only the binds new in the defaults", () => {
    const B = load("HyprBinds.js")
    const head = 'local mod = "SUPER"\n-- --- Apps ---\nhl.bind(mod .. " + Q", hl.dsp.exec_cmd("kitty"))  -- Terminal\n'
    const seen = head + 'hl.bind(mod .. " + E", hl.dsp.exec_cmd("files"))  -- Files\n'
    const fresh = seen + 'hl.bind(mod .. " + B", hl.dsp.exec_cmd("browser"))  -- Browser\n'
        + 'hl.bind(mod .. " + M", hl.dsp.exec_cmd("mail"))  -- Mail\n'
        + 'hl.bind(mod .. " + V", hl.dsp.exec_cmd("volume"))  -- Volume\n'
        + '\n-- --- Claude ---\n-- the sidebar\nhl.bind(mod .. " + I", hl.dsp.exec_cmd("qs ipc call claude toggle"))  -- Claude\n'
    // E removed on purpose, M's key taken, V's action moved to a combo of its own
    const mine = head + 'hl.bind(mod .. " + M", hl.dsp.exec_cmd("music"))  -- Music\n'
        + 'hl.bind(mod .. " + F12", hl.dsp.exec_cmd("volume"))  -- Volume\n'
    const r = B.mergeDefaults(mine, fresh, seen)
    assert.deepEqual(Array.from(r.added, (x) => x.keys), ["SUPER + B", "SUPER + I"])
    assert.deepEqual(Array.from(r.skipped, (x) => x.keys), ["SUPER + M", "SUPER + V"])
    assert.match(r.src, /"volume"\)\)  -- Volume\nhl\.bind\(mod \.\. " \+ B"/)
    assert.match(r.src, /\n\n-- --- Claude ---\n-- the sidebar\nhl\.bind\(mod \.\. " \+ I"/)
    assert.doesNotMatch(r.src, /files/)
    // the file's own lines all stay, unchanged and in order; only whole lines are added
    const own = mine.split("\n").filter((l) => l !== "")
    const kept = r.src.split("\n").filter((l) => own.includes(l))
    assert.deepEqual(kept, own)
    // a first run, with nothing seen, brings back every default the file lacks
    assert.equal(B.mergeDefaults(mine, fresh, "").added.length, 3)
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

test("Settings search excludes lid controls without lid hardware", () => {
    const index = load("SettingsIndex.js")
    const pages = [{ id: "power", label: "Battery & Idle", icon: "", blurb: "Profile, idle and sleep" }]
    for (const capabilities of [undefined, { lid: false }]) {
        const desktop = index.build(pages, capabilities)
        assert.equal(desktop.filter(e => e.section === "Lid").length, 0)
        assert.equal(index.search(desktop, "lid").length, 0)
        assert.ok(index.search(desktop, "hibernate").length > 0)
    }
    const laptop = index.build(pages, { lid: true })
    assert.equal(laptop.filter(e => e.section === "Lid").length, 3)
    assert.ok(index.search(laptop, "lid closes").length > 0)
})

test("Settings search follows hardware capabilities independently of profile", () => {
    const index = load("SettingsIndex.js")
    const pages = ["power", "input", "lockscreen"].map(id => ({ id, label: id, icon: "" }))
    const absent = index.build(pages, {})
    for (const label of ["Charging", "Dim the screen", "Suspend on battery", "Tap to click", "Unlock with a fingerprint"])
        assert.ok(!absent.some(e => e.label === label), label)
    const attached = index.build(pages, { touchpad: true, fingerprint: true, backlight: true, battery: true, charging: true })
    for (const label of ["Charging", "Dim the screen", "Suspend on battery", "Tap to click", "Unlock with a fingerprint"])
        assert.ok(attached.some(e => e.label === label), label)
    assert.ok(!attached.some(e => e.section === "Lid"))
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

test("Settings defaults, looks and styles obey their choices and bounds", () => {
    const V = load("SettingsValues.js"), L = load("Looks.js"), S = load("Styles.js")
    const validate = (values, label) => {
        for (const [key, value] of Object.entries(values)) {
            assert.equal(V.stored(key, value), value, `${label}.${key}: ${value}`)
        }
    }
    validate(V.defaults, 'defaults')
    for (const [name, look] of Object.entries(L.looks)) validate(look.settings, `look ${name}`)
    for (const [name, look] of Object.entries(L.looks)) validate(look.light.settings, `light look ${name}`)
    for (const name of S.order) validate(S.stockOf(name), `style ${name}`)
    for (const key of Object.keys(V.limits)) assert.equal(typeof V.defaults[key], 'number', key)
    for (const key of Object.keys(V.choices)) {
        if (key === 'density') continue // derived from three primitive dimensions
        assert.ok(key in V.defaults, key)
        assert.ok(V.choices[key].length > 0, key)
        assert.equal(new Set(V.choices[key]).size, V.choices[key].length, key)
    }
    const qml = fs.readFileSync(path.join(services, 'Settings.qml'), 'utf8')
    const declared = [...qml.matchAll(/property (?:string|int|bool) (\w+): Values\.defaults\.(\w+)/g)]
    for (const [, key, ref] of declared) {
        assert.equal(key, ref)
        assert.ok(key in V.defaults, key)
    }
    assert.equal(declared.length, Object.keys(V.defaults).length)
    // Installed choices must also accept the declared stock names.
    assert.ok(L.order.includes(V.defaults.look))
    assert.ok(S.order.includes(V.defaults.style))
    assert.ok(L.fonts.includes(V.defaults.systemFontFamily))
})

test("Every look has a readable dark and light half, with wallpapers that exist", () => {
    const L = load("Looks.js")
    const images = fs.readdirSync(path.join(services, "../../../../../wallpapers"), { recursive: true })
        .map(file => path.basename(file))
    const C = load("Contrast.js")
    const rgb = hex => ({ r: parseInt(hex.slice(1, 3), 16) / 255, g: parseInt(hex.slice(3, 5), 16) / 255, b: parseInt(hex.slice(5, 7), 16) / 255 })
    const lum = hex => C.luminance(rgb(hex)), contrast = (a, b) => C.ratio(rgb(a), rgb(b))
    for (const name of L.order) for (const variant of ["dark", "light"]) {
        const look = L.shade(name, variant), p = look.palette, label = `${name} ${variant}`
        assert.equal(lum(p.base) > lum(p.text), variant === "light", label)
        assert.equal(look.settings.accent, look.accent, label)
        assert.deepEqual(Object.keys(p), Object.keys(L.looks[name].palette), label)
        if (variant === "light") {
            for (const [role, least] of [["text", 5.5], ["bright", 7], ["subtext", 4]])
                assert.ok(contrast(p[role], p.bar) >= least, `${label} ${role}: ${contrast(p[role], p.bar)}`)
            for (const c of [look.accent, look.good, look.alert])
                assert.ok(contrast(c, p.panel) >= 3, `${label} ${c}: ${contrast(c, p.panel)}`)
        }
        // as Theme draws them: main text on every ground, dim text and the
        // status hues once Theme.readable() has lifted them, marks at 3
        for (const ground of ["bar", "panel", "surface", "overlay"])
            assert.ok(contrast(p.text, p[ground]) >= C.text, `${label} text on ${ground}`)
        const grounds = [rgb(p.bar), rgb(p.panel)]
        for (const c of [p.subtext, look.good, look.alert]) {
            const lifted = C.readable(rgb(c), rgb(p.bright), grounds, C.text)
            for (const g of grounds) assert.ok(C.ratio(lifted, g) >= C.text, `${label} ${c}`)
        }
        assert.ok(contrast(look.accent, p.panel) >= 3, `${label} accent`)
        assert.ok(look.wallpaper && images.includes(look.wallpaper), label)
    }
})

test("A colour is lifted only when it doesn't read", () => {
    const C = load("Contrast.js")
    const grey = v => ({ r: v, g: v, b: v }), white = grey(1), black = grey(0)
    assert.equal(Math.round(C.ratio(white, black)), 21)
    assert.deepEqual({ ...C.readable(grey(0.8), white, [black], 4.5) }, grey(0.8))
    const lifted = C.readable(grey(0.3), white, [black], 4.5)
    assert.ok(C.ratio(lifted, black) >= 4.5 && lifted.r < 0.6)
    assert.ok(C.ratio(C.readable(grey(0.7), black, [white], 4.5), white) >= 4.5)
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

test("Every installed font is listed once, by its own name", () => {
    const L = load("Looks.js")
    const found = L.parseFonts([
        "Terminess Nerd Font\t/f/T-Regular.ttf", "Terminess Nerd Font\t/f/T-Bold.ttf",
        "Terminess Nerd Font Mono\t/f/TM.ttf", "Terminess Nerd Font\t/f/T-Bold.ttf", "Foo-Bar Sans\t/f/a b.otf", 'Bad"Name\t/f/x.ttf', "",
    ].join("\n"))
    assert.deepEqual(JSON.parse(JSON.stringify(found)), {
        "Foo-Bar Sans": ["/f/a b.otf"],
        "Terminess Nerd Font": ["/f/T-Bold.ttf", "/f/T-Regular.ttf"],
    })
    assert.equal(L.fontLabel("Terminess Nerd Font"), "Terminus")
    assert.equal(L.fontLabel("Lilex Nerd Font"), "Lilex")
})

test("Settings reject invalid numeric edits and repair invalid stored values", () => {
    const V = load("SettingsValues.js")
    assert.equal(V.clamp('radius', -100), 0)
    assert.equal(V.clamp('radius', 999), 14)
    assert.equal(V.clamp('radius', 3.6), 4)
    for (const value of [NaN, Infinity, -Infinity, undefined, null, '5']) {
        assert.equal(V.clamp('radius', value), undefined)
        assert.equal(V.stored('radius', value), V.defaults.radius)
    }
    assert.equal(V.clamp('unknown', 5), undefined)
    assert.equal(V.stored('notifPositionX', 'typo'), 'right')
    assert.equal(V.stored('weekStart', 3), 1)
    assert.equal(V.stored('replaySeconds', 1000), 600)
    assert.equal(V.stored('fontFamily', 'A font currently uninstalled'), 'A font currently uninstalled')
    assert.equal(V.stored('cursorTheme', 'A theme currently uninstalled'), 'A theme currently uninstalled')
})


// Runs Lua against the real window-*.lua modules, on tools/window-harness.lua's
// synchronous stand-in for Hyprland, with a temporary HOME and runtime dir.
function runWindowLua(body) {
    const home = fs.mkdtempSync(path.join(os.tmpdir(), "singularity-windows-"))
    try {
        const result = spawnSync("lua", ["-"], { cwd: repo, encoding: "utf8", input: body,
            env: { ...process.env, HOME: home, XDG_RUNTIME_DIR: home } })
        assert.equal(result.status, 0, result.error?.message || result.stderr || result.stdout)
    } finally { fs.rmSync(home, { recursive: true, force: true }) }
}

test("Window sizing keeps geometry, restore and directional commands consistent", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local G = H.G
local function near(a, b) assert(math.abs(a - b) < 0.00001, tostring(a) .. " != " .. tostring(b)) end
local function same(a, b)
    for k, v in pairs(b) do near(a[k], v) end
end
local mon = { id = 1, x = -1920, y = 100, width = 3840, height = 2160, scale = 2,
    reserved = { top = 32, bottom = 8 } }
local area = G.area(mon, { left = 10, right = 10, top = 10, bottom = 10 }, 24)
same(area, { x = -1910, y = 166, w = 1900, h = 996 })
local custom = { fx = 0.2, fy = 0.1, fw = 0.3, fh = 0.7 }
same(G.shape(G.rect(area, custom), area), custom)
local other = G.area({ x = 0, y = -200, width = 1440, height = 2560, scale = 1.25 })
same(G.shape(G.rect(other, custom), other), custom)
local bounded = G.rect(other, { fx = -1, fy = 3, fw = 2, fh = 0.5 })
near(bounded.x, other.x)
near(bounded.y + bounded.h, other.y + other.h)
near(bounded.w, other.w)
assert(G.area(mon, { left = 9000, bottom = 9000 }).w == 1)
local nextShape, changed = G.step(custom, 1)
assert(changed)
near(nextShape.fh, 0.85)
near(nextShape.fw / nextShape.fh, custom.fw / custom.fh)
near(nextShape.fx + nextShape.fw / 2, custom.fx + custom.fw / 2)
local filled, didFill = G.step(nextShape, 1)
assert(filled == nil and didFill)
local _, didGrow = G.step(nil, 1)
assert(not didGrow)
local smallest = G.centred(0.55)
local _, didShrink = G.step(smallest, -1)
assert(not didShrink)
near(G.step(nil, -1).fw, 0.85)
local edge = G.step({ fx = 0.7, fy = 0.3, fw = 0.3, fh = 0.7 }, 1)
near(edge.fx + edge.fw, 1)
near(edge.fy + edge.fh, 1)

-- The real sizing commands on a synchronous compositor double.
local W = H.load()
H.gaps = { left = 10, right = 10, top = 10, bottom = 10 }
local active, state
local function reset(floating, monocle)
    H.windows, H.dispatched, H.timers = {}, {}, {}
    W.windowState = {}
    active = H.window({ address = "test", class = "test", floating = floating, monitor = mon,
        tags = monocle and { "monocle" } or {}, at = { x = -1500, y = 300 }, size = { x = 600, y = 500 } })
    H.active = active
    state = W.stateOf("test")
end
local function fitted(win, a) return G.fitted(H.rect(win), a) end
for _, monocle in ipairs({ false, true }) do
    reset(true, monocle)
    local initial = W.shapeOf(active, mon)
    stepWindowSize(1)
    local stepped = W.shapeOf(active, mon)
    assert(math.abs(stepped.fw / stepped.fh - initial.fw / initial.fh) < 0.002)
    initial = stepped
    toggleMaximize()
    same(state.lastShape, initial)
    assert(fitted(active, G.area(mon, H.gaps)))
    toggleMaximize()
    local back = W.shapeOf(active, mon)
    for k, v in pairs(initial) do assert(math.abs(back[k] - v) < 0.002) end
    -- Fill, change monitor, restore: both types preserve fractional geometry.
    toggleMaximize()
    active.monitor = { id = 2, x = 0, y = 0, width = 2560, height = 1440, scale = 1 }
    local target = G.area(active.monitor, H.gaps)
    W.applyRect(active, target)
    toggleMaximize()
    local restored = G.rect(target, initial)
    assert(math.abs(active.size.x - restored.w) <= 1)
    assert(math.abs(active.size.y - restored.h) <= 1)
end
-- The compositor keeps moving a dragged window after the workspace event.
-- Both filled types must re-fit again once that movement settles.
for _, monocle in ipairs({ false, true }) do
    reset(true, monocle)
    active.tags[#active.tags + 1] = "filled"
    active.monitor = { id = 2, x = 0, y = 0, width = 2560, height = 1440, scale = 1.25 }
    -- It can land in an open scratchpad.
    W.onMoveToWorkspace(active, { special = true, monitor = active.monitor })
    assert(state.refilling)
    active.at = { x = 120, y = 200 }
    H.flush(6)
    assert(not state.refilling)
    assert(fitted(active, G.area(active.monitor, H.gaps)))
end
reset(true, false)
-- Resizing may move the origin: applyRect must read it again.
H.resizeShift = 7
local target = H.rect(active)
W.applyRect(active, target)
assert(#H.dispatched == 0)
target.w = target.w + 100
W.applyRect(active, target)
assert(H.dispatched[1].name == "resize" and H.dispatched[2].name == "move")
near(active.at.x, target.x)
-- Near-full custom geometry stays custom instead of snapping at 94%.
local nearFull = G.rect(G.area(mon, H.gaps), G.centred(0.96))
W.applyRect(active, nearFull)
assert(W.shapeOf(active, mon) ~= nil)
local kind = W.screenKind(G.area(mon, H.gaps))
state.popoutKey = "test-popup"
active.tags[#active.tags + 1] = "popout"
W.rememberPopout(active)
assert(W.sizes["test-popup"][kind].fw > 0.95)
for key in pairs(W.sizes) do W.sizes[key] = nil end
W.applyRect(active, G.area(mon, H.gaps))
W.rememberPopout(active)
assert(next(W.sizes) == nil)
reset(false, false)
stepWindowSize(1)
assert(active.fullscreen == 1)
stepWindowSize(1)
assert(active.fullscreen == 1 and #H.dispatched == 1)
stepWindowSize(-1)
assert(active.fullscreen == 0 and state.small)
stepWindowSize(-1)
assert(active.fullscreen == 0 and #H.dispatched == 2)
active.fullscreen = 2
stepWindowSize(1)
stepWindowSize(-1)
assert(active.fullscreen == 2 and #H.dispatched == 2)
`)
});

test("autostart tray holds expire, recover refused closes, and leave existing windows alone", () => {
    const script = `
local windows, timers, rules, moves = {}, {}, {}, {}
local workspace = { id = 2 }
hl = {
    get_windows = function() return windows end,
    get_active_workspace = function() return workspace end,
    window_rule = function(spec)
        spec.enabled = true
        function spec:set_enabled(on) self.enabled = on end
        table.insert(rules, spec)
        return spec
    end,
    timer = function(fn, opts) table.insert(timers, { fn = fn, delay = opts.timeout }) end,
    dsp = { window = { move = function(opts) return opts end } },
    dispatch = function(opts) table.insert(moves, opts) end,
}
local function loadModule()
${hypr("autostart-tray.lua")}
end
local tray = loadModule()
tray.start("unknown")
assert(#rules == 0)
windows = {{ class = "Spotify" }}
tray.start("spotify")
assert(#rules == 0)
windows = {}
tray.start("spotify")
assert(#rules == 1 and rules[1].workspace == "special:autostart-spotify silent")
assert(rules[1].no_focus and timers[1].delay == 65000)
tray.start("spotify")
assert(#rules == 1)
windows = {
    { address = "0x1", workspace = { name = "special:autostart-spotify" } },
    { address = "0x2", workspace = { name = "2" } },
}
tray.finish("spotify")
assert(not rules[1].enabled and #moves == 0)
assert(timers[2].delay == 1000)
workspace = { id = 3 }
timers[2].fn()
assert(#moves == 1 and moves[1].workspace == 3 and moves[1].window == "address:0x1")
assert(moves[1].follow == false)
-- The old timeout cannot release a subsequent startup hold.
windows = {}
tray.start("spotify")
timers[1].fn()
assert(rules[2].enabled)
-- A launcher that dies still gets automatic recovery.
timers[3].fn()
assert(not rules[2].enabled)
windows = {{ address = "0x3", workspace = { name = "special:autostart-spotify" } }}
workspace = { special = true }
timers[4].fn()
assert(moves[2].workspace == 3)
-- A config reload recovers stale special workspaces, without touching others.
workspace = { id = 4 }
loadModule()
assert(#moves == 3 and moves[3].workspace == 4)
`
    const result = spawnSync("lua", ["-"], { input: script, encoding: "utf8" })
    assert.equal(result.status, 0, result.stderr || result.error?.message)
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

test("autostart releases holds after a tray close, native hidden startup, or timeout", () => {
    const source = fs.readFileSync(path.join(repo, "dotfiles/singularity/.config/singularity/autostart.sh"), "utf8")
        .split('case ${1:-run} in')[0]
    for (const mode of ["window", "hidden", "timeout"]) {
        const script = source + `
declare -A tray_keys=([10]=spotify)
sleep() { :; }
sid() { printf 10; }
busctl() {
    [[ '${mode}' == timeout ]] && return 1
    if [[ $* == *GetConnectionUnixProcessID* ]]; then printf 'u %s' "$$"
    else printf 'as 1 ":1.77/Item"'; fi
}
hyprctl() {
    if [[ $1 == clients ]]; then
        [[ '${mode}' != window ]] || printf 'Window abc -> test:\\n\\tpid: %s\\n' "$$"
    else printf '%s\\n' "$*" >> "$TEST_CALLS"; fi
}
to_tray 10
`
        const dir = fs.mkdtempSync("/tmp/singularity-autostart-test-")
        try {
            const calls = path.join(dir, "calls")
            const result = spawnSync("bash", ["-s"], {
                input: script, encoding: "utf8", env: { ...process.env, TEST_CALLS: calls },
            })
            assert.equal(result.status, 0, result.stderr)
            const output = fs.readFileSync(calls, "utf8")
            assert.match(output, /finish\("spotify"\)/)
            assert.equal(output.includes("window.close"), mode === "window")
        } finally {
            fs.rmSync(dir, { recursive: true, force: true })
        }
    }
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


test("Dwindle enables hover focus and preserves child popouts across layout changes", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
W.setMonocle(H.ws, false)
local owner = H.window({ address = "owner", pid = 1 })
local function child(tags, class)
    return H.window({ address = "c" .. #H.windows, class = class or "app", pid = 1, tags = tags })
end
for _, tags in ipairs({ { "popout*" }, { "popout", "rule-float" }, { "menu" } }) do
    for _, target in ipairs({ false, true }) do W.setWindowMonocle(child(tags), target) end
end
assert(#H.dispatched == 0, "dialogs must keep floating through layout switches")
W.setWindowMonocle(child({ "rule-float" }), false)
assert(H.dispatched[1].name == "float" and H.dispatched[1].args.action == "disable")
W.applyLayoutRules()
assert(H.config.input.follow_mouse == 1)
W.setMonocle(H.ws, true)
W.applyLayoutRules()
assert(H.config.input.follow_mouse == 2)

-- The popup gates: which new windows are held to their owner as popouts.
W.setMonocle(H.ws, false)
local function popup(class, floating, tags)
    local win = child(tags or {}, class)
    win.floating = floating
    W.holdPopup(win)
    return H.has(win, "from_owner")
end
assert(popup("app", true))
assert(not popup("app", false))
assert(not popup("firefox", false))
assert(not popup("firefox", true))
assert(popup("firefox", true, { "modal", "popout" }))
assert(not popup("app", true, { "app-opened" }))
`)
});


test("Maximizing a hidden window brings it back, filled and tagged", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
local area = W.fillArea({}, H.mon)
for name, ask in pairs({
    key = function() toggleMaximize() end,
    step = function() stepWindowSize(1) end,
    app = function(w) w.fullscreen = 1; W.unflagFloating(w) end,
}) do
    H.windows, H.timers, W.windowState = {}, {}, {}
    local w = H.window({ address = "h" .. name, at = { x = area.x, y = area.y }, size = { x = area.w, y = area.h } })
    H.active = w
    toggleMinimize()
    H.flush()
    assert(w.at.y > area.y + area.h, name .. ": hidden")
    ask(w)
    H.flush()
    assert(W.isFitted(w, area), name .. ": back in place")
    assert(not W.stateOf(w.address).minimized, name .. ": no longer hidden")
    assert(H.has(w, "filled"), name .. ": tagged filled")
end
`)
})

test("An app's key brings back its hidden window, and one launched over the scratchpad opens on top", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
H.load()
hl.dsp.exec_cmd = function(cmd) return { kind = "exec", name = "exec", args = {}, cmd = cmd } end
for _, name in ipairs({ "platform", "displays", "env", "autostart", "looks", "input", "overrides", "binds", "lid-input", "windows" }) do
    package.loaded[name] = {}
end
package.loaded["game-keys"] = function() end
package.loaded["shared"].cmdOf = {}
dofile("dotfiles/hypr/.config/hypr/hyprland.lua")
local W = require("window-core")
local press = hl.dsp.exec_cmd("thunar")

local w = H.window({ address = "files", class = "thunar" })
H.active = w
press()
assert(H.count("exec") == 0 and H.count("focus") == 0, "already in front: nothing to do")
toggleMinimize()
H.flush()
assert(W.stateOf("files").minimized, "hidden, still focused")
press()
H.flush()
assert(not W.stateOf("files").minimized and w.at.y == 100, "back in place")
assert(H.count("exec") == 0, "not run again")

local scratch = { id = -98, name = "special:scratchpad", special = true, monitor = H.mon }
H.mon.active_special_workspace = scratch
local new = H.window({ address = "new", class = "thunar", pid = 2, workspace = scratch })
H.active, H.dispatched = new, {}
W.launchOutOfScratchpad(new)
local last = H.dispatched[#H.dispatched]
assert(H.count("toggle_special") == 1 and last.name == "bring_to_top", "raised after the scratchpad closes")
`)
})

test("An app's window opened under its splash reopens as it was last left", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
require("windows")
local area = W.fillArea({}, H.mon)
local n = 0
local function launch(entry, tags)
    n = n + 1
    W.sizes.discord = entry and { normal = entry } or nil
    H.windows, H.timers = {}, {}
    local splash = H.window({ address = "splash" .. n, class = "discord", title = "Discord Updater", pid = n,
        size = { x = 300, y = 350 } })
    H.active = splash
    H.hooks["window.open"](splash)
    local main = H.window({ address = "main" .. n, class = "discord", title = "Discord", pid = n, tags = tags or {} })
    H.active = main
    H.hooks["window.open"](main)
    assert(H.has(main, "popout"), "held while the splash is up")
    splash.mapped = false
    H.hooks["window.close"](splash)
    assert(H.has(main, "monocle") and not H.has(main, "popout"), "the app's main window")
    return main
end
local main = launch({ fill = true })
assert(W.isFitted(main, area), "filled")
H.active = main
W.stateOf(main.address).openedAt = 0
W.rememberWindow(main)
assert(W.sizes.discord.normal.fill, "still remembered as filled")
assert(launch({ fullscreen = true }).fullscreen == 2, "fullscreen")
main = launch({ fx = 0.1, fy = 0.1, fw = 0.5, fh = 0.6 }, { "rule-fill*" })
assert(math.abs(main.size.x - area.w * 0.5) < 2 and math.abs(main.size.y - area.h * 0.6) < 2, "its shape, over Fills")
assert(W.isFitted(launch(nil, { "rule-fill*" }), area), "a Fills app's first time")
`)
})

test("Window rules are switched only on a change", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
W.applyLayoutRules()
local config, switches = H.config, H.monocleRule.switches
W.applyLayoutRules()
assert(H.config == config and H.monocleRule.switches == switches, "same layout: nothing set again")
W.setMonocle(H.ws, false)
W.applyLayoutRules()
assert(H.config.input.follow_mouse == 1 and not H.monocleRule.enabled, "dwindle")
`)
})

test("A filled window made fullscreen is still filled after another window had focus", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
local area = W.fillArea({}, H.mon)
local w = H.window({ address = "full", tags = { "monocle", "filled" }, fullscreen = 2, fullscreen_client = 2,
    at = { x = 0, y = 0 }, size = { x = 1920, y = 1080 } })
local other = H.window({ address = "other", tags = { "monocle" } })
local function focus(win)
    H.active = win
    W.onFocusLeave()
    W.onFocus()
    W.yieldFullscreen()
    W.onFocusBorder()
end
focus(w)
focus(other)
assert(w.fullscreen == 0 and H.has(w, "filled"), "gives way, still filled")
assert(w.fullscreen_client == 2 and w.sync_fullscreen, "the app's own fullscreen still counts")
focus(w)
assert(w.fullscreen == 2 and H.has(w, "filled"), "fullscreen again, still filled")
w.fullscreen, w.at, w.size = 0, { x = area.x, y = area.y }, { x = area.w, y = area.h }
W.onFocusBorder()
assert(H.has(w, "filled"))
`)
})

test("A fullscreen window can be hidden, and hidden ones come back on a monitor that's there", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
local w = H.window({ address = "full", tags = { "monocle" }, fullscreen = 2, fullscreen_client = 2 })
H.active = w
for _, press in ipairs({ toggleMinimize, singularityShowDesktop }) do
    press()
    H.flush()
    assert(w.at.y > H.mon.height / H.mon.scale, "off the screen")
    assert(w.sync_fullscreen, "the app's own fullscreen still counts")
    press()
    H.flush()
    assert(w.fullscreen == 2 and not W.stateOf("full").minimized, "back, and fullscreen again")
end

-- hidden or parked on a monitor since unplugged
local gone = { id = 2, name = "HDMI-1", x = 1920, y = 0, width = 2560, height = 1440, scale = 1, reserved = {} }
local function onScreen(win)
    return win.at.x >= 0 and win.at.y >= 0 and win.at.x + win.size.x <= 1920 and win.at.y + win.size.y <= 1080
end
for _, tags in ipairs({ { "monocle" }, { "monocle", "filled" } }) do
    H.windows, H.timers, W.windowState = {}, {}, {}
    local fills = tags[2] ~= nil
    local area = W.fillArea({}, gone)
    local m = H.window({ address = "m", tags = tags, monitor = gone,
        at = fills and { x = area.x, y = area.y } or { x = 2600, y = 400 },
        size = fills and { x = area.w, y = area.h } or { x = 900, y = 700 } })
    H.active = m
    toggleMinimize()
    H.flush()
    m.monitor = H.mon
    toggleMinimize()
    H.flush()
    assert(onScreen(m), "a minimized window comes back on screen")
    assert(W.isFitted(m, W.fillArea({}, H.mon)) == fills, "filled only if it was")
end
H.windows, H.timers, W.windowState = {}, {}, {}
local p = H.window({ address = "p", tags = { "monocle" }, at = { x = 2600, y = 2000 } })
W.stateOf("p").parked = { x = 2600, y = 400, w = 600, h = 500 }
H.active = p
W.onFocusUnpark()
H.flush()
assert(onScreen(p), "a parked window comes back on screen")
`)
})

test("A shut lid turns off the built-in input devices and no others", () => {
    const result = spawnSync("lua", ["-"], { cwd: repo, encoding: "utf8", input: String.raw`
package.loaded.shared = { allows = function() return true end }
local lid, enabled, binds = "open", {}, {}
io.popen = function() return { read = function() return "state: " .. lid end, close = function() end } end
io.open = function()
    local lines = { "I: Bus=0011 Vendor=0001", 'N: Name="AT Translated Set 2 keyboard"',
        "I: Bus=0018 Vendor=0488", 'N: Name="VEN_0488:00 0488:102D Touchpad"',
        "I: Bus=0019 Vendor=0000", 'N: Name="Power Button"',
        "I: Bus=0003 Vendor=046d", 'N: Name="USB Mouse"' }
    local i = 0
    return { lines = function() return function() i = i + 1; return lines[i] end end, close = function() end }
end
hl = { device = function(d) enabled[d.name] = d.enabled end, bind = function(key, run) binds[key] = run end }
local function check(want)
    assert(enabled["at-translated-set-2-keyboard"] == want and enabled["ven_0488:00-0488:102d-touchpad"] == want)
    assert(enabled["power-button"] == nil and enabled["usb-mouse"] == nil)
end
local load = function() dofile("dotfiles/hypr/.config/hypr/lid-input.lua") end
load(); check(nil)
binds["switch:on:Lid Switch"](); check(false)
binds["switch:off:Lid Switch"](); check(true)
lid = "closed"; load(); check(false)
` })
    assert.equal(result.status, 0, result.stderr)
})

test("A bind marks a launch only for another window of an open app", () => {
    const source = fs.readFileSync(path.join(repo, "dotfiles/hypr/.config/hypr/hyprland.lua"), "utf8")
    const block = source.slice(source.indexOf("-- An app bind focuses"), source.indexOf('require("binds")'))
    const result = spawnSync("lua", ["-"], { encoding: "utf8", input: String.raw`
local shared = { cmdOf = {}, appClasses = { ["zen-browser"] = "zen", ["~/term.sh"] = { "com.mitchellh.ghostty" } } }
package.loaded.shared = shared
local windows, marks, ran = {}, 0, 0
function markLaunch() marks = marks + 1 end
hl = {
    dsp = { exec_cmd = function(cmd) return { cmd = cmd } end, focus = function() end,
        window = { bring_to_top = function() end } },
    dispatch = function(d) if d and d.cmd then ran = ran + 1 end end,
    get_windows = function() return windows end, get_active_window = function() return nil end,
}
${block}
local function marked(cmd)
    marks, ran = 0, 0
    hl.dsp.exec_cmd(cmd)()
    assert(ran == 1, cmd .. " runs")
    return marks == 1
end
assert(not marked("floorp --private-window"), "not open yet")
for i, class in ipairs({ "floorp", "zen", "org.gimp.GIMP", "com.mitchellh.ghostty" }) do
    windows[i] = { address = tostring(i), class = class, mapped = true, focus_history_id = i }
end
for _, cmd in ipairs({ "floorp --private-window", "/usr/bin/floorp -P x", "zen-browser --new-window",
        "flatpak run org.gimp.GIMP", "~/term.sh -e btop" }) do
    assert(marked(cmd), cmd)
end
for _, cmd in ipairs({ "playerctl next", "brightnessctl -n1 set 5%+", "grim - | wl-copy", "hyprpicker -a",
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "qs ipc call media next", "~/.config/hypr/screenshot.sh area" }) do
    assert(not marked(cmd), cmd)
end
` })
    assert.equal(result.status, 0, result.stderr || result.error?.message)
})

test("An app's own maximize fills its window, and asking again restores it", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
local area = W.fillArea({}, H.mon)
local w = H.window({ address = "app", tags = { "monocle" }, at = { x = 200, y = 200 }, size = { x = 800, y = 500 } })
H.active = w
local function ask() w.fullscreen = 1; W.onMaximizeAsked(w); H.flush() end
ask()
assert(W.isFitted(w, area) and w.fullscreen == 0 and H.has(w, "filled"))
ask()
assert(not W.isFitted(w, area) and w.fullscreen == 0 and not H.has(w, "filled"))
assert(math.abs(w.size.x - 800) <= 2 and math.abs(w.size.y - 500) <= 2, "back to its shape")
ask()
assert(W.isFitted(w, area))
-- one that has only just opened stays filled
W.stateOf(w.address).openedAt = os.time()
ask()
assert(W.isFitted(w, area), "a request at startup must not shrink it")
`)
})

test("A main window opens as left or as its entry says, and a filled one stays on its monitor", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
local area = W.fillArea({}, H.mon)
local function open(tags, fields)
    local w = H.window({ class = "app" .. #H.windows, pid = #H.windows + 1, tags = tags })
    for k, v in pairs(fields or {}) do w[k] = v end
    H.active = w
    W.onOpen(w)
    return w
end
local own = open({})
assert(H.has(own, "monocle") and own.size.x == 600, "own size")
local fills = open({ "rule-fill*" })
assert(W.isFitted(fills, area) and H.has(fills, "monocle") and H.has(fills, "filled"))
W.sizes.left = { normal = { fx = 0.1, fy = 0.1, fw = 0.5, fh = 0.5 } }
local left = open({ "rule-fill*" }, { class = "left" })
assert(not W.isFitted(left, area) and math.abs(left.size.x - area.w / 2) <= 1, "as last left")
for _, tags in ipairs({ { "popout*" }, { "rule-float*" }, { "menu*" }, { "rule-full*" } }) do
    local w = open(tags)
    assert(not H.has(w, "monocle") and w.size.x == 600, tags[1] .. " isn't laid out")
end

-- the arrows leave a filled window alone, and nudge any other
H.active = fills
moveWindowDir("up")
resizeWindowDir("left")
assert(W.isFitted(fills, area))
H.active = own
local y = own.at.y
moveWindowDir("up")
assert(own.at.y == y - 40)

-- a smaller monitor: filled ones refill, others come inside, popouts stay
local held = open({ "popout" }, { at = { x = 1500, y = 900 } })
own.at = { x = 1500, y = 900 }
H.mon.width, H.mon.height = 2560, 1440
W.onMonitorsChanged()
assert(W.isFitted(fills, W.fillArea({}, H.mon)))
assert(own.at.x + own.size.x <= 1280 and own.at.y + own.size.y <= 720)
assert(held.at.x == 1500)
`)
})

test("A window floated in dwindle joins monocle, and one sent to a smaller monitor fits it", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
W.setMonocle(H.ws, false)
local floated = H.window({ class = "floated", pid = 1 })
local tiled = H.window({ class = "tiled", pid = 2, floating = false })
local popout = H.window({ class = "popout", pid = 3, tags = { "popout" } })
toggleLayout()
assert(H.has(floated, "monocle") and H.has(tiled, "monocle") and not H.has(popout, "monocle"))
assert(floated.at.x == 100 and floated.size.x == 600, "it stays where it was put")
local raises = H.count("bring_to_top")
H.active = floated
W.onFocus()
assert(H.count("bring_to_top") == raises + 1, "focusing it raises it")

-- a Window Rules floater that was filled
local small = { id = 2, name = "B", x = 1920, y = 0, width = 1280, height = 720, scale = 1, reserved = {} }
local ruled = H.window({ class = "ruled", pid = 4, tags = { "rule-float*", "filled" }, size = { x = 1900, y = 1060 } })
W.onMoveToWorkspace(ruled, { id = 5, name = "5", special = false, monitor = small })
assert(ruled.size.x == 1260 and ruled.size.y == 700)

-- not filled: brought inside when it's too big, left alone when it fits
local big = H.window({ class = "big", pid = 5, monitor = small, at = { x = 2000, y = 50 }, size = { x = 1500, y = 800 } })
W.fitSent(big)
assert(W.isFitted(big, W.fillArea(big, small)))
local fits = H.window({ class = "fits", pid = 6, monitor = small, at = { x = 2000, y = 50 } })
W.fitSent(fits)
assert(fits.at.x == 2000 and fits.size.x == 600)
`)
})

test("Browser sign-in popups keep dialog geometry with a filled monocle parent and late titles", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
local area = W.fillArea({}, H.mon)
local owner, child
local function reset(title, tags)
    H.windows, H.dispatched, H.timers = {}, {}, {}
    W.windowState = {}
    owner = H.window({ address = "parent", class = "firefox", pid = 1, tags = { "monocle" },
        at = { x = area.x, y = area.y }, size = { x = area.w, y = area.h }, focus_history_id = 0 })
    child = H.window({ address = "child" .. #H.dispatched .. os.clock(), class = "firefox", pid = 1,
        title = title, tags = tags or {}, size = { x = 640, y = 520 }, focus_history_id = 1 })
    H.active = child
end
local function filled() return child.size.x == area.w and child.size.y == area.h end
for _, title in ipairs({ "Sign in – Google accounts — Mozilla Firefox", "Log in to GitHub", "Extension: Password Manager" }) do
    reset(title)
    child.fullscreen = 2
    W.holdPopup(child)
    assert(not filled() and child.size.x == 640 and child.size.y == 520)
    assert(child.fullscreen == 0 and H.has(child, "browser-popup") and H.has(owner, "blocked"))
    assert(child.at.x == area.x + (area.w - 640) / 2 and child.at.y == area.y + (area.h - 520) / 2,
        "center over parent, not at cursor")
    for _, mode in ipairs({ 1, 2 }) do
        child.fullscreen = mode
        W.unflagFloating(child)
        assert(child.fullscreen == 0 and child.size.x == 640, "startup requests must not fill a popup")
    end
end
-- Explicit about:blank popup rules also bypass the browser tab sizing path.
reset("about:blank", { "popout*", "rule-float*" })
W.holdPopup(child)
assert(not filled() and child.size.x == 640 and H.has(child, "browser-popup"))
-- Generic titles can become auth titles after the window has been filled.
reset("Mozilla Firefox")
W.holdPopup(child)
assert(filled())
child.title = "Sign in to your account"
W.onTitle(child)
assert(H.has(child, "browser-popup") and not H.has(child, "monocle"))
assert(child.size.x == 640 and child.size.y == 520 and not W.stateOf(child.address).placedFromOwner)
-- A normal torn-off tab retains its parent's filled geometry.
reset("Project documentation — Mozilla Firefox")
W.holdPopup(child)
assert(filled() and not H.has(child, "browser-popup"))
-- Navigating an old window to a login page must not turn it into a dialog.
H.flush()
child.title = "Sign in to GitHub"
W.onTitle(child)
assert(filled() and not H.has(child, "browser-popup"))
`)
});

test("windows.lua wires every handler and a window's life runs through them", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
require("windows")
for _, event in ipairs({ "window.active", "window.open", "window.close", "window.fullscreen", "window.title",
        "window.move_to_workspace", "layer.closed", "monitor.added", "workspace.active" }) do
    assert(H.hooks[event], event .. " has no hook")
end
local owner = H.window({ address = "owner", pid = 1, tags = { "monocle" } })
H.active = owner
H.hooks["window.active"]()
local popup = H.window({ address = "popup", pid = 1, tags = { "monocle" }, size = { x = 300, y = 200 } })
H.hooks["window.open"](popup)
H.flush()
H.active = popup
H.hooks["window.active"]()
H.hooks["window.fullscreen"](popup)
H.hooks["window.title"](popup)
H.hooks["window.move_to_workspace"](popup, H.ws)
H.hooks["monitor.layout_changed"](H.mon)
H.hooks["workspace.active"](H.ws)
toggleLayout()
toggleMinimize()
singularityShowDesktop()
H.flush()
H.active = owner
H.hooks["window.close"](popup)
H.active = nil
H.hooks["window.close"](owner)
assert(W.windowState[popup.address] == nil and W.windowState[owner.address] == nil)
`)
});

test("an event fetches the active window and the window list once, and again after a dispatch", () => {
    runWindowLua(String.raw`
local H = dofile("tools/window-harness.lua")
local W = H.load()
require("windows")
local a = H.window({ address = "a", pid = 1, floating = false, fullscreen = 1 })
local b = H.window({ address = "b", pid = 2, floating = false, fullscreen = 1 })
H.active = a
H.hooks["window.active"]()
H.flush()

local fetched = { active = 0, list = 0 }
local getActive, getWindows = hl.get_active_window, hl.get_windows
hl.get_active_window = function() fetched.active = fetched.active + 1 return getActive() end
hl.get_windows = function() fetched.list = fetched.list + 1 return getWindows() end

-- nothing to do for the window in focus: no dispatch, so one fetch
local before = #H.dispatched
H.hooks["window.active"]()
assert(#H.dispatched == before, "the settled window was dispatched on")
assert(fetched.active == 1, "active window fetched " .. fetched.active .. " times")

-- focus moved by a dispatch is seen by what runs next
W.beginEvent()
assert(W.activeWindow() == a and W.windows() == H.windows)
H.active = b
assert(W.activeWindow() == a)
hl.dispatch(hl.dsp.focus({ window = "address:b" }))
assert(W.activeWindow() == b)
H.active = nil
W.forgetWindows()
assert(W.activeWindow() == nil)
W.endEvent()

-- outside an event it always asks
H.active = a
assert(W.activeWindow() == a)
H.active = b
assert(W.activeWindow() == b)
`)
});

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

test("fastfetch's logo is swapped in its config, and is as tall as the info", () => {
    const Logos = load("FastfetchLogos.js"), Values = load("SettingsValues.js")
    const config = fs.readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)),
        "../dotfiles/fastfetch/.config/fastfetch/config.jsonc"), "utf8")
    const parse = t => JSON.parse(t.replace(/^\s*\/\/.*$/gm, ""))
    const info = parse(config).modules.length
    assert.deepEqual(["blackhole", ...Object.keys(Logos.logos)], [...Values.choices.fastfetchLogo])
    const grey = v => ({ r: v, g: v, b: v })
    const shades = Logos.shades({ base: grey(0), accent: grey(0.4), text: grey(0.8), bright: grey(1) })
    for (const key of Values.choices.fastfetchLogo) {
        const rows = Logos.rows(config, key), out = Logos.apply(config, key, shades)
        assert.equal(rows.length, info, key)
        assert.ok(rows.every(r => r.length === rows[0].length && r.length <= 64), key)
        assert.deepEqual([...Logos.rows(out, "blackhole")], [...rows], key)
        assert.deepEqual(parse(out).modules, parse(config).modules)
        const tones = Logos.tones(config, key)
        // a shade for every drawn cell and only those; contours fills every row
        assert.deepEqual(tones.map(r => r.replace(/[0-7]/g, "x")),
                         rows.map(r => [...r].map(c => c === "\u2800" ? " " : "x").join("")), key)
        if (key === "contours") assert.ok(tones.every(r => r.trim()), key)
    }
    const drawn = spawnSync("node", [path.join(path.dirname(fileURLToPath(import.meta.url)), "contour-logo.mjs"), "js=1"], { encoding: "utf8" })
    assert.deepEqual(drawn.stdout.match(/[\u2800-\u28ff]{2,}/g), [...Logos.logos.contours])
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

test("The app themes are drawn in the look's colours", () => {
    const hex = h => colour(...[1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255))
    const { palette, accent, alert } = load("Looks.js").looks.singularity
    const theme = { isLight: false, panelOpacity: 0.8, radius: 6, radiusSmall: 3, radiusInner: 4,
        sectionRadius: 5, panelFrameRadius: 8, borderWidth: 1, frameInset: 2, spaceS: 4, spaceM: 6, spaceL: 8, headingSpacing: 1, headingPrefix: "//",
        headingShape: "text", fontText: "Sans", fs: n => n, alpha: (c, a) => colour(c.r, c.g, c.b, a) }
    for (const role in palette) theme[role] = hex(palette[role])
    theme.accent = hex(accent); theme.alert = hex(alert); theme.good = hex("#5fae6b")
    for (const name of ["textOnAccent", "headingColor", "headingMarkColor", "strokeFocus", "stroke", "sectionLine",
        "panelFill", "hoverFill", "selectedFill", "frameLine", "frameStroke"]) theme[name] = theme.bright
    const settings = { lockClockSize: "huge", lockClockPlace: "corner", lockDate: true, systemFontFamily: "Sans",
        iconTheme: "it's", cursorTheme: "c", cursorSize: 20 }
    const T = load("themes/Terminals.js"), gtk = load("themes/Gtk.js"), qt = load("themes/QtApps.js"), Y = load("themes/Yazi.js")
    const files = {
        alacritty: T.alacritty(theme), ghostty: T.ghostty(theme), nvim: T.nvim(theme), shell: T.shell(theme),
        claude: load("themes/Claude.js").json(theme), zathura: load("themes/Zathura.js").colours(theme),
        hyprlock: load("themes/Hyprlock.js").variables(theme, settings), yazi: Y.flavor(theme),
        discord: load("themes/Discord.js").css(theme, "Sans", "/* sheet */"), ...gtk.css(theme),
        qtColours: qt.colours(theme), qtSheet: qt.sheet(theme), qtConf: qt.conf(settings, "/state"),
        gtkCommand: gtk.command(theme, settings, "/state").join("\n"),
        prefs: load("themes/Browsers.js").prefs(theme).join("\n"), chrome: load("themes/Browsers.js").chrome(theme).join("\n"),
    }
    for (const [name, text] of Object.entries(files)) assert.doesNotMatch(text, /undefined|NaN|\[object/, name)
    assert.match(files.ghostty, new RegExp("background = " + palette.base))
    assert.equal(files.qtColours.split("\n")[1].split(", ").length, 21)
    assert.equal(JSON.parse(files.claude).base, "dark")
    assert.match(files.gtkCommand, /icon-theme 'it'\\''s'/)
    assert.equal(Y.pick("my own"), null)
    assert.equal(Y.pick(Y.pick("")), Y.pick(""))
})

test("The browsers' block is swapped in place, in the profile they open", () => {
    const B = load("themes/Browsers.js")
    const once = B.withBlock("mine\n", "// ", "", ["one"]), twice = B.withBlock(once, "// ", "", ["two"])
    assert.match(once, /^mine\n\/\/ singularity: begin[^\n]*\none\n\/\/ singularity: end\n$/)
    assert.equal(twice, once.replace("\none\n", "\ntwo\n"))
    assert.equal(B.activeProfile("/b", "[X]\nDefault=p1\n", ""), "/b/p1")
    assert.equal(B.activeProfile("/b", "", "[Profile0]\nPath=a\n\n[Profile1]\nPath=/abs\nDefault=1\n"), "/abs")
    assert.equal(B.activeProfile("/b", "", ""), "")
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
