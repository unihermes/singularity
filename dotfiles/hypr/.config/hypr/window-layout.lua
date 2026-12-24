-- Monocle and dwindle. In monocle (the default) every window floats, one on
-- top: at the size it was last left, else filling its monitor (a Fills app)
-- or centred at its own size. In dwindle they tile. SUPER+M picks a
-- workspace's layout, Settings can pin one. Also where windows are placed,
-- kept on screen and re-fitted when monitors or bars change.

local W = require("window-core")
local R = W.R
local hasTag, tag, stateOf, moveTo = W.hasTag, W.tag, W.stateOf, W.moveTo
local monocleOn, shapeRect, shapeOf = W.monocleOn, W.shapeRect, W.shapeOf
local fillArea, applyRect, sizeToFullFloat, syncFillBorder = W.fillArea, W.applyRect, W.sizeToFullFloat, W.syncFillBorder
local usableArea = W.G.area
local CASCADE = 32

-- A floater is maximized by filling the usable area, never by Hyprland's
-- maximized flag (a flagged floater ignores bring_to_top and move). The
-- flag is taken off wherever it turns up. Filling saves the old rect for
-- toggleMaximize(). Returns the window re-read.
function W.fillFloating(win)
    local addr = "address:" .. win.address
    local st = stateOf(win.address)
    if win.monitor and not st.lastShape then st.lastShape = shapeOf(win, win.monitor) end
    sizeToFullFloat(win)
    hl.dispatch(hl.dsp.window.bring_to_top())
    -- by selector: hl.get_window() returns nil for a bare address
    return hl.get_window(addr) or win
end

function W.unflagFloating(win)
    -- Ignore startup fullscreen requests from identified browser dialogs.
    if win and win.fullscreen == 2 and W.browserOpening[win.address] and hasTag(win, "browser-popup") then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", window = "address:" .. win.address }))
        return hl.get_window("address:" .. win.address) or win
    end
    if not (win and win.floating and win.fullscreen == 1) then return win end
    local addr = "address:" .. win.address
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = addr }))
    win = hl.get_window(addr) or win
    -- Quickshell's own windows size themselves in QML; just unflag them
    if W.isShell(win) or hasTag(win, "browser-popup") or W.showIfHidden(win) then return win end
    return W.fillFloating(win)
end
local unflagFloating = W.unflagFloating

-- Moves a window into or out of monocle (SUPER+M's sweep, or a window
-- landing on a workspace of the other layout), going by its Window Rules
-- "rule-*" tags rather than tags picked up at map time. Monocle: a
-- fullscreen entry goes fullscreen, a Fills app fills, a float entry
-- floats where it was before dwindle, others float centred. Dwindle:
-- every window tiles, whatever its rules. Popouts, menus and pinned windows
-- float in both, and an app's own fullscreen is left alone.
function W.setWindowMonocle(w, on, mon)
    if not W.isManaged(w) or w.pinned or hasTag(w, "menu") or W.isPopout(w) then return end
    local addr = "address:" .. w.address
    local st = stateOf(w.address)
    if hasTag(w, "rule-float") then
        if on and not w.floating then
            hl.dispatch(hl.dsp.window.float({ action = "enable", window = addr }))
            if st.ruleRect then moveTo(addr, st.ruleRect) else hl.dispatch(hl.dsp.window.center({ window = addr })) end
            st.ruleRect = nil
            syncFillBorder(w.address)
        elseif not on and w.floating then
            if w.fullscreen ~= 0 then
                hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", window = addr }))
            end
            st.ruleRect = { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
            hl.dispatch(hl.dsp.window.float({ action = "disable", window = addr }))
            tag(addr, "-filled")
            st.lastShape = nil
        end
        return
    end
    local full = hasTag(w, "rule-full")
    if on then
        if full then
            if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "enable", window = addr })) end
            if w.fullscreen ~= 2 then
                hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = addr }))
            end
        elseif w.fullscreen ~= 2 then
            tag(addr, "+monocle")
            -- one already floating (SUPER+SHIFT+V, or by itself) stays where it is
            if not w.floating then
                if w.fullscreen == 1 then
                    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = addr }))
                end
                hl.dispatch(hl.dsp.window.float({ action = "enable", window = addr }))
                if hasTag(w, "rule-fill") then
                    sizeToFullFloat(w, mon)
                else
                    hl.dispatch(hl.dsp.window.center({ window = addr }))
                end
            end
        end
        return
    end
    if full and w.fullscreen ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "unset", window = addr }))
    end
    if w.floating then
        hl.dispatch(hl.dsp.window.float({ action = "disable", window = addr }))
    end
    for _, t in ipairs({ "-monocle", "-filled" }) do tag(addr, t) end
    st.small = nil
end
local setWindowMonocle = W.setWindowMonocle

-- A new window of an app opening right on top of another of its windows
-- steps down and right of it.
local function cascade(win)
    win = hl.get_window("address:" .. win.address) or win
    local mon = win.monitor
    if not mon or not win.workspace or not W.rememberable(win) then return end
    if hasTag(win, "filled") then return end
    local area = fillArea(win, mon)
    local x, y = win.at.x, win.at.y
    local function taken()
        for _, o in ipairs(W.windows()) do
            if o.address ~= win.address and o.class == win.class and o.floating
                    and o.workspace and o.workspace.id == win.workspace.id
                    and math.abs(o.at.x - x) < 8 and math.abs(o.at.y - y) < 8 then
                return true
            end
        end
        return false
    end
    local steps = 0
    while steps < 10 and taken() do
        x, y = x + CASCADE, y + CASCADE
        if x + win.size.x > area.x + area.w or y + win.size.y > area.y + area.h then
            x, y = area.x + (steps + 1) * 8, area.y + (steps + 1) * 8
        end
        steps = steps + 1
    end
    if steps == 0 then return end
    hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = "address:" .. win.address }))
end

-- A window opens into its workspace's layout, at its remembered shape.
function W.onOpen(win)
    if not win then return end
    -- The rules follow the active workspace's layout, so a window mapped
    -- elsewhere can come up in the wrong one; only then is it converted.
    -- Re-read, as followOwner may have moved it.
    local fresh = hl.get_window("address:" .. win.address) or win
    local on = monocleOn(fresh.workspace)
    local active = hl.get_active_workspace()
    local elsewhere = fresh.workspace and active and fresh.workspace.id ~= active.id
    if elsewhere and on ~= W.inMonocleState(fresh) then
        setWindowMonocle(fresh, on, fresh.monitor)
        fresh = hl.get_window("address:" .. win.address) or fresh
    end
    if not on or not fresh.floating or not W.isMain(fresh) then return end
    local addr = "address:" .. win.address
    if not hasTag(fresh, "monocle") then tag(addr, "+monocle") end
    -- holdPopup placed a torn-off tab after its owner
    if stateOf(win.address).placedFromOwner then return end
    fresh = hl.get_window(addr) or fresh
    local mon = fresh.monitor
    if not W.rememberable(fresh) or not mon then return end
    local shape = W.recallShape(fresh, mon)
    if shape == "fullscreen" then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = addr }))
        return
    end
    if shape then
        moveTo(addr, shapeRect(fresh, mon, shape))
    elseif shape == false or hasTag(fresh, "rule-fill") then
        sizeToFullFloat(fresh, mon)
    end
    cascade(fresh)
end

-- In dwindle every window opens tiled: a maximize or fullscreen asked for
-- in its first 1.5s is undone.
local justOpened = {}
function W.keepNewWindowTiled(win)
    if not (win and justOpened[win.address]) then return end
    if win.floating or win.fullscreen == 0 or monocleOn(win.workspace) then return end
    hl.dispatch(hl.dsp.window.fullscreen({
        mode = win.fullscreen == 1 and "maximized" or "fullscreen", action = "unset",
        window = "address:" .. win.address }))
end
function W.onOpenTiled(win)
    if not win then return end
    local addr = win.address
    justOpened[addr] = true
    hl.timer(function() justOpened[addr] = nil end, { timeout = 1500, type = "oneshot" })
    W.keepNewWindowTiled(win)
end

-- A window moved to another workspace takes on its layout, and re-fits to
-- its monitor if it filled the old one.
function W.onMoveToWorkspace(win, ws)
    if not win or not ws or hasTag(win, "menu") then return end
    -- A drag onto a monitor with the scratchpad open lands in that special
    -- workspace. Keep its filled geometry without changing either layout.
    if ws.special then
        W.refitMoved(win, ws.monitor)
        return
    end
    local on = monocleOn(ws)
    if on ~= W.inMonocleState(win) then setWindowMonocle(win, on, ws.monitor or win.monitor) end
    W.refitMoved(win, ws.monitor)
end

-- Focuses the most recently used window still showing on `hidden`'s
-- workspace, if there is one.
function W.focusShowing(hidden)
    local next
    for _, w in ipairs(W.windows()) do
        if w.address ~= hidden.address and w.mapped and not w.hidden
                and w.workspace and hidden.workspace and w.workspace.id == hidden.workspace.id
                and not stateOf(w.address).minimized
                and (not next or w.focus_history_id < next.focus_history_id) then
            next = w
        end
    end
    if next then hl.dispatch(hl.dsp.focus({ window = "address:" .. next.address })) end
end

-- What focus does to the window it lands on: a hidden one comes back or
-- hands focus on, a main window is raised, a tiled one left in monocle is
-- floated into it.
function W.onFocus()
    local win = W.activeWindow()

    -- a hidden window a focus dispatch asked for comes back and is raised
    -- (a re-fit would cut the restore short); one Hyprland fell back to
    -- stays hidden and hands focus to the last window still showing
    if win and stateOf(win.address).minimized then
        if W.restoreWanted[win.address] then
            W.restoreMinimized(win)
            hl.dispatch(hl.dsp.window.bring_to_top())
        else
            W.focusShowing(win)
        end
        return
    end

    -- normally already done by the window.fullscreen hook
    win = unflagFloating(win)

    if not win or not win.class or win.fullscreen ~= 0 then return end
    if not monocleOn(win.workspace) then return end

    if win.floating then
        -- Hyprland doesn't raise floaters
        if hasTag(win, "monocle") then hl.dispatch(hl.dsp.window.bring_to_top()) end
        return
    end
    -- by class too: a Quickshell window can be focused before its float lands
    if W.isShell(win) then return end
    if stateOf(win.address).small then return end

    local mon = hl.get_active_monitor()
    if not mon then return end

    -- a tiled window left in monocle sits under every floater, so it can't
    -- be raised: it's floated into monocle instead
    if not W.isPopout(win) then
        setWindowMonocle(win, true, mon)
        hl.dispatch(hl.dsp.window.bring_to_top())
        return
    end

    -- a lone window already fills the area with fullscreen=0
    if W.isAlreadyFull(win, mon) then return end

    hl.dispatch(hl.dsp.window.fullscreen({mode="maximized"}))
end

-- KEEPING WINDOWS ON SCREEN -------------------------------------------------

-- An X11 app can place its own window, and some put it at the screen's
-- corner (Java's at 0,0), under the bar. Once it has, a floater at the
-- corner is centred, as a new window is, and one reaching past the usable
-- area is moved back inside it.
local function keepX11Inside(addr)
    local win = hl.get_window("address:" .. addr)
    local mon = win and win.monitor
    if not win or not win.mapped or not win.floating or win.pinned or win.fullscreen ~= 0
            or hasTag(win, "menu") or not mon then return end
    local area = usableArea(mon)
    local x, y = win.at.x, win.at.y
    if x == mon.x and y == mon.y then
        x, y = area.x + (area.w - win.size.x) / 2, area.y + (area.h - win.size.y) / 2
    end
    x = math.max(area.x, math.min(x, area.x + area.w - win.size.x))
    y = math.max(area.y, math.min(y, area.y + area.h - win.size.y))
    if math.abs(x - win.at.x) < 1 and math.abs(y - win.at.y) < 1 then return end
    hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = "address:" .. addr }))
end
function W.onOpenX11(win)
    if not win or not win.xwayland or win.class == "" then return end
    local addr = win.address
    hl.timer(function() keepX11Inside(addr) end, { timeout = 300, type = "oneshot" })
end

-- A Window Rules entry placed on a side ("place": "left" or "right") runs
-- the usable height against that edge, at its own or its entry's width.
-- Again once the app has sized it (Steam's friends list sets its own).
local function placeOnSide(addr)
    local win = hl.get_window("address:" .. addr)
    local side = win and (hasTag(win, "place-right") and "right" or hasTag(win, "place-left") and "left")
    if not side or not win.floating or win.fullscreen ~= 0 or not win.monitor then return end
    local area = fillArea(win, win.monitor)
    local w = math.min(win.size.x, area.w)
    local x = side == "right" and area.x + area.w - w or area.x
    moveTo("address:" .. addr, { x = math.floor(x), y = math.floor(area.y), w = math.floor(w), h = math.floor(area.h) })
end
function W.onOpenPlace(win)
    if not win then return end
    local addr = win.address
    placeOnSide(addr)
    hl.timer(function() placeOnSide(addr) end, { timeout = 300, type = "oneshot" })
end

-- Moves a floater that reaches past the usable area back inside it, shrunk
-- if it must be.
local function pullInside(w, area)
    local r = W.clampInto(area, w.at.x, w.at.y, w.size.x, w.size.y)
    applyRect(w, r)
end

-- Refills every filled window, and pulls the other floaters `astray` picks
-- back inside. Popouts, menus, pinned windows and ones placed on a side stay.
local function refit(astray)
    for _, w in ipairs(hl.get_windows()) do
        if w.floating and w.mapped and not w.hidden and w.fullscreen == 0 and w.monitor and W.isSettled(w) then
            if hasTag(w, "filled") then
                sizeToFullFloat(w, w.monitor)
            elseif W.isManaged(w) and not w.pinned and not W.isPopout(w) and not hasTag(w, "menu")
                    and not hasTag(w, "place-left") and not hasTag(w, "place-right") then
                local area = usableArea(w.monitor)
                if astray(w, area) then pullInside(w, area) end
            end
        end
    end
end

-- A floater whose monitor is smaller than the one it was sized for (a
-- workspace follows a monitor plugged in live): bigger than the usable area,
-- or its centre off the monitor.
local function strandedOn(w, area)
    local mon = w.monitor
    local cx, cy = w.at.x + w.size.x / 2, w.at.y + w.size.y / 2
    return w.size.x > area.w + 4 or w.size.y > area.h + 4
        or cx < mon.x or cx > mon.x + mon.width / mon.scale
        or cy < mon.y or cy > mon.y + mon.height / mon.scale
end

-- A floater sent to a smaller monitor comes inside it; refitMoved has the
-- filled ones.
function W.fitSent(win)
    win = hl.get_window("address:" .. win.address)
    if not win or not win.floating or win.fullscreen ~= 0 or not win.monitor or hasTag(win, "filled")
            or not W.isSettled(win) then return end
    local area = fillArea(win, win.monitor)
    if strandedOn(win, area) then pullInside(win, area) end
end

-- the monitor's workspaces follow it a moment after the event
function W.onMonitorsChanged()
    refit(strandedOn)
    hl.timer(function() refit(strandedOn) end, { timeout = 400, type = "oneshot" })
end

-- The bar and the Dock call this after their reserved edge changes (moved,
-- resized, shown or hidden). Tiled windows are handled by Hyprland; a
-- floater that now reaches under a bar or the Dock moves (and shrinks, if
-- it must) back into the usable area.
function singularityRefitWindows()
    refit(function(w, area)
        return w.at.x < area.x - 1 or w.at.y < area.y - 1
            or w.at.x + w.size.x > area.x + area.w + 1 or w.at.y + w.size.y > area.y + area.h + 1
    end)
end
-- after a reload, the gaps may have changed
hl.timer(singularityRefitWindows, { timeout = 200, type = "oneshot" })
hl.timer(function()
    for _, w in ipairs(hl.get_windows()) do syncFillBorder(w.address) end
end, { timeout = 300, type = "oneshot" })

-- THE LAYOUT RULES ----------------------------------------------------------
-- The monocle and fullscreen rules act at map time, so they're
-- switched to the active workspace's layout on every workspace change and
-- on SUPER+M. The toast announces only a change (SUPER+M always).
local rulesMonocle = nil
function W.applyLayoutRules(announce)
    local ws = hl.get_active_workspace()
    if ws and ws.special then return end
    local on = monocleOn(ws)
    -- Monocle routes pointer input on hover while keyboard focus waits for a click.
    hl.config({ input = { follow_mouse = on and 2 or 1 } })
    R.monocleRule:set_enabled(on)
    for _, f in ipairs(R.fullscreenRules) do f.rule:set_enabled(on and (not f.app or f.app.on)) end
    if announce or (rulesMonocle ~= nil and rulesMonocle ~= on) then
        hl.exec_cmd("qs ipc call layout set " .. (on and "monocle" or "dwindle"))
    end
    rulesMonocle = on
end

-- SUPER+M: monocle or dwindle on the focused workspace, converting its
-- open windows; hidden ones keep their state until they come back.
function toggleLayout()
    local ws = hl.get_active_workspace()
    if not ws or ws.special then return end
    local on = not monocleOn(ws)
    W.setMonocle(ws, on)

    W.applyLayoutRules(true)

    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.id == ws.id and not stateOf(w.address).minimized then
            setWindowMonocle(w, on, w.monitor or hl.get_active_monitor())
        end
    end
    W.scheduleParking()
end
