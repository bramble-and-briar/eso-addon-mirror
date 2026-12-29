-- Settings > Addons > Buff Debuff Icon Mover (needs LibAddonMenu-2.0)

local BDIM = BuffDebuffIconMover

local function GroupControls(group)
    local key = group.key
    local defaults = BDIM.defaults[key]
    local halfWidth = zo_round(GuiRoot:GetWidth() / 2)
    local halfHeight = zo_round(GuiRoot:GetHeight() / 2)

    local function Get(field)
        return function() return BDIM.sv[key][field] end
    end
    local function Set(field)
        return function(value)
            BDIM.sv[key][field] = value
            BDIM.Refresh()
        end
    end
    local function IsOff()
        return not BDIM.sv[key].enabled
    end
    local function Slider(field, name, min, max)
        return {
            type = "slider", name = name, min = min, max = max, step = 1,
            getFunc = Get(field), setFunc = Set(field), default = defaults[field], disabled = IsOff,
        }
    end

    return {
        {
            type = "checkbox", name = "Move " .. zo_strlower(group.label),
            tooltip = "Off puts these icons back in the game's normal spot.",
            getFunc = Get("enabled"), setFunc = Set("enabled"), default = defaults.enabled,
        },
        Slider("x", "Left / right", -halfWidth, halfWidth),
        Slider("y", "Up / down", -halfHeight, halfHeight),
        Slider("size", "Icon size", 20, 100),
        Slider("spacing", "Space between icons", 0, 40),
        {
            type = "dropdown", name = "Icons spread",
            choices = { "From the centre", "To the right", "To the left", "Upwards", "Downwards" },
            choicesValues = { "center", "right", "left", "up", "down" },
            getFunc = Get("grow"), setFunc = Set("grow"), default = defaults.grow, disabled = IsOff,
        },
        Slider("perLine", "Icons before a new line", 1, 30),
        {
            type = "button", name = "Reset position",
            func = function() BDIM.ResetPosition(key) end, disabled = IsOff,
        },
    }
end

function BDIM.CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then
        return -- /bdim still works without it
    end

    local options = {
        {
            type = "button", name = "Drag icons with mouse",
            tooltip = "Closes this menu and shows boxes you can drag. You can also type /bdim.",
            func = BDIM.StartMoving, isPCOnly = true,
        },
        {
            type = "checkbox", name = "Show preview",
            tooltip = "Shows sample icons on screen so you can place them with the sliders.",
            getFunc = function() return BDIM.previewing or false end,
            setFunc = BDIM.SetPreview, default = false,
        },
        {
            type = "button", name = "Turn on game icons",
            tooltip = "Use this if no icons show up. It turns on the game's own Buffs & Debuffs display for the groups you move.",
            func = BDIM.TurnOnGameIcons,
        },
    }
    for _, group in ipairs(BDIM.groups) do
        table.insert(options, { type = "submenu", name = group.label, controls = GroupControls(group) })
    end

    LAM:RegisterAddonPanel("BuffDebuffIconMoverPanel", {
        type = "panel", name = BDIM.title, version = BDIM.version,
        registerForRefresh = true, registerForDefaults = true,
    })
    LAM:RegisterOptionControls("BuffDebuffIconMoverPanel", options)
end
