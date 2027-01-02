-- The laptop's own touchscreen, touchpad and keyboard off while the lid is
-- shut: the screen lies on them, and reads as taps, pinches and keys. libinput
-- does this for the touchpad only. External devices and the power button stay on.

local S = require("shared")
if not S.allows("lid") then
    function singularityLidInput() end
    return
end

-- built-in input sits on the PS/2 and I2C buses
local builtInBus = { ["0011"] = true, ["0018"] = true }

-- the built-in devices, named as Hyprland does: lowercase, dashes for spaces
local function builtIn()
    local names = {}
    local f = io.open("/proc/bus/input/devices")
    if not f then return names end
    local bus
    for line in f:lines() do
        bus = line:match("^I: Bus=(%x+)") or bus
        local name = line:match('^N: Name="(.*)"')
        if name and builtInBus[bus] then
            names[#names + 1] = name:lower():gsub(" ", "-")
        end
    end
    f:close()
    return names
end

-- also called by lid.sh through `hyprctl eval`, once the lid has settled
function singularityLidInput(closed)
    for _, name in ipairs(builtIn()) do
        hl.device({ name = name, enabled = not closed and not S.touchOff[name] })
    end
end

-- At once, ahead of lid.sh's debounce
hl.bind("switch:on:Lid Switch",  function() singularityLidInput(true) end,  { locked = true })
hl.bind("switch:off:Lid Switch", function() singularityLidInput(false) end, { locked = true })

-- a reload turns every device back on
local p = io.popen("cat /proc/acpi/button/lid/*/state 2>/dev/null")
if p then
    if p:read("a"):find("closed", 1, true) then singularityLidInput(true) end
    p:close()
end
