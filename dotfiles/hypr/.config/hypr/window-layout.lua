-- Monocle and dwindle. In monocle (the default) every window floats and fills
-- its monitor or sits at its remembered shape, one on top; in dwindle they
-- tile. SUPER+M picks a workspace's layout, Settings can pin one. Also where
-- windows are placed, kept on screen and re-fitted when monitors or bars
-- change.

local W = require("window-core")
local R = W.R
local hasTag, tag, stateOf, moveTo = W.hasTag, W.tag, W.stateOf, W.moveTo
local monocleOn, isMonocleExempt = W.monocleOn, W.isMonocleExempt
local placeMonocle, setShape, shapeRect, shapeOf = W.placeMonocle, W.setShape, W.shapeRect, W.shapeOf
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
    if hasTag(win, "monocle") then
        setShape(win, nil)
        placeMonocle(win)
    else
        sizeToFullFloat(win)
    end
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
-- every window tiles, whatever its rules, but popups, menus and pinned windows;
-- an app's own fullscreen is left alone.
function W.setWindowMonocle(w, on, mon)
    if not W.isManaged(w) then return end
    if w.pinned or hasTag(w, "menu") then return end
    local addr = "address:" .. w.address
    if W.isPopout(w) or hasTag(w, "modal") or R.isPrompt(w.class) then return end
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
        elseif not w.floating and w.fullscreen ~= 2 then
            if w.fullscreen == 1 then
                hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = addr }))
            end
            hl.dispatch(hl.dsp.window.float({ action = "enable", window = addr }))
            if hasTag(w, "rule-fill") then
                tag(addr, "+monocle")
                -- filling: not a shape captureShape() took while it floated
                setShape(w, nil)
                placeMonocle(w, mon)
            else
                -- not filled: floated where it is, centred
                tag(addr, "+natural")
                hl.dispatch(hl.dsp.window.center({ window = addr }))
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
    -- the rule's copy of the monocle tag carries the *
    for _, t in ipairs({ "-monocle", "-natural", "-monocle*", "-filled" }) do tag(addr, t) end
    setShape(w, nil)
    st.small = nil
end
local setWindowMonocle = W.setWindowMonocle

-- A new window of an app opening right on top of another of its windows
-- steps down and right of it.
local function cascade(win)
    win = hl.get_window("address:" .. win.address) or win
    local mon = win.monitor
    if not mon or not win.workspace or not W.rememberable(win) then return end
    if hasTag(win, "monocle") and not stateOf(win.address).shape then return end
    local area = fillArea(win, mon)
    local x, y = win.at.x, win.at.y
    local function taken()
        for _, o in ipairs(hl.get_windows()) do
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
    if hasTag(win, "monocle") then W.captureShape(win) end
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
    if elsewhere and on ~= W.inMonocleState(fresh) and not (on and isMonocleExempt(fresh)) then
        setWindowMonocle(fresh, on, fresh.monitor)
        if not on then return end
        fresh = hl.get_window("address:" .. win.address) or fresh
    end
    -- tagged natural so SUPER+M tiles it again
    if on and fresh.floating and not hasTag(fresh, "monocle") and not isMonocleExempt(fresh)
            and not fresh.pinned and not hasTag(fresh, "popout") then
        tag("address:" .. win.address, "+natural")
    end
    -- placed per its remembered shape; exempt windows, and a torn-off tab
    -- holdPopup placed after its owner, keep their size
    if not on or stateOf(win.address).placedFromOwner then return end
    fresh = hl.get_window("address:" .. win.address) or fresh
    local mon = fresh.monitor
    local shape = nil
    if W.rememberable(fresh) and mon then shape = W.recallShape(fresh, mon) end
    local full = shape == "fullscreen"
    if full then shape = nil end
    if hasTag(fresh, "monocle") then
        if shape ~= nil or full then setShape(fresh, shape or nil) end
        placeMonocle(fresh)
    elseif shape == false then
        sizeToFullFloat(fresh, mon)
    elseif shape then
        moveTo("address:" .. fresh.address, shapeRect(fresh, mon, shape))
    end
    if full then
        hl.dispatch(hl.dsp.window.fullscreen({
            mode = "fullscreen", action = "set", window = "address:" .. fresh.address }))
        return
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

-- A window moved to another workspace takes on its layout, or re-fits to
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
    if on ~= W.inMonocleState(win) then
        setWindowMonocle(win, on, ws.monitor or win.monitor)
    else
        W.refitMoved(win, ws.monitor)
    end
end

-- Focuses the most recently used window still showing on `hidden`'s
-- workspace, if there is one.
function W.focusShowing(hidden)
    local next
    for _, w in ipairs(hl.get_windows()) do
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
-- hands focus on, a monocle window is re-fitted and raised, a tiled window
-- left in monocle is floated into it, a dwindle one is maximized if it's alone.
function W.onFocus()
    local win = hl.get_active_window()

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
        -- monocle windows are raised on focus (Hyprland doesn't raise floaters)
        if hasTag(win, "monocle") then
            -- re-fit one left sized for another monitor
            if win.monitor then placeMonocle(win, win.monitor) end
            hl.dispatch(hl.dsp.window.bring_to_top())
        end
        return
    end
    -- by class too: a Quickshell window can be focused before its float lands
    if W.isShell(win) then return end
    if stateOf(win.address).small then return end

    local mon = hl.get_active_monitor()
    if not mon then return end

    -- a tiled window left in monocle sits under every floater, so it can't
    -- be raised: it's floated into monocle instead
    if not isMonocleExempt(win) then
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

-- Re-fits every monocle window when the monitors change (dock, undock,
-- resolution, arrangement), keeping their shapes.
local function refitMonocle()
    for _, w in ipairs(hl.get_windows()) do
        if w.floating and hasTag(w, "monocle") and monocleOn(w.workspace) and w.monitor then
            placeMonocle(w, w.monitor)
        end
    end
end

-- a floater the layout leaves where it is (not a menu, a pinned window or
-- one of the shell's)
local function free(w)
    return w.floating and w.mapped and not w.hidden and w.fullscreen == 0 and w.monitor
        and not w.pinned and w.class and w.class ~= "" and not isMonocleExempt(w) and not hasTag(w, "menu")
end

-- Pulls a floater back on screen when its monitor is smaller than the one it
-- was sized for (a workspace follows a monitor plugged in live): one bigger
-- than the usable area shrinks to it, one whose centre is off the monitor
-- moves in. Monocle and filled windows have their own re-fit.
local function fitOverflowing()
    for _, w in ipairs(hl.get_windows()) do
        local mon = w.monitor
        if free(w) and not hasTag(w, "monocle") and not hasTag(w, "filled") and W.isSettled(w) then
            local area = usableArea(mon)
            local cx, cy = w.at.x + w.size.x / 2, w.at.y + w.size.y / 2
            local off = cx < mon.x or cx > mon.x + mon.width / mon.scale
                or cy < mon.y or cy > mon.y + mon.height / mon.scale
            if off or w.size.x > area.w + 4 or w.size.y > area.h + 4 then pullInside(w, area) end
        end
    end
end

-- the monitor's workspaces follow it a moment after the event
function W.onMonitorsChanged()
    refitMonocle()
    fitOverflowing()
    hl.timer(function() refitMonocle() fitOverflowing() end, { timeout = 400, type = "oneshot" })
end

-- The bar and the Dock call this after their reserved edge changes (moved,
-- resized, shown or hidden). Tiled windows are handled by Hyprland;
-- floating fills and monocle shapes are ours to refit, and any other
-- floater that now reaches under a bar or the Dock moves (and shrinks, if
-- it must) back into the usable area.
function singularityRefitWindows()
    for _, w in ipairs(hl.get_windows()) do
        if w.floating and w.fullscreen == 0 and w.monitor then
            local st = stateOf(w.address)
            if not (st.minimized or st.parked or st.settling) then
                if hasTag(w, "monocle") and monocleOn(w.workspace) then
                    placeMonocle(w, w.monitor)
                elseif hasTag(w, "filled") then
                    sizeToFullFloat(w, w.monitor)
                elseif free(w) and not st.refilling then
                    local area = usableArea(w.monitor)
                    local x, y, ww, wh = w.at.x, w.at.y, w.size.x, w.size.y
                    if x < area.x - 1 or y < area.y - 1
                            or x + ww > area.x + area.w + 1 or y + wh > area.y + area.h + 1 then
                        pullInside(w, area)
                    end
                end
            end
        end
    end
end
-- A filled window's old geometry may predate the new edge gap. Its tag
-- keeps it filled across a reload; only capture an unfilled mouse resize.
hl.timer(function()
    local active = hl.get_active_window()
    if active and not hasTag(active, "filled") then W.captureShape(active) end
    singularityRefitWindows()
    fitOverflowing()
end, { timeout = 200, type = "oneshot" })
hl.timer(function()
    for _, w in ipairs(hl.get_windows()) do syncFillBorder(w.address) end
end, { timeout = 300, type = "oneshot" })

-- THE LAYOUT RULES ----------------------------------------------------------
-- The monocle, natural and fullscreen rules act at map time, so they're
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
    R.naturalRule:set_enabled(on)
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
