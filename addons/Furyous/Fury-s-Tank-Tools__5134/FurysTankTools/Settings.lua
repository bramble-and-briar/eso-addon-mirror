-- Fury's Tank Tools - settings page (Settings > Addons > Fury's Tank Tools)
-- 1.0.13: one box per feature; inside each, what it shows, then when it shows, then its look.

local TT = FurysTankTools

local panel

-- One on/off switch bound to a saved field.
local walkSwitches = {}
local function Switch(field, name, tooltip, refresh, default)
    local function Get() return TT.SV()[field] end
    local function Set(value)
        TT.SV()[field] = value
        if refresh then refresh() end
    end
    local option = { type = "checkbox", name = name, tooltip = tooltip, getFunc = Get, setFunc = Set, default = default or false }
    walkSwitches[field] = option
    return option
end

-- 1.0.40: the Start here walkthrough shows the same switches (Walkthrough.lua).
function TT.WalkSwitch(field) return walkSwitches[field] end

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
-- every line shows until you turn it off. Only the lines that pick() keeps (nil: all of them).
-- 1.0.13: the lines sit right under the switch of their part, pushed in, instead of in a box of
-- their own, so all of a box's switches are in one place.
local function LineSwitches(lines, field, refresh, partOf, tipOf, pick)
    local controls = {}
    for _, line in ipairs(lines) do
        if not pick or pick(line) then
            local key = line.key
            controls[#controls + 1] = {
                type = "checkbox", name = "      " .. line.label .. " line", tooltip = tipOf(line),
                getFunc = function() return not TT.SV()[field][key] end,
                setFunc = function(value)
                    TT.SV()[field][key] = (not value) or nil
                    refresh()
                end,
                default = true,
                disabled = function() return not partOf(line) end,
            }
        end
    end
    return controls
end

-- 1.0.13: every feature sits in its own box that opens and closes (a LibAddonMenu submenu,
-- closed at first), the same as Fury's Quality of Life. Inside a box the settings come in
-- small groups, each under a sub-heading: what it shows first, then when it shows, then its look.
local function Box(name, tip, groups, state)
    local controls = {}
    for _, group in ipairs(groups) do
        if group.heading then
            controls[#controls + 1] = { type = "header", name = group.heading, tooltip = group.tip }
        end
        for _, control in ipairs(group) do
            controls[#controls + 1] = control
        end
    end
    -- 1.0.18: the boxes are sorted A to Z by the shared file; Characters stays first.
    -- 1.0.41: state (a saved field) adds "on" or "off" to the name of a box with a main switch.
    return { type = "submenu", name = name, controls = controls, fixed = (name == "Characters"),
             state = state and function() return TT.SV()[state] == true end or nil,
             tooltip = "Click to show or hide the " .. name .. " settings. " .. tip }
end

-- Adds a list of controls to a group.
local function Add(group, list)
    for _, control in ipairs(list) do group[#group + 1] = control end
    return group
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

    local warnNames, warnKeys = TT.WarnSoundChoices()

    local shapeNames, shapeKeys = {}, {}
    for index, shape in ipairs(TT.CROSS_SHAPES) do
        shapeKeys[index], shapeNames[index] = shape.key, shape.name
    end

    -- Meter: each part's switch, then the lines of that part right under it.
    local function MeterLines(part)
        return LineSwitches(TT.METER_LINES, "meterHide", TT.RefreshMeter,
            function(line) return TT.SV().meterOn and TT.SV()[line.part] end,
            function(line) return "Shows the " .. line.label .. " line on the meter. Greyed out while its part above is off." end,
            function(line) return line.part == part end)
    end
    local function MiniLines(debuff)
        return LineSwitches(TT.MINI_LINES, "miniHide", TT.RefreshMini,
            function(line) return TT.SV().miniOn and (not line.debuff or TT.SV().miniDebuffs) end,
            function(line) return type(line.tip) == "string" and ("Shows this line. " .. line.tip) or "Shows this line." end,
            function(line) return (line.debuff or false) == debuff end)
    end

    local meterShows = { heading = "What it shows",
        tip = "The parts of the meter. Each part has its lines right under it, so you can turn single lines off." }
    -- 1.0.29 (Albert): one switch for the whole meter; the parts keep their choices while it is off.
    Add(meterShows, { Switch("meterOn", "Show the Tank meter",
        "Turns the whole meter on or off. The parts below keep their choices while it is off, so you can put it away and bring it back as it was. Starts turned off.",
        function() TT.RefreshMissed(); TT.RefreshMeter() end) })
    local function MeterOff() return not TT.SV().meterOn end
    local function Off(control) control.disabled = MeterOff return control end
    Add(meterShows, { Off(Switch("meterResist", "Resistances",
        "Physical and spell resistance. The cap is 33,100 (50% less damage): white under the cap, green at it, yellow over it, red far over it (wasted stats). Starts turned off.", TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterResist"))
    Add(meterShows, { Off(Switch("meterExtra", "Health and crit resistance",
        "Your maximum health and your critical resistance. Starts turned off.", TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterExtra"))
    Add(meterShows, { Off(Switch("meterBlock", "Block",
        "Block mitigation (how much of a hit your block stops; green at the 90% cap, red past it) and block cost. Starts turned off.", TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterBlock"))
    Add(meterShows, { Off(Switch("meterMitigation", "Mitigation",
        "How much of a physical and of a spell hit you stop, and what a 100k hit becomes: not blocking / blocking. The same numbers as the tank page. Starts turned off.", TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterMitigation"))
    Add(meterShows, { Off(Switch("meterRegen", "Regen",
        "Stamina and magicka regen in combat. A line turns red and says Stopped when that regen is 0, for example the resource you block with. Starts turned off.", TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterRegen"))
    Add(meterShows, { Off(Switch("meterWatchBar", "      Also watch the bar",
        "Regen also counts as stopped when that bar is not full and has not gone up for about two seconds, for example while sprinting, sneaking or rolling. Starts turned off.", TT.RefreshMeter)) })

    local miniShows = { heading = "What it shows",
        tip = "The Battle Box itself and the lines it shows." }
    Add(miniShows, { Switch("miniOn", "Show the Battle Box",
        "A small box of its own with live numbers about the fight: fight time, taunt uptime, block uptime, average health/stamina/magicka, damage taken and healing in (total and per second), shielded, hits blocked and the biggest hit. It starts over each fight. Place it with Tank Tools settings > Place on screen > Move my windows. Starts turned off.", TT.RefreshMiniAll) })
    Add(miniShows, MiniLines(false))
    Add(miniShows, { Switch("miniMissed", "Missed blocks in the Battle Box",
        "Adds the missed-blocks line to the Battle Box: the big hits you took without blocking in this fight. What counts as big is set in Tank Tools settings > Missed blocks. Starts turned off.", function() TT.RefreshMissed(); TT.RefreshMini() end) })
    Add(miniShows, { Switch("miniDebuffs", "Debuff uptime in the Battle Box",
        "Adds how much of the fight Major Breach, Minor Breach, Minor Vulnerability and Off Balance were on your target (the boss, or the enemy under your crosshair), from anyone in your group. Starts turned off.", TT.RefreshMini) })
    Add(miniShows, MiniLines(true))

    local options = {
        { type = "description",
          text = "Tools for tanks. /ftank opens the tank page. Everything starts turned off: turn on what you want below. " ..
                 "Each feature has its own box: click its name to open it. " ..
                 "New here? Start here walks you through the first setup, one step at a time." },
        { type = "button", name = "Start here", width = "half",
          tooltip = "A short guide through the first setup: the crosshair warning, taunt list, meter, fight tracking and the Battle Box.\n(also /ftank start)",
          func = function() TT.ShowWalkthrough() end },
        { type = "button", name = "Open the tank page", width = "half",
          tooltip = "Opens the tank page (/ftank): your mitigation blocking and not blocking, what a 100,000 hit becomes, the caps, buffs and more.",
          func = TT.ShowPage },

        Box("Characters", "Whether this character shares its settings with your other characters.", {
            { { type = "dropdown", name = "Settings for",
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
              disabled = function() return not TT.IsPerCharacter() end } },
        }),

        -- 1.0.41: two groups. What you watch in real time, then what the fight is measured by.
        { type = "header", name = "On screen while you play", group = true },

        Box("Crosshair warning", "An icon near the crosshair when your target isn't taunted.", {
            { heading = "What it shows", tip = "Turn the warning on.",
              Switch("crossOn", "Warn when my target isn't taunted",
                "An icon shows near the crosshair when the enemy you are looking at is in the fight (aggroed on anyone, also a healer) but not taunted. A mob another tank has taunted counts as taunted, and a taunt-immune mob shows nothing. Starts turned off.", TT.RefreshCrosshair) },
            { heading = "When it shows", tip = "Limits on when the warning can show.",
              Switch("crossTankOnly", "Only when my group role is Tank",
                "Shows the warning only while the role you picked in the group finder is Tank, so it stays quiet when you play damage or healer. Starts turned off.", TT.RefreshCrosshair) },
            { heading = "Look", tip = "Shape, size and color of the warning icon.",
              { type = "dropdown", name = "Shape",
                tooltip = "What the warning looks like.",
                choices = shapeNames, choicesValues = shapeKeys,
                getFunc = GetShape, setFunc = SetShape, default = "shield" },
              Slider("crossSize", "Size", "How big the warning icon is.", 16, 128, 2, TT.RefreshCrosshair, 40),
              { type = "colorpicker", name = "Color",
                tooltip = "The color of the warning icon.",
                getFunc = GetColor, setFunc = SetColor, default = { r = 1, g = 0.25, b = 0.3, a = 1 } } },
        }, "crossOn"),

        Box("Place on screen", "Move the crosshair icon, the meter, the Battle Box, the taunt list, the Timers box and the combat warning.", {
            { { type = "button", name = "Move my windows", width = "half",
              tooltip = "Closes the settings and shows the crosshair icon, the meter, the Battle Box, the taunt list, the Timers box and the combat warning, unlocked, so you can drag them where you want them. Windows of your other Fury addons unlock with them. Click Done or press Esc when you are done: they lock where they are and these settings open again. Also /ftank move.",
              func = function() TT.StartMoving(TT.OpenSettings) end },
            { type = "button", name = "Reset places", width = "half",
              tooltip = "Puts the crosshair icon, the meter, the Battle Box, the taunt list, the Timers box and the combat warning back where they first were.",
              func = TT.ResetPlaces } },
        }),

        Box("Tank meter", "A small box with your resistances, block, mitigation and regen.", {
            { { type = "description",
                text = "A small box with the numbers a tank cares about. Turn it on with Show the Tank meter, then pick its parts." } },
            meterShows,
            { heading = "When it shows", tip = "Where and when the meter shows. Keeping it up after a fight is in Tank Tools settings > After a fight.",
              Switch("meterInventory", "Show it in the inventory too",
                "The meter also shows while your inventory is open, so you see the numbers change as you swap gear. Starts turned off.", TT.RefreshMeter),
              Switch("meterCombatOnly", "Only in combat",
                "Hides the meter outside combat. Starts turned off.", TT.RefreshMeter),
              Switch("meterTankOnly", "Only when my group role is Tank",
                "Shows the meter only while the role you picked in the group finder is Tank, so it stays out of the way when you play damage or healer. Starts turned off.", TT.RefreshMeter) },
            { heading = "Look", tip = "Background and size of the meter.",
              Switch("meterBg", "Dark background",
                "A dark box behind the numbers so they are easy to read.", TT.RefreshMeter, true),
              Slider("meterScale", "Size (%)", "How big the meter is.", 60, 200, 5, TT.RefreshMeter, 100) },
        }, "meterOn"),

        Box("Taunt list", "The mobs you taunted, with the time left on each taunt, and a sound before a taunt runs out.", {
            { heading = "What it shows", tip = "Turn the list on and pick how many rows it shows.",
              Switch("listOn", "Show the mobs I taunted",
                "One row per mob you taunted: a bar with the time left on your taunt (orange in the last 5 seconds), its taunt counter, and Immune with the time when it can't be taunted. A dropped taunt flashes red for 3 seconds. Starts turned off.", TT.RefreshTaunts),
              Switch("tauntStolenBlue", "Flash blue when my taunt is taken",
                "When another tank (or anyone) taunts a mob off you, its row flashes blue and says Taken instead of flashing red and saying Lost, so you can tell a stolen taunt from one that ran out or a mechanic removed. It is read from the mob's taunt counter going up as your taunt ends. Starts turned off.", TT.RefreshTaunts),
              Switch("listAreaReady", "Count mobs ready for an area taunt",
                "Update 52 area taunts (Unstoppable and its morphs, Tormentor) take up to 6 mobs that have no taunt or 5 seconds or less left. With this on, the list's title says how many of your mobs that is right now, for example \"Taunts   4 ready for area taunt\". Mobs that are taunt immune are not counted. The game doesn't tell addons about mobs nobody has taunted yet, so only the mobs on your list count. Starts turned off.", TT.RefreshTaunts),
              Slider("listMax", "Most rows", "How many mobs the list shows at once, most urgent first.", 1, 12, 1, TT.RefreshTaunts, 6) },
            { heading = "Which mobs", tip = "Which mobs the list and the sound care about.",
              Switch("listPriority", "Only bosses and big adds",
                "Leaves small trash mobs out of the list. A mob's size is read when you taunt it while looking at it, or from the boss bar. Starts turned off.", TT.RefreshTaunts) },
            { heading = "Sound", tip = "A sound before one of your taunts runs out. Works with the list hidden too.",
              Switch("tauntSoundOn", "Sound when a taunt has 5 seconds left",
                "Plays a sound once when one of your taunts on a living mob gets to 5 seconds left, so you can taunt it again in time. Works even when the taunt list is hidden. \"Only bosses and big adds\" applies to it too. The volume is the game's Interface sound volume (Settings > Audio). Starts turned off.", TT.RefreshTaunts),
              { type = "dropdown", name = "Sound",
                tooltip = "Which game sound plays. Picking one plays it so you can hear it.",
                choices = soundNames, choicesValues = soundKeys,
                getFunc = GetSound, setFunc = SetSound, default = TT.DEFAULT_TAUNT_SOUND,
                disabled = function() return not TT.SV().tauntSoundOn end },
              { type = "button", name = "Play sound",
                tooltip = "Plays the chosen sound once, so you can hear it.",
                func = function() TT.PlayTauntSound() end, width = "half" } },
        }, "listOn"),

        -- 2026.12.17.01: the Timers box (idea from Hyper Tanking Tools) and the combat warning
        -- (idea from TankHelper).
        Box("Timers", "Time left on your debuffs on the boss, and your proc sets' cooldowns.", {
            { heading = "What it shows", tip = "Turn the box on and pick its parts.",
              Switch("timersOn", "Show the Timers box",
                "A small box with live timers. Pick its parts below. Place it with Move my windows, size it below. Starts turned off.", TT.RefreshTimers),
              Switch("timersBoss", "      On the boss",
                "One bar per debuff you put on the boss (Major and Minor debuffs, Crusher, and the debuffs of the sets you wear) with the time left; it turns orange in the last 3 seconds. A debuff you put up earlier in this fight that has dropped shows a red \"off\". Off Balance (from anyone) and its immunity share one bar: violet while it is up, grey while the boss is immune. The boss is the first boss, or your target when there is no boss.", TT.RefreshTimers, true),
              Switch("timersSets", "      Your sets",
                "One row per proc set you wear: \"ready\" in green, or the seconds until it can proc again. The cooldown comes from the set's own text (\"once every 10 seconds\"); a set whose text gives none shows up once it has procced twice, with the shortest gap seen.", TT.RefreshTimers, true) },
            { heading = "When it shows", tip = "When the Timers box shows.",
              Switch("timersCombatOnly", "Only in combat",
                "Hides the Timers box outside combat. Ticked to begin with.", TT.RefreshTimers, true),
              Switch("timersTankOnly", "Only when my group role is Tank",
                "Shows the Timers box only while the role you picked in the group finder is Tank. Starts turned off.", TT.RefreshTimers) },
            { heading = "Look", tip = "Place and size of the Timers box.",
              Slider("timersScale", "Size (%)", "How big the Timers box is.", 60, 250, 5, TT.RefreshTimers, 100),
              { type = "button", name = "Move my windows", width = "half",
                tooltip = "Closes the settings and unlocks your Tank Tools windows (this box too) so you can drag them. Click Done or press Esc when you are done. Also /ftank move.",
                func = function() TT.StartMoving(TT.OpenSettings) end } },
        }, "timersOn"),

        Box("Combat warning", "A big Block, Dodge or Interrupt word when the game gives that combat tip.", {
            { heading = "What it shows", tip = "Turn the warning on.",
              { type = "description",
                text = function()
                    local text = "A big word in the middle of the screen (Block, Dodge, Interrupt and the like) whenever the game gives that combat tip. While it is on, the game's own small tip is not shown, so you see only this one. The game sends tips only with its own setting on: Settings > Combat > Active Combat Tips (Always is best)."
                    if not TT.GameTipsOn() then
                        text = text .. "\n|cFF6B86The game's Active Combat Tips setting is Off right now, so no warning can show.|r"
                    end
                    return text
                end },
              Switch("warnOn", "Show the combat warning",
                "Shows a big word when the game gives a combat tip, in place of the game's own small tip. Needs the game's Active Combat Tips setting (Settings > Combat) on. Starts turned off.", TT.RefreshWarn) },
            { heading = "Look", tip = "How big the warning is, and where.",
              Slider("warnSize", "Size (%)", "How big the warning word is. Click Test to see it.", 50, 300, 10, TT.RefreshWarn, 100),
              { type = "button", name = "Move my windows", width = "half",
                tooltip = "Closes the settings and unlocks your Tank Tools windows (this warning too) so you can drag them. Click Done or press Esc when you are done. Also /ftank move.",
                func = function() TT.StartMoving(TT.OpenSettings) end } },
            { heading = "Sound", tip = "The sound that plays with the warning.",
              { type = "dropdown", name = "Sound",
                tooltip = "Which sound plays with the warning. The game's tip sound is the one the game's own tip plays. Picking one plays it so you can hear it.",
                choices = warnNames, choicesValues = warnKeys,
                getFunc = function() return TT.SV().warnSound end,
                setFunc = function(value) TT.SV().warnSound = value; TT.PlayWarnSound() end,
                default = TT.WARN_GAME_SOUND },
              Slider("warnTimes", "Times it plays (louder)",
                "Addons can't set the volume (it is the game's Interface volume, Settings > Audio). Playing the sound 2 or 3 times in a row makes it stand out more.",
                1, 3, 1, function() TT.PlayWarnSound() end, 1),
              { type = "button", name = "Test", width = "half",
                tooltip = "Closes the settings and shows the warning with its sound for a moment, as a combat tip would.",
                func = function() TT.TestWarn() end } },
        }, "warnOn"),

        { type = "header", name = "Numbers about the fight", group = true },

        Box("After a fight", "Keep the meter and the Battle Box up for a while after a fight.", {
            { { type = "description",
                text = "For the meter and the Battle Box when they show only in combat. A new fight always brings them back." },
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
              end)() },
        }),

        Box("Battle Box", "A small box with live numbers about the fight you are in.", {
            miniShows,
            { heading = "When it shows", tip = "When the Battle Box shows. Keeping it up after a fight is in Tank Tools settings > After a fight.",
              -- 1.0.41: these three start ticked on a new install (FurysTankTools.lua).
              Switch("miniCombatOnly", "Only in combat",
                "Hides the Battle Box outside combat. Ticked to begin with on a new install.", TT.RefreshMini, true),
              { type = "checkbox", name = "      ... only in boss fights",
                tooltip = "With \"Only in combat\" on: the Battle Box pops up only in a boss fight, that is while the game shows a boss health bar at the top of the screen. Trash fights leave it hidden. Ticked to begin with on a new install.",
                getFunc = function() return TT.SV().miniBossOnly end,
                setFunc = function(value) TT.SV().miniBossOnly = value; TT.RefreshMini() end,
                default = true,
                disabled = function() return not TT.SV().miniCombatOnly end },
              Switch("miniTankOnly", "Only when my group role is Tank",
                "Shows the Battle Box only while the role you picked in the group finder is Tank, so it stays out of the way when you play damage or healer. Ticked to begin with on a new install.", TT.RefreshMini, true) },
            { heading = "Look", tip = "Size of the Battle Box.",
              Slider("miniScale", "Size (%)", "How big the Battle Box is.", 60, 200, 5, TT.RefreshMini, 100) },
        }, "miniOn"),

        Box("Qualification test", "A 10-minute solo tank test in veteran Asylum Sanctorium, and a card to show for it.", {
            { { type = "description",
                text = "Hold the boss in veteran Asylum Sanctorium for 10 minutes, alone, with your taunt up the whole time and without dying, and get a Qualification Card (Basic, Advanced or Expert) to screenshot and paste in Discord. Nothing runs until you press Start qualification test in its window. Also /ftank test; /ftank card shows your last card, /ftank cards the list of your cards; /ftank verify CODE @account checks someone's card." },
              { type = "button", name = "Open the test",
                tooltip = "Opens the Qualification test window: what it checks before you start, the rules, and the Start button.\n(also /ftank test)",
                func = function() TT.Qualify.ShowTest() end, width = "half" },
              { type = "button", name = "My cards",
                tooltip = "The list of your Qualification Cards: the ones you keep, then your newest. Click one to open it.\n(also /ftank cards)",
                func = function() TT.Qualify.ShowCards() end, width = "half" } },
        }),

        Box("Missed blocks", "What counts as a big hit for the missed-blocks line in the Battle Box.", {
            { { type = "description",
                text = "The game doesn't mark which attacks are heavy, so you pick the size as a share of your max health: a hit counts as a missed block when you took more than that from it while not blocking. It is worked out when a fight starts and stays the same for the whole fight. Turn the line on in Tank Tools settings > Battle Box. Use /ftank missdebug to see the big hits in chat." },
              Slider("missPercent", "Big hit: more than (% of max health)",
                "A hit counts when the damage you took from it (after your resistances) is more than this share of your max health. With 40,000 health, 30% means 12,000. Set when each fight starts, so buffs mid-fight don't change it. A change during a fight applies from the next one.",
                5, 100, 1, TT.RefreshMissed, 30) },
        }),

        Box("Tank page and fights", "Fight numbers on the tank page, and the fights it keeps for you.", {
            { heading = "Fight tracking", tip = "Turn fight numbers on, and when fights are tracked.",
              Switch("fightOn", "Track fights for the page",
                "Adds fight numbers to the tank page: how much of the fight your buffs and the debuffs on your target were up, and everything about your last fight: every number the Battle Box can show (also with the Battle Box off or lines turned off), missed blocks, and for each mob you taunted how much of the time your taunt was up, how often it dropped, how often it went immune. Starts turned off.",
                function() TT.RefreshTaunts(); TT.RefreshPageTracking(); TT.RefreshMissed(); TT.RefreshMini(); TT.RefreshDetails() end),
              Switch("fightTankOnly", "Only track fights when my role is Tank",
                "Fights are tracked for the page and the Battle Box only while the role you picked in the group finder is Tank. Fights you play as damage or healer are left out, so your last tank fight stays. Starts turned off.",
                nil, false),
              Switch("fightOffPvP", "No fight tracking in PvP",
                "Turns all fight tracking (the tank page, the Battle Box, saved fights) off in Cyrodil, Imperial City and battlegrounds. Starts turned off.", nil, false),
              { type = "dropdown", name = "Show players as",
                tooltip = "How the tank page names the people in your group under Who healed you and in the Who column of Major and Minor on your group. Character: the name of the character they play. Account: their @account name. For fights saved before Tank Tools 1.0.21, names are looked up in your group, guilds and friends list. Pets, companions and anyone not found keep their own name. Starts on Account.",
                choices = { "Character", "Account" },
                choicesValues = { "character", "account" },
                getFunc = function() return TT.SV().namesAs end,
                setFunc = function(value) TT.SV().namesAs = value end, default = "account" } },
            { heading = "Saved fights", tip = "Fights kept for you to look at later on the tank page.",
              { type = "description",
                text = "Saving a fight is by hand: the Save button under Your last fight on the tank page. These keep some fights for you on their own:" },
              Switch("holdBoss", "Hold my last boss fight",
                "Your last boss fight (one with a boss health bar) is held for you to look at later; the next boss fight takes its place. Find it on the tank page in the Fight drop-down. Starts turned off.", nil, false),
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
                func = function() TT.DeleteAllFights() end, width = "half" } },
        }, "fightOn"),
    }
    for _, o in ipairs(TT.Theme.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
    options = TT.Theme.Boxes(options)   -- 1.0.18: sorts the boxes A to Z
    TT.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysTankTools_Settings", options)
    TT.Theme.StylePanel(panel)   -- 1.0.18: glyph and Prose Antique title
end

function TT.OpenSettings()
    TT.HideStart()
    TT.HidePage()
    LibAddonMenu2:OpenToPanel(panel)
end
