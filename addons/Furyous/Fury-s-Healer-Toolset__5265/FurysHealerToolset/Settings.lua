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
    walkOptions.heavySoundKey = { type = "dropdown", name = GetString(SI_LIBFURY_W_SOUND),
             tooltip = GetString(SI_LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE),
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
    walkOptions.heavySoundTest = { type = "button", name = GetString(SI_LIBFURY_W_TEST),
             tooltip = GetString(SI_LIBFURY_W_PLAYS_THE_CHOSEN_SOUND_ONCE_SO),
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
             tooltip = string.format(GetString(SI_FURYSHEALERTOOLSET_BOX_TIP), name, tip) }
end

local function Off(field) return function() return not HT.SV()[field] end end

-- The same "When it shows" group on every box: Only in combat, Only when my group role is
-- Healer, Stay up after a fight (only means something with Only in combat on).
local function When(key)
    local off = Off(key .. "On")
    return { heading = GetString(SI_FURYSHEALERTOOLSET_WHEN_IT_SHOWS),
        Switch(key .. "CombatOnly", GetString(SI_LIBFURY_W_ONLY_IN_COMBAT), GetString(SI_FURYSHEALERTOOLSET_COMBAT_ONLY_TIP), off),
        Switch(key .. "HealerOnly", GetString(SI_FURYSHEALERTOOLSET_ONLY_HEALER_ROLE), GetString(SI_FURYSHEALERTOOLSET_ONLY_HEALER_ROLE_TIP), off),
        Switch(key .. "Stay", GetString(SI_FURYSHEALERTOOLSET_STAY), GetString(SI_FURYSHEALERTOOLSET_STAY_TIP),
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
        list[#list + 1] = Switch(f[1], GetString(_G["SI_FURYSHEALERTOOLSET_XS_" .. f[2]]), GetString(_G["SI_FURYSHEALERTOOLSET_XS_" .. f[2] .. "_TIP"]),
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
            tooltip = string.format(GetString(SI_FURYSHEALERTOOLSET_GRID_COL_TIP), HT.EffectName(buff.name)),
            getFunc = function() return HT.GridColOn(buff) end,
            setFunc = function(value)
                HT.SV().gridCols[buff.name] = value
                HT.RefreshAll()
            end,
            default = buff.on == true, disabled = Off("gridOn") }
    end
    HT.gridColOptions = gridCols

    local steps = { type = "description", text = GetString(SI_FURYSHEALERTOOLSET_STEPS_INTRO) }
    local options = {
        { type = "description", text = GetString(SI_FURYSHEALERTOOLSET_SETTINGS_INTRO) },
        { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSHEALERTOOLSET_START_HERE_TIP), func = function() HT.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES), width = "half",
          tooltip = GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES_TIP), func = function() HT.Theme.StartMoving(HT.OpenSettings) end },
        { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY), width = "half",
          tooltip = GetString(SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP), func = function() HT.ShowSummary() end },
        { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_HEALER_TEST), width = "half",
          tooltip = GetString(SI_FURYSHEALERTOOLSET_HEALER_TEST_TIP), func = function() HT.Test.ShowTest() end },

        Box(GetString(SI_FURYSHEALERTOOLSET_WHERE_ARE_YOU), GetString(SI_FURYSHEALERTOOLSET_WHERE_ARE_YOU_TIP), {
            { steps,
              { type = "button", name = HT.STEPS[1].name, tooltip = HT.STEPS[1].text, width = "full", func = function() HT.PickStep(1) end },
              { type = "button", name = HT.STEPS[2].name, tooltip = HT.STEPS[2].text, width = "full", func = function() HT.PickStep(2) end },
              { type = "button", name = HT.STEPS[3].name, tooltip = HT.STEPS[3].text, width = "full", func = function() HT.PickStep(3) end } },
        }, nil, true),

        Box(GetString(SI_FURYSHEALERTOOLSET_ALERTS), GetString(SI_FURYSHEALERTOOLSET_ALERTS_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("alertsOn", GetString(SI_FURYSHEALERTOOLSET_SHOW_ALERTS), GetString(SI_FURYSHEALERTOOLSET_SHOW_ALERTS_TIP)),
              Switch("alertLow", GetString(SI_FURYSHEALERTOOLSET_ALERT_LOW), GetString(SI_FURYSHEALERTOOLSET_ALERT_LOW_TIP), alertsOff),
              Slider("lowSelf", GetString(SI_FURYSHEALERTOOLSET_LOW_SELF), GetString(SI_FURYSHEALERTOOLSET_LOW_SELF_TIP), 10, 90, 5, alertsOff),
              Slider("lowTank", GetString(SI_FURYSHEALERTOOLSET_LOW_TANK), GetString(SI_FURYSHEALERTOOLSET_LOW_TANK_TIP), 10, 90, 5, alertsOff),
              Slider("lowOther", GetString(SI_FURYSHEALERTOOLSET_LOW_OTHER), GetString(SI_FURYSHEALERTOOLSET_LOW_OTHER_TIP), 10, 90, 5, alertsOff),
              Switch("alertCleanse", GetString(SI_FURYSHEALERTOOLSET_ALERT_CLEANSE), GetString(SI_FURYSHEALERTOOLSET_ALERT_CLEANSE_TIP), alertsOff),
              Switch("cleanseNeedSkill", GetString(SI_FURYSHEALERTOOLSET_CLEANSE_NEED_SKILL), GetString(SI_FURYSHEALERTOOLSET_CLEANSE_NEED_SKILL_TIP), alertsOff),
              Switch("alertDead", GetString(SI_FURYSHEALERTOOLSET_ALERT_DEAD), GetString(SI_FURYSHEALERTOOLSET_ALERT_DEAD_TIP), alertsOff),
              Switch("alertDry", GetString(SI_FURYSHEALERTOOLSET_ALERT_DRY), GetString(SI_FURYSHEALERTOOLSET_ALERT_DRY_TIP), alertsOff),
              Slider("dryPct", GetString(SI_FURYSHEALERTOOLSET_DRY_PCT), GetString(SI_FURYSHEALERTOOLSET_DRY_PCT_TIP), 5, 50, 5, alertsOff),
              Switch("alertDrop", GetString(SI_FURYSHEALERTOOLSET_ALERT_DROP), GetString(SI_FURYSHEALERTOOLSET_ALERT_DROP_TIP), alertsOff),
              Switch("alertRange", GetString(SI_FURYSHEALERTOOLSET_ALERT_RANGE), GetString(SI_FURYSHEALERTOOLSET_ALERT_RANGE_TIP), alertsOff) },
            { heading = GetString(SI_FURYSHEALERTOOLSET_HEAVY_HITS),
              { type = "description", text = GetString(SI_FURYSHEALERTOOLSET_HEAVY_INTRO) },
              Switch("heavySelf", GetString(SI_FURYSHEALERTOOLSET_HEAVY_SELF), GetString(SI_FURYSHEALERTOOLSET_HEAVY_SELF_TIP), alertsOff),
              Switch("heavyGroup", GetString(SI_FURYSHEALERTOOLSET_HEAVY_GROUP), GetString(SI_FURYSHEALERTOOLSET_HEAVY_GROUP_TIP), alertsOff),
              Slider("heavyMinMs", GetString(SI_FURYSHEALERTOOLSET_HEAVY_MIN), GetString(SI_FURYSHEALERTOOLSET_HEAVY_MIN_TIP), 500, 3000, 100, HeavyOff),
              Switch("heavySound", GetString(SI_FURYSHEALERTOOLSET_HEAVY_SOUND), GetString(SI_FURYSHEALERTOOLSET_HEAVY_SOUND_TIP), HeavyOff),
              SoundPick(function() return HeavyOff() or not HT.SV().heavySound end),
              SoundTest() },
            When("alerts"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("alertsScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, alertsOff) },
        }, "alertsOn"),

        Box(GetString(SI_LIBFURY_W_CHARACTERS), GetString(SI_LIBFURY_CHAR_BOX_TIP), { HT.chars.Controls() }),

        Box(GetString(SI_FURYSHEALERTOOLSET_KEEP_TITLE), GetString(SI_FURYSHEALERTOOLSET_KEEP_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("keepOn", GetString(SI_FURYSHEALERTOOLSET_SHOW_KEEP), GetString(SI_FURYSHEALERTOOLSET_SHOW_KEEP_TIP)),
              Switch("keepHots", GetString(SI_FURYSHEALERTOOLSET_KEEP_HOTS), GetString(SI_FURYSHEALERTOOLSET_KEEP_HOTS_TIP), keepOff),
              Switch("keepBuffs", GetString(SI_FURYSHEALERTOOLSET_KEEP_BUFFS), GetString(SI_FURYSHEALERTOOLSET_KEEP_BUFFS_TIP), keepOff),
              Switch("keepDebuffs", GetString(SI_FURYSHEALERTOOLSET_KEEP_DEBUFFS), GetString(SI_FURYSHEALERTOOLSET_KEEP_DEBUFFS_TIP), keepOff),
              Switch("keepSynergies", GetString(SI_FURYSHEALERTOOLSET_KEEP_SYNERGIES), GetString(SI_FURYSHEALERTOOLSET_KEEP_SYNERGIES_TIP), keepOff),
              Switch("keepSets", GetString(SI_FURYSHEALERTOOLSET_KEEP_SETS), GetString(SI_FURYSHEALERTOOLSET_KEEP_SETS_TIP), keepOff),
              Switch("keepLapse", GetString(SI_FURYSHEALERTOOLSET_KEEP_LAPSE), GetString(SI_FURYSHEALERTOOLSET_KEEP_LAPSE_TIP), keepOff),
              Switch("keepCasting", GetString(SI_FURYSHEALERTOOLSET_KEEP_CASTING_SWITCH), GetString(SI_FURYSHEALERTOOLSET_KEEP_CASTING_TIP), keepOff),
              Switch("keepPotion", GetString(SI_FURYSHEALERTOOLSET_KEEP_POTION), GetString(SI_FURYSHEALERTOOLSET_KEEP_POTION_TIP), keepOff),
              Switch("keepSynTaken", GetString(SI_FURYSHEALERTOOLSET_KEEP_SYN_TAKEN), GetString(SI_FURYSHEALERTOOLSET_KEEP_SYN_TAKEN_TIP), keepOff) },
            { heading = GetString(SI_FURYSHEALERTOOLSET_KEEP_OVERHEAL),
              { type = "description", text = GetString(SI_FURYSHEALERTOOLSET_OVERHEAL_INTRO) },
              Switch("ohVerve", GetString(SI_FURYSHEALERTOOLSET_VERVE), GetString(SI_FURYSHEALERTOOLSET_VERVE_TIP), keepOff),
              Switch("ohCure", HT.SetName(HT.SET_SPELL_POWER_CURE), GetString(SI_FURYSHEALERTOOLSET_CURE_TIP), keepOff),
              Switch("ohMaelstrom", HT.SetName(HT.SET_MALIGALIG), GetString(SI_FURYSHEALERTOOLSET_MAELSTROM_TIP), keepOff),
              Switch("ohOverflow", GetString(SI_FURYSHEALERTOOLSET_OVERFLOW), GetString(SI_FURYSHEALERTOOLSET_OVERFLOW_TIP), keepOff) },
            When("keep"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("keepScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, keepOff) },
        }, "keepOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_GRID_TITLE), GetString(SI_FURYSHEALERTOOLSET_GRID_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("gridOn", GetString(SI_FURYSHEALERTOOLSET_SHOW_GRID), GetString(SI_FURYSHEALERTOOLSET_SHOW_GRID_TIP)),
              Switch("gridOnlyMissing", GetString(SI_FURYSHEALERTOOLSET_GRID_ONLY_MISSING), GetString(SI_FURYSHEALERTOOLSET_GRID_ONLY_MISSING_TIP), Off("gridOn")) },
            { heading = GetString(SI_FURYSHEALERTOOLSET_GRID_COLUMNS), unpack(gridCols) },
            When("grid"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("gridScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("gridOn")) },
        }, "gridOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_SETUP_DEBUFFS), GetString(SI_FURYSHEALERTOOLSET_DEB_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("debOn", GetString(SI_FURYSHEALERTOOLSET_SHOW_DEB), GetString(SI_FURYSHEALERTOOLSET_SHOW_DEB_TIP)) },
            When("deb"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("debScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("debOn")) },
        }, "debOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_TRK_TITLE), GetString(SI_FURYSHEALERTOOLSET_TRK_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("trkOn", GetString(SI_FURYSHEALERTOOLSET_TRK_SHOW), GetString(SI_FURYSHEALERTOOLSET_TRK_SHOW_TIP)),
              { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_TRK_PICK), tooltip = GetString(SI_FURYSHEALERTOOLSET_TRK_PICK_TIP),
                func = function() HT.ShowPage("trackers") end, width = "half" } },
            When("trk"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("trkScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("trkOn")) },
        }, "trkOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_HORN), GetString(SI_FURYSHEALERTOOLSET_SHOW_HORN_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("resOn", GetString(SI_FURYSHEALERTOOLSET_SHOW_HORN), GetString(SI_FURYSHEALERTOOLSET_SHOW_HORN_TIP)) },
            When("res"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("resScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("resOn")) },
        }, "resOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_SETS_TITLE), GetString(SI_FURYSHEALERTOOLSET_SETS_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("setsOn", GetString(SI_FURYSHEALERTOOLSET_SHOW_SETS), GetString(SI_FURYSHEALERTOOLSET_SHOW_SETS_TIP)) },
            When("sets"),
            { heading = GetString(SI_LIBFURY_W_LOOK),
              Slider("setsScale", GetString(SI_FURYSHEALERTOOLSET_SIZE), GetString(SI_FURYSHEALERTOOLSET_SIZE_TIP), 50, 150, 5, Off("setsOn")) },
        }, "setsOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY), GetString(SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP), {
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHAT_IT_SHOWS),
              Switch("summaryOn", GetString(SI_FURYSHEALERTOOLSET_KEEP_FIGHTS), GetString(SI_FURYSHEALERTOOLSET_KEEP_FIGHTS_TIP)),
              Switch("summaryBossOnly", GetString(SI_FURYSHEALERTOOLSET_BOSS_ONLY), GetString(SI_FURYSHEALERTOOLSET_BOSS_ONLY_TIP), Off("summaryOn")),
              Switch("summaryHealerOnly", GetString(SI_FURYSHEALERTOOLSET_ONLY_HEALER_ROLE), GetString(SI_FURYSHEALERTOOLSET_SUMMARY_HEALER_ONLY_TIP), Off("summaryOn")),
              Slider("summaryMinSeconds", GetString(SI_FURYSHEALERTOOLSET_MIN_SECONDS), GetString(SI_FURYSHEALERTOOLSET_MIN_SECONDS_TIP), 5, 120, 5, Off("summaryOn")) },
            { heading = GetString(SI_FURYSHEALERTOOLSET_X_HEADING), unpack(FactSwitches()) },
            { heading = GetString(SI_FURYSHEALERTOOLSET_WHEN_IT_SHOWS),
              Switch("summaryOpen", GetString(SI_FURYSHEALERTOOLSET_OPEN_AFTER), GetString(SI_FURYSHEALERTOOLSET_OPEN_AFTER_TIP), Off("summaryOn")),
              Switch("encounterLog", GetString(SI_FURYSHEALERTOOLSET_LOG_SWITCH), GetString(SI_FURYSHEALERTOOLSET_LOG_SWITCH_TIP)) },
            { heading = GetString(SI_FURYSHEALERTOOLSET_PLAYERS),
              { type = "dropdown", name = GetString(SI_FURYSHEALERTOOLSET_SHOW_PLAYERS_AS), tooltip = GetString(SI_FURYSHEALERTOOLSET_SHOW_PLAYERS_AS_TIP),
                choices = { GetString(SI_FURYSHEALERTOOLSET_ACCOUNT), GetString(SI_FURYSHEALERTOOLSET_CHARACTER) },
                choicesValues = { "account", "character" },
                getFunc = function() return HT.SV().namesAs end,
                setFunc = function(value) HT.SV().namesAs = value end, default = "account" },
              { type = "button", name = GetString(SI_LIBFURY_W_DELETE_ALL_FIGHTS), tooltip = GetString(SI_FURYSHEALERTOOLSET_DELETE_FIGHTS_TIP),
                isDangerous = true, warning = GetString(SI_FURYSHEALERTOOLSET_DELETE_FIGHTS_TIP),
                func = function() HT.SV().fights = {} end, width = "half" } },
        }, "summaryOn"),

        Box(GetString(SI_FURYSHEALERTOOLSET_PLACES), GetString(SI_FURYSHEALERTOOLSET_PLACES_TIP), {
            { { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES), tooltip = GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
                func = function() HT.Theme.StartMoving(HT.OpenSettings) end, width = "half" },
              { type = "button", name = GetString(SI_FURYSHEALERTOOLSET_RESET_PLACES), tooltip = GetString(SI_FURYSHEALERTOOLSET_RESET_PLACES_TIP),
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
