-- TABS. These apps open each file as a tab of one Hyprland group, joining
-- the first window of the same class on the workspace.

local W = require("window-core")
local S = W.S

local TABBED_CLASSES = {
    ["org.pwmt.zathura"] = true,
}

-- a monocle group is refitted as its tab bar comes and goes
local function refitGroup(win)
    if W.isMonocleWin(win) and W.monocleOn(win.workspace) then W.placeMonocle(win) end
end

function W.onOpenTab(win)
    if not win or not TABBED_CLASSES[win.class] or not win.workspace then return end
    local host
    for _, w in ipairs(W.windows()) do
        if w.address ~= win.address and w.class == win.class and w.workspace
            and w.workspace.id == win.workspace.id and (not host or (w.group and not host.group)) then
            host = w
        end
    end
    if not host then return end
    if not host.group then
        hl.dispatch(hl.dsp.group.toggle({ window = "address:" .. host.address }))
    end
    if not host.group then return end
    host.group:add(win)
    W.forgetWindows()  -- a change made without a dispatch
    refitGroup(win)
end

-- SUPER+SHIFT+Q: every tab of the focused window's group.
function closeAllTabs()
    local win = hl.get_active_window()
    if not win then return end
    local members = win.group and win.group.members or { win }
    for _, w in ipairs(members) do
        hl.dispatch(hl.dsp.window.close({ window = "address:" .. w.address }))
    end
end

-- The Tabs binds are live only while a tabbed app has focus.
function W.syncTabBinds()
    local win = W.activeWindow()
    local on = win ~= nil and TABBED_CLASSES[win.class] == true
    for _, b in ipairs(S.tabBinds or {}) do b:set_enabled(on) end
end

-- A group down to its last tab is dissolved, once the close has settled.
function W.dissolveLoneGroups()
    hl.timer(function()
        for _, w in ipairs(hl.get_windows()) do
            if w.group and w.group.size == 1 then
                hl.dispatch(hl.dsp.group.toggle({ window = "address:" .. w.address }))
                refitGroup(w)
            end
        end
    end, { timeout = 50, type = "oneshot" })
end

W.syncTabBinds()
