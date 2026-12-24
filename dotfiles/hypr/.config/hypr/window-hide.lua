-- HIDING WINDOWS. SUPER+C hides a window below the screen, animated per the
-- window style (slide, or fade then move), and transparent while hidden; a
-- tiled window is floated first, and a focus dispatch aimed at it brings it
-- back. SUPER+D hides them all. Windows a filled one covers are parked the
-- same way, to stop their frames.

local W = require("window-core")
local S = W.S
local hasTag, tag, tagsOf, stateOf = W.hasTag, W.tag, W.tagsOf, W.stateOf
local setProp, moveTo, jumpTo, afterAnimation, shrunk = W.setProp, W.moveTo, W.jumpTo, W.afterAnimation, W.shrunk
local notifyShell, monocleOn = W.notifyShell, W.monocleOn
local windowAnim, windowSlides, windowShrink = S.windowAnim, S.windowSlides, S.windowShrink
local windowSpeed, fadeSpeed = S.windowSpeed, S.fadeSpeed

-- SUPER+C's saved rect, also kept as a tag so it survives a config reload.
local function minimizedTag(m)
    return string.format("minimized_%d_%d_%d_%d_%d_%d",
        m.x, m.y, m.w, m.h, m.tiled and 1 or 0, m.fullscreen)
end

local function hiddenRect(r, mon)
    -- mon.height is in pixels, the layout in logical ones
    local y = windowAnim == "drop" and mon.y - r.h - 100 or mon.y + math.ceil(mon.height / mon.scale) + 100
    return { x = r.x, y = y, w = r.w, h = r.h }
end

-- Where a hidden or parked window goes back to: all of its monitor if it
-- filled it, else the rect saved, brought inside when its monitor has gone or
-- shrunk since.
local function homeRect(win, saved, mon)
    if not mon then return saved end
    local r
    if hasTag(win, "filled") then
        r = W.fillArea(win, mon)
    else
        local area = W.G.area(mon)
        local cx, cy = saved.x + saved.w / 2, saved.y + saved.h / 2
        if saved.w <= area.w + 4 and saved.h <= area.h + 4
                and cx >= mon.x and cx <= mon.x + mon.width / mon.scale
                and cy >= mon.y and cy <= mon.y + mon.height / mon.scale then return saved end
        r = W.clampInto(area, saved.x, saved.y, saved.w, saved.h)
    end
    return { x = math.floor(r.x), y = math.floor(r.y), w = math.floor(r.w), h = math.floor(r.h) }
end

-- Puts a SUPER+C-hidden window back, animated per the window style,
-- re-tiles it if it was tiled, then brings it into its workspace's layout
-- if SUPER+M switched it meanwhile. `instant`: no animation (show
-- desktop).
function W.restoreMinimized(win, instant)
    local st = stateOf(win.address)
    local saved = st.minimized
    st.minimized = nil
    W.restoreWanted[win.address] = nil
    st.hideGen = (st.hideGen or 0) + 1
    local gen = st.hideGen
    local addr = "address:" .. win.address
    tag(addr, "-" .. minimizedTag(saved))
    local home = homeRect(win, saved, win.monitor)
    -- hidden by show desktop: the bar's button reads the tag
    if hasTag(win, "showdesktop") then
        tag(addr, "-showdesktop")
        notifyShell()
    end

    -- skipped if it was hidden again, or closed, in the meantime
    local function current()
        return W.windowState[win.address] == st and st.hideGen == gen
    end
    -- re-tiled only once it has arrived, or a maximized window would hide
    -- the rest while it fades in
    local function retile()
        if not current() then return end
        if saved.tiled then
            hl.dispatch(hl.dsp.window.float({ action = "disable", window = addr }))
            if saved.fullscreen ~= 0 then
                hl.dispatch(hl.dsp.window.fullscreen({
                    mode = saved.fullscreen == 1 and "maximized" or "fullscreen", action = "set", window = addr }))
            end
        elseif saved.fullscreen == 2 and win.fullscreen_client ~= 0 then
            hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 2, client = win.fullscreen_client, window = addr }))
        end
        local w = hl.get_window(addr)
        if w and w.workspace and not w.workspace.special and saved.monocle ~= nil
                and saved.monocle ~= monocleOn(w.workspace) then
            W.setWindowMonocle(w, not saved.monocle, w.monitor)
        end
        -- with animations off this is after `settling` has ended
        W.syncFillBorder(win.address)
    end
    -- nothing places or remembers it until it has arrived
    st.settling = true
    afterAnimation(math.max(windowSpeed, fadeSpeed) + 1, function()
        if current() then
            st.settling = nil
            W.syncFillBorder(win.address)
        end
    end)
    local function show()
        if not current() then return end
        if windowAnim ~= "fade" then moveTo(addr, home) end
        -- slide too: the window may have been hidden under another style
        setProp(addr, "opacity", "1")
        afterAnimation(windowSpeed, retile)
    end

    if instant then
        moveTo(addr, home)
        setProp(addr, "opacity", "1")
        retile()
        st.settling = nil
        W.syncFillBorder(win.address)
    elseif windowSlides then
        show()
    else
        jumpTo(addr, windowShrink and shrunk(home) or home, show)
    end
end
local restoreMinimized = W.restoreMinimized

-- A window hidden with nothing else showing keeps the focus, so sizing or
-- maximizing can be asked of it: it comes back as it was instead. Sized
-- where it hides, it would show while still counted as hidden, without the
-- square corners and missing border of a filled one. True if it was hidden.
function W.showIfHidden(win)
    if not stateOf(win.address).minimized then return false end
    restoreMinimized(win)
    return true
end

local function parkTag(r)
    return string.format("parked_%d_%d_%d_%d", r.x, r.y, r.w, r.h)
end

local function minimizeWindow(win, instant)
    local st = stateOf(win.address)
    local mon = win.monitor or hl.get_active_monitor()
    if not mon then return end
    local addr = "address:" .. win.address

    local tiled = not win.floating
    if not tiled then win = W.unflagFloating(win) end
    -- a fullscreen floater can't be moved: it drops the fullscreen on
    -- Hyprland's side only, and gets it back when it returns
    local fullscreen = win.fullscreen
    if not tiled and fullscreen == 2 then
        hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = win.fullscreen_client, window = addr }))
        win = hl.get_window(addr) or win
    end
    local r = { x = math.floor(win.at.x), y = math.floor(win.at.y),
                w = math.floor(win.size.x), h = math.floor(win.size.y),
                tiled = tiled, fullscreen = fullscreen,
                monocle = monocleOn(win.workspace) }
    -- a parked window comes back where it was before it was parked
    if st.parked then
        local back = homeRect(win, st.parked, mon)
        r.x, r.y, r.w, r.h = back.x, back.y, back.w, back.h
        tag(addr, "-" .. parkTag(st.parked))
        st.parked = nil
        instant = true
    end
    st.minimized = r
    st.hideGen = (st.hideGen or 0) + 1
    local gen = st.hideGen
    tag(addr, "+" .. minimizedTag(r))

    -- skipped if it was restored, or closed, in the meantime
    local function current()
        return W.windowState[win.address] == st and st.hideGen == gen
    end

    local function gone()
        if not current() then return end
        if not windowSlides then jumpTo(addr, hiddenRect(r, mon)) end
        W.focusShowing(win)
    end
    local function hide()
        if not current() then return end
        if windowAnim == "none" then return gone() end
        if windowSlides then
            moveTo(addr, hiddenRect(r, mon))
        else
            setProp(addr, "opacity", "0")
            if windowShrink then moveTo(addr, shrunk(r)) end
        end
        afterAnimation(windowSlides and windowSpeed or fadeSpeed, gone)
    end

    if tiled then
        if r.fullscreen ~= 0 then
            hl.dispatch(hl.dsp.window.fullscreen({
                mode = r.fullscreen == 1 and "maximized" or "fullscreen", action = "unset", window = addr }))
        end
        hl.dispatch(hl.dsp.window.float({ action = "enable", window = addr }))
        if instant then moveTo(addr, hiddenRect(r, mon)) else jumpTo(addr, r, hide) end
    elseif instant then
        moveTo(addr, hiddenRect(r, mon))
    else
        hide()
    end
end

function toggleMinimize()
    local win = hl.get_active_window()
    if not win then return end
    if stateOf(win.address).minimized then restoreMinimized(win) else minimizeWindow(win) end
end

-- The Dock and the open-windows strip: a click on the window in focus
-- minimizes it, and the next brings it back: a hidden window keeps focus
-- when nothing else is showing. `address` with or without its 0x.
function singularityMinimize(address)
    local want = tostring(address):gsub("^0x", "")
    for _, w in ipairs(hl.get_windows()) do
        if tostring(w.address):gsub("^0x", "") == want then
            if stateOf(w.address).minimized then
                hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address }))
                hl.dispatch(hl.dsp.window.bring_to_top())
            else
                minimizeWindow(w)
            end
            return
        end
    end
end

-- SUPER+D and the bar's show-desktop button: hides every showing window on
-- every non-special workspace (tagged "showdesktop"), or brings those back
-- and focuses the last used one. Always instant (no_anim held until drawn).
function singularityShowDesktop()
    local showing, hidden = {}, {}
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and not w.hidden and w.workspace and not w.workspace.special and not W.isShell(w) then
            if not stateOf(w.address).minimized then
                showing[#showing + 1] = w
            elseif hasTag(w, "showdesktop") then
                hidden[#hidden + 1] = w
            end
        end
    end
    local touched = #showing > 0 and showing or hidden
    if #touched == 0 then return end
    for _, w in ipairs(touched) do setProp("address:" .. w.address, "no_anim", "1") end

    if #showing > 0 then
        for _, w in ipairs(showing) do
            tag("address:" .. w.address, "+showdesktop")
            minimizeWindow(w, true)
        end
    else
        local ws = hl.get_active_workspace()
        local last
        for _, w in ipairs(hidden) do
            restoreMinimized(w, true)
            if ws and w.workspace.id == ws.id
                    and (not last or w.focus_history_id < last.focus_history_id) then
                last = w
            end
        end
        if last then hl.dispatch(hl.dsp.focus({ window = "address:" .. last.address })) end
    end

    hl.timer(function()
        for _, w in ipairs(touched) do setProp("address:" .. w.address, "no_anim", "0") end
    end, { timeout = 30, type = "oneshot" })
    notifyShell()
end

-- PARKING. Hyprland keeps sending frames to main windows a filled one
-- covers completely, so they're parked below the screen, where they're
-- throttled. Each visible monocle stack keeps everything down to the first
-- covering window plus the one under it. Focusing a parked window brings it
-- back. Only main windows park, and not grouped ones. The
-- "parked_x_y_w_h" tag survives a reload.
local function parkable(w)
    return w.mapped and w.floating and not w.pinned and not w.group
        and hasTag(w, "monocle") and not W.isPopout(w)
end

local function covers(w)
    if w.fullscreen == 2 then return true end
    local mon = w.workspace and w.workspace.monitor or w.monitor
    return mon ~= nil and W.isFitted(w, W.fillArea(w, mon))
end

local function parkWin(w)
    local st = stateOf(w.address)
    local mon = w.workspace and w.workspace.monitor or w.monitor
    if st.parked or st.minimized or st.settling or not mon then return end
    local r = { x = math.floor(w.at.x), y = math.floor(w.at.y), w = math.floor(w.size.x), h = math.floor(w.size.y) }
    st.parked = r
    local addr = "address:" .. w.address
    tag(addr, "+" .. parkTag(r))
    jumpTo(addr, hiddenRect(r, mon))
end

local function unparkWin(w)
    local st = stateOf(w.address)
    if not st.parked then return end
    local mon = w.workspace and w.workspace.monitor or w.monitor
    local back = homeRect(w, st.parked, mon)
    local addr = "address:" .. w.address
    tag(addr, "-" .. parkTag(st.parked))
    st.parked = nil
    if not w.floating then return end
    jumpTo(addr, back, function() W.syncFillBorder(w.address) end)
end

local function syncParking()
    local stacks = {}
    for _, mon in ipairs(hl.get_monitors()) do
        local ws = mon.active_workspace
        if ws and monocleOn(ws) then stacks[ws.id] = {} end
    end
    for _, w in ipairs(hl.get_windows()) do
        local st = stateOf(w.address)
        local stack = w.workspace and stacks[w.workspace.id]
        if stack and parkable(w) and not st.minimized then
            table.insert(stack, 1, w)
        elseif st.parked and not (w.workspace and monocleOn(w.workspace) and parkable(w)) then
            -- out of monocle, or no longer a window that parks
            unparkWin(w)
        end
    end
    for _, stack in pairs(stacks) do
        local keep = #stack
        for i, w in ipairs(stack) do
            if covers(w) then
                keep = i + 1
                break
            end
        end
        for i, w in ipairs(stack) do
            if i <= keep then unparkWin(w) else parkWin(w) end
        end
    end
end

-- once per burst of events, on the next tick
local parkPending = false
function W.scheduleParking()
    if parkPending then return end
    parkPending = true
    hl.timer(function()
        parkPending = false
        syncParking()
    end, { timeout = 1, type = "oneshot" })
end

-- the focused window comes back at once and goes on top, or the next sync
-- would park it again
function W.onFocusUnpark()
    local win = W.activeWindow()
    if win and stateOf(win.address).parked then
        unparkWin(win)
        hl.dispatch(hl.dsp.window.bring_to_top())
    end
    W.scheduleParking()
end

-- after a reload: the parked and minimized windows from their tags; one
-- caught mid-fade is moved away now, then the stacks are synced afresh
for _, w in ipairs(hl.get_windows()) do
    for _, t in ipairs(tagsOf(w)) do
        t = tostring(t)
        local x, y, pw, ph = t:match("^parked_(%-?%d+)_(%-?%d+)_(%d+)_(%d+)$")
        if x then
            stateOf(w.address).parked = { x = tonumber(x), y = tonumber(y), w = tonumber(pw), h = tonumber(ph) }
        end
        local mx, my, width, height, tiled, fullscreen =
            t:match("^minimized_(%-?%d+)_(%-?%d+)_(%d+)_(%d+)_([01])_(%d+)$")
        if mx then
            local r = { x = tonumber(mx), y = tonumber(my), w = tonumber(width), h = tonumber(height),
                        tiled = tiled == "1", fullscreen = tonumber(fullscreen) }
            stateOf(w.address).minimized = r
            local mon = w.monitor
            if mon and w.at.y + w.size.y > mon.y and w.at.y < mon.y + mon.height then
                jumpTo("address:" .. w.address, hiddenRect(r, mon))
            end
        end
    end
end
hl.timer(syncParking, { timeout = 300, type = "oneshot" })
