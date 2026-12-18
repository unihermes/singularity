-- POPOUTS. A window from an app that already has one up, unless a bind or
-- the launcher just launched something (markLaunch). It floats centred over
-- its owner at its remembered size (per app and title), else its own; one
-- asking for nearly the whole screen gets POPOUT_SHARE instead. A
-- dialog-sized popout blocks its owner like a modal dialog. A browser's
-- popout is a torn-off tab instead. Menus and X11 popups are kept with their
-- owner here too.

local W = require("window-core")
local R = W.R
local hasTag, tag, tagsOf, stateOf, moveTo = W.hasTag, W.tag, W.tagsOf, W.stateOf, W.moveTo
local isPopout, monocleOn, fillArea, isFitted = W.isPopout, W.monocleOn, W.fillArea, W.isFitted
local BROWSER_CLASSES, popupOpts, sizes = R.BROWSER_CLASSES, W.popupOpts, W.sizes
local notifyShell = W.notifyShell

local POPOUT_SHARE = { 0.5, 0.6 }
local TEAR_GRAB = { 48, 16 }
local CASCADE = 32

-- Windows open at load (a reload) are left alone.
local knownWindows = {}
for _, w in ipairs(hl.get_windows()) do knownWindows[w.address] = true end

-- A launch is pending: set by markLaunch (window-apps), cleared by the next
-- window or after a few seconds.
W.launch = { waiting = false }

-- the key a popout's size is remembered under: app and opening title,
-- unless the title looks like a document's
local function popoutKey(win)
    local title = win.initial_title or win.title or ""
    if title == "" or #title > 40 or title:find(" [-—–|] ") then return nil end
    return "popout:" .. win.class .. ":" .. title
end

-- OWNERS AND BLOCKING -------------------------------------------------------
-- A dialog-sized popout blocks its owner: focusing the owner (a click on it,
-- alt-tab) brings up the popout instead. Not no_focus, which would pass a
-- click on the owner through to the window behind it. Kept on tags too
-- ("owner_<addr>", "blocked"), since this table doesn't survive a reload.
local popoutOwner = {}
W.popoutOwner = popoutOwner

local function setBlocked(ownerAddr, on)
    local addr = "address:" .. ownerAddr
    if not hl.get_window(addr) then return end
    tag(addr, (on and "+" or "-") .. "blocked")
    notifyShell()
end

function W.blockOwner(popAddr, ownerAddr)
    popoutOwner[popAddr] = ownerAddr
    tag("address:" .. popAddr, "+owner_" .. ownerAddr)
    setBlocked(ownerAddr, true)
end
local blockOwner = W.blockOwner

local function releasePopout(popAddr)
    local ownerAddr = popoutOwner[popAddr]
    if not ownerAddr then return end
    popoutOwner[popAddr] = nil
    tag("address:" .. popAddr, "-owner_" .. ownerAddr)
    for _, o in pairs(popoutOwner) do
        if o == ownerAddr then return end
    end
    setBlocked(ownerAddr, false)
end

-- The owner's most recently used popout.
function W.blockingPopout(ownerAddr)
    local best
    for p, o in pairs(popoutOwner) do
        local w = o == ownerAddr and hl.get_window("address:" .. p)
        if w and (not best or w.focus_history_id < best.focus_history_id) then best = w end
    end
    return best
end
local blockingPopout = W.blockingPopout

-- after a reload: the owners from their popouts' tags
for _, w in ipairs(hl.get_windows()) do
    for _, t in ipairs(tagsOf(w)) do
        local o = tostring(t):match("^owner_(.+)$")
        if o and hl.get_window("address:" .. o) then popoutOwner[w.address] = o end
    end
end
for _, w in ipairs(hl.get_windows()) do
    -- no_focus outlives a reload: owners blocked by the old way
    if hasTag(w, "blocked") then W.setProp("address:" .. w.address, "no_focus", "0") end
    if hasTag(w, "blocked") and not blockingPopout(w.address) then setBlocked(w.address, false) end
end

-- Focus lands on a blocked owner (its pointer rests on it): it goes to the
-- popout. Once per owner in half a second: with follow_mouse = 1 a pointer
-- resting on the owner takes focus back after every raise, and the two would
-- trade focus until the app's Wayland connection overflows.
local redirectedFrom = {}
function W.redirectBlocked()
    local win = hl.get_active_window()
    local pop = win and blockingPopout(win.address)
    if not pop or redirectedFrom[win.address] then return end
    local owner = win.address
    redirectedFrom[owner] = true
    hl.timer(function() redirectedFrom[owner] = nil end, { timeout = 500, type = "oneshot" })
    local addr = "address:" .. pop.address
    -- next tick, after the hooks that raise the window just focused
    hl.timer(function()
        hl.dispatch(hl.dsp.focus({ window = addr }))
        hl.dispatch(hl.dsp.window.bring_to_top())
    end, { timeout = 1, type = "oneshot" })
end

-- an X11 window comes back with its old address and tags, so an
-- owner hidden while blocked (Steam to its tray) would stay blocked
function W.releaseStaleBlock(win)
    if win and hasTag(win, "blocked") and not blockingPopout(win.address) then setBlocked(win.address, false) end
end

-- OWNER LOOKUP --------------------------------------------------------------

-- on the workspace in front of you (or the shown scratchpad), where a new
-- window maps
function W.onActiveWorkspace(win)
    local mon = hl.get_active_monitor()
    local active = mon and (mon.active_special_workspace or mon.active_workspace)
    return win.workspace and active and win.workspace.id == active.id
end
local onActiveWorkspace = W.onActiveWorkspace

-- The window a new one came from: the app's most recently used window, one
-- of its main ones if it has any. Returns it and whether it's a main one.
local function popoutOwnerOf(win)
    local owner, ownerMain
    for _, w in ipairs(hl.get_windows()) do
        if w.pid == win.pid and w.address ~= win.address and w.mapped then
            local main = not isPopout(w)
            if not owner or (main and not ownerMain)
                    or (main == ownerMain and w.focus_history_id < owner.focus_history_id) then
                owner, ownerMain = w, main
            end
        end
    end
    return owner, ownerMain
end

-- A window an app opens by itself goes to its owner's workspace, not the
-- one you're on, unless just launched, pinned, or sent by a Window Rules
-- entry. A browser's opened with the cursor off its owner (a tab dragged
-- out) goes to the workspace under the cursor instead. Returns the window
-- after the move.
local function followOwner(win)
    if W.launch.waiting or hasTag(win, "app-opened") or win.pinned or hasTag(win, "rule-ws") or not onActiveWorkspace(win) then return win end
    local owner = popoutOwnerOf(win)
    local ws = owner and owner.workspace
    local cur = owner and BROWSER_CLASSES[win.class] and hl.get_cursor_pos()
    if cur and not (cur.x >= owner.at.x and cur.x < owner.at.x + owner.size.x
            and cur.y >= owner.at.y and cur.y < owner.at.y + owner.size.y) then
        local mon = hl.get_monitor_at_cursor()
        ws = mon and (mon.active_special_workspace or mon.active_workspace) or ws
    end
    if not ws or ws.id == win.workspace.id then return win end
    local special = ws.name and ws.name:find("^special:")
    hl.dispatch(hl.dsp.window.move({ workspace = special and ws.name or ws.id,
        window = "address:" .. win.address, follow = false }))
    return hl.get_window("address:" .. win.address) or win
end

-- MENUS ---------------------------------------------------------------------
-- A menu goes on its owner's workspace: Hyprland puts an X11 one on the
-- regular workspace of the monitor it's on, under a shown scratchpad.
-- Checked again once the app has placed it, and whenever it's moved.
local menuOwner = {}
local function syncMenu(addr)
    local win = hl.get_window("address:" .. addr)
    local owner = menuOwner[addr] and hl.get_window("address:" .. menuOwner[addr])
    if not win or not owner or not win.workspace or not owner.workspace
            or win.workspace.id == owner.workspace.id then return end
    hl.dispatch(hl.dsp.window.move({ workspace = owner.workspace.special and owner.workspace.name or owner.workspace.id,
        window = "address:" .. addr, follow = false }))
end
local function keepMenuWithOwner(addr)
    local win = hl.get_window("address:" .. addr)
    local owner = win and popoutOwnerOf(win)
    if not owner then return end
    menuOwner[addr] = owner.address
    syncMenu(addr)
    hl.timer(function() syncMenu(addr) end, { timeout = 50, type = "oneshot" })
end
function W.syncMenuOnMove(win)
    if win and menuOwner[win.address] then syncMenu(win.address) end
end

-- A titled X11 menu, tooltip or dropdown (Tk's, Java's): Hyprland doesn't
-- focus a window that says it's one, so it maps unfocused while its app's
-- window has focus. Taken for a menu like the untitled ones, not a popout
-- to centre and block the app with. A focused X11 window of the same class
-- on its workspace counts as the app's (not by pid: an X11 window reopened
-- at an old address keeps the old process's pid), so another X11 app's new
-- window (Spotify opening beside Discord) isn't taken for one. Not under a
-- fullscreen one, which a new window can open behind without focus.
local function isX11Popup(win)
    if not win.xwayland or hasTag(win, "modal") then return false end
    local active = hl.get_active_window()
    return active ~= nil and active.address ~= win.address and active.xwayland and active.fullscreen == 0
        and active.class == win.class
        and active.workspace ~= nil and win.workspace ~= nil and active.workspace.id == win.workspace.id
end

-- An X11 app whose main window maps untitled (Spotify) is taken for a menu
-- when it opens. When the title comes, the menu rule's tags drop; a window
-- that size is the app's, and opens again now. Menus that gain a title stay
-- small and are left alone.
local untitledAtOpen = {}
function W.noteUntitled(win)
    if win and win.xwayland and (win.title or "") == "" then untitledAtOpen[win.address] = true end
end

-- BROWSER POPUPS ------------------------------------------------------------
-- Browser popup titles often arrive after map; existing tabs are never
-- reclassified just because they navigate to a sign-in page.
local function browserPopupTitle(title)
    title = (title or ""):lower()
    for _, prefix in ipairs({ "sign in", "sign-in", "signin", "log in", "login", "sign up", "signup",
            "authentication", "authenticate", "authorize", "authorization", "verify", "connect account",
            "select account", "choose an account", "choose a profile", "password", "reset password",
            "extension:", "permission", "allow access" }) do
        if title:sub(1, #prefix) == prefix then
            local nextChar = title:sub(#prefix + 1, #prefix + 1)
            if prefix:sub(-1) == ":" or nextChar == "" or nextChar:match("[%s%p]") then return true end
        end
    end
    return false
end
-- a browser window opened off an owner, by address: { owner, w, h } for 15s
local browserOpening = {}
W.browserOpening = browserOpening
local function isBrowserPopup(win)
    return BROWSER_CLASSES[win.class] and (hasTag(win, "browser-popup") or hasTag(win, "modal")
        or (hasTag(win, "popout") and not hasTag(win, "app-held")) or browserPopupTitle(win.title))
end

-- HOLDING A NEW WINDOW AS A POPOUT ------------------------------------------

-- Makes a popout a main window: filled for a Fills app, natural otherwise.
local function promotePopout(win)
    if not isPopout(win) then return win end
    releasePopout(win.address)
    local addr = "address:" .. win.address
    -- "promoted" makes isMonocleExempt() look past the held rule's tag
    for _, t in ipairs({ "popout", "app-held", "monocle-exempt", "browser-popup" }) do tag(addr, "-" .. t) end
    tag(addr, "+promoted")
    for _, t in ipairs(tagsOf(win)) do
        if tostring(t):match("^from_") then tag(addr, "-" .. t) end
    end
    stateOf(win.address).popoutKey = nil
    if monocleOn(win.workspace) then
        tag(addr, hasTag(win, "rule-fill") and "+monocle" or "+natural")
    end
    notifyShell()
    return hl.get_window(addr) or win
end

-- Fills a floater the user asked to fill, promoting it if it's a popout.
function W.fillByHand(win)
    win = promotePopout(win)
    W.fillFloating(win)
end

-- The window strip's "make main window": promoted where it is, and filled
-- if it's a Fills app's.
function promoteWindow(address)
    local win = hl.get_window("address:" .. address)
    if not win then return end
    win = promotePopout(win)
    if hasTag(win, "monocle") then
        W.setShape(win, nil)
        W.placeMonocle(win)
    end
end

local function holdPopup(win)
    if not win or knownWindows[win.address] then return end
    knownWindows[win.address] = true
    if not W.isManaged(win) then return end
    local waddr = "address:" .. win.address
    local x11Popup = not hasTag(win, "menu") and isX11Popup(win)
    if hasTag(win, "menu") or x11Popup then
        -- an X11 window comes back with its old address and tags: drop
        -- the ones it picked up here as something else (the rules' carry a *)
        for _, t in ipairs(tagsOf(win)) do
            t = tostring(t)
            if t:sub(-1) ~= "*" then tag(waddr, "-" .. t) end
        end
        if x11Popup then
            tag(waddr, "+menu")
            tag(waddr, "+monocle-exempt")
        end
        keepMenuWithOwner(win.address)
        return
    end
    win = followOwner(win)
    local browserPopup = monocleOn(win.workspace) and isBrowserPopup(win) and popoutOwnerOf(win) ~= nil
    if BROWSER_CLASSES[win.class] and monocleOn(win.workspace) and not browserOpening[win.address] then
        local owner = popoutOwnerOf(win)
        if owner and not W.launch.waiting then
            local opening = { owner = owner.address, w = win.size.x, h = win.size.y }
            browserOpening[win.address] = opening
            hl.timer(function()
                if browserOpening[win.address] == opening then browserOpening[win.address] = nil end
            end, { timeout = 15000, type = "oneshot" })
        end
    end
    if browserPopup then
        tag(waddr, "+browser-popup")
        tag(waddr, "+popout")
    end
    if not win.floating or win.pinned then return end
    -- In dwindle, native floaters and tagged dialogs remain popouts; ordinary
    -- new windows (including torn-off browser tabs) keep tiling.
    if not monocleOn(win.workspace) and (hasTag(win, "app-opened")
            or (BROWSER_CLASSES[win.class] and not hasTag(win, "popout")
                and not hasTag(win, "modal"))) then return end
    -- a Window Rules entry's window places itself; a popout entry still blocks
    if hasTag(win, "rule-full") and not browserPopup then return end
    local ruled = hasTag(win, "rule-float")
    if ruled and not hasTag(win, "popout") and not browserPopup then return end
    if W.launch.waiting and not ruled and not browserPopup then
        W.launch.waiting = false
        return
    end
    local owner, ownerMain = popoutOwnerOf(win)
    local opening = browserOpening[win.address]
    if browserPopup and opening then
        owner = hl.get_window("address:" .. opening.owner) or owner
    end
    if not owner then return end

    local addr = waddr
    -- the window strip lists it under the window it came from
    tag(addr, "+from_" .. owner.address)
    if ruled and not browserPopup then
        notifyShell()
        local mon = win.monitor or hl.get_active_monitor()
        local area = mon and fillArea(win, mon)
        if area and popupOpts.block and ownerMain and win.size.x <= area.w * 0.85 and win.size.y <= area.h * 0.85 then
            blockOwner(win.address, owner.address)
            if onActiveWorkspace(win) then hl.dispatch(hl.dsp.focus({ window = addr })) end
        end
        return
    end
    -- monocleRule's tag is a rule's, so it carries the *
    tag(addr, "-monocle*")
    tag(addr, "+monocle-exempt")
    tag(addr, "+app-held")
    tag(addr, "+popout")
    stateOf(win.address).heldFrom = { owner = owner.address, at = os.time() }
    notifyShell()

    local mon = win.monitor or hl.get_active_monitor()
    if not mon then return end
    local area = fillArea(win, mon)
    local browser = BROWSER_CLASSES[win.class] and not browserPopup
    local key = not browser and popoutKey(win) or nil
    stateOf(win.address).popoutKey = key
    local w, h = win.size.x, win.size.y
    if browserPopup and opening then w, h = opening.w, opening.h end
    if browserPopup and win.fullscreen ~= 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = win.fullscreen == 1 and "maximized" or "fullscreen",
            action = "unset", window = addr }))
    end
    local dialogSized = browserPopup or (w <= area.w * 0.85 and h <= area.h * 0.85)
    local m = popupOpts.remember and key and type(sizes[key]) == "table" and sizes[key][W.screenKind(area)]
    local ownerArea = browser and owner.monitor and fillArea(owner, owner.monitor)
    if ownerArea then
        -- the owner's share of its screen, so it's the same shape on another
        w = math.min(owner.size.x / ownerArea.w, 1) * area.w
        h = math.min(owner.size.y / ownerArea.h, 1) * area.h
    elseif browser then
        w, h = math.min(owner.size.x, area.w), math.min(owner.size.y, area.h)
    elseif type(m) == "table" and tonumber(m.fw) and tonumber(m.fh) then
        w, h = math.min(m.fw, 1) * area.w, math.min(m.fh, 1) * area.h
    elseif w > area.w * 0.85 or h > area.h * 0.85 then
        w, h = area.w * POPOUT_SHARE[1], area.h * POPOUT_SHARE[2]
    end
    if browserPopup and (w > area.w * 0.85 or h > area.h * 0.85) then
        w, h = area.w * POPOUT_SHARE[1], area.h * POPOUT_SHARE[2]
    end
    -- over its owner when that's on the same monitor, else the screen's centre
    local cx, cy = area.x + area.w / 2, area.y + area.h / 2
    if popupOpts.over and owner.monitor and owner.monitor.id == mon.id and owner.workspace and win.workspace
            and owner.workspace.id == win.workspace.id then
        cx, cy = owner.at.x + owner.size.x / 2, owner.at.y + owner.size.y / 2
    end
    local x = math.max(area.x, math.min(cx - w / 2, area.x + area.w - w))
    local y = math.max(area.y, math.min(cy - h / 2, area.y + area.h - h))
    -- stepped down and right off another of the app's popouts already there
    for _ = 1, 10 do
        local taken = false
        for _, o in ipairs(hl.get_windows()) do
            if o.pid == win.pid and o.address ~= win.address and hasTag(o, "popout")
                    and math.abs(o.at.x - x) < 8 and math.abs(o.at.y - y) < 8 then
                taken = true
            end
        end
        if not taken then break end
        x = math.min(x + CASCADE, area.x + area.w - w)
        y = math.min(y + CASCADE, area.y + area.h - h)
    end
    -- An ordinary browser child is a torn-off tab: its
    -- owner's size, its corner at the cursor (TEAR_GRAB in), its centre kept
    -- on the screen, and the owner stays a drop target for dragging the tab back.
    local cur = browser and hl.get_cursor_pos()
    if cur and cur.x >= area.x and cur.x < area.x + area.w and cur.y >= area.y and cur.y < area.y + area.h then
        x = math.max(area.x, math.min(cur.x - TEAR_GRAB[1], area.x + area.w - w / 2))
        y = math.max(area.y, math.min(cur.y - TEAR_GRAB[2], area.y + area.h - h / 2))
    end
    local rect = { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
    -- an owner that fills its screen (or is fullscreen) makes it a main
    -- window filling this one, the cursor rect kept for SUPER+X
    if ownerArea and (owner.fullscreen ~= 0 or isFitted(owner, ownerArea)) then
        local st = stateOf(win.address)
        st.lastShape, st.placedFromOwner = W.G.shape(rect, area), true
        W.fillByHand(hl.get_window(addr) or win)
        return
    end
    moveTo(addr, rect)
    if popupOpts.block and dialogSized and ownerMain and not browser then
        blockOwner(win.address, owner.address)
        if onActiveWorkspace(win) then hl.dispatch(hl.dsp.focus({ window = addr })) end
    end
end
W.holdPopup = holdPopup

-- A window that took focus without opening here first (a window opened at a
-- reload, one Thunar opens for a browser) goes through the same gates.
function W.holdActive()
    local win = hl.get_active_window()
    if win and not knownWindows[win.address] then win = W.browserOpenedThunar(win) end
    holdPopup(win)
end

-- EVENTS ---------------------------------------------------------------------

-- Re-run placement once a new browser window reveals its popup title.
-- The opening geometry is retained even if it was initially filled as a tab.
-- Also an untitled X11 window that gets its title.
function W.onTitle(win)
    if not win then return end
    if browserOpening[win.address] and not hasTag(win, "browser-popup")
            and monocleOn(win.workspace) and isBrowserPopup(win) then
        local addr = "address:" .. win.address
        for _, t in ipairs({ "-promoted", "-monocle", "-natural" }) do tag(addr, t) end
        local st = stateOf(win.address)
        st.placedFromOwner, st.lastShape = nil, nil
        W.setShape(win, nil)
        knownWindows[win.address] = nil
        holdPopup(hl.get_window(addr) or win)
        hl.timer(function() W.adoptDialog(addr) end, { timeout = 1, type = "oneshot" })
    end
    if untitledAtOpen[win.address] and (win.title or "") ~= "" then
        untitledAtOpen[win.address] = nil
        local addr = win.address
        -- after the rules have dropped the untitled tags
        hl.timer(function()
            local w = hl.get_window("address:" .. addr)
            if not w or not w.mapped or hasTag(w, "menu") or hasTag(w, "monocle-exempt") then return end
            if w.size.x < 400 or w.size.y < 300 then return end
            knownWindows[addr] = nil
            holdPopup(w)
            W.onOpen(hl.get_window("address:" .. addr) or w)
        end, { timeout = 100, type = "oneshot" })
    end
end

-- A splash (Discord's, Steam's) is up when the real window opens, so
-- holdPopup takes it for a popout; if the splash closes within SPLASH_SECS,
-- leaving no main window, promote it.
local function promoteAfterSplash(closed)
    for _, w in ipairs(hl.get_windows()) do
        local held = w.address ~= closed.address and W.windowState[w.address] and W.windowState[w.address].heldFrom
        if held and held.owner == closed.address and os.time() - held.at <= W.SPLASH_SECS then
            W.windowState[w.address].heldFrom = nil
            local hasMain = false
            for _, o in ipairs(hl.get_windows()) do
                if o.pid == w.pid and o.address ~= w.address and o.address ~= closed.address and o.mapped
                        and not isPopout(o) then
                    hasMain = true
                end
            end
            if not hasMain then
                tag("address:" .. w.address, "-owner_" .. closed.address)
                promoteWindow(w.address)
            end
        end
    end
end

function W.onClosePopouts(win)
    if not win then return end
    knownWindows[win.address] = nil
    menuOwner[win.address] = nil
    browserOpening[win.address] = nil
    untitledAtOpen[win.address] = nil
    releasePopout(win.address)
    -- an owner closed under its popouts
    for p, o in pairs(popoutOwner) do
        if o == win.address then popoutOwner[p] = nil end
    end
    promoteAfterSplash(win)
end
