-- Fury's Armory Toolset: Start here (2026.12.15.27), the first-time guide in LibFury's guide window.
--   Step 1 turns Fury's Armory Toolset on with your own click (Albert: "ask if you want to turn on Fury's
--   Armory and do it as the first step"). Start here in the settings, /farmory start, and /farmory
--   while it is off open it. Nothing changes without a click.
-- 2026.12.18.01: rewritten in plain words, one idea per step, and now covers every part: loading,
--   Undo and Update, favorites, gear storage, gear sets and groups, look and quickslots, saved gear
--   locks, armory trips (auto load, armory assistant), shared builds and ESO-Hub. The switches are
--   the same saved settings as Fury's Armory Toolset settings.
local A = FurysArmory
local walk

local NOTE_FIRST = GetString(FURYSARMORY_THIS_GUIDE_SHOWS_YOU_EVERY_PART)
local NOTE_MIDDLE = GetString(FURYSARMORY_EVERY_SWITCH_HERE_IS_ALSO_IN)
local NOTE_LAST = GetString(FURYSARMORY_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall
-- 2026.12.18.17 (Albert): visit the hall the way the game's own house link does. JumpToSpecificHouse
-- is for other people's houses; for your own the game uses RequestJumpToHouse. VisitHouse picks the right one.

local function Text(text) return { type = "description", text = text } end
-- A note in a box of its own (LibFury 2026121501; Albert: "I like the separation of thought").
-- kind: nil (blue), "warn", "good" or "accent".
local function Box(text, kind, title) return { type = "description", text = text, title = title, box = kind or true } end
local function Off() return not A.IsOn() end

-- A switch on a field of the saved settings, the same field Fury's Armory Toolset settings uses.
local function Switch(name, tooltip, get, set, suggested)
    return { type = "checkbox", name = name, tooltip = tooltip, suggested = suggested, disabled = Off,
             getFunc = get, setFunc = set }
end

local function OpenWindow()
    return { type = "button", name = GetString(FURYSARMORY_OPEN_FURY_S_ARMORY_TOOLSET), width = "half", disabled = Off,
             tooltip = GetString(FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET_2),
             func = function() A.ToggleWindow() end }
end

local function StepWelcome()
    return { title = GetString(FURYSARMORY_WELCOME_TO_FURY_S_ARMORY_TOOLSET), note = NOTE_FIRST,
        intro = GetString(FURYSARMORY_THE_GAME_S_ARMORY_HAS_ONLY),
        controls = {
            Text(GetString(FURYSARMORY_IT_STARTS_TURNED_OFF_WHILE_IT)),
            { type = "checkbox", name = GetString(FURYSARMORY_TURN_ON_FURY_S_ARMORY_TOOLSET), suggested = true,
              tooltip = GetString(FURYSARMORY_OFF_IT_DOES_NOTHING_AT_ALL),
              getFunc = function() return A.IsOn() end,
              setFunc = function(v) A.SetOn(v) if walk then walk:Refresh() end end },
        } }
end

local function StepBase()
    return { title = GetString(FURYSARMORY_TWO_WORDS_TO_KNOW_BASE_AND),
        controls = {
            Box(GetString(FURYSARMORY_YOUR_CURSE_CLEAN_VAMPIRE_OR_WEREWOLF), nil, GetString(FURYSARMORY_BASE_3)),
            Box(GetString(FURYSARMORY_SAVE_EACH_BASE_WITH_ONLY_THE), "good", GetString(FURYSARMORY_SAVE_BASES_WITH_NOTHING_SPENT)),
            Box(GetString(FURYSARMORY_EVERYTHING_ELSE_SKILLS_AND_MORPHS_ALL), nil, GetString(FURYSARMORY_VARIATION_2)),
            Text(GetString(FURYSARMORY_CHANGING_TO_ANOTHER_VARIATION_IS_FREE)),
            Text(GetString(FURYSARMORY_CHANGING_THE_BASE_TAKES_A_TRIP)),
            Box(GetString(FURYSARMORY_DON_T_WORRY_ABOUT_GETTING_ANYTHING), "good"),
        } }
end

-- Which plan fits your armory slots: 1 = 2 slots, 2 = 4, 3 = 6, 4 = 10.
local function Tier()
    local slots = GetNumUnlockedArmoryBuilds()
    if slots >= 10 then return 4 elseif slots >= 6 then return 3 elseif slots >= 4 then return 2 end
    return 1
end

local function Plan(tier) return function() return Tier() == tier and "warn" or true end end

local function StepPlan()
    return { title = GetString(FURYSARMORY_TAKE_THE_SIMPLE_PATH),
        controls = {
            Box(GetString(FURYSARMORY_EVERYTHING_EXCEPT_YOUR_CURSE_CAN_BE), "good", GetString(FURYSARMORY_A_GUILD_HALL_DOES_THE_REST)),
            Text(GetString(FURYSARMORY_SO_ONE_VAMPIRE_BASE_AND_ONE)),
            Text(GetString(FURYSARMORY_MORE_SLOTS_LET_YOU_SKIP_THE)),
            Text(function()
                local slots = GetNumUnlockedArmoryBuilds()
                return ((slots == 1) and zo_strformat(GetString(FURYSARMORY_YOU_HAVE_ARMORY_SLOT_YOUR_PLAN_IS), slots) or zo_strformat(GetString(FURYSARMORY_YOU_HAVE_ARMORY_SLOTS_YOUR_PLAN_IS), slots))
            end),
            Box(GetString(FURYSARMORY_VAMPIRE_AND_WEREWOLF_EACH_WITH_THE), Plan(1), GetString(FURYSARMORY_N2_SLOTS_1_ROLE_DPS_TANK)),
            Box(GetString(FURYSARMORY_THE_2_BASES_ABOVE_PLUS_VAMPIRE), Plan(2), GetString(FURYSARMORY_N4_SLOTS_2_ROLES)),
            Box(GetString(FURYSARMORY_THE_4_BASES_ABOVE_PLUS_VAMPIRE), Plan(3), GetString(FURYSARMORY_N6_SLOTS_ALL_3_ROLES)),
            Box(GetString(FURYSARMORY_ALL_6_PLUS_ONE_OFF_MUNDUS), Plan(4), GetString(FURYSARMORY_N10_SLOTS_SPECIALTY_BUILDS)),
            Text(GetString(FURYSARMORY_THE_FIRST_TWO_SLOTS_ARE_FREE)),
            Box(GetString(FURYSARMORY_THE_NUBER_GUILD_HALL_HAS_AN), "accent", GetString(FURYSARMORY_NO_GUILD_HALL_YET)),
            { type = "button", name = GetString(FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL), width = "half",
              tooltip = GetString(FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL_2),
              func = function() HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER) end },
        } }
end

local function StepArmory()
    return { title = GetString(FURYSARMORY_ALREADY_USING_THE_ARMORY),
        intro = GetString(FURYSARMORY_YOU_LOSE_NOTHING_TWO_BUTTONS_GET),
        controls = {
            -- 2026.12.19.16 (Albert): the guide that makes the bases for you
            Box(GetString(FURYSARMORY_SETUP_STARTHERE_TEXT), "good", GetString(FURYSARMORY_SETUP_TITLE)),
            { type = "button", name = GetString(FURYSARMORY_SETUP_TITLE), width = "half", disabled = Off,
              tooltip = GetString(FURYSARMORY_SETUP_STARTHERE_TIP),
              func = function() A.ShowSetup() end },
            Text(GetString(FURYSARMORY_N1_CLICK_BACK_UP_ARMORY_IT)),
            { type = "button", name = GetString(FURYSARMORY_BACK_UP_ARMORY), width = "half", disabled = Off,
              tooltip = GetString(FURYSARMORY_A_WRITTEN_COPY_OF_EVERY_ARMORY),
              func = function() A.BackupArmory() end },
            Text(GetString(FURYSARMORY_N2_CLICK_FROM_ARMORY_IT_MAKES)),
            { type = "button", name = GetString(FURYSARMORY_FROM_ARMORY), width = "half", disabled = Off,
              tooltip = GetString(FURYSARMORY_ONE_VARIATION_FROM_EACH_ARMORY_BUILD),
              func = function() A.ConfirmArmoryToVariations() end },
            Box(GetString(FURYSARMORY_THE_GAME_DOESN_T_TELL_ADDONS), nil, GetString(FURYSARMORY_GOOD_TO_KNOW)),
            Box(GetString(FURYSARMORY_LOADING_A_BLANK_ARMORY_BUILD_AT), "warn", GetString(FURYSARMORY_CAREFUL)),
            Text(GetString(FURYSARMORY_NO_ARMORY_BUILDS_YET_GO_ON)),
        } }
end

local function StepFirst()
    return { title = GetString(FURYSARMORY_SAVE_YOUR_FIRST_VARIATION),
        controls = {
            Text(GetString(FURYSARMORY_N1_SET_UP_YOUR_CHARACTER_THE)),
            Text(GetString(FURYSARMORY_N2_CLICK_OPEN_FURY_S_ARMORY)),
            Text(GetString(FURYSARMORY_N3_CLICK_SAVE_NEW_AND_GIVE)),
            OpenWindow(),
            Text(GetString(FURYSARMORY_A_GOOD_START_ONE_DPS_VARIATION)),
            Box(function() return A.ZeroBaseAdvice() end, "good", GetString(FURYSARMORY_CHAMPION_POINTS_4)),
        } }
end

local function StepLoad()
    return { title = GetString(FURYSARMORY_LOAD_A_VARIATION),
        controls = {
            Text(GetString(FURYSARMORY_N1_PICK_A_VARIATION_IN_THE)),
            Text(GetString(FURYSARMORY_N2_CLICK_LOAD_OR_DOUBLE_CLICK)),
            Text(GetString(FURYSARMORY_N3_A_CHECKLIST_OPENS_WITH_EVERY)),
            Text(GetString(FURYSARMORY_N4_SOME_STEPS_WAIT_A_FEW)),
            Box(GetString(FURYSARMORY_SKILLS_YOU_ALREADY_BOUGHT_STAY_BOUGHT), "good"),
            Text(GetString(FURYSARMORY_CHANGED_SOMETHING_LATER_LOAD_IT_CHANGE)),
            Text(GetString(FURYSARMORY_MADE_A_MISTAKE_UNDO_PUTS_BACK)),
            Text(GetString(FURYSARMORY_LIKE_ONE_A_LOT_CLICK_THE)),
        } }
end

local function StepStorage()
    return { title = GetString(FURYSARMORY_KEEP_YOUR_GEAR_IN_THE_BANK), note = NOTE_MIDDLE,
        intro = GetString(FURYSARMORY_BAG_FULL_OF_GEAR_SETS_TURN),
        controls = {
            Switch(GetString(FURYSARMORY_USE_THE_BANK_AND_STORAGE_CHESTS),
                GetString(FURYSARMORY_LOADING_A_VARIATION_AT_YOUR_BANK),
                function() return A.Storage().on == true end, function(v) A.SetStorage(v) end),
            Text(GetString(FURYSARMORY_LOAD_AWAY_FROM_THE_BANK_GEAR)),
            Text(GetString(FURYSARMORY_WANT_A_VARIATION_S_GEAR_TO)),
            Switch(GetString(FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY),
                GetString(FURYSARMORY_A_SMALL_FURY_S_ARMORY_TOOLSET_2),
                function() return A.SV().sideBag == true end,
                function(v) A.SV().sideBag = v A.BagSideListen() end),
        } }
end

local function StepSets()
    return { title = GetString(FURYSARMORY_GEAR_SETS_AND_GROUPS),
        intro = GetString(FURYSARMORY_WANT_TO_SWAP_JUST_ONE_SET),
        controls = {
            Text(GetString(FURYSARMORY_N1_OPEN_THE_GEAR_SETS_TAB)),
            Text(GetString(FURYSARMORY_N2_CLICK_WEAR_ONLY_THAT_SET)),
            Text(GetString(FURYSARMORY_N3_THE_GROUPS_TAB_PUTS_SEVERAL)),
            Text(GetString(FURYSARMORY_N4_A_VARIATION_CAN_USE_SETS)),
            Text(GetString(FURYSARMORY_BEFORE_ANYTHING_MOVES_FURY_S_ARMORY)),
            OpenWindow(),
        } }
end

local function StepExtras()
    return { title = GetString(FURYSARMORY_YOUR_LOOK_QUICKSLOTS_AND_SAVED_GEAR), note = NOTE_MIDDLE,
        intro = GetString(FURYSARMORY_EXTRAS_THAT_GO_WITH_EACH_VARIATION),
        controls = {
            Switch(GetString(FURYSARMORY_SAVE_AND_PUT_BACK_MY_LOOK),
                GetString(FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_3),
                function() return A.SV().look == true end, function(v) A.SV().look = v end),
            Switch(GetString(FURYSARMORY_SAVE_AND_PUT_BACK_MY_QUICKSLOTS),
                GetString(FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_4),
                function() return A.SV().quick == true end, function(v) A.SV().quick = v end),
            Switch(GetString(FURYSARMORY_LOCK_SAVED_GEAR),
                GetString(FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A_2),
                function() return A.SV().lockSaved == true end,
                function(v) A.SV().lockSaved = v if v then A.LockSaved() end end),
            Switch(GetString(FURYSARMORY_MARK_SAVED_GEAR_IN_MY_BAG),
                GetString(FURYSARMORY_SAVED_PIECES_SHOW_A_SMALL_VIOLET),
                function() return A.SV().markSaved == true end,
                function(v) A.SV().markSaved = v A.MarksListen() A.RefreshMarks() end),
            Text(GetString(FURYSARMORY_IF_YOU_HAVE_AN_ADDON_THAT)),
        } }
end

local function StepTrips()
    return { title = GetString(FURYSARMORY_TRIPS_TO_THE_ARMORY), note = NOTE_MIDDLE,
        intro = GetString(FURYSARMORY_WHEN_A_VARIATION_NEEDS_ANOTHER_BASE),
        controls = {
            Switch(GetString(FURYSARMORY_AUTO_LOAD_THE_BASE_AT_THE),
                GetString(FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS_2),
                function() return A.SV().autoBase == true end,
                function(v) A.SV().autoBase = v A.AutoBaseListen() end),
            Switch(GetString(FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT),
                GetString(FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_AN_2),
                function() return A.SV().autoHelper == true end, function(v) A.SV().autoHelper = v end),
            Switch(GetString(FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT),
                GetString(FURYSARMORY_WHEN_THE_CHECKLIST_S_GEAR_STEP),
                function() return A.SV().autoBanker == true end, function(v) A.SV().autoBanker = v end),
            Text(GetString(FURYSARMORY_NEED_TO_BE_CURED_OF_VAMPIRE)),
        } }
end

local function StepShare()
    return { title = GetString(FURYSARMORY_SHARE_BUILDS_AND_USE_ESO_HUB),
        controls = {
            Box(GetString(FURYSARMORY_PICK_A_VARIATION_AND_CLICK_SHARE), nil, GetString(FURYSARMORY_SHARED_BUILDS)),
            Box(GetString(FURYSARMORY_ON_ESO_HUB_CLICK_COPY_TO), nil, GetString(FURYSARMORY_ESO_HUB_BUILDS)),
            Text(GetString(FURYSARMORY_YOU_CAN_ALSO_SEND_A_VARIATION)),
            OpenWindow(),
        } }
end

local function StepDone()
    local function Line(on, name) return ((on) and zo_strformat(GetString(FURYSARMORY_ON_4), tostring(name)) or zo_strformat(GetString(FURYSARMORY_OFF_4), tostring(name))) end
    return { title = GetString(FURYSARMORY_YOU_RE_SET), note = NOTE_LAST,
        controls = {
            Text(function()
                local lines = {
                    Line(A.IsOn(), "Fury's Armory Toolset"),
                    Line(A.Storage().on == true, GetString(FURYSARMORY_GEAR_IN_THE_BANK)),
                    Line(A.SV().sideBag == true, GetString(FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY)),
                    Line(A.SV().look == true, GetString(FURYSARMORY_LOOK_2)),
                    Line(A.SV().quick == true, GetString(FURYSARMORY_QUICKSLOTS_2)),
                    Line(A.SV().lockSaved == true, GetString(FURYSARMORY_LOCK_SAVED_GEAR)),
                    Line(A.SV().markSaved == true, GetString(FURYSARMORY_MARK_SAVED_GEAR)),
                    Line(A.SV().autoBase == true, GetString(FURYSARMORY_AUTO_LOAD_THE_BASE)),
                    Line(A.SV().autoHelper == true, GetString(FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT)),
                    Line(A.SV().autoBanker == true, GetString(FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT)),
                }
                return table.concat(lines, "\n")
            end),
            Text(GetString(FURYSARMORY_WANT_A_KEY_TO_OPEN_THE)),
            { type = "button", name = GetString(FURYSARMORY_OPEN_FURY_S_ARMORY_TOOLSET), width = "half", disabled = Off,
              tooltip = GetString(FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET),
              func = function() walk:Hide() A.ToggleWindow() end },
            { type = "button", name = GetString(FURYSARMORY_OPEN_SETTINGS), width = "half",
              tooltip = GetString(FURYSARMORY_OPENS_FURY_S_ARMORY_TOOLSET_SETTINGS),
              func = function() walk:Hide() A.OpenSettings() end },
            { type = "button", name = GetString(FURYSARMORY_VIDEO_TUTORIAL), width = "half",
              tooltip = GetString(FURYSARMORY_OPENS_THE_VIDEO_TUTORIAL_ON_YOUTUBE),
              -- Close the guide first, then ask the game to open the page (the game's question stays on top).
              func = function()
                  walk:Hide()
                  zo_callLater(function() RequestOpenUnsafeURL("https://youtube.com/live/IZMRIGZ4n1k") end, 200)
              end },
        } }
end

function A.HideWalkthrough()
    if walk then walk:Hide() end
end

function A.ShowWalkthrough()
    if not walk then
        walk = A.Theme.SettingsWindow(nil, {
            title = GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_START_HERE), version = A.version,
            steps = { StepWelcome(), StepBase(), StepPlan(), StepArmory(), StepFirst(), StepLoad(),
                StepStorage(), StepSets(), StepExtras(), StepTrips(), StepShare(), StepDone() },
        })
    end
    walk:Show(1)
end
