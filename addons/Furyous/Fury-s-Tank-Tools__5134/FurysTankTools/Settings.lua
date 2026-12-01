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

-- One switch per line of a box: on = the line shows. Saved as a list of the lines turned off, so
-- every line shows until you turn it off.
local function LineSwitches(lines, field, refresh, partOf, tipOf)
    local controls = {}
    for _, line in ipairs(lines) do
        local key = line.key
        controls[#controls + 1] = {
            type = "checkbox", name = line.label, tooltip = tipOf(line),
            getFunc = function() return not TT.SV()[field][key] end,
            setFunc = function(value)
                TT.SV()[field][key] = (not value) or nil
                refresh()
            end,
            default = true,
            disabled = function() return not partOf(line) end,
        }
    end
    return controls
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
    TT.settingsPanel = panel

    local soundNames, soundKeys = TT.TauntSoundChoices()
    local function GetSound() return TT.SV().tauntSound end
    local function SetSound(value)
        TT.SV().tauntSound = value
        TT.PlayTauntSound(value)
    end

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

        { type = "header", name = "Characters" },
        { type = "dropdown", name = "Settings for",
          tooltip = "All characters: this character uses the settings your characters share (how it has always worked). This character only: this character gets its own settings, starting as a copy of the shared ones, so changes here don't touch your other characters. Each character picks for itself. Switching asks first, then reloads the UI.",
          choices = { "All characters", "This character only" }, choicesValues = { "all", "char" },
          getFunc = function()
              if TT.IsPerCharacter() then return "char" end
              return "all"
          end,
          setFunc = function(value)
              if value == "char" then TT.SetPerCharacter(true)
              elseif value == "all" then TT.SetPerCharacter(false)
              else TT.SetPerCharacter(nil) end
          end },
        { type = "button", name = "Copy to all characters",
          tooltip = "Only when this character has its own settings: copies them (places, switches and saved fights) to the shared settings, so your characters on the shared settings get them at their next login or reload. Characters with their own settings keep theirs. Asks first.",
          func = TT.CopyToAllCharacters,
          disabled = function() return not TT.IsPerCharacter() end },

        { type = "header", name = "Place on screen" },
        { type = "checkbox", name = "Move them",
          tooltip = "Shows the crosshair icon, the meter, the mini box and the taunt list all the time so you can drag them with the mouse (press the mouse-cursor key in game, or close the settings first). Turn it off to lock them. Also /ftank move. Always locked again after a reload.",
          getFunc = GetMoving, setFunc = SetMoving, default = false },
        { type = "button", name = "Reset places",
          tooltip = "Puts the crosshair icon, the meter, the mini box and the taunt list back where they first were.",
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
        Switch("meterMissed", "Missed blocks",
            "Counts the big hits you took without blocking in this fight, with the damage of the last one; red for 2 seconds after each miss. What counts as big is set under Missed blocks below. Starts turned off.", function() TT.RefreshMissed(); TT.RefreshMeter() end),
        Switch("meterRegen", "Regen",
            "Stamina and magicka regen in combat. A line turns red and says Stopped when that regen is 0, for example the resource you block with. Starts turned off.", TT.RefreshMeter),
        Switch("meterWatchBar", "Also watch the bar",
            "Regen also counts as stopped when that bar is not full and has not gone up for about two seconds, for example while sprinting, sneaking or rolling. Starts turned off.", TT.RefreshMeter),
        { type = "submenu", name = "Meter lines",
          tooltip = "Turn single lines of the meter on or off. A line shows only when its part above is on too.",
          controls = LineSwitches(TT.METER_LINES, "meterHide", TT.RefreshMeter,
              function(line) return TT.SV()[line.part] end,
              function(line) return "Shows the " .. line.label .. " line on the meter. Greyed out while its part above is off." end) },
        Switch("meterInventory", "Show it in the inventory too",
            "The meter also shows while your inventory is open, so you see the numbers change as you swap gear. Starts turned off.", TT.RefreshMeter),
        Switch("meterCombatOnly", "Only in combat",
            "Hides the meter outside combat. Starts turned off.", TT.RefreshMeter),
        Switch("meterTankOnly", "Only when my group role is Tank",
            "Shows the meter only while the role you picked in the group finder is Tank, so it stays out of the way when you play damage or healer. Starts turned off.", TT.RefreshMeter),
        Switch("meterBg", "Dark background",
            "A dark box behind the numbers so they are easy to read.", TT.RefreshMeter, true),
        Slider("meterScale", "Size (%)", "How big the meter is.", 60, 200, 5, TT.RefreshMeter, 100),

        { type = "header", name = "Mini box" },
        Switch("miniOn", "Show the mini box",
            "A small box of its own with live numbers about the fight: fight time, taunt uptime, block uptime, average health/stamina/magicka, damage taken and healing in (total and per second), shielded, hits blocked and the biggest hit. It starts over each fight. Place it with Move them. Starts turned off.", TT.RefreshMiniAll),
        Switch("miniDebuffs", "Debuff uptime in the mini box",
            "Adds how much of the fight Major Breach, Minor Breach, Minor Vulnerability and Off Balance were on your target (the boss, or the enemy under your crosshair), from anyone in your group. Starts turned off.", TT.RefreshMini),
        Switch("miniCombatOnly", "Mini box only in combat",
            "Hides the mini box outside combat. Starts turned off.", TT.RefreshMini),
        { type = "checkbox", name = "    ... only in boss fights",
          tooltip = "With \"Mini box only in combat\" on: the mini box pops up only in a boss fight, that is while the game shows a boss health bar at the top of the screen. Trash fights leave it hidden. Starts turned off.",
          getFunc = function() return TT.SV().miniBossOnly end,
          setFunc = function(value) TT.SV().miniBossOnly = value; TT.RefreshMini() end,
          default = false,
          disabled = function() return not TT.SV().miniCombatOnly end },
        Switch("miniTankOnly", "Mini box only when my group role is Tank",
            "Shows the mini box only while the role you picked in the group finder is Tank, so it stays out of the way when you play damage or healer. Starts turned off.", TT.RefreshMini),
        Switch("miniMissed", "Missed blocks in the mini box",
            "Adds the missed-blocks line to the mini box: the big hits you took without blocking in this fight. What counts as big is set under Missed blocks below. Starts turned off.", function() TT.RefreshMissed(); TT.RefreshMini() end),
        { type = "submenu", name = "Mini box lines",
          tooltip = "Turn single lines of the mini box on or off. The debuff lines show only with \"Debuff uptime in the mini box\" on.",
          controls = LineSwitches(TT.MINI_LINES, "miniHide", TT.RefreshMini,
              function(line) return TT.SV().miniOn and (not line.debuff or TT.SV().miniDebuffs) end,
              function(line) return type(line.tip) == "string" and ("Shows this line. " .. line.tip) or "Shows this line." end) },
        Slider("miniScale", "Mini box size (%)", "How big the mini box is.", 60, 200, 5, TT.RefreshMini, 100),

        { type = "header", name = "After a fight" },
        { type = "description",
          text = "For the meter and the mini box when they show only in combat. A new fight always brings them back." },
        { type = "dropdown", name = "After a fight, keep the boxes up",
          tooltip = "Hide right away: they go away when the fight ends. For a few minutes: they stay up for the minutes below, so you can read the numbers. Until I close them: they stay up until you click the small X above them (press the mouse-cursor key first), type /ftank close or press its key (Controls > Keybindings).",
          choices = { "Hide right away", "For a few minutes", "Until I close them" },
          choicesValues = { "hide", "minutes", "click" },
          getFunc = function() return TT.SV().afterFight end,
          setFunc = function(value) TT.SV().afterFight = value end, default = "hide",
          disabled = function() return not (TT.SV().meterCombatOnly or TT.SV().miniCombatOnly) end },
        (function()
            local slider = Slider("afterMinutes", "Minutes to keep them up",
            "How many minutes the boxes stay up after a fight with \"For a few minutes\". The X above them, /ftank close or its key puts them away sooner.",
            1, 10, 1, function() end, 3)
            slider.disabled = function() return TT.SV().afterFight ~= "minutes" end
            return slider
        end)(),

        { type = "header", name = "Missed blocks" },
        { type = "description",
          text = "The game doesn't mark which attacks are heavy, so you pick the size as a share of your max health: a hit counts as a missed block when you took more than that from it while not blocking. It is worked out when a fight starts and stays the same for the whole fight. Use /ftank missdebug to see the big hits in chat." },
        Slider("missPercent", "Big hit: more than (% of max health)",
            "A hit counts when the damage you took from it (after your resistances) is more than this share of your max health. With 40,000 health, 30% means 12,000. Set when each fight starts, so buffs mid-fight don't change it. A change during a fight applies from the next one.",
            5, 100, 1, TT.RefreshMissed, 30),

        { type = "header", name = "Taunt list" },
        Switch("listOn", "Show the mobs I taunted",
            "One row per mob you taunted: a bar with the time left on your taunt (orange in the last 5 seconds), its taunt counter, and Immune with the time when it can't be taunted. A dropped taunt flashes red for 3 seconds. Starts turned off.", TT.RefreshTaunts),
        Switch("listPriority", "Only bosses and big adds",
            "Leaves small trash mobs out of the list. A mob's size is read when you taunt it while looking at it, or from the boss bar. Starts turned off.", TT.RefreshTaunts),
        Slider("listMax", "Most rows", "How many mobs the list shows at once, most urgent first.", 1, 12, 1, TT.RefreshTaunts, 6),
        Switch("tauntSoundOn", "Sound when a taunt has 5 seconds left",
            "Plays a sound once when one of your taunts on a living mob gets to 5 seconds left, so you can taunt it again in time. Works even when the taunt list is hidden. \"Only bosses and big adds\" applies to it too. The volume is the game's Interface sound volume (Settings > Audio). Starts turned off.", TT.RefreshTaunts),
        { type = "dropdown", name = "Sound",
          tooltip = "Which game sound plays. Picking one plays it so you can hear it.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetSound, setFunc = SetSound, default = TT.DEFAULT_TAUNT_SOUND,
          disabled = function() return not TT.SV().tauntSoundOn end },
        { type = "button", name = "Play sound",
          tooltip = "Plays the chosen sound once, so you can hear it.",
          func = function() TT.PlayTauntSound() end, width = "half" },

        { type = "header", name = "Tank page" },
        Switch("fightOn", "Track fights for the page",
            "Adds fight numbers to the tank page: how much of the fight your buffs and the debuffs on your target were up, and everything about your last fight: every number the mini box can show (also with the mini box off or lines turned off), missed blocks, and for each mob you taunted how much of the time your taunt was up, how often it dropped, how often it went immune. Starts turned off.",
            function() TT.RefreshTaunts(); TT.RefreshPageTracking(); TT.RefreshMissed(); TT.RefreshMini(); TT.RefreshDetails() end),
        { type = "description",
          text = "Saving a fight is by hand: the Save button under Your last fight on the tank page. These keep some fights for you on their own:" },
        Switch("holdBoss", "Hold my last boss fight",
            "Your last boss fight (one with a boss health bar) is held for you to look at later; the next boss fight takes its place. Find it on the tank page with Older. Starts turned off.", nil, false),
        Switch("autoOn", "Keep my last fights",
            "Also keeps your last few fights (how many and which below); the oldest drops off when a new one comes in. Save on the tank page keeps one for good. Starts turned off.", nil, false),
        { type = "dropdown", name = "Which fights",
          tooltip = "Boss fights only, or all fights (fights shorter than the time below are left out, so trash pulls don't push out the rest).",
          choices = { "Boss fights only", "All fights" }, choicesValues = { true, false },
          getFunc = function() return TT.SV().autoBossOnly end,
          setFunc = function(value) TT.SV().autoBossOnly = value end, default = true,
          disabled = function() return not TT.SV().autoOn end },
        Slider("autoMax", "How many fights", "How many of your last fights are kept.", 1, 30, 1, function() end, 10),
        Slider("autoMinSeconds", "Shortest fight to keep (seconds)",
            "With All fights, fights shorter than this are not kept.", 5, 120, 5, function() end, 15),
        { type = "button", name = "Delete all fights",
          tooltip = "Deletes every saved, held and kept fight. Asks first; it can't be undone.",
          isDangerous = true, warning = "Deletes every saved, held and kept fight. This can't be undone.",
          func = function() TT.DeleteAllFights() end, width = "half" },
        Switch("fightOffPvP", "No fight tracking in PvP",
            "Turns all fight tracking (the tank page, the mini box, saved fights) off in Cyrodil, Imperial City and battlegrounds. Starts turned off.", nil, false),
        Switch("fightTankOnly", "Only track fights when my role is Tank",
            "Fights are tracked for the page and the mini box only while the role you picked in the group finder is Tank. Fights you play as damage or healer are left out, so your last tank fight stays. Starts turned off.",
            nil, false),
    }
    TT.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysTankTools_Settings", options)
end

function TT.OpenSettings()
    TT.HideStart()
    TT.HidePage()
    LibAddonMenu2:OpenToPanel(panel)
end
