-- APP RULES. Window Rules entries that apply while an app has no window open
-- (or just launched one): the app's first window follows its rule; a window
-- it opens later is "app-held" to the window it came from. markLaunch tells
-- this a bind or the launcher ran something.

local W = require("window-core")
local R = W.R
local hasTag, tag = W.hasTag, W.tag
local appRules, BROWSER_CLASSES = R.appRules, R.BROWSER_CLASSES

-- the apps whose launch is pending, by tag: their rules are on until the
-- app opens a window
local launchPending = {}

-- A browser's Show in Folder opens a main Thunar window even when Thunar's
-- daemon already has windows. Give it the configured main-window size.
function W.browserOpenedThunar(win)
    if not win.class or win.class:lower() ~= "thunar" or win.modal then return win end
    local active = hl.get_active_window()
    local previous = active and active.address ~= win.address and active
        or hl.get_window("address:" .. (W.previousFocus(win.address) or ""))
    local class = previous and previous.class and previous.class:lower()
    if not BROWSER_CLASSES[class] then return win end
    for _, app in ipairs(appRules) do
        if hasTag(win, app.tag) then
            local addr = "address:" .. win.address
            tag(addr, "+app-opened")
            local w, h
            if type(app.size) == "string" then w, h = app.size:match("^(%d+%%?) (%d+%%?)$") end
            local mon = win.monitor
            if w and h and mon then
                local function pixels(value, extent)
                    local pct = value:match("^(%d+)%%$")
                    return pct and math.floor(extent * tonumber(pct) / 100) or tonumber(value)
                end
                hl.dispatch(hl.dsp.window.resize({ x = pixels(w, mon.width / mon.scale),
                    y = pixels(h, mon.height / mon.scale), window = addr }))
                hl.dispatch(hl.dsp.window.center({ window = addr }))
            end
        end
    end
    return hl.get_window("address:" .. win.address) or win
end

-- The app rules' switch: on while none of the app's windows is open or a
-- launch is pending. `closing` is a window still listed on its way out.
local function syncAppRules(closing)
    if #appRules == 0 then return end
    local open = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.address ~= closing then
            for _, app in ipairs(appRules) do
                if hasTag(w, app.tag) then open[app.tag] = true end
            end
        end
    end
    for _, app in ipairs(appRules) do
        app.on = launchPending[app.tag] or not open[app.tag]
        for _, r in ipairs(app.rules) do r:set_enabled(app.on) end
        for _, r in ipairs(app.held) do r:set_enabled(not app.on) end
    end
    W.applyLayoutRules()
end
W.syncAppRules = syncAppRules

-- A bind or the launcher just ran something: app rules are on for 4s or
-- until that app opens, and the next window isn't a popout. Called by the
-- launcher through `hyprctl eval`.
local launchGen = 0
function markLaunch()
    launchGen = launchGen + 1
    local gen = launchGen
    for _, app in ipairs(appRules) do launchPending[app.tag] = true end
    W.launch.waiting = true
    syncAppRules()
    hl.timer(function()
        if gen ~= launchGen then return end
        launchPending = {}
        W.launch.waiting = false
        syncAppRules()
    end, { timeout = 4000, type = "oneshot" })
end

function W.onOpenApp(win)
    if not win then return end
    for _, app in ipairs(appRules) do
        if hasTag(win, app.tag) then
            local addr = "address:" .. win.address
            local opened = app.on or hasTag(win, "app-opened")
            tag(addr, opened and "+app-opened" or "+app-held")
            if not opened then tag(addr, "+monocle-exempt") end
            launchPending[app.tag] = nil
        end
    end
    syncAppRules()
end

function W.onCloseApp(win)
    syncAppRules(win and win.address)
end

syncAppRules()
