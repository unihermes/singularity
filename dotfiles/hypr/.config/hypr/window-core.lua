-- What the window-*.lua modules share: per-window state, tags, the layout
-- a workspace is in, and the placing of floaters (areas, shapes, fills). It
-- returns W; each module adds the functions others call to it.

local G = require("window-geometry")
local S = require("shared")
local R = require("window-rules")

local W = { G = G, S = S, R = R }

-- WHAT'S OPEN --------------------------------------------------------------
-- W.activeWindow() and W.windows() are Hyprland's answers, asked for once
-- per event and shared by its handlers. Any dispatch may change focus, the
-- stacking or what's open, so it drops them and the next reader asks again.
-- Outside an event (a bind, a timer) they always ask.
local eventDepth, activeNow, windowsNow = 0, nil, nil
function W.forgetWindows() activeNow, windowsNow = nil, nil end
local forget = W.forgetWindows

function W.beginEvent()
    eventDepth = eventDepth + 1
    forget()
end
function W.endEvent()
    eventDepth = eventDepth - 1
    forget()
end

local dispatch = hl.dispatch
hl.dispatch = function(...)
    forget()
    -- again after it: an event it set off may have asked meanwhile
    return (function(...) forget() return ... end)(dispatch(...))
end

function W.activeWindow()
    if eventDepth == 0 then return hl.get_active_window() end
    if activeNow == nil then activeNow = hl.get_active_window() or false end
    return activeNow or nil
end

function W.windows()
    if eventDepth == 0 then return hl.get_windows() end
    windowsNow = windowsNow or hl.get_windows()
    return windowsNow
end

-- TAGS --------------------------------------------------------------------

-- A window's tags as a list: Hyprland hands over a lone tag as a string.
function W.tagsOf(w)
    return type(w.tags) == "table" and w.tags or { w.tags }
end

-- Has the tag `name` (a rule's tag comes back with a trailing "*").
function W.hasTag(win, name)
    if not win.tags then return false end
    for _, t in ipairs(W.tagsOf(win)) do
        if t == name or t == name .. "*" then return true end
    end
    return false
end
local hasTag, tagsOf = W.hasTag, W.tagsOf

-- Adds ("+name") or removes ("-name") a tag; `target` is a window selector.
function W.tag(target, t)
    hl.dispatch(hl.dsp.window.tag({ tag = t, window = target }))
end
local tag = W.tag

function W.setProp(addr, prop, value)
    hl.dispatch(hl.dsp.window.set_prop({ prop = prop, value = value, window = addr }))
end
local setProp = W.setProp

-- Takes a fullscreen window's fullscreen away on Hyprland's side only: the app
-- still thinks it has it. Unequal states also turn the window's sync_fullscreen
-- off, and with it off the app's next fullscreen would stay under the bar.
function W.suspendFullscreen(win)
    local addr = "address:" .. win.address
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = win.fullscreen_client, window = addr }))
    setProp(addr, "sync_fullscreen", "1")
end

-- Switches a window rule. Hyprland re-applies every rule to every window on
-- each set_enabled, changed or not, so only a change is passed on.
function W.switchRule(rule, on)
    if rule:is_enabled() ~= on then rule:set_enabled(on) end
end

-- WHAT A WINDOW IS ----------------------------------------------------------
-- A popout (a dialog, prompt or popup) stays over the window it came from,
-- outside the layout. A menu is an X11 app's. A window with a "rule-float" or
-- "rule-full" tag goes where its Window Rules entry puts it. Any other is a
-- main window: monocle lays it out, tagged "monocle" while it does, and its
-- size is remembered.

function W.isPopout(w)
    return hasTag(w, "popout")
end

function W.isShell(w)
    return w.class == "org.quickshell"
end

-- a window the layout manages: it has a class, and is neither the shell's nor
-- the scratchpad's terminal
function W.isManaged(w)
    return w.class and w.class ~= "" and w.class ~= "org.quickshell" and w.class ~= R.SCRATCH_CLASS
end

function W.isMain(w)
    return W.isManaged(w) and not w.pinned and not W.isPopout(w) and not hasTag(w, "menu")
        and not hasTag(w, "rule-float") and not hasTag(w, "rule-full")
end

-- Tells the shell to re-read window tags (strip, show-desktop button), at
-- most once per tick.
local notifyPending = false
function W.notifyShell()
    if notifyPending then return end
    notifyPending = true
    hl.timer(function()
        notifyPending = false
        hl.exec_cmd("qs ipc call desktop changed")
    end, { timeout = 1, type = "oneshot" })
end

-- LAYOUT PER WORKSPACE -----------------------------------------------------
-- SUPER+M's choice per workspace ("1 dwindle" lines) is kept in a runtime
-- file so a reload keeps it; back to the pins and monocle at login.

local LAYOUT_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/singularity-layout"
local workspaceModes = {}
do
    local f = io.open(LAYOUT_FILE)
    if f then
        for line in f:lines() do
            local ws, mode = line:match("^(%S+) (%a+)$")
            if mode == "monocle" or mode == "dwindle" then workspaceModes[ws] = mode end
        end
        f:close()
    end
end

-- Workspaces pinned to a layout, from workspace-layouts.json (written by
-- Settings > Window Rules): { "1": "monocle", "3": "dwindle" }.
local workspaceLayouts = {}
for ws, mode in pairs(S.stateJson("workspace-layouts.json") or {}) do
    if mode == "monocle" or mode == "dwindle" then workspaceLayouts[tostring(ws)] = mode end
end

-- Whether monocle applies on this workspace: SUPER+M's choice for it,
-- else its pin, else monocle.
function W.monocleOn(ws)
    local id = ws and tostring(ws.id)
    local mode = id and (workspaceModes[id] or workspaceLayouts[id])
    return mode ~= "dwindle"
end

function W.setMonocle(ws, on)
    workspaceModes[tostring(ws.id)] = on and "monocle" or "dwindle"
    local f = io.open(LAYOUT_FILE, "w")
    if f then
        for id, mode in pairs(workspaceModes) do f:write(id .. " " .. mode .. "\n") end
        f:close()
    end
end

-- laid out for monocle, or a fullscreen entry's window
function W.inMonocleState(w)
    return w.floating and (hasTag(w, "monocle") or hasTag(w, "rule-full"))
end

-- PER-WINDOW STATE ---------------------------------------------------------
-- By address, on top of Hyprland's own:
--   refilling -- filled, moved to another monitor, not yet settled there
--   lastShape -- a floater's shape before it filled its monitor
--   parked    -- moved off-screen while covered (window-hide)
--   settling  -- coming back from SUPER+C, still animating
--   small     -- a tiled window unmaximized on purpose (toggleMaximize)
--   minimized -- where SUPER+C hid it from, whether it was tiled/fullscreen,
--                and in monocle
--   hideGen   -- bumped by every hide and restore, so stale steps skip
--   ruleRect  -- a Window Rules floater's rect before dwindle tiled it
--   openedAt, heldFrom, popoutKey, placedFromOwner, yieldedFullscreen
-- Cleared on close: Hyprland reuses addresses.
W.windowState = {}
function W.stateOf(addr)
    local st = W.windowState[addr]
    if not st then
        st = {}
        W.windowState[addr] = st
    end
    return st
end
local stateOf = W.stateOf

-- Minimized windows a focus dispatch asked for (alt-tab, the window strip,
-- a notification): only these come back when focused. Hyprland's own
-- fallback focus, after a menu or window closes, leaves them hidden.
W.restoreWanted = {}

-- MOVING ---------------------------------------------------------------------

-- Sizes and places a floater at r = {x, y, w, h}. jumpTo does it without
-- animation: no_anim is read on the next draw, so it's held briefly.
function W.moveTo(addr, r)
    hl.dispatch(hl.dsp.window.resize({ x = r.w, y = r.h, window = addr }))
    hl.dispatch(hl.dsp.window.move({ x = r.x, y = r.y, window = addr }))
end
local moveTo = W.moveTo

function W.jumpTo(addr, r, andThen)
    setProp(addr, "no_anim", "1")
    moveTo(addr, r)
    hl.timer(function()
        setProp(addr, "no_anim", "0")
        if andThen then andThen() end
    end, { timeout = 30, type = "oneshot" })
end

-- Calls fn once an animation of the given speed has played out.
function W.afterAnimation(speed, fn)
    if S.animOff then
        fn()
    else
        hl.timer(fn, { timeout = math.floor(speed * 100 * S.animFactor * S.windowsFactor), type = "oneshot" })
    end
end

-- r at the style's starting size (windowShrink), same centre
function W.shrunk(r)
    local w, h = math.floor(r.w * S.windowShrink[1]), math.floor(r.h * S.windowShrink[2])
    return { x = r.x + (r.w - w) // 2, y = r.y + (r.h - h) // 2, w = w, h = h }
end

-- r moved inside area, and shrunk to it if it must
function W.clampInto(area, x, y, w, h)
    local r = { w = math.min(w, area.w), h = math.min(h, area.h) }
    r.x = math.max(area.x, math.min(x, area.x + area.w - r.w))
    r.y = math.max(area.y, math.min(y, area.y + area.h - r.h))
    return r
end

-- AREAS AND SHAPES ----------------------------------------------------------
-- A floater's place is a shape: fractions of the monitor's usable area
-- (nil: it fills it).

-- Available space after reserved bars, edge gaps and the window's tab bar.
function W.fillArea(win, mon)
    return G.area(mon, R.edgeGaps(), win.group and S.GROUPBAR_HEIGHT or 0)
end
local fillArea = W.fillArea

function W.windowRect(win)
    return { x = win.at.x, y = win.at.y, w = win.size.x, h = win.size.y }
end

function W.isFitted(win, area)
    return G.fitted(W.windowRect(win), area)
end
local isFitted = W.isFitted

function W.isAlreadyFull(win, mon)
    local area = G.area(mon)
    return math.abs(win.size.x - area.w) <= 4 and math.abs(win.size.y - area.h) <= 4
end

-- Tags a floater "filled" while it fills its monitor, which drops its
-- border. Run after every resize made here.
function W.syncFillBorder(addr)
    local win = hl.get_window("address:" .. addr)
    -- a fullscreen, hidden, parked or returning window is off its rect: it
    -- keeps its tag
    if not win or win.fullscreen == 2 then return end
    local st = W.windowState[addr]
    if st and (st.minimized or st.parked or st.settling) then return end
    local filled = win.floating and win.monitor ~= nil and isFitted(win, fillArea(win, win.monitor))
    if filled ~= hasTag(win, "filled") then
        tag("address:" .. addr, (filled and "+" or "-") .. "filled")
    end
end
local syncFillBorder = W.syncFillBorder

-- Apply managed geometry once, skipping dimensions that already match.
function W.applyRect(win, r)
    local addr = "address:" .. win.address
    local x, y, w, h = math.floor(r.x), math.floor(r.y), math.floor(r.w), math.floor(r.h)
    local fresh = win
    if win.size.x ~= w or win.size.y ~= h then
        hl.dispatch(hl.dsp.window.resize({ x = w, y = h, window = addr }))
        fresh = hl.get_window(addr) or win
    end
    if fresh.at.x ~= x or fresh.at.y ~= y then
        hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = addr }))
    end
    syncFillBorder(win.address)
end
local applyRect = W.applyRect

function W.sizeToFullFloat(win, mon)
    mon = mon or win.monitor or hl.get_active_monitor()
    if mon then applyRect(win, fillArea(win, mon)) end
end

-- nil means filled; custom shapes retain both dimensions.
function W.shapeRect(win, mon, shape)
    return G.rect(fillArea(win, mon), shape)
end

-- The shape a floater's geometry makes on `mon` (nil: fills it).
function W.shapeOf(win, mon)
    local area = fillArea(win, mon)
    if isFitted(win, area) then return nil end
    return G.shape(W.windowRect(win), area)
end

-- Re-fits a floater that filled its old monitor to the one it's now on
-- (`mon`, else its own).
-- A drag carries it across monitors with no event at the end, so it's
-- sized at once and placed once it has kept still for REFILL_SETTLE ms.
local REFILL_TICK, REFILL_SETTLE = 25, 50
function W.refitMoved(win, mon)
    win = win and hl.get_window("address:" .. win.address)
    if not (win and win.floating and win.fullscreen == 0) then return end
    mon = mon or win.monitor
    local st = stateOf(win.address)
    if not mon or st.minimized or st.parked then return end
    if not (hasTag(win, "filled") or st.refilling) then return end
    W.sizeToFullFloat(win, mon)
    if st.refilling then return end
    st.refilling = true
    local addr, last, still = "address:" .. win.address, nil, 0
    local function tick()
        local w = hl.get_window(addr)
        if not w or W.windowState[w.address] ~= st or not w.floating or w.fullscreen ~= 0 then
            st.refilling = nil
            return
        end
        local at = w.at.x .. "," .. w.at.y
        still = at == last and still + REFILL_TICK or 0
        last = at
        if still < REFILL_SETTLE then
            return hl.timer(tick, { timeout = REFILL_TICK, type = "oneshot" })
        end
        st.refilling = nil
        if w.monitor then W.sizeToFullFloat(w, w.monitor) end
    end
    hl.timer(tick, { timeout = REFILL_TICK, type = "oneshot" })
end

-- Window Rules' popup switches (popups.json), each on unless false
W.popupOpts = { block = true, over = true, remember = true }
local popupSwitches = S.stateJson("popups.json") or {}
for k in pairs(W.popupOpts) do
    if popupSwitches[k] == false then W.popupOpts[k] = false end
end

-- Is the window at rest where managed placing may touch it? (not hidden,
-- parked, coming back or being re-fitted)
function W.isSettled(w)
    local st = stateOf(w.address)
    return not (st.minimized or st.parked or st.settling or st.refilling)
end

return W
