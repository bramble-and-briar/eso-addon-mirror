-- Fury's Quality of Life - settings page, the group "Combat": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, Switch = P.Box, P.On, P.Sub, P.Note, P.Switch
local Tick, TickOn, Saved, Under, Button = P.Tick, P.TickOn, P.Saved, P.Under, P.Button
local OtherAddons = P.OtherAddons

-- The combat log: normal, veteran or both
local function ModeDrop(field, name)
    return Saved(field, { type = "dropdown", name = name, tooltip = Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_THE_SWITCH_ABOVE),
        choices = { Text(SI_FURYSQUALITYOFLIFE_NORMAL_AND_VETERAN), Text(SI_FURYSQUALITYOFLIFE_VETERAN_ONLY),
            Text(SI_FURYSQUALITYOFLIFE_NORMAL_ONLY) },
        choicesValues = { "both", "vet", "normal" }, default = "both" })
end

local function StackSoundDrop()
    local names, keys = P.SoundList(QOL.STACK_SOUNDS)
    return Saved("stackSound", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_STACK_SOUND),
        tooltip = Text(SI_FURYSQUALITYOFLIFE_THE_SOUND_FOR_SOUND_WHEN_FULL), choices = names, choicesValues = keys,
        default = "ABILITY_ULTIMATE_READY" })
end

local function LogIntro()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_THE_GAMES_OWN_COMBAT_LOG_ENCOUNTERLOG_WRITES)),
    }
end

local function WhereItLogs()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHEN_IT_LOGS)),
        Switch("logDungeons", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_GROUP_DUNGEONS),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN), QOL.RefreshCombatLog),
        ModeDrop("logDungeonsMode", Text(SI_FURYSQUALITYOFLIFE_DUNGEONS_NORMAL_OR_VETERAN)),
        Switch("logTrials", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_TRIALS),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_2), QOL.RefreshCombatLog),
        ModeDrop("logTrialsMode", Text(SI_FURYSQUALITYOFLIFE_TRIALS_NORMAL_OR_VETERAN)),
        Switch("logArenas", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_ARENAS),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_3), QOL.RefreshCombatLog),
        ModeDrop("logArenasMode", Text(SI_FURYSQUALITYOFLIFE_ARENAS_NORMAL_OR_VETERAN)),
        Switch("logEndless", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_THE_ENDLESS_ARCHIVE),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_4), QOL.RefreshCombatLog),
        Switch("logHouses", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_HOUSES),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_5), QOL.RefreshCombatLog),
        Switch("logBGs", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_BATTLEGROUNDS),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_6), QOL.RefreshCombatLog),
        Switch("logCyrodiil", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_CYRODIIL),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_7), QOL.RefreshCombatLog),
        Switch("logIC", Text(SI_FURYSQUALITYOFLIFE_LOG_IN_IMPERIAL_CITY),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_IN_8), QOL.RefreshCombatLog),
        { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_AUTOMATICALLY_THE_LOG_TURNS_ON_BY),
            choices = { Text(SI_FURYSQUALITYOFLIFE_AUTOMATICALLY), Text(SI_FURYSQUALITYOFLIFE_ASK_EACH_TIME) },
            choicesValues = { "auto", "ask" }, getFunc = function() return QOL.SV().logAsk and "ask" or "auto" end,
            setFunc = function(value) QOL.SV().logAsk = value == "ask" end, default = "auto" },
    }
end

local function LogByHand()
    return {
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Switch("logMarker", Text(SI_FURYSQUALITYOFLIFE_LOG_MARKER_ON_SCREEN),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_A_SMALL_LOG_MARKER_ON), QOL.RefreshCombatLog),
        Sub(Text(SI_FURYSQUALITYOFLIFE_BY_HAND)),
        { type = "checkbox", name = Text(SI_FURYSQUALITYOFLIFE_APPEAR_ANONYMOUS_IN_COMBAT_LOGS),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_THE_GAME_S_OWN_SETTING_SETTINGS), getFunc = QOL.GetLogAnonymous,
            setFunc = QOL.SetLogAnonymous },
        Button(Text(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_ON_OFF), Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_COMBAT_LOG_ON_OR),
            QOL.ToggleCombatLog),
    }
end

function B.CombatLog()
    return Box(Text(SI_FURYSQUALITYOFLIFE_COMBAT_LOG),
        On("logDungeons", "logTrials", "logArenas", "logEndless", "logHouses", "logBGs", "logCyrodiil", "logIC", "logMarker"),
        LogIntro(), WhereItLogs(), LogByHand())
end

function B.QuickslotPicker()
    return Box(Text(SI_FURYSQUALITYOFLIFE_QUICKSLOT_PICKER), On("quickPicker"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_SMALL_BOXES_ON_THE_GAME_SCREEN_2)),
        Switch("quickPicker", Text(SI_FURYSQUALITYOFLIFE_SHOW_THE_QUICKSLOT_PICKER),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_QUICKSLOT_PICKER_ON_THE), QOL.RefreshQuickPicker),
        Under("quickPicker", Saved("quickDirection", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_DIRECTION),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_TWO_COLUMNS_THAT_RUN_UP_AND),
            choices = { Text(SI_FURYSQUALITYOFLIFE_SIDE_BY_SIDE), Text(SI_FURYSQUALITYOFLIFE_UP_AND_DOWN) },
            choicesValues = { "across", "down" }, default = "down" }, QOL.RefreshQuickPicker)),
        Under("quickPicker", Saved("quickSize", { type = "slider", name = Text(SI_LIBFURY_W_SIZE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_BIG_EACH_BOX_IS_IN), min = 28, max = 64, step = 2,
            default = 40 }, QOL.RefreshQuickPicker)),
        Under("quickPicker", TickOn("quickHideEmpty", Text(SI_FURYSQUALITYOFLIFE_HIDE_EMPTY_WHEEL_SLOTS),
            Text(SI_FURYSQUALITYOFLIFE_ON_ONLY_THE_SLOTS_THAT_HOLD), QOL.RefreshQuickPicker)),
        Under("quickPicker", Tick("quickInstances", Text(SI_FURYSQUALITYOFLIFE_ONLY_IN_GROUP_DUNGEONS_TRIALS_AND),
            Text(SI_FURYSQUALITYOFLIFE_ON_THE_BOXES_ONLY_SHOW_IN), QOL.RefreshQuickPicker)),
    })
end

function B.ResourceBars()
    return Box(Text(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS), On("resBars"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_YOUR_OWN_FRAME_CLASS_ICON_NAME_2)),
        Switch("resBars", Text(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_RESOURCE_BARS_ON_THE), QOL.RefreshResourceBars),
        Switch("resHideGame", Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_RESOURCE_BARS_2),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_RESOURCE_BARS_IS), QOL.RefreshResourceBars),
    })
end

function B.RunSummary()
    return Box(Text(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), On("runSummary"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_RUN_DESC)),
        Switch("runSummary", Text(SI_FURYSQUALITYOFLIFE_RUN_SWITCH), Text(SI_FURYSQUALITYOFLIFE_RUN_SWITCH_TIP),
            QOL.RefreshRunSummary),
        Under("runSummary", Saved("runShow", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_RUN_SHOW),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_RUN_SHOW_TIP), choices = { Text(SI_FURYSQUALITYOFLIFE_RUN_SHOW_END),
            Text(SI_FURYSQUALITYOFLIFE_RUN_SHOW_OPEN) }, choicesValues = { "end", "open" }, default = "end" })),
        Under("runSummary", Saved("runKeep", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_RUN_KEEP),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_RUN_KEEP_TIP), min = 1, max = 20, step = 1,
            default = 10 }, QOL.TrimRuns)),
        Under("runSummary", Button(Text(SI_FURYSQUALITYOFLIFE_RUN_OPEN_NOW), Text(SI_FURYSQUALITYOFLIFE_RUN_OPEN_TIP),
            QOL.ToggleRunSummary)),
    })
end

function B.GroupShare()
    return Box(Text(SI_LIBFURY_SHARE_NAME), On("shareNumbers"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_SHARE_TEXT)),
        P.Unless(function() return not QOL.CanShareNumbers() end, Switch("shareNumbers", Text(SI_LIBFURY_SHARE_SWITCH),
            Text(SI_FURYSQUALITYOFLIFE_SHARE_TIP), QOL.RefreshGroupShare)),
    })
end

function B.SkillBars()
    return Box(Text(SI_FURYSQUALITYOFLIFE_SKILL_BARS), On("barWidget"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_OUR_OWN_ACTION_BAR_IN_TWO_ROWS)),
        Switch("barWidget", Text(SI_FURYSQUALITYOFLIFE_SKILL_BARS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_TWO_ROW_ACTION_BAR), QOL.RefreshActionBars),
        Switch("barHideGame", Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_ACTION_BAR),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SKILL_BARS_IS), QOL.RefreshActionBars),
        Switch("barLock", Text(SI_FURYSQUALITYOFLIFE_LOCK_BAR_SKILLS), Text(SI_FURYSQUALITYOFLIFE_LOCK_BAR_SKILLS_TIP)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Switch("barQuickslot", Text(SI_HOTBARCATEGORY10), Text(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_QUICKSLOT_ON_THE_LEFT),
            QOL.RefreshActionBars),
        Switch("barKeys", Text(SI_FURYSQUALITYOFLIFE_KEY_LABELS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_KEYS_UNDER_THE_BOTTOM), QOL.RefreshActionBars),
        Switch("barUltPoints", Text(SI_FURYSQUALITYOFLIFE_ULTIMATE_POINTS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_YOUR_ULTIMATE_POINTS_ONCE_TO), QOL.RefreshActionBars),
        Switch("barUltCost", Text(SI_FURYSQUALITYOFLIFE_POINTS_AND_COST),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_ULTIMATE_POINTS_IS), QOL.RefreshActionBars),
        Switch("barStyles", Text(SI_FURYSQUALITYOFLIFE_SKILL_STYLES_2),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_ICON_OF_THE_SKILL), QOL.RefreshActionBars),
        Switch("barToggles", Text(SI_FURYSQUALITYOFLIFE_MARK_TOGGLES_THAT_ARE_ON),
            Text(SI_FURYSQUALITYOFLIFE_A_SKILL_YOU_TOGGLE_ON_AND), QOL.RefreshActionBars),
        Switch("barUltLoop", Text(SI_FURYSQUALITYOFLIFE_ANIMATE_A_READY_ULTIMATE),
            Text(SI_FURYSQUALITYOFLIFE_A_READY_ULTIMATE_KEEPS_ITS_GREEN), QOL.RefreshActionBars),
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Saved("barScale", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_ACTION_BAR_SIZE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_BIG_OUR_ACTION_BAR_IS), min = 50, max = 200, step = 5,
            default = 100 }, QOL.RefreshActionBars),
        { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_TIMER_LOOK),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_THE_TIME_LEFT_SHOWS_ON),
            choices = { Text(SI_FURYSQUALITYOFLIFE_CURRENT), Text(SI_FURYSQUALITYOFLIFE_BRIGHT),
            Text(SI_FURYSQUALITYOFLIFE_BIG), Text(SI_FURYSQUALITYOFLIFE_SMALL_CORNER) },
            choicesValues = { "current", "bright", "big", "corner" },
            getFunc = function() return QOL.SV().barTimerLook or "current" end,
            setFunc = function(value) QOL.SV().barTimerLook = value; QOL.RefreshActionBars() end,
            default = "current" },
    })
end

local function StackRows()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_A_SMALL_ROW_FOR_EACH_CLASS_STACK)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Switch("stackCrux", Text(SI_FURYSQUALITYOFLIFE_CRUX_ARCANIST), Text(SI_FURYSQUALITYOFLIFE_A_ROW_OF_3_BOXES_FOR),
            QOL.RefreshStacks),
        Switch("cruxCounter", Text(SI_FURYSQUALITYOFLIFE_CRUX_COUNTER),
            Text(SI_FURYSQUALITYOFLIFE_FOR_ARCANISTS_PUTS_THE_NUMBER_OF_2),
            function() QOL.RefreshCrux(); QOL.RefreshActionBars() end),
        Switch("stackBA", Text(SI_FURYSQUALITYOFLIFE_BOUND_ARMAMENTS_SORCERER),
            Text(SI_FURYSQUALITYOFLIFE_A_ROW_OF_4_BOXES_FOR), QOL.RefreshStacks),
        Switch("stackMW", Text(SI_FURYSQUALITYOFLIFE_MOLTEN_WHIP_DRAGONKNIGHT),
            Text(SI_FURYSQUALITYOFLIFE_A_ROW_OF_3_BOXES_FOR_2), QOL.RefreshStacks),
        Switch("stackGF", Text(SI_FURYSQUALITYOFLIFE_GRIM_FOCUS_NIGHTBLADE),
            Text(SI_FURYSQUALITYOFLIFE_A_ROW_OF_BOXES_FOR_YOUR), QOL.RefreshStacks),
        Switch("stackFS", Text(SI_FURYSQUALITYOFLIFE_FLAME_SKULL_NECROMANCER),
            Text(SI_FURYSQUALITYOFLIFE_A_ROW_OF_2_BOXES_FOR), QOL.RefreshStacks),
        Switch("stackFI", Text(SI_FURYSQUALITYOFLIFE_FETCHER_INFECTION_WARDEN),
            Text(SI_FURYSQUALITYOFLIFE_ONE_BOX_THAT_IS_FULL_WHEN), QOL.RefreshStacks),
        Switch("stackTimer", Text(SI_FURYSQUALITYOFLIFE_TIME_LEFT),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED)),
        Switch("stackBar", Text(SI_FURYSQUALITYOFLIFE_TIMER_BAR),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_2), QOL.RefreshStacks),
    }
end

local function StackWarnings()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_WARNINGS_AND_SOUNDS)),
        Switch("stackWarn", Text(SI_FURYSQUALITYOFLIFE_WARN_BEFORE_THEY_RUN_OUT),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_3)),
        Saved("stackWarnSec", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_WARN_THIS_MANY_SECONDS_BEFORE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_EARLY_THE_WARNING_STARTS_IN), min = 1, max = 10, step = 1,
            default = 3 }),
        Switch("stackWarnSound", Text(SI_FURYSQUALITYOFLIFE_SOUND_BEFORE_THEY_RUN_OUT),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WARN_BEFORE_THEY)),
        Switch("stackFullPulse", Text(SI_FURYSQUALITYOFLIFE_PULSE_WHEN_FULL),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_4)),
        Switch("stackFullSound", Text(SI_FURYSQUALITYOFLIFE_SOUND_WHEN_FULL),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_5)),
        StackSoundDrop(),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_SOUND), Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_STACK_SOUND_ONCE),
            QOL.TryStackSound),
    }
end

local function StackLook()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Switch("stackCombat", Text(SI_LIBFURY_W_ONLY_IN_COMBAT),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WITH_A_ROW_TURNED_6), QOL.RefreshStacks),
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Saved("stackScale", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_STACK_TRACKER_SIZE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_BIG_THE_STACK_TRACKER_IS), min = 50, max = 200, step = 5,
            default = 100 }, QOL.RefreshStacks),
    }
end

function B.StackTracker()
    return Box(Text(SI_FURYSQUALITYOFLIFE_STACK_TRACKER),
        On("stackCrux", "stackBA", "stackMW", "stackGF", "stackFS", "stackFI", "cruxCounter"), StackRows(),
        StackWarnings(), StackLook())
end

function B.WhoPulled()
    return Box(Text(SI_FURYSQUALITYOFLIFE_WHO_PULLED), On("pullCallout"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_TRIALS_AND_ARENAS_WHEN)),
        Switch("pullCallout", Text(SI_FURYSQUALITYOFLIFE_WHO_PULLED),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_A_FIGHT_STARTS_ONE_LINE), QOL.RefreshWhoPulled),
        Switch("pullSkipTank", Text(SI_FURYSQUALITYOFLIFE_SKIP_IT_WHEN_A_TANK_PULLED),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS)),
        Switch("pullBossOnly", Text(SI_FURYSQUALITYOFLIFE_ONLY_BOSS_FIGHTS),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_2)),
        Switch("pullHideUnknown", Text(SI_FURYSQUALITYOFLIFE_HIDE_COULDN_T_TELL),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_3)),
        Switch("pullFlash", Text(SI_FURYSQUALITYOFLIFE_FLASH_IT_ON_SCREEN),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_4)),
        Switch("pullShare", Text(SI_FURYSQUALITYOFLIFE_PUT_IT_IN_THE_GROUP_CHAT),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_WHO_PULLED_IS_5)),
        QOL.Theme.ChatLines("whopulled"),
    })
end

-- A text with the game's own names of skills in it
local function Named(id, ability, other)
    return zo_strformat(id, GetAbilityName(ability), other and GetAbilityName(other))
end

-- Idea from Lykeion's Aware Wolf (Werewolf.lua)
function B.Werewolf()
    local POUNCE, CARNAGE, RAMPAGE, FEEDING, FRENZY = 32632, 137156, 267416, 33208, 131353
    return Box(Text(SI_FURYSQUALITYOFLIFE_WOLF), On("wolfPounce", "wolfBack", "wolfHunger", "wolfFrenzy"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_WOLF_ABOUT)),
        Switch("wolfPounce", Named(SI_FURYSQUALITYOFLIFE_WOLF_HOLD, POUNCE),
            Named(SI_FURYSQUALITYOFLIFE_WOLF_HOLD_TIP, POUNCE, CARNAGE), QOL.RefreshWerewolf),
        Switch("wolfBack", Text(SI_FURYSQUALITYOFLIFE_WOLF_BACK),
            Named(SI_FURYSQUALITYOFLIFE_WOLF_BACK_TIP, RAMPAGE), QOL.RefreshWerewolf),
        Switch("wolfHunger", Named(SI_FURYSQUALITYOFLIFE_WOLF_HUNGER, FEEDING),
            Named(SI_FURYSQUALITYOFLIFE_WOLF_HUNGER_TIP, FEEDING), QOL.RefreshWerewolf),
        Under("wolfHunger", Saved("wolfHungerWait", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_WOLF_WAIT),
            tooltip = Named(SI_FURYSQUALITYOFLIFE_WOLF_WAIT_TIP, FEEDING), min = 1, max = 10, step = 1, default = 2 })),
        Switch("wolfFrenzy", Named(SI_FURYSQUALITYOFLIFE_WOLF_FRENZY, FRENZY),
            Named(SI_FURYSQUALITYOFLIFE_WOLF_FRENZY_TIP, FRENZY), QOL.RefreshWerewolf),
        OtherAddons(),
    })
end
