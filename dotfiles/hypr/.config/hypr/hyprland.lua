-- The Lua config. It only runs the modules beside it, in order:
--
--   shared     the Settings state files and constants the others share
--   platform   hardware and profile gates for configuration and bindings
--   displays   monitor rules, docked mode, workspaces across displays
--   env        environment variables
--   autostart  what starts with the session
--   looks      gaps, borders, shadows, blur, tabs, animations
--   input      keyboard, mouse, touchpad, gestures
--   overrides  this machine's hyprland.json, then Game Mode
--   game-keys  SUPER binds and CTRL+SPACE off while a game has focus
--   binds      every keybind; the Keybinds window rewrites this one
--   lid-input  the built-in input devices off while the lid is shut
--   windows    monocle, popouts, scratchpad, tabs (with window-rules and
--              window-keys)
--
-- Every reload starts a fresh Lua state, so each module runs once per load.

require("shared")
require("platform")
require("displays")
require("env")
require("autostart")
require("looks")
require("input")
require("overrides")
local syncGameKeys = require("game-keys")

-- An app bind focuses the app when it's open (cycling through its windows,
-- least recently used next), classes from shared.appClasses; otherwise it
-- runs, marked as a launch (markLaunch) if it's another window of an open
-- app. Wrapped here so binds keep the plain hl.dsp.exec_cmd("...") form the
-- Keybinds window edits.
do
    local shared = require("shared")

    local function classesOf(cmd)
        local c = shared.appClasses and shared.appClasses[cmd]
        if type(c) == "string" then return { c } end
        if c then return c end
        if type(cmd) == "string" and cmd:match("^[%w._-]+$") then return { cmd } end
    end

    -- whether the app is open, and the window to focus (none when its only
    -- window already has focus). A window SUPER+C hid keeps the focus when
    -- nothing else is showing: it counts as not focused, so it comes back.
    local function openWindow(cmd)
        local classes = classesOf(cmd)
        if not classes then return false end
        local want = {}
        for _, c in ipairs(classes) do want[c:lower()] = true end
        local function isApp(w) return w and w.mapped and want[(w.class or ""):lower()] end
        local active = hl.get_active_window()
        local onApp = isApp(active) and not require("window-core").stateOf(active.address).minimized
        local target
        for _, w in ipairs(hl.get_windows()) do
            if isApp(w) and not (onApp and w.address == active.address) and (not target
                    or (onApp and w.focus_history_id > target.focus_history_id)
                    or (not onApp and w.focus_history_id < target.focus_history_id)) then
                target = w
            end
        end
        return onApp or target ~= nil, target
    end

    -- Whether cmd names an app that has a window, the only launch markLaunch
    -- matters for: an app's first window is never taken for a popup. After any
    -- other command (volume, media, a screenshot) a popup is still its app's.
    -- Named by the program's appClasses, or by a word that is a window's class
    -- or its last part (gimp for org.gimp.GIMP).
    local function namesOpenApp(cmd)
        if type(cmd) ~= "string" then return false end
        local names = {}
        for word in cmd:gmatch("[^%s/\"'=;|&()]+") do names[word:lower()] = true end
        for _, c in ipairs(classesOf(cmd:match("^%s*(%S+)")) or {}) do names[c:lower()] = true end
        for _, w in ipairs(hl.get_windows()) do
            local class = w.mapped and (w.class or ""):lower() or ""
            if class ~= "" and (names[class] or names[class:match("[^.]*$")]) then return true end
        end
        return false
    end

    local execCmd = hl.dsp.exec_cmd
    hl.dsp.exec_cmd = function(cmd, ...)
        local dispatcher = execCmd(cmd, ...)
        local run = function()
            local open, target = openWindow(cmd)
            if open then
                if target then
                    local addr = "address:" .. target.address
                    -- focus alone leaves a floating window under the others
                    hl.dispatch(hl.dsp.focus({ window = addr }))
                    hl.dispatch(hl.dsp.window.bring_to_top())
                end
                return
            end
            if markLaunch and namesOpenApp(cmd) then markLaunch() end
            hl.dispatch(dispatcher)
        end
        -- what it runs, for game-keys.lua
        shared.cmdOf[run] = cmd
        return run
    end
end

require("binds")
require("lid-input")
require("windows")
syncGameKeys()

-- ~/.local/state/singularity/custom.lua runs last, so it wins; a failure
-- shows a notification.
do
    local path = os.getenv("HOME") .. "/.local/state/singularity/custom.lua"
    local ok, err = pcall(dofile, path)
    if not ok and not tostring(err):find("cannot open", 1, true) then
        hl.exec_cmd("notify-send -a Hyprland -u critical 'custom.lua' '"
            .. tostring(err):gsub("'", "’") .. "'")
    end
end
