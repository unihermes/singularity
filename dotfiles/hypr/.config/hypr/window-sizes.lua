-- REMEMBERED SIZES. An app's main window reopens as last left, per kind of
-- screen (wide, normal, tall): fullscreen, filled, or at its shape. Kept in
-- window-sizes.json, the 100 most recent apps; monocle and natural windows
-- only (not popouts, prompts, rule entries, pinned or shell windows). A
-- browser left fullscreen (a video, F11) reopens filled instead. A popout's
-- size is kept the same way under its own key.

local W = require("window-core")
local S, R = W.S, W.R
local hasTag, stateOf, fillArea, isFitted, shapeOf = W.hasTag, W.stateOf, W.fillArea, W.isFitted, W.shapeOf
local popupOpts = W.popupOpts

local SIZES_FILE = os.getenv("HOME") .. "/.local/state/singularity/window-sizes.json"
local SIZES_MAX = 100
local sizes = S.stateJson("window-sizes.json") or {}
W.sizes = sizes

local function screenKind(area)
    local ratio = area.w / area.h
    return ratio > 1.9 and "wide" or ratio < 1 and "tall" or "normal"
end
W.screenKind = screenKind

-- How long an app's splash or updater window stays up, at most. A window
-- younger than this isn't remembered: a splash shares its app's class, so
-- its size would become the size the real window opens at.
local SPLASH_SECS = 10
W.SPLASH_SECS = SPLASH_SECS
function W.markOpened(win)
    stateOf(win.address).openedAt = os.time()
end

function W.rememberable(win)
    return win and win.class and win.class ~= "" and win.class ~= "org.quickshell"
        and win.class ~= R.SCRATCH_CLASS and win.floating and win.fullscreen ~= 1 and not win.pinned
        and (hasTag(win, "monocle") or hasTag(win, "natural"))
        and not (W.isPopout(win) or hasTag(win, "rule-float")
            or hasTag(win, "rule-full") or hasTag(win, "monocle-exempt"))
        and W.monocleOn(win.workspace)
end

local function num(v) return string.format("%.4f", v) end
W.num = num

local function writeSizes()
    local classes = {}
    for class, entry in pairs(sizes) do
        if type(entry) == "table" then table.insert(classes, class) end
    end
    table.sort(classes, function(a, b) return (sizes[a].t or 0) > (sizes[b].t or 0) end)
    local lines = {}
    for i, class in ipairs(classes) do
        if i > SIZES_MAX then
            sizes[class] = nil
        else
            local parts = { '"t":' .. math.floor(sizes[class].t or 0) }
            for _, kind in ipairs({ "normal", "wide", "tall" }) do
                local m = sizes[class][kind]
                if type(m) == "table" and m.fullscreen then
                    table.insert(parts, '"' .. kind .. '":{"fullscreen":true}')
                elseif type(m) == "table" and m.fill then
                    table.insert(parts, '"' .. kind .. '":{"fill":true}')
                elseif type(m) == "table" and m.fw then
                    table.insert(parts, string.format('"%s":{"fx":%s,"fy":%s,"fw":%s,"fh":%s}',
                        kind, num(m.fx), num(m.fy), num(m.fw), num(m.fh)))
                end
            end
            local key = class:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end)
            table.insert(lines, string.format('  "%s": {%s}', key, table.concat(parts, ",")))
        end
    end
    local tmp = SIZES_FILE .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then return end
    f:write("{\n" .. table.concat(lines, ",\n") .. "\n}\n")
    f:close()
    os.rename(tmp, SIZES_FILE)
end

-- written 2s after the last change
local sizesDirty = false
local function saveSizes()
    if sizesDirty then return end
    sizesDirty = true
    hl.timer(function()
        sizesDirty = false
        writeSizes()
    end, { timeout = 2000, type = "oneshot" })
end
W.saveSizes = saveSizes

-- Stores `m` as the app's (or popout's) size for this kind of screen; saved
-- unless it's what was already there.
local function store(key, kind, m)
    local entry = type(sizes[key]) == "table" and sizes[key] or {}
    local old = entry[kind]
    entry.t = os.time()
    entry[kind] = m
    sizes[key] = entry
    local same = type(old) == "table" and old.fullscreen == m.fullscreen and old.fill == m.fill
        and (m.fullscreen or m.fill or (num(old.fx) == num(m.fx) and num(old.fy) == num(m.fy)
            and num(old.fw) == num(m.fw) and num(old.fh) == num(m.fh)))
    if not same then saveSizes() end
end

-- Records how `win` is now: fullscreen, filled, or its shape.
function W.rememberWindow(win)
    if not W.rememberable(win) or not win.monitor then return end
    local st = stateOf(win.address)
    if st.minimized or st.parked or st.settling then return end
    if st.openedAt and os.time() - st.openedAt < SPLASH_SECS then return end
    local area = fillArea(win, win.monitor)
    local m
    if win.fullscreen == 2 and R.BROWSER_CLASSES[win.class] then
        m = { fill = true }
    elseif win.fullscreen == 2 then
        m = { fullscreen = true }
    else
        local shape
        if hasTag(win, "monocle") then
            shape = st.shape
        elseif not isFitted(win, area) then
            shape = shapeOf(win, win.monitor)
            if not shape then return end
        end
        m = shape and { fx = shape.fx, fy = shape.fy, fw = shape.fw, fh = shape.fh } or { fill = true }
    end
    store(win.class, screenKind(area), m)
end

-- Records a popout's size, as a share of the screen, under its key.
function W.rememberPopout(win)
    local key = win and stateOf(win.address).popoutKey
    if not key or not popupOpts.remember or not win.floating or win.fullscreen ~= 0 or not win.monitor then return end
    if not W.isPopout(win) then return end
    local area = fillArea(win, win.monitor)
    if isFitted(win, area) then return end
    store(key, screenKind(area), { fx = 0, fy = 0,
        fw = math.min(win.size.x / area.w, 1), fh = math.min(win.size.y / area.h, 1) })
end

-- Settings > Window Rules' Forget: drops an app's remembered size at once.
function forgetSize(class)
    if sizes[class] == nil then return end
    sizes[class] = nil
    writeSizes()
end

-- The remembered shape on `mon`: "fullscreen", false for filled, nil for
-- none; another screen kind's entry stands in.
function W.recallShape(win, mon)
    local entry = sizes[win.class]
    if type(entry) ~= "table" then return nil end
    local m = entry[screenKind(fillArea(win, mon))] or entry.normal or entry.wide or entry.tall
    if type(m) ~= "table" then return nil end
    if m.fullscreen and not R.BROWSER_CLASSES[win.class] then return "fullscreen" end
    if m.fill or m.fullscreen then return false end
    local fx, fy, fw, fh = tonumber(m.fx), tonumber(m.fy), tonumber(m.fw), tonumber(m.fh)
    if not (fx and fy and fw and fh) or fw <= 0 or fh <= 0 then return nil end
    fw, fh = math.min(fw, 1), math.min(fh, 1)
    return {
        fx = math.max(0, math.min(fx, 1 - fw)), fy = math.max(0, math.min(fy, 1 - fh)),
        fw = fw, fh = fh,
    }
end
