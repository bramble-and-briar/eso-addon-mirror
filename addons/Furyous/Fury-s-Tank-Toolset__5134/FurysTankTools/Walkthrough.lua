-- Fury's Tank Toolset - Start here (1.0.40): a first-time walkthrough with the real switches in it
-- (LibFury). It opens with the tank page the first time on a new install; the Start here
-- button on the tank page, the settings page and /ftank start bring it back. The page it replaced
-- is still there, as "What each feature does" (last step, and /ftank guide).
--
-- 1.0.41: every choice is the user's own click. No button turns on several things at once; a few
-- switches carry a (suggested) tag, which is a word and not a color. The Battle Box is not
-- suggested: it is a lot on screen for a first-timer.
-- 2026.12.18.01: rewritten in plain words, one thing per step, and now covers every feature:
-- taunt sound, area taunt count, Timers box, combat warning (with a Test button), the
-- Qualification test and the keys in Controls > Fury's Addons.

local TT = FurysTankTools

local NOTE_FIRST = GetString(SI_FURYSTANKTOOLS_THIS_GUIDE_SHOWS_YOU_EVERY_PART)
local NOTE_MIDDLE = GetString(SI_FURYSTANKTOOLS_MORE_CHOICES_FOR_THIS_PART_SIZE)
local NOTE_LAST = GetString(SI_FURYSTANKTOOLS_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)
-- The places of the combat warning and Place on screen steps in the list in TT.ShowWalkthrough:
-- their buttons put the guide away and bring it back on the same step.
local WARN_STEP, MOVE_STEP = 8, 9
local walk

-- The same switch as on the settings page (Settings.lua keeps them by saved field): it reads and
-- writes the same saved setting. A copy, so the guide can tag it without touching the page.
local function S(field, suggested)
    local source = TT.WalkSwitch(field)
    local option = {}
    for key, value in pairs(source) do option[key] = value end
    if suggested then
        option.suggested = true
    elseif TT.InAStep(field) then
        option.suggested = function() return TT.StepSuggests(field) end
    end
    return option
end

-- A few lines of text, one description each.
local function Lines(lines)
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return controls
end

local function Add(controls, more)
    for _, control in ipairs(more) do controls[#controls + 1] = control end
    return controls
end

local function StepWelcome()
    return { title = GetString(SI_FURYSTANKTOOLS_WELCOME_TO_FURY_S_TANK_TOOLSET), note = NOTE_FIRST,
        intro = GetString(SI_FURYSTANKTOOLS_WELCOME_TANK_THIS_ADDON_HELPS_YOU),
        controls = Lines({
            GetString(SI_FURYSTANKTOOLS_NOTHING_IS_TURNED_ON_YET_YOU),
            GetString(SI_FURYSTANKTOOLS_SOME_SWITCHES_SAY_SUGGESTED_THOSE_MAKE),
            GetString(SI_FURYSTANKTOOLS_ONE_THING_WORKS_RIGHT_AWAY_WITH),
            GetString(SI_FURYSTANKTOOLS_WANT_A_KEY_FOR_IT_PRESS),
            GetString(SI_LIBFURY_W_CLICK_NEXT_TO_START),
        }) }
end

-- 2026.12.21.08: "Where are you as a tank?", the same three steps as Fury's other role toolsets.
-- Picking one turns nothing on: it decides which switches say (suggested) in the steps after it.
local function StepWhere()
    local controls = {}
    for index, step in ipairs(TT.STEPS) do
        controls[#controls + 1] = { type = "button", name = step.name, tooltip = step.text, width = "half",
            func = function() TT.PickStep(index) end }
        controls[#controls + 1] = { type = "description", text = step.text }
    end
    return { title = GetString(SI_FURYSTANKTOOLS_WHERE_ARE_YOU), intro = GetString(SI_FURYSTANKTOOLS_WALK_STEPS_INTRO), controls = controls }
end

local function StepCrosshair()
    return { title = GetString(SI_FURYSTANKTOOLS_CROSSHAIR_WARNING), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSTANKTOOLS_LOOK_AT_AN_ENEMY_IF_IT),
        controls = {
            S("crossOn"),
            S("crossTankOnly"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_ONLY_WHEN_MY_GROUP_ROLE_IS_2) },
        } }
end

local function StepTaunts()
    return { title = GetString(SI_FURYSTANKTOOLS_TAUNT_LIST), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSTANKTOOLS_A_SMALL_LIST_OF_THE_ENEMIES),
        controls = {
            S("listOn"),
            S("listPriority"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_ONLY_BOSSES_AND_BIG_ADDS_LEAVES_2) },
            S("tauntStolenBlue"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_WITH_FLASH_BLUE_ON_A_ROW) },
            S("listAreaReady"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_AREA_TAUNTS_LIKE_UNSTOPPABLE_CAN_TAUNT) },
        } }
end

local function StepSound()
    local soundNames, soundKeys = TT.TauntSoundChoices()
    return { title = GetString(SI_FURYSTANKTOOLS_TAUNT_SOUND),
        intro = GetString(SI_FURYSTANKTOOLS_A_SOUND_CAN_PLAY_WHEN_ONE),
        controls = {
            S("tauntSoundOn"),
            { type = "dropdown", name = GetString(SI_LIBFURY_W_SOUND),
              tooltip = GetString(SI_LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE),
              choices = soundNames, choicesValues = soundKeys,
              getFunc = function() return TT.SV().tauntSound end,
              setFunc = function(value)
                  TT.SV().tauntSound = value
                  TT.PlayTauntSound(value)
              end,
              disabled = function() return not TT.SV().tauntSoundOn end },
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_PLAY_SOUND), width = "half",
              tooltip = GetString(SI_LIBFURY_W_PLAYS_THE_CHOSEN_SOUND_ONCE_SO),
              func = function() TT.PlayTauntSound() end },
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_TOO_QUIET_THE_SOUND_USES_THE) },
        } }
end

local function StepMeter()
    return { title = GetString(SI_FURYSTANKTOOLS_TANK_METER), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_YOUR_OWN),
        controls = {
            S("meterOn"),
            S("meterTankOnly"),
            { type = "header", name = GetString(SI_FURYSTANKTOOLS_PARTS_OF_THE_METER) },
            S("meterResist"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_RESISTANCES_THE_CAP_IS_33_100) },
            S("meterBlock"),
            S("meterMitigation"),
            S("meterRegen"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_REGEN_TURNS_RED_AND_SAYS_STOPPED) },
        } }
end

local function StepTimers()
    return { title = GetString(SI_FURYSTANKTOOLS_TIMERS_BOX), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_TWO_KINDS),
        controls = {
            S("timersOn"),
            S("timersTankOnly"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_TO_BEGIN_WITH_IT_SHOWS_ONLY) },
        } }
end

local function StepWarning()
    return { title = GetString(SI_FURYSTANKTOOLS_COMBAT_WARNING), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSTANKTOOLS_WHEN_THE_GAME_GIVES_A_COMBAT),
        controls = {
            { type = "description", text = function()
                if TT.GameTipsOn() then
                    return GetString(SI_FURYSTANKTOOLS_THE_GAME_S_OWN_COMBAT_TIPS)
                end
                return GetString(SI_FURYSTANKTOOLS_THE_GAME_S_OWN_COMBAT_TIPS_2)
              end },
            S("warnOn"),
            { type = "button", name = GetString(SI_LIBFURY_W_TEST), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_PUTS_THIS_GUIDE_AWAY_FOR_A),
              func = function()
                  walk:Hide()
                  TT.TestWarn()
                  zo_callLater(function() walk:Show(WARN_STEP) end, 3000)
              end },
        } }
end

local function StepMove()
    return { title = GetString(SI_FURYSTANKTOOLS_PLACE_THINGS_ON_SCREEN),
        intro = GetString(SI_FURYSTANKTOOLS_NOW_PUT_EACH_PIECE_WHERE_YOU),
        controls = Add({
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_MOVE_MY_WINDOWS),
              tooltip = GetString(SI_FURYSTANKTOOLS_PUTS_THIS_GUIDE_AWAY_AND_SHOWS),
              func = function()
                  walk:Hide()
                  TT.StartMoving(function() walk:Show(MOVE_STEP) end)
              end },
        }, Lines({
            GetString(SI_FURYSTANKTOOLS_N1_DRAG_EACH_PIECE_WITH_THE),
            GetString(SI_LIBFURY_W_2_WHEN_YOU_ARE_HAPPY_CLICK),
            GetString(SI_FURYSTANKTOOLS_N3_EVERYTHING_LOCKS_IN_PLACE_AND),
            GetString(SI_FURYSTANKTOOLS_MADE_A_MESS_TANK_TOOLSET_SETTINGS),
        })) }
end

local function StepFight()
    return { title = GetString(SI_FURYSTANKTOOLS_NUMBERS_ABOUT_THE_FIGHT), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSTANKTOOLS_TANK_TOOLSET_CAN_KEEP_THE_NUMBERS),
        controls = {
            S("fightOn"),
            S("fightTankOnly"),
            S("holdBoss"),
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_HOLD_MY_LAST_BOSS_FIGHT_KEEPS) },
            S("autoOn"),
            { type = "header", name = GetString(SI_FURYSTANKTOOLS_BATTLE_BOX) },
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_THE_BATTLE_BOX_SHOWS_THE_SAME) },
            S("miniOn"),
            { type = "checkbox", name = GetString(SI_FURYSTANKTOOLS_ONLY_IN_BOSS_FIGHTS_2), suggested = true,
              tooltip = GetString(SI_FURYSTANKTOOLS_THE_BATTLE_BOX_POPS_UP_ONLY),
              getFunc = function() return TT.SV().miniCombatOnly == true and TT.SV().miniBossOnly == true end,
              setFunc = function(value)
                  if value then TT.SV().miniCombatOnly = true end
                  TT.SV().miniBossOnly = value
                  TT.RefreshMini()
              end },
            S("miniTankOnly"),
        } }
end

local function StepTest()
    return { title = GetString(SI_FURYSTANKTOOLS_QUALIFICATION_TEST),
        intro = GetString(SI_FURYSTANKTOOLS_WANT_TO_SHOW_A_GROUP_YOU),
        controls = Add(Lines({
            GetString(SI_FURYSTANKTOOLS_N1_GO_TO_VETERAN_ASYLUM_SANCTORIUM),
            GetString(SI_FURYSTANKTOOLS_N2_OPEN_THE_TEST_AND_CLICK),
            GetString(SI_FURYSTANKTOOLS_N3_HOLD_THE_BOSS_FOR_10),
            GetString(SI_FURYSTANKTOOLS_N4_YOU_GET_A_QUALIFICATION_CARD),
            GetString(SI_FURYSTANKTOOLS_NOTHING_RUNS_UNTIL_YOU_CLICK_START),
        }), {
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_OPEN_THE_TEST), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_OPENS_THE_QUALIFICATION_TEST_WINDOW_WHAT),
              func = function() TT.Qualify.ShowTest() end },
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_MY_CARDS), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS_3),
              func = function() TT.Qualify.ShowCards() end },
        }) }
end

local function StepRead()
    return { title = GetString(SI_FURYSTANKTOOLS_WHAT_YOUR_SCREEN_IS_TELLING_YOU),
        intro = GetString(SI_FURYSTANKTOOLS_A_QUICK_LIST_SO_YOU_KNOW),
        controls = Lines({
            GetString(SI_FURYSTANKTOOLS_N1_AN_ICON_BY_YOUR_CROSSHAIR),
            GetString(SI_FURYSTANKTOOLS_N2_A_TAUNT_LIST_BAR_TURNS),
            GetString(SI_FURYSTANKTOOLS_N3_A_TAUNT_LIST_ROW_FLASHES),
            GetString(SI_FURYSTANKTOOLS_N4_A_RED_OFF_IN_THE),
            GetString(SI_FURYSTANKTOOLS_N5_A_BIG_WORD_IN_THE),
            GetString(SI_FURYSTANKTOOLS_N6_A_METER_NUMBER_IN_YELLOW),
            GetString(SI_FURYSTANKTOOLS_N7_AFTER_THE_FIGHT_TYPE_FTANK),
        }) }
end

local function StepDone()
    local features = {
        { "crossOn", GetString(SI_FURYSTANKTOOLS_CROSSHAIR_WARNING_2) }, { "listOn", GetString(SI_FURYSTANKTOOLS_TAUNT_LIST_2) }, { "tauntSoundOn", GetString(SI_FURYSTANKTOOLS_TAUNT_SOUND_2) },
        { "meterOn", GetString(SI_FURYSTANKTOOLS_TANK_METER_2) }, { "timersOn", GetString(SI_FURYSTANKTOOLS_TIMERS_BOX) }, { "warnOn", GetString(SI_FURYSTANKTOOLS_COMBAT_WARNING_2) },
        { "fightOn", GetString(SI_FURYSTANKTOOLS_FIGHT_TRACKING_2) }, { "miniOn", GetString(SI_FURYSTANKTOOLS_BATTLE_BOX) },
    }
    return { title = GetString(SI_FURYSTANKTOOLS_YOU_RE_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                local names = {}
                for _, feature in ipairs(features) do
                    if TT.SV()[feature[1]] then names[#names + 1] = feature[2] end
                end
                if #names == 0 then
                    return GetString(SI_FURYSTANKTOOLS_NOTHING_IS_TURNED_ON_YET_SO)
                end
                return string.format(GetString(SI_FURYSTANKTOOLS_OF_MAIN_FEATURES_ARE_ON_NOTHING), #names, #features, table.concat(names, ", "))
              end },
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_OPEN_THE_TANK_PAGE), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_OPENS_THE_TANK_PAGE_ALSO_FTANK),
              func = function() walk:Hide() TT.ShowPage() end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_OPENS_TANK_TOOLSET_SETTINGS_WHERE_EVERY),
              func = function() walk:Hide() TT.OpenSettings() end },
            { type = "button", name = GetString(SI_FURYSTANKTOOLS_WHAT_EACH_FEATURE_DOES), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_ONE_PAGE_THAT_EXPLAINS_EACH_FEATURE),
              func = function() walk:Hide() TT.ShowStart() end },
            { type = "button", name = GetString(SI_LIBFURY_W_VIDEO_TUTORIAL), width = "half",
              tooltip = GetString(SI_FURYSTANKTOOLS_OPENS_THE_VIDEO_TUTORIAL_ON_YOUTUBE),
              func = function() RequestOpenUnsafeURL(TT.videoUrl) end },
            { type = "description", text = GetString(SI_FURYSTANKTOOLS_TYPE_FTANK_HELP_TO_SEE_EVERY) },
        } }
end

function TT.ShowWalkthrough()
    TT.SV().walkthroughPending = nil
    TT.HideStart()
    if not walk then
        walk = TT.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSTANKTOOLS_FURY_S_TANK_TOOLSET_START_HERE), version = TT.version,
            -- WARN_STEP and MOVE_STEP (top of the file) are the places of StepWarning and StepMove here.
            steps = { StepWelcome(), StepWhere(), StepCrosshair(), StepTaunts(), StepSound(), StepMeter(), StepTimers(),
                StepWarning(), StepMove(), StepFight(), StepTest(), StepRead(), StepDone() },
            -- 2026.12.12.01: no onDone any more: the shared move screen always locks the pieces when it ends
        })
    end
    walk:Show(1)
end

-- The first time the tank page opens on a new install.
function TT.WalkthroughIfPending()
    if TT.SV().walkthroughPending then zo_callLater(TT.ShowWalkthrough, 200) end
end
