-- A synchronous stand-in for Hyprland's Lua API, to run the real
-- window-*.lua modules from tools/test-hypr.mjs. Run from the repo root with a
-- temporary HOME and XDG_RUNTIME_DIR (the modules read and write state files).
--
--   local H = dofile("tools/window-harness.lua")
--   local W = H.load()                  -- window-core, layout, popouts, keys...
--   local win = H.window({ address = "a", tags = { "monocle" } })
--
-- Windows are plain tables with tags as lists, like Hyprland's. The dispatchers
-- the modules use (resize, move, tag, fullscreen, float, focus) change them;
-- H.dispatched records every command, H.flush() runs the pending timers and
-- H.fire(event, ...) calls the hooks windows.lua would have wired.

package.path = (os.getenv("WINDOW_MODULES") or "dotfiles/hypr/.config/hypr") .. "/?.lua;dotfiles/hypr/.config/hypr/?.lua;" .. package.path

local H = { windows = {}, dispatched = {}, timers = {}, hooks = {}, config = {} }
local G = require("window-geometry")
H.G = G

H.mon = { id = 1, name = "DP-1", x = 0, y = 0, width = 3840, height = 2160, scale = 2, reserved = {} }
H.ws = { id = 1, name = "1", special = false, monitor = H.mon }
H.mon.active_workspace = H.ws
H.gaps = { left = 10, right = 10, top = 10, bottom = 10 }
H.active = nil

function H.window(fields)
    local w = { address = "w" .. (#H.windows + 1), class = "app", title = "", pid = 1, mapped = true,
        hidden = false, floating = true, fullscreen = 0, fullscreen_client = 0, pinned = false,
        monitor = H.mon, workspace = H.ws, at = { x = 100, y = 100 }, size = { x = 600, y = 500 },
        focus_history_id = #H.windows, tags = {} }
    for k, v in pairs(fields or {}) do w[k] = v end
    H.windows[#H.windows + 1] = w
    return w
end

local function find(selector)
    local address = tostring(selector):gsub("^address:", "")
    for _, w in ipairs(H.windows) do
        if w.address == address then return w end
    end
end

local function retag(w, tag)
    local op, name = tag:sub(1, 1), tag:sub(2)
    for i = #w.tags, 1, -1 do
        if w.tags[i] == name then table.remove(w.tags, i) end
    end
    if op == "+" then w.tags[#w.tags + 1] = name end
end

local commands = {
    -- H.resizeShift: a resize that moves the window's origin, as Hyprland's can
    -- (it refuses to move or resize a fullscreen window)
    resize = function(w, a)
        if w.fullscreen == 2 then return end
        w.size = { x = a.x, y = a.y }
        w.at = { x = w.at.x + (H.resizeShift or 0), y = w.at.y }
    end,
    move = function(w, a)
        if w.fullscreen == 2 then return end
        if a.x then w.at = a.relative and { x = w.at.x + a.x, y = w.at.y + a.y } or { x = a.x, y = a.y } end
    end,
    tag = function(w, a) retag(w, a.tag) end,
    float = function(w, a) w.floating = a.action == "enable" or (a.action == "toggle" and not w.floating) end,
    fullscreen = function(w, a)
        if a.action == "unset" then w.fullscreen = 0
        elseif a.action == "set" then w.fullscreen = a.mode == "maximized" and 1 or 2
        else w.fullscreen = w.fullscreen == 0 and 1 or 0 end
    end,
    -- unequal states turn sync_fullscreen off, as in Hyprland
    fullscreen_state = function(w, a)
        w.fullscreen, w.fullscreen_client = a.internal, a.client
        w.sync_fullscreen = a.internal == a.client
    end,
    set_prop = function(w, a) if a.prop == "sync_fullscreen" then w.sync_fullscreen = a.value == "1" end end,
}

function H.load()
    H.monocleRule = { enabled = true, switches = 0 }
    function H.monocleRule:is_enabled() return self.enabled end
    function H.monocleRule:set_enabled(on) self.enabled, self.switches = on, self.switches + 1 end
    package.loaded["window-rules"] = {
        monocleRule = H.monocleRule, fullscreenRules = {}, appRules = {},
        edgeGaps = function() return H.gaps end, SCRATCH_CLASS = "scratch",
        isPrompt = function(class) return class == "prompt" end, BROWSER_CLASSES = { firefox = true },
    }
    package.loaded["shared"] = {
        animOff = true, animFactor = 1, windowsFactor = 1, windowAnim = "popin", windowSlides = false,
        windowShrink = { 0.92, 0.92 }, windowSpeed = 2, fadeSpeed = 1.5, GROUPBAR_HEIGHT = 24,
        decodeJson = function() return nil end, stateJson = function() return nil end, isGame = function() return false end, tabBinds = {},
    }
    local construct = function(kind)
        return setmetatable({}, { __index = function(_, name)
            return function(args) return { kind = kind, name = name, args = args } end
        end })
    end
    hl = {
        on = function(event, fn) H.hooks[event] = fn end,
        timer = function(fn) H.timers[#H.timers + 1] = fn end,
        exec_cmd = function() end,
        config = function(c) H.config = c end,
        get_config = function() return H.config.input and H.config.input.follow_mouse end,
        get_windows = function() return H.windows end,
        get_window = find,
        get_active_window = function() return H.active end,
        get_active_monitor = function() return H.mon end,
        get_active_workspace = function() return H.ws end,
        get_monitors = function() return { H.mon } end,
        get_monitor_at_cursor = function() return H.mon end,
        get_cursor_pos = function() return { x = 1800, y = 900 } end,
        get_layers = function() return {} end,
        dsp = { window = construct("window"), group = construct("group"), workspace = construct("workspace"),
            focus = function(args) return { kind = "focus", name = "focus", args = args } end },
        dispatch = function(cmd)
            -- a dispatcher that wraps others (focus) is a function to call
            if type(cmd) == "function" then return cmd() end
            H.dispatched[#H.dispatched + 1] = cmd
            -- a command without a window is for the focused one
            local target = cmd.args and cmd.args.window and find(cmd.args.window) or H.active
            if cmd.kind == "window" and target and commands[cmd.name] then commands[cmd.name](target, cmd.args) end
        end,
    }
    local W = require("window-core")
    for _, name in ipairs({ "window-sizes", "window-layout", "window-popouts", "window-dialogs",
            "window-focus", "window-hide", "window-apps", "window-tabs", "window-keys" }) do
        require(name)
    end
    return W
end

-- Runs the timers pending now, and those they set, up to `rounds` times.
function H.flush(rounds)
    for _ = 1, rounds or 6 do
        local pending = H.timers
        H.timers = {}
        for _, fn in ipairs(pending) do fn() end
    end
end

-- A window's rect, as the layout sees it
function H.rect(w)
    return { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
end

function H.has(w, tag)
    for _, t in ipairs(w.tags) do
        if t == tag then return true end
    end
    return false
end

function H.count(name)
    local n = 0
    for _, c in ipairs(H.dispatched) do
        if c.name == name then n = n + 1 end
    end
    return n
end

return H
