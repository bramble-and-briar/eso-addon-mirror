-- Fury's Tank Toolset - settings page (Settings > Addons > Fury's Tank Toolset)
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
                type = "checkbox", name = "      " .. string.format(GetString(SI_FURYSTANKTOOLS_LABEL_LINE), line.label), tooltip = tipOf(line),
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
    return { type = "submenu", name = name, controls = controls, fixed = (name == GetString(SI_LIBFURY_W_CHARACTERS)),
             state = state and function() return TT.SV()[state] == true end or nil,
             tooltip = string.format(GetString(SI_FURYSTANKTOOLS_CLICK_TO_SHOW_OR_HIDE_THE_SETTINGS), name, tip) }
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
        displayName = "|c" .. TT.Theme.HEX.VIOLET .. TT.title .. "|r",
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
            function(line) return string.format(GetString(SI_FURYSTANKTOOLS_SHOWS_THE_LINE_ON_THE_METER), line.label) end,
            function(line) return line.part == part end)
    end
    local function MiniLines(debuff)
        return LineSwitches(TT.MINI_LINES, "miniHide", TT.RefreshMini,
            function(line) return TT.SV().miniOn and (not line.debuff or TT.SV().miniDebuffs) end,
            function(line) return type(line.tip) == "string" and string.format(GetString(SI_FURYSTANKTOOLS_SHOWS_THIS_LINE_TIP), line.tip) or GetString(SI_FURYSTANKTOOLS_SHOWS_THIS_LINE_2) end,
            function(line) return (line.debuff or false) == debuff end)
    end

    local meterShows = { heading = GetString(SI_FURYSTANKTOOLS_WHAT_IT_SHOWS),
        tip = GetString(SI_FURYSTANKTOOLS_THE_PARTS_OF_THE_METER_EACH) }
    -- 1.0.29 (Albert): one switch for the whole meter; the parts keep their choices while it is off.
    Add(meterShows, { Switch("meterOn", GetString(SI_FURYSTANKTOOLS_SHOW_THE_TANK_METER),
        GetString(SI_FURYSTANKTOOLS_TURNS_THE_WHOLE_METER_ON_OR),
        function() TT.RefreshMissed(); TT.RefreshMeter() end) })
    local function MeterOff() return not TT.SV().meterOn end
    local function Off(control) control.disabled = MeterOff return control end
    Add(meterShows, { Off(Switch("meterResist", GetString(SI_FURYSTANKTOOLS_RESISTANCES),
        GetString(SI_FURYSTANKTOOLS_PHYSICAL_AND_SPELL_RESISTANCE_THE_CAP), TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterResist"))
    Add(meterShows, { Off(Switch("meterExtra", GetString(SI_FURYSTANKTOOLS_HEALTH_AND_CRIT_RESISTANCE),
        GetString(SI_FURYSTANKTOOLS_YOUR_MAXIMUM_HEALTH_AND_YOUR_CRITICAL), TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterExtra"))
    Add(meterShows, { Off(Switch("meterBlock", GetString(SI_DERIVEDSTATS14),
        GetString(SI_FURYSTANKTOOLS_BLOCK_MITIGATION_HOW_MUCH_OF_A), TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterBlock"))
    Add(meterShows, { Off(Switch("meterMitigation", GetString(SI_FURYSTANKTOOLS_MITIGATION),
        GetString(SI_FURYSTANKTOOLS_HOW_MUCH_OF_A_PHYSICAL_AND), TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterMitigation"))
    Add(meterShows, { Off(Switch("meterRegen", GetString(SI_FURYSTANKTOOLS_REGEN),
        GetString(SI_FURYSTANKTOOLS_STAMINA_AND_MAGICKA_REGEN_IN_COMBAT), TT.RefreshMeter)) })
    Add(meterShows, MeterLines("meterRegen"))
    Add(meterShows, { Off(Switch("meterWatchBar", GetString(SI_FURYSTANKTOOLS_ALSO_WATCH_THE_BAR),
        GetString(SI_FURYSTANKTOOLS_REGEN_ALSO_COUNTS_AS_STOPPED_WHEN), TT.RefreshMeter)) })

    local miniShows = { heading = GetString(SI_FURYSTANKTOOLS_WHAT_IT_SHOWS),
        tip = GetString(SI_FURYSTANKTOOLS_THE_BATTLE_BOX_ITSELF_AND_THE) }
    Add(miniShows, { Switch("miniOn", GetString(SI_FURYSTANKTOOLS_SHOW_THE_BATTLE_BOX),
        GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_OF_ITS_OWN_2), TT.RefreshMiniAll) })
    Add(miniShows, MiniLines(false))
    Add(miniShows, { Switch("miniMissed", GetString(SI_FURYSTANKTOOLS_MISSED_BLOCKS_IN_THE_BATTLE_BOX),
        GetString(SI_FURYSTANKTOOLS_ADDS_THE_MISSED_BLOCKS_LINE_TO), function() TT.RefreshMissed(); TT.RefreshMini() end) })
    Add(miniShows, { Switch("miniDebuffs", GetString(SI_FURYSTANKTOOLS_DEBUFF_UPTIME_IN_THE_BATTLE_BOX),
        GetString(SI_FURYSTANKTOOLS_ADDS_HOW_MUCH_OF_THE_FIGHT), TT.RefreshMini) })
    Add(miniShows, MiniLines(true))

    local options = {
        { type = "description",
          text = GetString(SI_FURYSTANKTOOLS_TOOLS_FOR_TANKS_FTANK_OPENS_THE) },
        { type = "button", name = GetString(SI_FURYSTANKTOOLS_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSTANKTOOLS_A_STEP_BY_STEP_GUIDE_THROUGH),
          func = function() TT.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSTANKTOOLS_OPEN_THE_TANK_PAGE), width = "half",
          tooltip = GetString(SI_FURYSTANKTOOLS_OPENS_THE_TANK_PAGE_FTANK_YOUR),
          func = TT.ShowPage },

        Box(GetString(SI_LIBFURY_W_CHARACTERS), GetString(SI_FURYSTANKTOOLS_WHETHER_THIS_CHARACTER_SHARES_ITS_SETTINGS), {
            { { type = "dropdown", name = GetString(SI_FURYSTANKTOOLS_SETTINGS_FOR),
              tooltip = GetString(SI_FURYSTANKTOOLS_ALL_CHARACTERS_THIS_CHARACTER_USES_THE),
              choices = { GetString(SI_FURYSTANKTOOLS_ALL_CHARACTERS), GetString(SI_FURYSTANKTOOLS_THIS_CHARACTER_ONLY) }, choicesValues = { "all", "char" },
              getFunc = function()
                  if TT.IsPerCharacter() then return "char" end
                  return "all"
              end,
              setFunc = function(value)
                  if value == "char" then TT.SetPerCharacter(true)
                  elseif value == "all" then TT.SetPerCharacter(false)
                  else TT.SetPerCharacter(nil) end
              end },
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_COPY_TO_ALL_CHARACTERS),
              tooltip = GetString(SI_FURYSTANKTOOLS_ONLY_WHEN_THIS_CHARACTER_HAS_ITS),
              func = TT.CopyToAllCharacters,
              disabled = function() return not TT.IsPerCharacter() end } },
        }),

        -- 1.0.41: two groups. What you watch in real time, then what the fight is measured by.
        { type = "header", name = GetString(SI_FURYSTANKTOOLS_ON_SCREEN_WHILE_YOU_PLAY), group = true },

        Box(GetString(SI_FURYSTANKTOOLS_CROSSHAIR_WARNING), GetString(SI_FURYSTANKTOOLS_AN_ICON_NEAR_THE_CROSSHAIR_WHEN), {
            { heading = GetString(SI_FURYSTANKTOOLS_WHAT_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_TURN_THE_WARNING_ON),
              Switch("crossOn", GetString(SI_FURYSTANKTOOLS_WARN_WHEN_MY_TARGET_ISN_T),
                GetString(SI_FURYSTANKTOOLS_AN_ICON_SHOWS_NEAR_THE_CROSSHAIR), TT.RefreshCrosshair) },
            { heading = GetString(SI_FURYSTANKTOOLS_WHEN_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_LIMITS_ON_WHEN_THE_WARNING_CAN),
              Switch("crossTankOnly", GetString(SI_FURYSTANKTOOLS_ONLY_WHEN_MY_GROUP_ROLE_IS),
                GetString(SI_FURYSTANKTOOLS_SHOWS_THE_WARNING_ONLY_WHILE_THE), TT.RefreshCrosshair) },
            { heading = GetString(SI_LIBFURY_W_LOOK), tip = GetString(SI_FURYSTANKTOOLS_SHAPE_SIZE_AND_COLOR_OF_THE),
              { type = "dropdown", name = GetString(SI_FURYSTANKTOOLS_SHAPE),
                tooltip = GetString(SI_FURYSTANKTOOLS_WHAT_THE_WARNING_LOOKS_LIKE),
                choices = shapeNames, choicesValues = shapeKeys,
                getFunc = GetShape, setFunc = SetShape, default = "shield" },
              Slider("crossSize", GetString(SI_LIBFURY_W_SIZE), GetString(SI_FURYSTANKTOOLS_HOW_BIG_THE_WARNING_ICON_IS), 16, 128, 2, TT.RefreshCrosshair, 40),
              { type = "colorpicker", name = GetString(SI_GUILD_HERALDRY_COLOR),
                tooltip = GetString(SI_FURYSTANKTOOLS_THE_COLOR_OF_THE_WARNING_ICON),
                getFunc = GetColor, setFunc = SetColor, default = { r = 1, g = 0.25, b = 0.3, a = 1 } } },
        }, "crossOn"),

        Box(GetString(SI_FURYSTANKTOOLS_PLACE_ON_SCREEN), GetString(SI_FURYSTANKTOOLS_MOVE_THE_CROSSHAIR_ICON_THE_METER), {
            { { type = "button", name = GetString(SI_FURYSTANKTOOLS_MOVE_MY_WINDOWS), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_CLOSES_THE_SETTINGS_AND_SHOWS_THE),
              func = function() TT.StartMoving(TT.OpenSettings) end },
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_RESET_PLACES), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_PUTS_THE_CROSSHAIR_ICON_THE_METER),
              func = TT.ResetPlaces } },
        }),

        Box(GetString(SI_FURYSTANKTOOLS_TANK_METER), GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_YOUR_RESISTANCES), {
            { { type = "description",
                text = GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_THE_NUMBERS_2) } },
            meterShows,
            { heading = GetString(SI_FURYSTANKTOOLS_WHEN_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_WHERE_AND_WHEN_THE_METER_SHOWS),
              Switch("meterInventory", GetString(SI_FURYSTANKTOOLS_SHOW_IT_IN_THE_INVENTORY_TOO_2),
                GetString(SI_FURYSTANKTOOLS_THE_METER_ALSO_SHOWS_WHILE_YOUR), TT.RefreshMeter),
              Switch("meterCombatOnly", GetString(SI_LIBFURY_W_ONLY_IN_COMBAT),
                GetString(SI_FURYSTANKTOOLS_HIDES_THE_METER_OUTSIDE_COMBAT_STARTS), TT.RefreshMeter),
              Switch("meterTankOnly", GetString(SI_FURYSTANKTOOLS_ONLY_WHEN_MY_GROUP_ROLE_IS),
                GetString(SI_FURYSTANKTOOLS_SHOWS_THE_METER_ONLY_WHILE_THE), TT.RefreshMeter) },
            { heading = GetString(SI_LIBFURY_W_LOOK), tip = GetString(SI_FURYSTANKTOOLS_BACKGROUND_AND_SIZE_OF_THE_METER),
              Switch("meterBg", GetString(SI_FURYSTANKTOOLS_DARK_BACKGROUND),
                GetString(SI_FURYSTANKTOOLS_A_DARK_BOX_BEHIND_THE_NUMBERS), TT.RefreshMeter, true),
              Slider("meterScale", GetString(SI_FURYSTANKTOOLS_SIZE_2), GetString(SI_FURYSTANKTOOLS_HOW_BIG_THE_METER_IS), 60, 200, 5, TT.RefreshMeter, 100) },
        }, "meterOn"),

        Box(GetString(SI_FURYSTANKTOOLS_TAUNT_LIST), GetString(SI_FURYSTANKTOOLS_THE_MOBS_YOU_TAUNTED_WITH_THE), {
            { heading = GetString(SI_FURYSTANKTOOLS_WHAT_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_TURN_THE_LIST_ON_AND_PICK),
              Switch("listOn", GetString(SI_FURYSTANKTOOLS_SHOW_THE_MOBS_I_TAUNTED),
                GetString(SI_FURYSTANKTOOLS_ONE_ROW_PER_MOB_YOU_TAUNTED), TT.RefreshTaunts),
              Switch("tauntStolenBlue", GetString(SI_FURYSTANKTOOLS_FLASH_BLUE_WHEN_MY_TAUNT_IS),
                GetString(SI_FURYSTANKTOOLS_WHEN_ANOTHER_TANK_OR_ANYONE_TAUNTS), TT.RefreshTaunts),
              Switch("listAreaReady", GetString(SI_FURYSTANKTOOLS_COUNT_MOBS_READY_FOR_AN_AREA_2),
                GetString(SI_FURYSTANKTOOLS_UPDATE_52_AREA_TAUNTS_UNSTOPPABLE_AND), TT.RefreshTaunts),
              Switch("listOthers", GetString(SI_FURYSTANKTOOLS_SHOW_OTHER_TANKS_TAUNTS),
                GetString(SI_FURYSTANKTOOLS_SHOW_OTHER_TANKS_TAUNTS_TIP), TT.RefreshTaunts),
              Slider("listMax", GetString(SI_FURYSTANKTOOLS_MOST_ROWS), GetString(SI_FURYSTANKTOOLS_HOW_MANY_MOBS_THE_LIST_SHOWS), 1, 12, 1, TT.RefreshTaunts, 6) },
            { heading = GetString(SI_FURYSTANKTOOLS_WHICH_MOBS), tip = GetString(SI_FURYSTANKTOOLS_WHICH_MOBS_THE_LIST_AND_THE),
              Switch("listPriority", GetString(SI_FURYSTANKTOOLS_ONLY_BOSSES_AND_BIG_ADDS),
                GetString(SI_FURYSTANKTOOLS_LEAVES_SMALL_TRASH_MOBS_OUT_OF), TT.RefreshTaunts) },
            { heading = GetString(SI_LIBFURY_W_SOUND), tip = GetString(SI_FURYSTANKTOOLS_A_SOUND_BEFORE_ONE_OF_YOUR),
              Switch("tauntSoundOn", GetString(SI_FURYSTANKTOOLS_SOUND_WHEN_A_TAUNT_HAS_5),
                GetString(SI_FURYSTANKTOOLS_PLAYS_A_SOUND_ONCE_WHEN_ONE), TT.RefreshTaunts),
              { type = "dropdown", name = GetString(SI_LIBFURY_W_SOUND),
                tooltip = GetString(SI_LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE),
                choices = soundNames, choicesValues = soundKeys,
                getFunc = GetSound, setFunc = SetSound, default = TT.DEFAULT_TAUNT_SOUND,
                disabled = function() return not (TT.SV().tauntSoundOn or TT.SV().areaSoundOn) end },
              { type = "button", name = GetString(SI_FURYSTANKTOOLS_PLAY_SOUND),
                tooltip = GetString(SI_LIBFURY_W_PLAYS_THE_CHOSEN_SOUND_ONCE_SO),
                func = function() TT.PlayTauntSound() end, width = "half" },
              Switch("areaSoundOn", GetString(SI_FURYSTANKTOOLS_AREA_SOUND),
                GetString(SI_FURYSTANKTOOLS_AREA_SOUND_TIP), TT.RefreshTaunts) },
        }, "listOn"),

        -- 2026.12.17.01: the Timers box (idea from Hyper Tanking Tools) and the combat warning
        -- (idea from TankHelper).
        Box(GetString(SI_FURYSTANKTOOLS_TIMERS), GetString(SI_FURYSTANKTOOLS_TIME_LEFT_ON_YOUR_DEBUFFS_ON), {
            { heading = GetString(SI_FURYSTANKTOOLS_WHAT_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_TURN_THE_BOX_ON_AND_PICK),
              Switch("timersOn", GetString(SI_FURYSTANKTOOLS_SHOW_THE_TIMERS_BOX),
                GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_LIVE_TIMERS), TT.RefreshTimers),
              Switch("timersBoss", "      " .. GetString(SI_LIBFURY_BOX_DEBUFFS),
                GetString(SI_FURYSTANKTOOLS_ONE_BAR_PER_DEBUFF_YOU_PUT), TT.RefreshTimers, true),
              Switch("timersSets", "      " .. GetString(SI_LIBFURY_BOX_SETS),
                GetString(SI_FURYSTANKTOOLS_ONE_ROW_PER_PROC_SET_YOU), TT.RefreshTimers, true),
              Switch("timersArea", GetString(SI_FURYSTANKTOOLS_TIMERS_AREA),
                GetString(SI_FURYSTANKTOOLS_TIMERS_AREA_TIP), TT.RefreshTimers),
              Switch("timersSynergies", GetString(SI_FURYSTANKTOOLS_TIMERS_SYNERGIES),
                GetString(SI_FURYSTANKTOOLS_TIMERS_SYNERGIES_TIP), TT.RefreshTimers) },
            { heading = GetString(SI_FURYSTANKTOOLS_WHEN_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_WHEN_THE_TIMERS_BOX_SHOWS),
              Switch("timersCombatOnly", GetString(SI_LIBFURY_W_ONLY_IN_COMBAT),
                GetString(SI_FURYSTANKTOOLS_HIDES_THE_TIMERS_BOX_OUTSIDE_COMBAT), TT.RefreshTimers, true),
              Switch("timersTankOnly", GetString(SI_FURYSTANKTOOLS_ONLY_WHEN_MY_GROUP_ROLE_IS),
                GetString(SI_FURYSTANKTOOLS_SHOWS_THE_TIMERS_BOX_ONLY_WHILE), TT.RefreshTimers) },
            { heading = GetString(SI_LIBFURY_W_LOOK), tip = GetString(SI_FURYSTANKTOOLS_PLACE_AND_SIZE_OF_THE_TIMERS),
              Slider("timersScale", GetString(SI_FURYSTANKTOOLS_SIZE_2), GetString(SI_FURYSTANKTOOLS_HOW_BIG_THE_TIMERS_BOX_IS), 60, 250, 5, TT.RefreshTimers, 100),
              { type = "button", name = GetString(SI_FURYSTANKTOOLS_MOVE_MY_WINDOWS), width = "half",
                tooltip = GetString(SI_FURYSTANKTOOLS_CLOSES_THE_SETTINGS_AND_UNLOCKS_YOUR),
                func = function() TT.StartMoving(TT.OpenSettings) end } },
        }, "timersOn"),

        Box(GetString(SI_FURYSTANKTOOLS_COMBAT_WARNING), GetString(SI_FURYSTANKTOOLS_A_BIG_BLOCK_DODGE_OR_INTERRUPT), {
            { heading = GetString(SI_FURYSTANKTOOLS_WHAT_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_TURN_THE_WARNING_ON),
              { type = "description",
                text = function()
                    return GetString(TT.GameTipsOn() and SI_FURYSTANKTOOLS_A_BIG_WORD_IN_THE_MIDDLE or SI_FURYSTANKTOOLS_A_BIG_WORD_IN_THE_MIDDLE_TIPS_OFF)
                end },
              Switch("warnOn", GetString(SI_FURYSTANKTOOLS_SHOW_THE_COMBAT_WARNING),
                GetString(SI_FURYSTANKTOOLS_SHOWS_A_BIG_WORD_WHEN_THE), TT.RefreshWarn) },
            { heading = GetString(SI_LIBFURY_W_LOOK), tip = GetString(SI_FURYSTANKTOOLS_HOW_BIG_THE_WARNING_IS_AND),
              Slider("warnSize", GetString(SI_FURYSTANKTOOLS_SIZE_2), GetString(SI_FURYSTANKTOOLS_HOW_BIG_THE_WARNING_WORD_IS), 50, 300, 10, TT.RefreshWarn, 100),
              { type = "button", name = GetString(SI_FURYSTANKTOOLS_MOVE_MY_WINDOWS), width = "half",
                tooltip = GetString(SI_FURYSTANKTOOLS_CLOSES_THE_SETTINGS_AND_UNLOCKS_YOUR_2),
                func = function() TT.StartMoving(TT.OpenSettings) end } },
            { heading = GetString(SI_LIBFURY_W_SOUND), tip = GetString(SI_FURYSTANKTOOLS_THE_SOUND_THAT_PLAYS_WITH_THE),
              { type = "dropdown", name = GetString(SI_LIBFURY_W_SOUND),
                tooltip = GetString(SI_FURYSTANKTOOLS_WHICH_SOUND_PLAYS_WITH_THE_WARNING),
                choices = warnNames, choicesValues = warnKeys,
                getFunc = function() return TT.SV().warnSound end,
                setFunc = function(value) TT.SV().warnSound = value; TT.PlayWarnSound() end,
                default = TT.WARN_GAME_SOUND },
              Slider("warnTimes", GetString(SI_FURYSTANKTOOLS_TIMES_IT_PLAYS_LOUDER),
                GetString(SI_FURYSTANKTOOLS_ADDONS_CAN_T_SET_THE_VOLUME),
                1, 3, 1, function() TT.PlayWarnSound() end, 1),
              { type = "button", name = GetString(SI_LIBFURY_W_TEST), width = "half",
                tooltip = GetString(SI_FURYSTANKTOOLS_CLOSES_THE_SETTINGS_AND_SHOWS_THE_2),
                func = function() TT.TestWarn() end } },
        }, "warnOn"),

        { type = "header", name = GetString(SI_FURYSTANKTOOLS_NUMBERS_ABOUT_THE_FIGHT), group = true },

        Box(GetString(SI_FURYSTANKTOOLS_AFTER_A_FIGHT), GetString(SI_FURYSTANKTOOLS_KEEP_THE_METER_AND_THE_BATTLE), {
            { { type = "description",
                text = GetString(SI_FURYSTANKTOOLS_FOR_THE_METER_AND_THE_BATTLE) },
              { type = "dropdown", name = GetString(SI_FURYSTANKTOOLS_AFTER_A_FIGHT_KEEP_THE_BOXES),
                tooltip = GetString(SI_FURYSTANKTOOLS_HIDE_RIGHT_AWAY_THEY_GO_AWAY),
                choices = { GetString(SI_FURYSTANKTOOLS_HIDE_RIGHT_AWAY), GetString(SI_FURYSTANKTOOLS_FOR_A_FEW_MINUTES), GetString(SI_FURYSTANKTOOLS_UNTIL_I_CLOSE_THEM) },
                choicesValues = { "hide", "minutes", "click" },
                getFunc = function() return TT.SV().afterFight end,
                setFunc = function(value) TT.SV().afterFight = value end, default = "hide",
                disabled = function() return not (TT.SV().meterCombatOnly or TT.SV().miniCombatOnly) end },
              (function()
                  local slider = Slider("afterMinutes", GetString(SI_FURYSTANKTOOLS_MINUTES_TO_KEEP_THEM_UP),
                  GetString(SI_FURYSTANKTOOLS_HOW_MANY_MINUTES_THE_BOXES_STAY),
                  1, 10, 1, function() end, 3)
                  slider.disabled = function() return TT.SV().afterFight ~= "minutes" end
                  return slider
              end)() },
        }),

        Box(GetString(SI_FURYSTANKTOOLS_BATTLE_BOX), GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_LIVE_NUMBERS), {
            miniShows,
            { heading = GetString(SI_FURYSTANKTOOLS_WHEN_IT_SHOWS), tip = GetString(SI_FURYSTANKTOOLS_WHEN_THE_BATTLE_BOX_SHOWS_KEEPING),
              -- 1.0.41: these three start ticked on a new install (FurysTankTools.lua).
              Switch("miniCombatOnly", GetString(SI_LIBFURY_W_ONLY_IN_COMBAT),
                GetString(SI_FURYSTANKTOOLS_HIDES_THE_BATTLE_BOX_OUTSIDE_COMBAT), TT.RefreshMini, true),
              { type = "checkbox", name = GetString(SI_FURYSTANKTOOLS_ONLY_IN_BOSS_FIGHTS),
                tooltip = GetString(SI_FURYSTANKTOOLS_WITH_ONLY_IN_COMBAT_ON_THE),
                getFunc = function() return TT.SV().miniBossOnly end,
                setFunc = function(value) TT.SV().miniBossOnly = value; TT.RefreshMini() end,
                default = true,
                disabled = function() return not TT.SV().miniCombatOnly end },
              Switch("miniTankOnly", GetString(SI_FURYSTANKTOOLS_ONLY_WHEN_MY_GROUP_ROLE_IS),
                GetString(SI_FURYSTANKTOOLS_SHOWS_THE_BATTLE_BOX_ONLY_WHILE), TT.RefreshMini, true) },
            { heading = GetString(SI_LIBFURY_W_LOOK), tip = GetString(SI_FURYSTANKTOOLS_SIZE_OF_THE_BATTLE_BOX),
              Slider("miniScale", GetString(SI_FURYSTANKTOOLS_SIZE_2), GetString(SI_FURYSTANKTOOLS_HOW_BIG_THE_BATTLE_BOX_IS), 60, 200, 5, TT.RefreshMini, 100) },
        }, "miniOn"),

        Box(GetString(SI_FURYSTANKTOOLS_QUALIFICATION_TEST), GetString(SI_FURYSTANKTOOLS_A_10_MINUTE_SOLO_TANK_TEST), {
            { { type = "description",
                text = GetString(SI_FURYSTANKTOOLS_HOLD_THE_BOSS_IN_VETERAN_ASYLUM_2) },
              { type = "button", name = GetString(SI_FURYSTANKTOOLS_OPEN_THE_TEST),
                tooltip = GetString(SI_FURYSTANKTOOLS_OPENS_THE_QUALIFICATION_TEST_WINDOW_WHAT),
                func = function() TT.Qualify.ShowTest() end, width = "half" },
              { type = "button", name = GetString(SI_FURYSTANKTOOLS_MY_CARDS),
                tooltip = GetString(SI_FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS_2),
                func = function() TT.Qualify.ShowCards() end, width = "half" } },
        }),

        Box(GetString(SI_FURYSTANKTOOLS_MISSED_BLOCKS), GetString(SI_FURYSTANKTOOLS_WHAT_COUNTS_AS_A_BIG_HIT), {
            { { type = "description",
                text = GetString(SI_FURYSTANKTOOLS_THE_GAME_DOESN_T_MARK_WHICH_2) },
              Slider("missPercent", GetString(SI_FURYSTANKTOOLS_BIG_HIT_MORE_THAN_OF_MAX),
                GetString(SI_FURYSTANKTOOLS_A_HIT_COUNTS_WHEN_THE_DAMAGE),
                5, 100, 1, TT.RefreshMissed, 30) },
        }),

        Box(GetString(SI_FURYSTANKTOOLS_TANK_PAGE_AND_FIGHTS), GetString(SI_FURYSTANKTOOLS_FIGHT_NUMBERS_ON_THE_TANK_PAGE), {
            { heading = GetString(SI_FURYSTANKTOOLS_FIGHT_TRACKING), tip = GetString(SI_FURYSTANKTOOLS_TURN_FIGHT_NUMBERS_ON_AND_WHEN),
              Switch("fightOn", GetString(SI_FURYSTANKTOOLS_TRACK_FIGHTS_FOR_THE_PAGE),
                GetString(SI_FURYSTANKTOOLS_ADDS_FIGHT_NUMBERS_TO_THE_TANK),
                function() TT.RefreshTaunts(); TT.RefreshPageTracking(); TT.RefreshMissed(); TT.RefreshMini(); TT.RefreshDetails() end),
              Switch("fightTankOnly", GetString(SI_FURYSTANKTOOLS_ONLY_TRACK_FIGHTS_WHEN_MY_ROLE_2),
                GetString(SI_FURYSTANKTOOLS_FIGHTS_ARE_TRACKED_FOR_THE_PAGE),
                nil, false),
              Switch("fightOffPvP", GetString(SI_FURYSTANKTOOLS_NO_FIGHT_TRACKING_IN_PVP),
                GetString(SI_FURYSTANKTOOLS_TURNS_ALL_FIGHT_TRACKING_THE_TANK), nil, false),
              { type = "dropdown", name = GetString(SI_FURYSTANKTOOLS_SHOW_PLAYERS_AS),
                tooltip = GetString(SI_FURYSTANKTOOLS_HOW_THE_TANK_PAGE_NAMES_THE),
                choices = { GetString(SI_FURYSTANKTOOLS_CHARACTER), GetString(SI_LIBFURY_W_ACCOUNT) },
                choicesValues = { "character", "account" },
                getFunc = function() return TT.SV().namesAs end,
                setFunc = function(value) TT.SV().namesAs = value end, default = "account" } },
            { heading = GetString(SI_FURYSTANKTOOLS_SAVED_FIGHTS), tip = GetString(SI_FURYSTANKTOOLS_FIGHTS_KEPT_FOR_YOU_TO_LOOK),
              { type = "description",
                text = GetString(SI_FURYSTANKTOOLS_SAVING_A_FIGHT_IS_BY_HAND) },
              Switch("holdBoss", GetString(SI_FURYSTANKTOOLS_HOLD_MY_LAST_BOSS_FIGHT),
                GetString(SI_FURYSTANKTOOLS_YOUR_LAST_BOSS_FIGHT_ONE_WITH), nil, false),
              Switch("autoOn", GetString(SI_FURYSTANKTOOLS_KEEP_MY_LAST_FIGHTS),
                GetString(SI_FURYSTANKTOOLS_ALSO_KEEPS_YOUR_LAST_FEW_FIGHTS), nil, false),
              { type = "dropdown", name = GetString(SI_FURYSTANKTOOLS_WHICH_FIGHTS),
                tooltip = GetString(SI_FURYSTANKTOOLS_BOSS_FIGHTS_ONLY_OR_ALL_FIGHTS),
                choices = { GetString(SI_FURYSTANKTOOLS_BOSS_FIGHTS_ONLY), GetString(SI_FURYSTANKTOOLS_ALL_FIGHTS) }, choicesValues = { "boss", "all" },   -- words, not true/false: a false value is read as "no value"
                getFunc = function() return TT.SV().autoBossOnly == true and "boss" or "all" end,
                setFunc = function(value) TT.SV().autoBossOnly = (value == "boss") end, default = "boss",
                disabled = function() return not TT.SV().autoOn end },
              Slider("autoMax", GetString(SI_FURYSTANKTOOLS_HOW_MANY_FIGHTS), GetString(SI_FURYSTANKTOOLS_HOW_MANY_OF_YOUR_LAST_FIGHTS), 1, 30, 1, function() end, 10),
              Slider("autoMinSeconds", GetString(SI_FURYSTANKTOOLS_SHORTEST_FIGHT_TO_KEEP_SECONDS),
                GetString(SI_FURYSTANKTOOLS_WITH_ALL_FIGHTS_FIGHTS_SHORTER_THAN), 5, 120, 5, function() end, 15),
              { type = "button", name = GetString(SI_LIBFURY_W_DELETE_ALL_FIGHTS),
                tooltip = GetString(SI_FURYSTANKTOOLS_DELETES_EVERY_SAVED_HELD_AND_KEPT),
                isDangerous = true, warning = GetString(SI_FURYSTANKTOOLS_DELETES_EVERY_SAVED_HELD_AND_KEPT_2),
                func = function() TT.DeleteAllFights() end, width = "half" } },
        }, "fightOn"),
    }
    for _, o in ipairs(TT.Theme.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
    for _, o in ipairs(TT.Theme.ThemeOptions()) do options[#options + 1] = o end   -- 2026.12.19: Theme (Fury's theme / ESO theme)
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
