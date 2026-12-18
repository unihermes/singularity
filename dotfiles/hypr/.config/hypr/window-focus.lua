-- FOCUS. What changing focus does besides the layout's own raise (window-
-- layout's onFocus): the focus dispatch itself, a fullscreen window giving way
-- to the one focused over it, the shape of the window focus leaves, and a
-- window opened under a flyout.

local W = require("window-core")
local stateOf = W.stateOf
local S = W.S

-- A focus aimed at a blocked owner, from a bind or the shell (alt-tab, the
-- window strip), goes to its popout instead. A hidden window comes back. A
-- window on a special workspace shown on another monitor (the scratchpad)
-- is focused there, its monitor first: focused straight from the other
-- monitor, Hyprland pulls the special workspace across.
local focus = hl.dsp.focus
hl.dsp.focus = function(args)
    local target = type(args) == "table" and type(args.window) == "string" and args.window:match("^address:(.+)$")
    local pop = target and W.blockingPopout(target)
    if pop then
        for _ = 1, 4 do
            local next = W.blockingPopout(pop.address)
            if not next then break end
            pop = next
        end
        args = { window = "address:" .. pop.address }
    end
    local w = type(args) == "table" and type(args.window) == "string" and hl.get_window(args.window)
    if w and stateOf(w.address).minimized then
        return function()
            W.restoreWanted[w.address] = true
            hl.dispatch(focus(args))
            -- already focused: no window.active to restore it
            local a = hl.get_active_window()
            if a and a.address == w.address and stateOf(a.address).minimized then
                W.restoreMinimized(a)
                hl.dispatch(hl.dsp.window.bring_to_top())
            end
        end
    end
    local ws, mon = w and w.workspace, w and w.monitor
    local active = hl.get_active_monitor()
    if ws and ws.special and mon and active and mon.id ~= active.id and mon.active_special_workspace
            and mon.active_special_workspace.id == ws.id then
        return function()
            hl.dispatch(focus({ monitor = mon.name }))
            hl.dispatch(focus(args))
        end
    end
    return focus(args)
end

-- The window focus leaves keeps whatever shape the mouse gave it (and is
-- remembered for next time); a floater resized by the mouse gets its border
-- back, or loses it.
local shapeWatch = nil
function W.onFocusLeave()
    local win = hl.get_active_window()
    if shapeWatch and (not win or win.address ~= shapeWatch) then
        local left = hl.get_window("address:" .. shapeWatch)
        W.captureShape(left)
        left = left and hl.get_window("address:" .. left.address)
        W.rememberWindow(left)
        W.rememberPopout(left)
    end
    shapeWatch = win and win.address
end

function W.onFocusBorder()
    local win = hl.get_active_window()
    if win then W.syncFillBorder(win.address) end
end

-- Focusing another window over a fullscreen one drops the fullscreen on
-- Hyprland's side only (it would keep the workspace's input), so the app
-- stays fullscreen in its own eyes and refocusing restores it. Only true
-- fullscreen (2); maximized (1) is dwindle's fill. A game keeps its
-- fullscreen: the window focused is drawn over it, and goes back under when
-- the game is focused again.
function W.yieldFullscreen()
    local win = hl.get_active_window()
    if not win or not win.workspace then return end
    local st = stateOf(win.address)
    local yielded = st.yieldedFullscreen
    if yielded then
        st.yieldedFullscreen = nil
        if win.fullscreen == 0 and win.fullscreen_client == yielded.client then
            hl.dispatch(hl.dsp.window.fullscreen_state({
                internal = 2, client = yielded.client, window = "address:" .. win.address }))
        end
        return
    end
    if win.fullscreen == 2 and S.isGame(win) then
        for _, w in ipairs(hl.get_windows()) do
            if w.address ~= win.address and w.floating and not w.pinned and w.workspace
                    and w.workspace.id == win.workspace.id then
                hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom", window = "address:" .. w.address }))
            end
        end
    end
    if win.fullscreen ~= 0 then return end
    for _, w in ipairs(hl.get_windows()) do
        if w.address ~= win.address and w.fullscreen == 2 and w.workspace
                and w.workspace.id == win.workspace.id then
            if S.isGame(w) then
                hl.dispatch(hl.dsp.window.bring_to_top())
                return
            end
            stateOf(w.address).yieldedFullscreen = { client = w.fullscreen_client }
            hl.dispatch(hl.dsp.window.fullscreen_state({
                internal = 0, client = w.fullscreen_client, window = "address:" .. w.address }))
            hl.dispatch(hl.dsp.window.bring_to_top())
        end
    end
end

-- A window that maps while a flyout holds the keyboard (Update now) gets no
-- focus, and the flyout closing hands focus back to the window before it,
-- which is raised over the new one. Once the last flyout closes, the new
-- window is focused and raised instead.
-- a flyout's namespace, "unblurred-" before it on a display scaled under 1
local function isFlyout(ns) return ns and ns:match("singularity%-flyout$") ~= nil end
local openedUnderFlyout = nil
local function flyoutUp(except)
    for _, l in ipairs(hl.get_layers()) do
        if isFlyout(l.namespace) and l.mapped and l.address ~= except then return true end
    end
    return false
end
function W.noteOpenUnderFlyout(win)
    if win and flyoutUp() then openedUnderFlyout = win.address end
end
function W.onLayerClosed(layer)
    if not layer or not isFlyout(layer.namespace) or not openedUnderFlyout or flyoutUp(layer.address) then return end
    local addr = "address:" .. openedUnderFlyout
    openedUnderFlyout = nil
    -- next tick, after Hyprland's own refocus
    hl.timer(function()
        local win = hl.get_window(addr)
        local active = hl.get_active_window()
        if not win or (active and active.address == win.address) or not W.onActiveWorkspace(win) then return end
        hl.dispatch(hl.dsp.focus({ window = addr }))
        hl.dispatch(hl.dsp.window.bring_to_top())
    end, { timeout = 1, type = "oneshot" })
end

-- A window closing: the shape it had is remembered, then its state dropped.
function W.onCloseRemember(win)
    if not win then return end
    W.captureShape(win)
    local last = hl.get_window("address:" .. win.address) or win
    W.rememberWindow(last)
    W.rememberPopout(last)
end
