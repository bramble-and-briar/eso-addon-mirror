-- Fury's Tank Tools - settings page (Settings > Addons > Fury's Tank Tools)

local TT = FurysTankTools

local panel

-- One on/off switch bound to a saved field.
local function Switch(field, name, tooltip, refresh, default)
    local function Get() return TT.SV()[field] end
    local function Set(value)
        TT.SV()[field] = value
        if refresh then refresh() end
    end
    return { type = "checkbox", name = name, tooltip = tooltip, getFunc = Get, setFunc = Set, default = default or false }
end

local function Slider(field, name, tooltip, low, high, step, refresh, default)
    local function Get() return TT.SV()[field] end
    local function Set(value)
        TT.SV()[field] = value
        refresh()
    end
    return { type = "slider", name = name, tooltip = tooltip, min = low, max = high, step = step,
             getFunc = Get, setFunc = Set, default = default }
end

local function GetMoving() return TT.SV().moving end
local function SetMoving(value)
    if TT.SV().moving ~= value then TT.ToggleMove() end
end

local function GetShape() return TT.SV().crossShape end
local function SetShape(value)
    TT.SV().crossShape = value
    TT.RefreshCrosshair()
end

local function GetColor() return unpack(TT.SV().crossColor) end
local function SetColor(r, g, b, a)
    TT.SV().crossColor = { r, g, b, a }
    TT.RefreshCrosshair()
end

function TT.InitSettings()
    local LAM = LibAddonMenu2

    panel = LAM:RegisterAddonPanel("FurysTankTools_Settings", {
        type = "panel",
        name = TT.title,
        displayName = "|cA08CFF" .. TT.title .. "|r",
        author = "Furyous",
        version = TT.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local shapeNames, shapeKeys = {}, {}
    for index, shape in ipairs(TT.CROSS_SHAPES) do
        shapeKeys[index], shapeNames[index] = shape.key, shape.name
    end

    local options = {
        { type = "description",
          text = "Tools for tanks. Everything starts turned off: turn on what you want below. " ..
                 "The Start here page explains each feature in plain words." },
        { type = "button", name = "Tank page",
          tooltip = "Opens the tank page (/ftank): your mitigation blocking and not blocking, what a 100,000 hit becomes, the caps, buffs and more.",
          func = TT.ShowPage },
        { type = "button", name = "Start here",
          tooltip = "Opens the Start here page (/ftank start): what each feature does and how to use it.",
          func = TT.ShowStart },

        { type = "header", name = "Place on screen" },
        { type = "checkbox", name = "Move them",
          tooltip = "Shows the crosshair icon, the meter and the taunt list all the time so you can drag them with the mouse (press the mouse-cursor key in game, or close the settings first). Turn it off to lock them. Also /ftank move. Always locked again after a reload.",
          getFunc = GetMoving, setFunc = SetMoving, default = false },
        { type = "button", name = "Reset places",
          tooltip = "Puts the crosshair icon, the meter and the taunt list back where they first were.",
          func = TT.ResetPlaces },

        { type = "header", name = "Crosshair warning" },
        Switch("crossOn", "Warn when my target isn't taunted",
            "An icon shows near the crosshair when the enemy you are looking at is in the fight (aggroed on anyone, also a healer) but not taunted. A mob another tank has taunted counts as taunted, and a taunt-immune mob shows nothing. Starts turned off.", TT.RefreshCrosshair),
        Switch("crossTankOnly", "Only when my group role is Tank",
            "Shows the warning only while the role you picked in the group finder is Tank, so it stays quiet when you play damage or healer. Starts turned off.", TT.RefreshCrosshair),
        { type = "dropdown", name = "Shape",
          tooltip = "What the warning looks like.",
          choices = shapeNames, choicesValues = shapeKeys,
          getFunc = GetShape, setFunc = SetShape, default = "shield" },
        Slider("crossSize", "Size", "How big the warning icon is.", 16, 128, 2, TT.RefreshCrosshair, 40),
        { type = "colorpicker", name = "Color",
          tooltip = "The color of the warning icon.",
          getFunc = GetColor, setFunc = SetColor, default = { r = 1, g = 0.25, b = 0.3, a = 1 } },

        { type = "header", name = "Tank meter" },
        { type = "description",
          text = "A small box with the numbers a tank cares about. It shows as soon as one part is on." },
        Switch("meterResist", "Resistances",
            "Physical and spell resistance. The cap is 33,100 (50% less damage): white under the cap, green at it, yellow over it, red far over it (wasted stats). Starts turned off.", TT.RefreshMeter),
        Switch("meterExtra", "Health and crit resistance",
            "Your maximum health and your critical resistance. Starts turned off.", TT.RefreshMeter),
        Switch("meterBlock", "Block",
            "Block mitigation (how much of a hit your block stops; green at the 90% cap, red past it) and block cost. Starts turned off.", TT.RefreshMeter),
        Switch("meterMitigation", "Mitigation",
            "How much of a physical and of a spell hit you stop, and what a 100k hit becomes: not blocking / blocking. The same numbers as the tank page. Starts turned off.", TT.RefreshMeter),
        Switch("meterRegen", "Regen",
            "Stamina and magicka regen in combat. A line turns red and says Stopped when that regen is 0, for example the resource you block with. Starts turned off.", TT.RefreshMeter),
        Switch("meterWatchBar", "Also watch the bar",
            "Regen also counts as stopped when that bar is not full and has not gone up for about two seconds, for example while sprinting, sneaking or rolling. Starts turned off.", TT.RefreshMeter),
        Switch("meterInventory", "Show it in the inventory too",
            "The meter also shows while your inventory is open, so you see the numbers change as you swap gear. Starts turned off.", TT.RefreshMeter),
        Switch("meterCombatOnly", "Only in combat",
            "Hides the meter outside combat. Starts turned off.", TT.RefreshMeter),
        Switch("meterBg", "Dark background",
            "A dark box behind the numbers so they are easy to read.", TT.RefreshMeter, true),
        Slider("meterScale", "Size (%)", "How big the meter is.", 60, 200, 5, TT.RefreshMeter, 100),

        { type = "header", name = "Taunt list" },
        Switch("listOn", "Show the mobs I taunted",
            "One row per mob you taunted: a bar with the time left on your taunt (orange in the last 5 seconds), its taunt counter, and Immune with the time when it can't be taunted. A dropped taunt flashes red for 3 seconds. Starts turned off.", TT.RefreshTaunts),
        Switch("listPriority", "Only bosses and big adds",
            "Leaves small trash mobs out of the list. A mob's size is read when you taunt it while looking at it, or from the boss bar. Starts turned off.", TT.RefreshTaunts),
        Slider("listMax", "Most rows", "How many mobs the list shows at once, most urgent first.", 1, 12, 1, TT.RefreshTaunts, 6),

        { type = "header", name = "Tank page" },
        Switch("fightOn", "Track fights for the page",
            "Adds fight numbers to the tank page: how much of the fight your buffs and the debuffs on your target were up, and a summary of your last fight (for each mob you taunted: how much of the time your taunt was up, how often it dropped, how often it went immune). Starts turned off.",
            function() TT.RefreshTaunts(); TT.RefreshPageTracking() end),
    }
    TT.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysTankTools_Settings", options)
end

function TT.OpenSettings()
    TT.HideStart()
    TT.HidePage()
    LibAddonMenu2:OpenToPanel(panel)
end
