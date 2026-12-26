-- Fury's Quality of Life - settings page, the group "Combat": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local G = GetString
local Box, On, Sub, Note, Cmd, Switch = P.Box, P.On, P.Sub, P.Note, P.Cmd, P.Switch
local Tick, TickOn, Saved, Under, Button = P.Tick, P.TickOn, P.Saved, P.Under, P.Button

-- The combat log: normal, veteran or both
local function ModeDrop(field, name)
    return Saved(field, { type = "dropdown", name = name, tooltip = G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_THE_SWITCH_ABOVE),
        choices = { G(SI_FURYSQUALITYOFLIFE_NORMAL_AND_VETERAN), G(SI_FURYSQUALITYOFLIFE_VETERAN_ONLY),
            G(SI_FURYSQUALITYOFLIFE_NORMAL_ONLY) },
        choicesValues = { "both", "vet", "normal" }, default = "both" })
end

local function StackSoundDrop()
    local names, keys = P.SoundList(QOL.STACK_SOUNDS)
    return Saved("stackSound", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_STACK_SOUND),
        tooltip = G(SI_FURYSQUALITYOFLIFE_THE_SOUND_FOR_SOUND_WHEN_FULL), choices = names, choicesValues = keys,
        default = "ABILITY_ULTIMATE_READY" })
end

local function LogIntro()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_THE_GAMES_OWN_COMBAT_LOG_ENCOUNTERLOG_WRITES)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LOG_TURN_THE_COMBAT_LOG),
    }
end

local function WhereItLogs()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_WHEN_IT_LOGS)),
        Switch("logDungeons", G(SI_FURYSQUALITYOFLIFE_LOG_IN_GROUP_DUNGEONS),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN), QOL.RefreshCombatLog),
        ModeDrop("logDungeonsMode", G(SI_FURYSQUALITYOFLIFE_DUNGEONS_NORMAL_OR_VETERAN)),
        Switch("logTrials", G(SI_FURYSQUALITYOFLIFE_LOG_IN_TRIALS),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_2), QOL.RefreshCombatLog),
        ModeDrop("logTrialsMode", G(SI_FURYSQUALITYOFLIFE_TRIALS_NORMAL_OR_VETERAN)),
        Switch("logArenas", G(SI_FURYSQUALITYOFLIFE_LOG_IN_ARENAS),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_3), QOL.RefreshCombatLog),
        ModeDrop("logArenasMode", G(SI_FURYSQUALITYOFLIFE_ARENAS_NORMAL_OR_VETERAN)),
        Switch("logEndless", G(SI_FURYSQUALITYOFLIFE_LOG_IN_THE_ENDLESS_ARCHIVE),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_4), QOL.RefreshCombatLog),
        Switch("logHouses", G(SI_FURYSQUALITYOFLIFE_LOG_IN_HOUSES),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_5), QOL.RefreshCombatLog),
        Switch("logBGs", G(SI_FURYSQUALITYOFLIFE_LOG_IN_BATTLEGROUNDS),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_6), QOL.RefreshCombatLog),
        Switch("logCyrodiil", G(SI_FURYSQUALITYOFLIFE_LOG_IN_CYRODIIL),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_7), QOL.RefreshCombatLog),
        Switch("logIC", G(SI_FURYSQUALITYOFLIFE_LOG_IN_IMPERIAL_CITY),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_8), QOL.RefreshCombatLog),
        { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_AUTOMATICALLY_THE_LOG_TURNS_ON_BY),
            choices = { G(SI_FURYSQUALITYOFLIFE_AUTOMATICALLY), G(SI_FURYSQUALITYOFLIFE_ASK_EACH_TIME) },
            choicesValues = { "auto", "ask" }, getFunc = function() return QOL.SV().logAsk and "ask" or "auto" end,
            setFunc = function(value) QOL.SV().logAsk = value == "ask" end, default = "auto" },
    }
end

local function LogByHand()
    return {
        Sub(G(SI_LIBFURY_W_LOOK)),
        Switch("logMarker", G(SI_FURYSQUALITYOFLIFE_LOG_MARKER_ON_SCREEN),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_A_SMALL_LOG_MARKER_ON), QOL.RefreshCombatLog),
        Sub(G(SI_FURYSQUALITYOFLIFE_BY_HAND)),
        { type = "checkbox", name = G(SI_FURYSQUALITYOFLIFE_APPEAR_ANONYMOUS_IN_COMBAT_LOGS),
            tooltip = G(SI_FURYSQUALITYOFLIFE_THE_GAME_S_OWN_SETTING_SETTINGS), getFunc = QOL.GetLogAnonymous,
            setFunc = QOL.SetLogAnonymous },
        Button(G(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_ON_OFF), G(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_OR),
            QOL.ToggleCombatLog),
    }
end

function B.CombatLog()
    return Box(G(SI_FURYSQUALITYOFLIFE_COMBAT_LOG),
        On("logDungeons", "logTrials", "logArenas", "logEndless", "logHouses", "logBGs", "logCyrodiil", "logIC", "logMarker"),
        LogIntro(), WhereItLogs(), LogByHand())
end

function B.QuickslotPicker()
    return Box(G(SI_FURYSQUALITYOFLIFE_QUICKSLOT_PICKER), On("quickPicker"), {
        Note(G(SI_FURYSQUALITYOFLIFE_SMALL_BOXES_ON_THE_GAME_SCREEN_2)),
        Switch("quickPicker", G(SI_FURYSQUALITYOFLIFE_SHOW_THE_QUICKSLOT_PICKER),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_QUICKSLOT_PICKER_ON_THE), QOL.RefreshQuickPicker),
        Under("quickPicker", Saved("quickDirection", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_DIRECTION),
            tooltip = G(SI_FURYSQUALITYOFLIFE_TWO_COLUMNS_THAT_RUN_UP_AND),
            choices = { G(SI_FURYSQUALITYOFLIFE_SIDE_BY_SIDE), G(SI_FURYSQUALITYOFLIFE_UP_AND_DOWN) },
            choicesValues = { "across", "down" }, default = "down" }, QOL.RefreshQuickPicker)),
        Under("quickPicker", Saved("quickSize", { type = "slider", name = G(SI_LIBFURY_W_SIZE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_BIG_EACH_BOX_IS_IN), min = 28, max = 64, step = 2,
            default = 40 }, QOL.RefreshQuickPicker)),
        Under("quickPicker", TickOn("quickHideEmpty", G(SI_FURYSQUALITYOFLIFE_HIDE_EMPTY_WHEEL_SLOTS),
            G(SI_FURYSQUALITYOFLIFE_ON_ONLY_THE_SLOTS_THAT_HOLD), QOL.RefreshQuickPicker)),
        Under("quickPicker", Tick("quickInstances", G(SI_FURYSQUALITYOFLIFE_ONLY_IN_GROUP_DUNGEONS_TRIALS_AND),
            G(SI_FURYSQUALITYOFLIFE_ON_THE_BOXES_ONLY_SHOW_IN), QOL.RefreshQuickPicker)),
    })
end

function B.ResourceBars()
    return Box(G(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS), On("resBars"), {
        Note(G(SI_FURYSQUALITYOFLIFE_YOUR_OWN_FRAME_CLASS_ICON_NAME_2)),
        Switch("resBars", G(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_RESOURCE_BARS_ON_THE), QOL.RefreshResourceBars),
        Switch("resHideGame", G(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_RESOURCE_BARS_2),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_RESOURCE_BARS_IS), QOL.RefreshResourceBars),
    })
end

function B.RunSummary()
    return Box(G(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), On("runSummary"), {
        Note(G(SI_FURYSQUALITYOFLIFE_RUN_DESC)),
        Cmd(SI_FURYSQUALITYOFLIFE_RUN_HELP),
        Switch("runSummary", G(SI_FURYSQUALITYOFLIFE_RUN_SWITCH), G(SI_FURYSQUALITYOFLIFE_RUN_SWITCH_TIP),
            QOL.RefreshRunSummary),
        Under("runSummary", Saved("runShow", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_RUN_SHOW),
            tooltip = G(SI_FURYSQUALITYOFLIFE_RUN_SHOW_TIP), choices = { G(SI_FURYSQUALITYOFLIFE_RUN_SHOW_END),
            G(SI_FURYSQUALITYOFLIFE_RUN_SHOW_OPEN) }, choicesValues = { "end", "open" }, default = "end" })),
        Under("runSummary", Saved("runKeep", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_RUN_KEEP),
            tooltip = G(SI_FURYSQUALITYOFLIFE_RUN_KEEP_TIP), min = 1, max = 20, step = 1,
            default = 10 }, QOL.TrimRuns)),
        Under("runSummary", Button(G(SI_FURYSQUALITYOFLIFE_RUN_OPEN_NOW), G(SI_FURYSQUALITYOFLIFE_RUN_OPEN_TIP),
            QOL.ToggleRunSummary)),
    })
end

function B.SkillBars()
    return Box(G(SI_FURYSQUALITYOFLIFE_SKILL_BARS), On("barWidget"), {
        Note(G(SI_FURYSQUALITYOFLIFE_OUR_OWN_ACTION_BAR_IN_TWO_ROWS)),
        Switch("barWidget", G(SI_FURYSQUALITYOFLIFE_SKILL_BARS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_TWO_ROW_ACTION_BAR), QOL.RefreshActionBars),
        Switch("barHideGame", G(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_ACTION_BAR),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SKILL_BARS_IS), QOL.RefreshActionBars),
        Switch("barLock", G(SI_FURYSQUALITYOFLIFE_LOCK_BAR_SKILLS), G(SI_FURYSQUALITYOFLIFE_LOCK_BAR_SKILLS_TIP)),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Switch("barQuickslot", G(SI_HOTBARCATEGORY10), G(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_QUICKSLOT_ON_THE_LEFT),
            QOL.RefreshActionBars),
        Switch("barKeys", G(SI_FURYSQUALITYOFLIFE_KEY_LABELS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_KEYS_UNDER_THE_BOTTOM), QOL.RefreshActionBars),
        Switch("barUltPoints", G(SI_FURYSQUALITYOFLIFE_ULTIMATE_POINTS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_ULTIMATE_POINTS_ONCE_TO), QOL.RefreshActionBars),
        Switch("barUltCost", G(SI_FURYSQUALITYOFLIFE_POINTS_AND_COST),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_ULTIMATE_POINTS_IS), QOL.RefreshActionBars),
        Switch("barStyles", G(SI_FURYSQUALITYOFLIFE_SKILL_STYLES_2),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_ICON_OF_THE_SKILL), QOL.RefreshActionBars),
        Switch("barToggles", G(SI_FURYSQUALITYOFLIFE_MARK_TOGGLES_THAT_ARE_ON),
            G(SI_FURYSQUALITYOFLIFE_A_SKILL_YOU_TOGGLE_ON_AND), QOL.RefreshActionBars),
        Switch("barUltLoop", G(SI_FURYSQUALITYOFLIFE_ANIMATE_A_READY_ULTIMATE),
            G(SI_FURYSQUALITYOFLIFE_A_READY_ULTIMATE_KEEPS_ITS_GREEN), QOL.RefreshActionBars),
        Sub(G(SI_LIBFURY_W_LOOK)),
        Saved("barScale", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_ACTION_BAR_SIZE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_BIG_OUR_ACTION_BAR_IS), min = 50, max = 200, step = 5,
            default = 100 }, QOL.RefreshActionBars),
        { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_TIMER_LOOK),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_THE_TIME_LEFT_SHOWS_ON),
            choices = { G(SI_FURYSQUALITYOFLIFE_CURRENT), G(SI_FURYSQUALITYOFLIFE_BRIGHT),
            G(SI_FURYSQUALITYOFLIFE_BIG), G(SI_FURYSQUALITYOFLIFE_SMALL_CORNER) },
            choicesValues = { "current", "bright", "big", "corner" },
            getFunc = function() return QOL.SV().barTimerLook or "current" end,
            setFunc = function(value) QOL.SV().barTimerLook = value; QOL.RefreshActionBars() end,
            default = "current" },
    })
end

local function StackRows()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_A_SMALL_ROW_FOR_EACH_CLASS_STACK)),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Switch("stackCrux", G(SI_FURYSQUALITYOFLIFE_CRUX_ARCANIST), G(SI_FURYSQUALITYOFLIFE_A_ROW_OF_3_BOXES_FOR),
            QOL.RefreshStacks),
        Switch("cruxCounter", G(SI_FURYSQUALITYOFLIFE_CRUX_COUNTER),
            G(SI_FURYSQUALITYOFLIFE_FOR_ARCANISTS_PUTS_THE_NUMBER_OF_2),
            function() QOL.RefreshCrux(); QOL.RefreshActionBars() end),
        Switch("stackBA", G(SI_FURYSQUALITYOFLIFE_BOUND_ARMAMENTS_SORCERER),
            G(SI_FURYSQUALITYOFLIFE_A_ROW_OF_4_BOXES_FOR), QOL.RefreshStacks),
        Switch("stackMW", G(SI_FURYSQUALITYOFLIFE_MOLTEN_WHIP_DRAGONKNIGHT),
            G(SI_FURYSQUALITYOFLIFE_A_ROW_OF_3_BOXES_FOR_2), QOL.RefreshStacks),
        Switch("stackGF", G(SI_FURYSQUALITYOFLIFE_GRIM_FOCUS_NIGHTBLADE),
            G(SI_FURYSQUALITYOFLIFE_A_ROW_OF_BOXES_FOR_YOUR), QOL.RefreshStacks),
        Switch("stackFS", G(SI_FURYSQUALITYOFLIFE_FLAME_SKULL_NECROMANCER),
            G(SI_FURYSQUALITYOFLIFE_A_ROW_OF_2_BOXES_FOR), QOL.RefreshStacks),
        Switch("stackFI", G(SI_FURYSQUALITYOFLIFE_FETCHER_INFECTION_WARDEN),
            G(SI_FURYSQUALITYOFLIFE_ONE_BOX_THAT_IS_FULL_WHEN), QOL.RefreshStacks),
        Switch("stackTimer", G(SI_FURYSQUALITYOFLIFE_TIME_LEFT),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED)),
        Switch("stackBar", G(SI_FURYSQUALITYOFLIFE_TIMER_BAR),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_2), QOL.RefreshStacks),
    }
end

local function StackWarnings()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_WARNINGS_AND_SOUNDS)),
        Switch("stackWarn", G(SI_FURYSQUALITYOFLIFE_WARN_BEFORE_THEY_RUN_OUT),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_3)),
        Saved("stackWarnSec", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_WARN_THIS_MANY_SECONDS_BEFORE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_EARLY_THE_WARNING_STARTS_IN), min = 1, max = 10, step = 1,
            default = 3 }),
        Switch("stackWarnSound", G(SI_FURYSQUALITYOFLIFE_SOUND_BEFORE_THEY_RUN_OUT),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WARN_BEFORE_THEY)),
        Switch("stackFullPulse", G(SI_FURYSQUALITYOFLIFE_PULSE_WHEN_FULL),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_4)),
        Switch("stackFullSound", G(SI_FURYSQUALITYOFLIFE_SOUND_WHEN_FULL),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_5)),
        StackSoundDrop(),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_SOUND), G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_STACK_SOUND_ONCE),
            QOL.TryStackSound),
    }
end

local function StackLook()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Switch("stackCombat", G(SI_LIBFURY_W_ONLY_IN_COMBAT),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_6), QOL.RefreshStacks),
        Sub(G(SI_LIBFURY_W_LOOK)),
        Saved("stackScale", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_STACK_TRACKER_SIZE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_BIG_THE_STACK_TRACKER_IS), min = 50, max = 200, step = 5,
            default = 100 }, QOL.RefreshStacks),
    }
end

function B.StackTracker()
    return Box(G(SI_FURYSQUALITYOFLIFE_STACK_TRACKER),
        On("stackCrux", "stackBA", "stackMW", "stackGF", "stackFS", "stackFI", "cruxCounter"), StackRows(),
        StackWarnings(), StackLook())
end

function B.WhoPulled()
    return Box(G(SI_FURYSQUALITYOFLIFE_WHO_PULLED), On("pullCallout"), {
        Note(G(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_TRIALS_AND_ARENAS_WHEN)),
        Switch("pullCallout", G(SI_FURYSQUALITYOFLIFE_WHO_PULLED),
            G(SI_FURYSQUALITYOFLIFE_WHEN_A_FIGHT_STARTS_ONE_LINE), QOL.RefreshWhoPulled),
        Switch("pullSkipTank", G(SI_FURYSQUALITYOFLIFE_SKIP_IT_WHEN_A_TANK_PULLED),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS)),
        Switch("pullBossOnly", G(SI_FURYSQUALITYOFLIFE_ONLY_BOSS_FIGHTS),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_2)),
        Switch("pullHideUnknown", G(SI_FURYSQUALITYOFLIFE_HIDE_COULDN_T_TELL),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_3)),
        Switch("pullFlash", G(SI_FURYSQUALITYOFLIFE_FLASH_IT_ON_SCREEN),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_4)),
        Switch("pullShare", G(SI_FURYSQUALITYOFLIFE_PUT_IT_IN_THE_GROUP_CHAT),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_5)),
        QOL.Theme.ChatLines("whopulled"),
    })
end
