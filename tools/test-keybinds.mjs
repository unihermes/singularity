// The readers and writers of the Hyprland config's tables and binds, and the
// Keybinds page's groups and presets.
//
// Run: python3 tools/check.py keybinds

import { test } from "node:test"
import assert from "node:assert/strict"
import { looks, input, binds, load } from "./js-harness.mjs"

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
