// Looks, styles and settings: what each resolves to, what the search and pages
// show for them, and the themes written for other apps.
//
// Run: python3 tools/check.py looks

import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import { spawnSync } from "node:child_process"
import { repo, services, colour, load } from "./js-harness.mjs"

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

test("fastfetch's logo is swapped in its config, and is as tall as the info", () => {
    const Logos = load("FastfetchLogos.js"), Values = load("SettingsValues.js")
    const config = fs.readFileSync(path.join(repo, "dotfiles/fastfetch/.config/fastfetch/config.jsonc"), "utf8")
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
        // a shade for every drawn cell and only those; contours and cherenkov fill every row
        assert.deepEqual(tones.map(r => r.replace(/[0-7]/g, "x")),
                         rows.map(r => [...r].map(c => c === "\u2800" ? " " : "x").join("")), key)
        if (["contours", "cherenkov"].includes(key)) assert.ok(tones.every(r => r.trim()), key)
    }
    for (const [tool, key] of [["contour-logo.mjs", "contours"], ["cherenkov-logo.mjs", "cherenkov"]]) {
        const drawn = spawnSync("node", [path.join(repo, "tools", tool), "js=1"], { encoding: "utf8" })
        assert.deepEqual(drawn.stdout.match(/[\u2800-\u28ff]{2,}/g), [...Logos.logos[key]])
    }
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
        "panelFill", "hoverSolid", "selectedSolid", "frameLine", "frameStroke"]) theme[name] = theme.bright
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
