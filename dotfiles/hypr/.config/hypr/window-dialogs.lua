-- DIALOGS AND THE SCRATCHPAD. A dialog or popout stays over the window it
-- came from: focusing a window raises its dialogs over it, and focusing one
-- raises its owner under it. A window launched while the scratchpad is up
-- goes to the workspace under it; a prompt joins it.

local W = require("window-core")
local R = W.R
local hasTag, tag = W.hasTag, W.tag
local isPrompt, SCRATCH_CLASS, popupOpts = R.isPrompt, R.SCRATCH_CLASS, W.popupOpts

-- the window focused now and the one before it
local focusedNow, focusedBefore = nil, nil

-- SCRATCHPAD ----------------------------------------------------------------
-- A window launched (a bind, the launcher, the scratchpad's terminal) while
-- the scratchpad is up would map in it, filled over everything and out of
-- SUPER+M's reach; it goes to the workspace under the scratchpad instead,
-- which closes. A window of an app already in the scratchpad (its dialog,
-- one stashed there) stays, and so does a prompt (polkit, keyring), which
-- answers whatever is running in the scratchpad.
local function inScratchpad(win)
    return win.workspace and win.workspace.name == "special:scratchpad"
end

function W.launchOutOfScratchpad(win)
    if not win then return win end
    win = hl.get_window("address:" .. win.address) or win
    if not inScratchpad(win) then return win end
    if win.class == SCRATCH_CLASS or W.isShell(win) or win.pinned or isPrompt(win.class) then
        return win
    end
    if not W.launch.waiting then
        for _, w in ipairs(W.windows()) do
            if w.pid == win.pid and w.address ~= win.address and w.mapped and inScratchpad(w) then return win end
        end
    end
    local mon = win.monitor
    local ws = mon and mon.active_workspace
    if not ws then return win end
    local target = "address:" .. win.address
    if mon.active_special_workspace then hl.dispatch(hl.dsp.workspace.toggle_special("scratchpad")) end
    hl.dispatch(hl.dsp.window.move({ workspace = ws.id, window = target }))
    hl.dispatch(hl.dsp.focus({ window = target }))
    -- the scratchpad closing focused, and raised, a window already there
    hl.dispatch(hl.dsp.window.bring_to_top())
    return hl.get_window(target) or win
end

-- Whether a process runs under the scratchpad's terminal, as sudo's password
-- window for a command there does.
local function fromScratchpad(pid)
    local terminals = {}
    for _, w in ipairs(hl.get_windows({ class = SCRATCH_CLASS })) do terminals[w.pid] = true end
    if not next(terminals) then return false end
    for _ = 1, 32 do
        if not pid or pid <= 1 then return false end
        if terminals[pid] then return true end
        local f = io.open("/proc/" .. math.floor(pid) .. "/stat")
        if not f then return false end
        local stat = f:read("a") or ""
        f:close()
        -- "pid (name) state parent ..."; the name can hold spaces and brackets
        pid = tonumber(stat:match("^.*%) %S (%d+)"))
    end
    return false
end

-- A prompt that maps while the scratchpad is up joins it, centred on the
-- scratchpad terminal (not wherever the pointer is) and focused. One for a
-- command running in a hidden scratchpad opens it.
function W.promptIntoScratchpad(win)
    if not (win and isPrompt(win.class)) then return win end
    local shown = false
    for _, mon in ipairs(hl.get_monitors()) do
        local special = mon.active_special_workspace
        if special and special.name == "special:scratchpad" then shown = true break end
    end
    if not shown then
        if not fromScratchpad(win.pid) then return win end
        toggleScratchpad()
    end
    local target = "address:" .. win.address
    if not inScratchpad(win) then
        hl.dispatch(hl.dsp.window.move({ workspace = "special:scratchpad", window = target }))
    end
    win = hl.get_window(target) or win
    local term = hl.get_windows({ class = SCRATCH_CLASS })[1]
    if term and inScratchpad(term) and win.size then
        hl.dispatch(hl.dsp.window.move({ window = target,
            x = math.floor(term.at.x + (term.size.x - win.size.x) / 2),
            y = math.floor(term.at.y + (term.size.y - win.size.y) / 2) }))
    end
    hl.dispatch(hl.dsp.focus({ window = target }))
    return hl.get_window(target) or win
end

-- DIALOGS -------------------------------------------------------------------
-- Lua isn't told a Wayland dialog's parent, so the owner is the window
-- focused just before it opened, if they share a process or the dialog is a
-- prompt (file chooser, polkit).
local dialogOwner = {}   -- dialog or popout address -> owner address

-- The window a new dialog opened over: the browser window a popup came from,
-- else the one focused before it.
function W.adoptDialog(addr)
    local win = hl.get_window("address:" .. addr)
    if not win or not win.floating or W.isShell(win) or hasTag(win, "menu")
            or hasTag(win, "place-left") or hasTag(win, "place-right") then return end
    -- an app rule's window is the app's own, unless it's a prompt
    local prompt = isPrompt(win.class)
    if hasTag(win, "monocle") or (hasTag(win, "app-opened") and not prompt
            and not hasTag(win, "browser-popup")) or win.pinned then return end
    local opening = W.browserOpening[addr]
    local ownerAddr = opening and opening.owner or (focusedNow == addr and focusedBefore or focusedNow)
    local owner = ownerAddr and hl.get_window("address:" .. ownerAddr)
    if not owner or owner.address == addr then return end
    if owner.pid ~= win.pid and not prompt then return end
    local modal = hasTag(win, "modal") or prompt
    if modal or hasTag(win, "popout") then dialogOwner[addr] = owner.address end
    local waddr = "address:" .. addr
    if prompt and popupOpts.over and owner.monitor and win.monitor
            and owner.monitor.id == win.monitor.id and owner.workspace and win.workspace
            and owner.workspace.id == win.workspace.id then
        local area = W.G.area(win.monitor)
        hl.dispatch(hl.dsp.window.move({ window = waddr,
            x = math.floor(math.max(area.x, math.min(owner.at.x + (owner.size.x - win.size.x) / 2,
                area.x + area.w - win.size.x))),
            y = math.floor(math.max(area.y, math.min(owner.at.y + (owner.size.y - win.size.y) / 2,
                area.y + area.h - win.size.y))) }))
    end
    -- the window strip lists popouts under the window they came from
    if not hasTag(win, "popout") then
        tag(waddr, "+popout")
        W.notifyShell()
    end
    -- a modal dialog or a prompt blocks its owner, as a popout does
    if popupOpts.block and not W.popoutOwner[addr] and modal then
        if not hasTag(win, "from_" .. owner.address) then tag(waddr, "+from_" .. owner.address) end
        W.blockOwner(addr, owner.address)
    end
end

-- after the rules' and holdPopup's tags are on
function W.onOpenDialog(win)
    if not win then return end
    local addr = win.address
    hl.timer(function() W.adoptDialog(addr) end, { timeout = 60, type = "oneshot" })
end

-- STACKING ------------------------------------------------------------------

-- Raises win's dialogs over it, then theirs over them.
local function raiseDialogs(addr, depth)
    if depth > 4 then return end
    for d, o in pairs(dialogOwner) do
        if o == addr then
            -- not bring_to_top, which only ever raises the active window
            hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = "address:" .. d }))
            raiseDialogs(d, depth + 1)
        end
    end
end

-- Raises the windows a dialog came from under it, owner's owner first.
local function raiseOwners(addr)
    local chain, o = {}, dialogOwner[addr] or W.popoutOwner[addr]
    while o and #chain < 4 do
        table.insert(chain, 1, o)
        o = dialogOwner[o] or W.popoutOwner[o]
    end
    if #chain == 0 then return end
    for _, a in ipairs(chain) do
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = "address:" .. a }))
    end
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = "address:" .. addr }))
end

-- The window focus lands on: remembered, and its dialogs and owners restacked.
local restacking = false
function W.onFocusStack()
    local win = W.activeWindow()
    if not win then return end
    if win.address ~= focusedNow then focusedBefore, focusedNow = focusedNow, win.address end
    -- Each raise puts another window under the pointer, which focuses it
    -- with follow_mouse = 1: focus changes during a restack don't restack
    -- again, or owner and dialog would trade focus every few milliseconds
    -- until the app's Wayland connection overflows.
    if restacking then return end
    -- next tick: the focus change raises the window itself after the hooks
    local addr = win.address
    hl.timer(function()
        restacking = true
        raiseOwners(addr)
        raiseDialogs(addr, 0)
        hl.timer(function() restacking = false end, { timeout = 100, type = "oneshot" })
    end, { timeout = 1, type = "oneshot" })
end

-- the window focused before this one, for what opened over it
function W.previousFocus(addr)
    return focusedNow == addr and focusedBefore or focusedNow
end

function W.onCloseDialog(win)
    if not win then return end
    dialogOwner[win.address] = nil
    for d, o in pairs(dialogOwner) do
        if o == win.address then dialogOwner[d] = nil end
    end
end
