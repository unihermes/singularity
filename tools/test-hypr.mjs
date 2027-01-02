// Hyprland's side: the window-*.lua modules, the lid and the login apps, run by
// lua and bash against stand-ins.
//
// Run: python3 tools/check.py hypr

import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import { spawnSync } from "node:child_process"
import { repo, hypr } from "./js-harness.mjs"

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
local S = { allows = function() return true end, touchOff = {} }
package.loaded.shared = S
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
S.touchOff["ven_0488:00-0488:102d-touchpad"] = true
binds["switch:off:Lid Switch"]()
assert(enabled["at-translated-set-2-keyboard"] and not enabled["ven_0488:00-0488:102d-touchpad"], "one turned off by hand stays off")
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
