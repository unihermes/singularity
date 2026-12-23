-- How windows behave. The state and helpers they share are in window-core;
-- one module per concern adds to them, and this file runs them in order and
-- wires each Hyprland event to the handlers that care, in the order they run:
--
--   window-core      per-window state, tags, layout per workspace, geometry
--   window-sizes     remembered sizes (windows and popouts)
--   window-layout    monocle and dwindle, SUPER+M, placing and re-fitting
--   window-popouts   popouts, blocked owners, menus, browser popups
--   window-dialogs   dialogs over their owners, the scratchpad's launches
--   window-focus     what focusing does besides raising, fullscreen, flyouts
--   window-hide      SUPER+C, SUPER+D, parking covered windows
--   window-apps      app rules, markLaunch
--   window-tabs      apps that open files as tabs
--   window-keys      SUPER+X, SUPER+equal/minus and the arrow keys
--
-- The static rules are in window-rules.lua. The functions binds.lua calls are
-- globals defined by these modules, as are the ones Quickshell runs through
-- `hyprctl eval` (singularityShowDesktop, markLaunch, promoteWindow,
-- forgetSize, singularityMinimize, singularityRefitWindows).

local W = require("window-core")
require("window-sizes")
require("window-layout")
require("window-popouts")
require("window-dialogs")
require("window-focus")
require("window-hide")
require("window-apps")
require("window-tabs")
require("window-keys")

-- The layout rules follow the active workspace's layout from the start.
W.applyLayoutRules()

-- a handler another module defined
local function h(name) return (assert(W[name], "window handler missing: " .. name)) end

-- One hook per event, running its handlers in this order (a handler that
-- reads what an earlier one changed comes after it). A handler that fails
-- doesn't keep the rest from running; the first failure is raised after them.
-- They share one fetch of the active window and the window list (window-core).
local function on(event, handlers)
    hl.on(event, function(...)
        local failed
        W.beginEvent()
        for _, handler in ipairs(handlers) do
            local ok, err = pcall(handler, ...)
            if not ok and not failed then failed = err end
        end
        W.endEvent()
        if failed then error(failed, 0) end
    end)
end

-- A window opened: it goes through the scratchpad's gates and is held as a
-- popout if it is one, then takes its layout and place.
local function openWindow(win)
    if not win then return end
    win = W.browserOpenedThunar(win)
    W.holdPopup(W.launchOutOfScratchpad(W.promptIntoScratchpad(win)))
end

on("window.active", {
    h"holdActive",          -- a window that took focus without opening here
    h"redirectBlocked",     -- a blocked owner hands focus to its popout
    h"onFocusLeave",        -- the window left keeps its shape
    h"onFocus",             -- the one focused is raised or fitted
    h"yieldFullscreen",
    h"onFocusBorder",
    h"onFocusStack",        -- its dialogs and owners restack
    h"syncTabBinds",
    h"onFocusUnpark",
})

on("window.open", {
    openWindow,
    h"markOpened",
    h"releaseStaleBlock",
    h"onOpen",
    h"noteUntitled",
    h"onOpenX11",
    h"onOpenTiled",
    h"noteOpenUnderFlyout",
    h"onOpenDialog",
    h"onOpenPlace",
    h"onOpenTab",
    function() W.scheduleParking() end,
    h"onOpenApp",
})

on("window.close", {
    h"onClosePopouts",
    h"onFocus",             -- focus falls to the next window
    h"onCloseRemember",
    h"onCloseDialog",
    h"syncTabBinds",
    h"dissolveLoneGroups",
    function() W.scheduleParking() end,
    h"onCloseApp",
    function(win) if win then W.windowState[win.address] = nil end end,
})

on("window.fullscreen", {
    h"onMaximizeAsked",
    h"keepNewWindowTiled",
    function() W.scheduleParking() end,
})

on("window.title", { W.onTitle })

on("window.move_to_workspace", {
    h"syncMenuOnMove",
    h"onMoveToWorkspace",
    function() W.scheduleParking() end,
})

on("layer.closed", { W.onLayerClosed })

for _, event in ipairs({ "monitor.added", "monitor.removed", "monitor.layout_changed" }) do
    on(event, { h"onMonitorsChanged", function() W.scheduleParking() end })
end

-- wrapped: the handler's workspace argument would toast every change
on("workspace.active", {
    function() W.applyLayoutRules() end,
    function() W.scheduleParking() end,
})
