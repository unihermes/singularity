-- The window keys, as globals for binds.lua: SUPER+X/equal/minus (size) and
-- the arrow-key moves.

local W = require("window-core")
local G, S = W.G, W.S
local isMonocleWin, stateOf, captureShape, refitMoved = W.isMonocleWin, W.stateOf, W.captureShape, W.refitMoved
local hasTag, applyRect, shapeRect, shapeOf = W.hasTag, W.applyRect, W.shapeRect, W.shapeOf
local setShape, placeMonocle, syncFillBorder = W.setShape, W.placeMonocle, W.syncFillBorder

-- SUPER+X: every floater restores the same proportional custom shape.
-- Tiled windows retain Hyprland's maximize state and deliberate shrink flag.
-- A game switches between fullscreen and a window.
local function toggleMaximizeWin(win)
    if S.isGame(win) then
        local addr = "address:" .. win.address
        local full = win.fullscreen == 2
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = full and "unset" or "set", window = addr }))
        local after = full and hl.get_window(addr)
        local mon = after and after.monitor
        -- a windowed-fullscreen game comes back screen-sized, which would
        -- be made fullscreen again (game-keys.lua)
        if mon and after.floating and after.size.x >= mon.width / mon.scale
                and after.size.y >= mon.height / mon.scale then
            applyRect(after, shapeRect(after, mon, G.centred(0.7)))
        end
        return
    end
    if win.floating then
        win = W.unflagFloating(win)
        local mon = win.monitor or hl.get_active_monitor()
        if not mon or win.fullscreen ~= 0 then return end
        local monocle = hasTag(win, "monocle")
        if monocle then
            captureShape(win)
            win = hl.get_window("address:" .. win.address) or win
        end
        local st = stateOf(win.address)
        local cur = shapeOf(win, mon)
        if cur then
            st.lastShape = cur
            W.fillByHand(win)
        else
            local shape = st.lastShape or G.centred(0.7)
            if monocle then
                setShape(win, shape)
                placeMonocle(win, mon)
            else
                applyRect(win, shapeRect(win, mon, shape))
            end
        end
        return
    end

    hl.dispatch(hl.dsp.window.fullscreen({mode="maximized"}))

    -- read the state back: rules can override where the toggle lands
    local after = hl.get_window("address:" .. win.address)
    stateOf(win.address).small = not (after and after.fullscreen ~= 0) or nil
end

function toggleMaximize()
    local win = hl.get_active_window()
    if not win or W.showIfHidden(win) then return end
    toggleMaximizeWin(win)
    syncFillBorder(win.address)
end

-- An app asking to be maximized (a double-click on its title bar). A filled
-- floater doesn't know it is, so it asks again to be restored: it goes back
-- to its shape, as SUPER+X would. Not just after it opens, when apps ask for
-- the size they were closed at.
function W.onMaximizeAsked(win)
    if not win then return end
    local st = stateOf(win.address)
    if win.floating and win.fullscreen == 1 and hasTag(win, "filled")
            and not st.minimized and not W.isShell(win) and not hasTag(win, "browser-popup")
            and not (st.openedAt and os.time() - st.openedAt < 3) then
        toggleMaximizeWin(win)
        syncFillBorder(win.address)
    else
        W.unflagFloating(win)
    end
end

-- SUPER+equal/minus: a floater steps through 55%, 70%, 85%, filled, about
-- its centre. A tiled window maximizes or restores.
function stepWindowSize(dir)
    local win = hl.get_active_window()
    if not win or W.isShell(win) or W.showIfHidden(win) then return end
    if not win.floating then
        if (dir > 0 and win.fullscreen == 0) or (dir < 0 and win.fullscreen == 1) then
            toggleMaximizeWin(win)
        end
        return
    end
    win = W.unflagFloating(win)
    local mon = win.monitor
    if not mon or win.fullscreen ~= 0 then return end
    local monocle = hasTag(win, "monocle")
    if monocle then
        captureShape(win)
        win = hl.get_window("address:" .. win.address) or win
    end
    local cur = shapeOf(win, mon)
    local shape, changed = G.step(cur, dir)
    if not changed then return end
    if not shape then
        stateOf(win.address).lastShape = cur
        W.fillByHand(win)
    elseif monocle then
        setShape(win, shape)
        placeMonocle(win, mon)
    else
        applyRect(win, shapeRect(win, mon, shape))
    end
end

-- WINDOW KEYS: SUPER+SHIFT/ALT/CTRL + arrows and SUPER+O. Global so the
-- binds can reach them.
--
-- A monocle window filling its monitor has nowhere to move or grow on it,
-- so the arrows leave it alone, except that SHIFT+left/right sends it to
-- the monitor that way. SUPER+X shrinks it first to move or size it by hand.
local NUDGE = 40
local ARROWS = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }

local function isFullMonocle(win)
    return isMonocleWin(win) and not stateOf(win.address).shape
end

-- Tiled: along the layout, and on to the next monitor past its edge.
-- Floating: nudged, since a floater moved by direction jumps to the edge.
function moveWindowDir(dir)
    local win = hl.get_active_window()
    if not win then return end
    if not win.floating then
        hl.dispatch(hl.dsp.window.move({ direction = dir }))
    elseif isFullMonocle(win) then
        if dir ~= "left" and dir ~= "right" then return end
        hl.dispatch(hl.dsp.window.move({ monitor = dir == "left" and "l" or "r" }))
        refitMoved(win)  -- filled or monocle: fitted to the new monitor
    else
        local d = ARROWS[dir]
        hl.dispatch(hl.dsp.window.move({ x = d[1] * NUDGE, y = d[2] * NUDGE, relative = true }))
        captureShape(win)
    end
end

-- Tiled only: a floater has no place in the layout to trade. Hyprland
-- reports a missing neighbour as an error, which is nothing here.
function swapWindowDir(dir)
    local win = hl.get_active_window()
    if not win or win.floating then return end
    pcall(hl.dispatch, hl.dsp.window.swap({ direction = dir }))
end

-- On a tiled window the arrow moves the split it shares with its
-- neighbour that way. A floater grows to the right and down and shrinks to
-- the left and up, about its centre.
function resizeWindowDir(dir)
    local win = hl.get_active_window()
    if not win or isFullMonocle(win) then return end
    local d = ARROWS[dir]
    hl.dispatch(hl.dsp.window.resize({ x = d[1] * NUDGE, y = d[2] * NUDGE, relative = true }))
    captureShape(win)
end

function sendToNextMonitor()
    local win = hl.get_active_window()
    if not win or #hl.get_monitors() < 2 then return end
    hl.dispatch(hl.dsp.window.move({ monitor = "+1" }))
    refitMoved(win)  -- filled or monocle: fitted to the new monitor
end
