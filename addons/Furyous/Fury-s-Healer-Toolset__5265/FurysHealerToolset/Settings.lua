-- Fury's Healer Toolset - settings page (Settings > Addons > Fury's Healer Toolset)
-- One box per feature; inside each, what it shows, then when it shows, then its look.

local HT = FurysHealerToolset

local panel
-- Every switch and slider by its saved field, so Start here (Walkthrough.lua) shows the same ones.
local walkOptions = {}
function HT.WalkOption(field) return walkOptions[field] end

local function Switch(field, name, tooltip, disabled)
    walkOptions[field] = { type = "checkbox", name = name, tooltip = tooltip,
             getFunc = function() return HT.SV()[field] end,
             setFunc = function(value)
                 HT.SV()[field] = value
                 HT.RefreshAll()
             end,
             default = HT.defaults[field], disabled = disabled }
    return walkOptions[field]
end

local function Slider(field, name, tooltip, low, high, step, disabled)
    walkOptions[field] = { type = "slider", name = name, tooltip = tooltip, min = low, max = high, step = step,
             getFunc = function() return HT.SV()[field] end,
             setFunc = function(value)
                 HT.SV()[field] = value
                 HT.RefreshAll()
             end,
             default = HT.defaults[field], disabled = disabled }
    return walkOptions[field]
end

-- Heavy-hit sound: which one, and a button to hear it.
local function SoundPick(disabled)
    local names, keys = HT.HeavySoundChoices()
    walkOptions.heavySoundKey = { type = "dropdown", name = GetString(LIBFURY_W_SOUND),
             tooltip = GetString(LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE),
             choices = names, choicesValues = keys,
             getFunc = function() return HT.SV().heavySoundKey end,
             setFunc = function(value)
                 HT.SV().heavySoundKey = value
                 HT.PlayHeavySound(value)
             end,
             default = HT.DEFAULT_HEAVY_SOUND, disabled = disabled }
    return walkOptions.heavySoundKey
end

local function SoundTest()
    walkOptions.heavySoundTest = { type = "button", name = GetString(LIBFURY_W_TEST),
             tooltip = GetString(LIBFURY_W_PLAYS_THE_CHOSEN_SOUND_ONCE_SO),
             func = function() HT.PlayHeavySound() end, width = "half" }
    return walkOptions.heavySoundTest
end

local function Box(name, tip, groups, state, fixed)
    local controls = {}
    for _, group in ipairs(groups) do
        if group.heading then controls[#controls + 1] = { type = "header", name = group.heading } end
        for _, control in ipairs(group) do controls[#controls + 1] = control end
    end
    return { type = "submenu", name = name, controls = controls, fixed = fixed,
             state = state and function() return HT.SV()[state] == true end or nil,
             tooltip = string.format(GetString(FURYSHEALERTOOLSET_BOX_TIP), name, tip) }
end

local function Off(field) return function() return not HT.SV()[field] end end

-- The same "When it shows" group on every box: Only in combat, Only when my group role is
-- Healer, Stay up after a fight (only means something with Only in combat on).
local function When(key)
    local off = Off(key .. "On")
    return { heading = GetString(FURYSHEALERTOOLSET_WHEN_IT_SHOWS),
        Switch(key .. "CombatOnly", GetString(LIBFURY_W_ONLY_IN_COMBAT), GetString(FURYSHEALERTOOLSET_COMBAT_ONLY_TIP), off),
        Switch(key .. "HealerOnly", GetString(FURYSHEALERTOOLSET_ONLY_HEALER_ROLE), GetString(FURYSHEALERTOOLSET_ONLY_HEALER_ROLE_TIP), off),
        Switch(key .. "Stay", GetString(FURYSHEALERTOOLSET_STAY), GetString(FURYSHEALERTOOLSET_STAY_TIP),
            function() return not HT.SV()[key .. "On"] or not HT.SV()[key .. "CombatOnly"] end) }
end

-- More facts (information only): one switch per line. Fight summary lines need the summary on;
-- the mundus line shows in Setup check.
local FACTS = {
    { "xBurst", "BURST" }, { "xFirst", "FIRST" }, { "xOffBalance", "OB" }, { "xEnchant", "ENCH" },
    { "xStacks", "STACKS" }, { "xArmor", "ARMOR" }, { "xReach", "REACH" }, { "xSpike", "SPIKE" },
    { "xUlt", "ULT" }, { "xBig", "BIG" }, { "xMundus", "MUNDUS" },
}
HT.FACTS = FACTS
local function FactSwitches()
    local list = {}
    for _, f in ipairs(FACTS) do
        list[#list + 1] = Switch(f[1], GetString(_G["FURYSHEALERTOOLSET_XS_" .. f[2]]), GetString(_G["FURYSHEALERTOOLSET_XS_" .. f[2] .. "_TIP"]),
            f[1] ~= "xMundus" and Off("summaryOn") or nil)
    end
    return list
end

function HT.InitSettings()
    local LAM = LibAddonMenu2
    panel = LAM:RegisterAddonPanel("FurysHealerToolset_Settings", {
        type = "panel",
        name = HT.title,
        displayName = "|c" .. HT.Theme.HEX.VIOLET .. HT.title .. "|r",
        author = "Furyous",
        version = HT.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    HT.settingsPanel = panel

    local alertsOff, keepOff = Off("alertsOn"), Off("keepOn")
    local function HeavyOff()
        local sv = HT.SV()
        return not sv.alertsOn or not (sv.heavySelf or sv.heavyGroup)
    end

    local gridCols = {}
    for _, buff in ipairs(HT.GRID_BUFFS) do
        gridCols[#gridCols + 1] = { type = "checkbox", name = HT.EffectName(buff.name),
            tooltip = string.format(GetString(FURYSHEALERTOOLSET_GRID_COL_TIP), HT.EffectName(buff.name)),
            getFunc = function() return HT.GridColOn(buff) end,
            setFunc = function(value)
                HT.SV().gridCols[buff.name] = value
                HT.RefreshAll()
            end,
            default = buff.on == true, disabled = Off("gridOn") }
    end
    HT.gridColOptions = gridCols

    local steps = { type = "description", text = GetString(FURYSHEALERTOOLSET_STEPS_INTRO) }
    local options = {
        { type = "description", text = GetString(FURYSHEALERTOOLSET_SETTINGS_INTRO) },
        { type = "button", name = GetString(FURYSHEALERTOOLSET_START_HERE), width = "half",
          tooltip = GetString(FURYSHEALERTOOLSET_START_HERE_TIP), func = function() HT.ShowWalkthrough() end },
        { type = "button", name = GetString(FURYSHEALERTOOLSET_MOVE_BOXES), width = "half",
          tooltip = GetString(FURYSHEALERTOOLSET_MOVE_BOXES_TIP), func = function() HT.Theme.StartMoving(HT.OpenSettings) end },
        { type = "button", name = GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), width = "half",
          tooltip = GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP), func = function() HT.ShowSummary() end },
        { type = "button", name = GetString(FURYSHEALERTOOLSET_HEALER_TEST), width = "half",
          tooltip = GetString(FURYSHEALERTOOLSET_HEALER_TEST_TIP), func = function() HT.Test.ShowTest() end },

        Box(GetString(FURYSHEALERTOOLSET_WHERE_ARE_YOU), GetString(FURYSHEALERTOOLSET_WHERE_ARE_YOU_TIP), {
            { steps,
              { type = "button", name = HT.STEPS[1].name, tooltip = HT.STEPS[1].text, width = "full", func = function() HT.PickStep(1) end },
              { type = "button", name = HT.STEPS[2].name, tooltip = HT.STEPS[2].text, width = "full", func = function() HT.PickStep(2) end },
              { type = "button", name = HT.STEPS[3].name, tooltip = HT.STEPS[3].text, width = "full", func = function() HT.PickStep(3) end } },
        }, nil, true),

        Box(GetString(FURYSHEALERTOOLSET_ALERTS), GetString(FURYSHEALERTOOLSET_ALERTS_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("alertsOn", GetString(FURYSHEALERTOOLSET_SHOW_ALERTS), GetString(FURYSHEALERTOOLSET_SHOW_ALERTS_TIP)),
              Switch("alertLow", GetString(FURYSHEALERTOOLSET_ALERT_LOW), GetString(FURYSHEALERTOOLSET_ALERT_LOW_TIP), alertsOff),
              Slider("lowSelf", GetString(FURYSHEALERTOOLSET_LOW_SELF), GetString(FURYSHEALERTOOLSET_LOW_SELF_TIP), 10, 90, 5, alertsOff),
              Slider("lowTank", GetString(FURYSHEALERTOOLSET_LOW_TANK), GetString(FURYSHEALERTOOLSET_LOW_TANK_TIP), 10, 90, 5, alertsOff),
              Slider("lowOther", GetString(FURYSHEALERTOOLSET_LOW_OTHER), GetString(FURYSHEALERTOOLSET_LOW_OTHER_TIP), 10, 90, 5, alertsOff),
              Switch("alertCleanse", GetString(FURYSHEALERTOOLSET_ALERT_CLEANSE), GetString(FURYSHEALERTOOLSET_ALERT_CLEANSE_TIP), alertsOff),
              Switch("cleanseNeedSkill", GetString(FURYSHEALERTOOLSET_CLEANSE_NEED_SKILL), GetString(FURYSHEALERTOOLSET_CLEANSE_NEED_SKILL_TIP), alertsOff),
              Switch("alertDead", GetString(FURYSHEALERTOOLSET_ALERT_DEAD), GetString(FURYSHEALERTOOLSET_ALERT_DEAD_TIP), alertsOff),
              Switch("alertDry", GetString(FURYSHEALERTOOLSET_ALERT_DRY), GetString(FURYSHEALERTOOLSET_ALERT_DRY_TIP), alertsOff),
              Slider("dryPct", GetString(FURYSHEALERTOOLSET_DRY_PCT), GetString(FURYSHEALERTOOLSET_DRY_PCT_TIP), 5, 50, 5, alertsOff),
              Switch("alertDrop", GetString(FURYSHEALERTOOLSET_ALERT_DROP), GetString(FURYSHEALERTOOLSET_ALERT_DROP_TIP), alertsOff),
              Switch("alertRange", GetString(FURYSHEALERTOOLSET_ALERT_RANGE), GetString(FURYSHEALERTOOLSET_ALERT_RANGE_TIP), alertsOff) },
            { heading = GetString(FURYSHEALERTOOLSET_HEAVY_HITS),
              { type = "description", text = GetString(FURYSHEALERTOOLSET_HEAVY_INTRO) },
              Switch("heavySelf", GetString(FURYSHEALERTOOLSET_HEAVY_SELF), GetString(FURYSHEALERTOOLSET_HEAVY_SELF_TIP), alertsOff),
              Switch("heavyGroup", GetString(FURYSHEALERTOOLSET_HEAVY_GROUP), GetString(FURYSHEALERTOOLSET_HEAVY_GROUP_TIP), alertsOff),
              Slider("heavyMinMs", GetString(FURYSHEALERTOOLSET_HEAVY_MIN), GetString(FURYSHEALERTOOLSET_HEAVY_MIN_TIP), 500, 3000, 100, HeavyOff),
              Switch("heavySound", GetString(FURYSHEALERTOOLSET_HEAVY_SOUND), GetString(FURYSHEALERTOOLSET_HEAVY_SOUND_TIP), HeavyOff),
              SoundPick(function() return HeavyOff() or not HT.SV().heavySound end),
              SoundTest() },
            When("alerts"),
            { heading = GetString(LIBFURY_W_LOOK),
              Slider("alertsScale", GetString(FURYSHEALERTOOLSET_SIZE), GetString(FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, alertsOff) },
        }, "alertsOn"),

        Box(GetString(LIBFURY_W_CHARACTERS), GetString(LIBFURY_CHAR_BOX_TIP), { HT.chars.Controls() }),

        Box(GetString(FURYSHEALERTOOLSET_KEEP_TITLE), GetString(FURYSHEALERTOOLSET_KEEP_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("keepOn", GetString(FURYSHEALERTOOLSET_SHOW_KEEP), GetString(FURYSHEALERTOOLSET_SHOW_KEEP_TIP)),
              Switch("keepHots", GetString(FURYSHEALERTOOLSET_KEEP_HOTS), GetString(FURYSHEALERTOOLSET_KEEP_HOTS_TIP), keepOff),
              Switch("keepBuffs", GetString(FURYSHEALERTOOLSET_KEEP_BUFFS), GetString(FURYSHEALERTOOLSET_KEEP_BUFFS_TIP), keepOff),
              Switch("keepDebuffs", GetString(FURYSHEALERTOOLSET_KEEP_DEBUFFS), GetString(FURYSHEALERTOOLSET_KEEP_DEBUFFS_TIP), keepOff),
              Switch("keepSynergies", GetString(FURYSHEALERTOOLSET_KEEP_SYNERGIES), GetString(FURYSHEALERTOOLSET_KEEP_SYNERGIES_TIP), keepOff),
              Switch("keepSets", GetString(FURYSHEALERTOOLSET_KEEP_SETS), GetString(FURYSHEALERTOOLSET_KEEP_SETS_TIP), keepOff),
              Switch("keepLapse", GetString(FURYSHEALERTOOLSET_KEEP_LAPSE), GetString(FURYSHEALERTOOLSET_KEEP_LAPSE_TIP), keepOff),
              Switch("keepCasting", GetString(FURYSHEALERTOOLSET_KEEP_CASTING_SWITCH), GetString(FURYSHEALERTOOLSET_KEEP_CASTING_TIP), keepOff),
              Switch("keepPotion", GetString(FURYSHEALERTOOLSET_KEEP_POTION), GetString(FURYSHEALERTOOLSET_KEEP_POTION_TIP), keepOff) },
            { heading = GetString(FURYSHEALERTOOLSET_KEEP_OVERHEAL),
              { type = "description", text = GetString(FURYSHEALERTOOLSET_OVERHEAL_INTRO) },
              Switch("ohVerve", GetString(FURYSHEALERTOOLSET_VERVE), GetString(FURYSHEALERTOOLSET_VERVE_TIP), keepOff),
              Switch("ohCure", HT.SetName(HT.SET_SPELL_POWER_CURE), GetString(FURYSHEALERTOOLSET_CURE_TIP), keepOff),
              Switch("ohMaelstrom", HT.SetName(HT.SET_MALIGALIG), GetString(FURYSHEALERTOOLSET_MAELSTROM_TIP), keepOff),
              Switch("ohOverflow", GetString(FURYSHEALERTOOLSET_OVERFLOW), GetString(FURYSHEALERTOOLSET_OVERFLOW_TIP), keepOff) },
            When("keep"),
            { heading = GetString(LIBFURY_W_LOOK),
              Slider("keepScale", GetString(FURYSHEALERTOOLSET_SIZE), GetString(FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, keepOff) },
        }, "keepOn"),

        Box(GetString(FURYSHEALERTOOLSET_GRID_TITLE), GetString(FURYSHEALERTOOLSET_GRID_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("gridOn", GetString(FURYSHEALERTOOLSET_SHOW_GRID), GetString(FURYSHEALERTOOLSET_SHOW_GRID_TIP)),
              Switch("gridOnlyMissing", GetString(FURYSHEALERTOOLSET_GRID_ONLY_MISSING), GetString(FURYSHEALERTOOLSET_GRID_ONLY_MISSING_TIP), Off("gridOn")) },
            { heading = GetString(FURYSHEALERTOOLSET_GRID_COLUMNS), unpack(gridCols) },
            When("grid"),
            { heading = GetString(LIBFURY_W_LOOK),
              Slider("gridScale", GetString(FURYSHEALERTOOLSET_SIZE), GetString(FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("gridOn")) },
        }, "gridOn"),

        Box(GetString(FURYSHEALERTOOLSET_SETUP_DEBUFFS), GetString(FURYSHEALERTOOLSET_DEB_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("debOn", GetString(FURYSHEALERTOOLSET_SHOW_DEB), GetString(FURYSHEALERTOOLSET_SHOW_DEB_TIP)) },
            When("deb"),
            { heading = GetString(LIBFURY_W_LOOK),
              Slider("debScale", GetString(FURYSHEALERTOOLSET_SIZE), GetString(FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("debOn")) },
        }, "debOn"),

        Box(GetString(FURYSHEALERTOOLSET_HORN), GetString(FURYSHEALERTOOLSET_SHOW_HORN_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("resOn", GetString(FURYSHEALERTOOLSET_SHOW_HORN), GetString(FURYSHEALERTOOLSET_SHOW_HORN_TIP)) },
            When("res"),
            { heading = GetString(LIBFURY_W_LOOK),
              Slider("resScale", GetString(FURYSHEALERTOOLSET_SIZE), GetString(FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("resOn")) },
        }, "resOn"),

        Box(GetString(FURYSHEALERTOOLSET_SETS_TITLE), GetString(FURYSHEALERTOOLSET_SETS_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("setsOn", GetString(FURYSHEALERTOOLSET_SHOW_SETS), GetString(FURYSHEALERTOOLSET_SHOW_SETS_TIP)) },
            When("sets"),
            { heading = GetString(LIBFURY_W_LOOK),
              Slider("setsScale", GetString(FURYSHEALERTOOLSET_SIZE), GetString(FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("setsOn")) },
        }, "setsOn"),

        Box(GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP), {
            { heading = GetString(FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("summaryOn", GetString(FURYSHEALERTOOLSET_KEEP_FIGHTS), GetString(FURYSHEALERTOOLSET_KEEP_FIGHTS_TIP)),
              Switch("summaryBossOnly", GetString(FURYSHEALERTOOLSET_BOSS_ONLY), GetString(FURYSHEALERTOOLSET_BOSS_ONLY_TIP), Off("summaryOn")),
              Switch("summaryHealerOnly", GetString(FURYSHEALERTOOLSET_ONLY_HEALER_ROLE), GetString(FURYSHEALERTOOLSET_SUMMARY_HEALER_ONLY_TIP), Off("summaryOn")),
              Slider("summaryMinSeconds", GetString(FURYSHEALERTOOLSET_MIN_SECONDS), GetString(FURYSHEALERTOOLSET_MIN_SECONDS_TIP), 5, 120, 5, Off("summaryOn")) },
            { heading = GetString(FURYSHEALERTOOLSET_X_HEADING), unpack(FactSwitches()) },
            { heading = GetString(FURYSHEALERTOOLSET_WHEN_IT_SHOWS),
              Switch("summaryOpen", GetString(FURYSHEALERTOOLSET_OPEN_AFTER), GetString(FURYSHEALERTOOLSET_OPEN_AFTER_TIP), Off("summaryOn")),
              Switch("encounterLog", GetString(FURYSHEALERTOOLSET_LOG_SWITCH), GetString(FURYSHEALERTOOLSET_LOG_SWITCH_TIP)) },
            { heading = GetString(FURYSHEALERTOOLSET_PLAYERS),
              { type = "dropdown", name = GetString(FURYSHEALERTOOLSET_SHOW_PLAYERS_AS), tooltip = GetString(FURYSHEALERTOOLSET_SHOW_PLAYERS_AS_TIP),
                choices = { GetString(FURYSHEALERTOOLSET_ACCOUNT), GetString(FURYSHEALERTOOLSET_CHARACTER) },
                choicesValues = { "account", "character" },
                getFunc = function() return HT.SV().namesAs end,
                setFunc = function(value) HT.SV().namesAs = value end, default = "account" },
              { type = "button", name = GetString(LIBFURY_W_DELETE_ALL_FIGHTS), tooltip = GetString(FURYSHEALERTOOLSET_DELETE_FIGHTS_TIP),
                isDangerous = true, warning = GetString(FURYSHEALERTOOLSET_DELETE_FIGHTS_TIP),
                func = function() HT.SV().fights = {} end, width = "half" } },
        }, "summaryOn"),

        Box(GetString(FURYSHEALERTOOLSET_PLACES), GetString(FURYSHEALERTOOLSET_PLACES_TIP), {
            { { type = "button", name = GetString(FURYSHEALERTOOLSET_MOVE_BOXES), tooltip = GetString(FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
                func = function() HT.Theme.StartMoving(HT.OpenSettings) end, width = "half" },
              { type = "button", name = GetString(FURYSHEALERTOOLSET_RESET_PLACES), tooltip = GetString(FURYSHEALERTOOLSET_RESET_PLACES_TIP),
                func = function() HT.ResetPlaces() end, width = "half" } },
        }),
    }
    for _, o in ipairs(HT.Theme.ChatOptions()) do options[#options + 1] = o end
    for _, o in ipairs(HT.Theme.ThemeOptions()) do options[#options + 1] = o end
    options = HT.Theme.Boxes(options)
    HT.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysHealerToolset_Settings", options)
    HT.Theme.StylePanel(panel)
end

function HT.OpenSettings()
    HT.HideGuide()
    LibAddonMenu2:OpenToPanel(panel)
end
