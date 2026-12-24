-- Fury's Armory Toolset: Start here (2026.12.15.27), the first-time guide in LibFury's guide window.
--   Step 1 turns Fury's Armory Toolset on with your own click (Albert: "ask if you want to turn on Fury's
--   Armory and do it as the first step"). Start here in the settings, /farmory start, and /farmory
--   while it is off open it. Nothing changes without a click.
-- 2026.12.18.01: rewritten in plain words, one idea per step, and now covers every part: loading,
--   Undo and Update, favorites, gear storage, gear sets and groups, look and quickslots, saved gear
--   locks, armory trips (auto load, armory assistant), shared builds and ESO-Hub. The switches are
--   the same saved settings as Fury's Armory Toolset settings.
-- 2026.12.21.38 (Albert, Start here review): the order a new player meets things. 12 steps: welcome,
--   base and variation, Set up my bases (with your own plan only), first build (icon view), loading
--   (Skip, Undo, Update, favorites), another base (auto load, armory assistant, Save as a new base),
--   gear in the bank (Keep in: Bag or Bank, banker assistant, side window), gear sets (From what I
--   wear first), missing gear (Missing gear list, help at the transmute station), extras (look,
--   quickslots, role, locks, marks), sharing and ESO-Hub, and the on/off list.
local A = FurysArmory
local walk

local NOTE_FIRST = GetString(SI_FURYSARMORY_THIS_GUIDE_SHOWS_YOU_EVERY_PART)
local NOTE_MIDDLE = GetString(SI_FURYSARMORY_EVERY_SWITCH_HERE_IS_ALSO_IN)
local NOTE_LAST = GetString(SI_FURYSARMORY_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)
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
    return { type = "button", name = GetString(SI_FURYSARMORY_OPEN_FURY_S_ARMORY_TOOLSET), width = "half", disabled = Off,
             tooltip = GetString(SI_FURYSARMORY_SH_OPEN_TIP),
             func = function() A.ToggleWindow() end }
end

local function StepWelcome()
    return { title = GetString(SI_FURYSARMORY_WELCOME_TO_FURY_S_ARMORY_TOOLSET), note = NOTE_FIRST,
        intro = GetString(SI_FURYSARMORY_THE_GAME_S_ARMORY_HAS_ONLY),
        controls = {
            Text(GetString(SI_FURYSARMORY_IT_STARTS_TURNED_OFF_WHILE_IT)),
            { type = "checkbox", name = GetString(SI_FURYSARMORY_TURN_ON_FURY_S_ARMORY_TOOLSET), suggested = true,
              tooltip = GetString(SI_FURYSARMORY_OFF_IT_DOES_NOTHING_AT_ALL),
              getFunc = function() return A.IsOn() end,
              setFunc = function(v) A.SetOn(v) if walk then walk:Refresh() end end },
        } }
end

local function StepBase()
    return { title = GetString(SI_FURYSARMORY_SH_WORDS_TITLE),
        controls = {
            Box(GetString(SI_FURYSARMORY_SH_WORDS_BASE), nil, GetString(SI_FURYSARMORY_BASE_3)),
            Box(GetString(SI_FURYSARMORY_SH_WORDS_VAR), nil, GetString(SI_FURYSARMORY_VARIATION_2)),
            Text(GetString(SI_FURYSARMORY_SH_WORDS_FREE)),
            Box(GetString(SI_FURYSARMORY_SH_WORDS_ZERO), "good"),
        } }
end

-- Which plan fits your armory slots: 1 = 2 slots, 2 = 4, 3 = 6, 4 = 10.
local function Tier()
    local slots = GetNumUnlockedArmoryBuilds()
    if slots >= 10 then return 4 elseif slots >= 6 then return 3 elseif slots >= 4 then return 2 end
    return 1
end

local PLANS = { GetString(SI_FURYSARMORY_SH_PLAN_2), GetString(SI_FURYSARMORY_SH_PLAN_4),
    GetString(SI_FURYSARMORY_SH_PLAN_6), GetString(SI_FURYSARMORY_SH_PLAN_10) }

-- 2026.12.21.38: Set up my bases leads (it backs up the armory and makes the variations itself), and
-- only your own plan shows, as one live line.
local SETUP_STEP = 3   -- where "Set up my bases" sits in the steps below
local function StepSetup()
    return { title = GetString(SI_FURYSARMORY_SH_SETUP_TITLE),
        intro = GetString(SI_FURYSARMORY_SH_SETUP_INTRO),
        controls = {
            Text(GetString(SI_FURYSARMORY_SH_SETUP_1)),
            Text(GetString(SI_FURYSARMORY_SH_SETUP_2)),
            Text(GetString(SI_FURYSARMORY_SH_SETUP_3)),
            Box(function()
                local slots = GetNumUnlockedArmoryBuilds()
                return zo_strformat(GetString((slots == 1) and SI_FURYSARMORY_SH_PLAN_SLOT or SI_FURYSARMORY_SH_PLAN_SLOTS), slots)
                    .. " " .. PLANS[Tier()]
            end, "accent", GetString(SI_FURYSARMORY_SH_PLAN_TITLE)),
            { type = "button", name = GetString(SI_FURYSARMORY_SETUP_TITLE), width = "half", disabled = Off,
              tooltip = GetString(SI_FURYSARMORY_SETUP_STARTHERE_TIP),
              func = function()
                  -- 2026.12.21.57 (Albert: "it doesn't send you back to the start here window"):
                  -- the guide closes this window; it comes back when the guide closes
                  A.walkBack = SETUP_STEP
                  A.ShowSetup()
              end },
            { type = "button", name = GetString(SI_FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL), width = "half",
              tooltip = GetString(SI_FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL_2),
              func = function() HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER) end },
            Text(GetString(SI_FURYSARMORY_SH_SETUP_LATER)),
        } }
end

local function StepFirst()
    return { title = GetString(SI_FURYSARMORY_SH_FIRST_TITLE),
        controls = {
            Text(GetString(SI_FURYSARMORY_N1_SET_UP_YOUR_CHARACTER_THE)),
            Text(GetString(SI_FURYSARMORY_N2_CLICK_OPEN_FURY_S_ARMORY)),
            Text(GetString(SI_FURYSARMORY_N3_CLICK_SAVE_NEW_AND_GIVE)),
            OpenWindow(),
            Box(GetString(SI_FURYSARMORY_SH_FIRST_ICONS), "good"),
        } }
end

local function StepLoad()
    return { title = GetString(SI_FURYSARMORY_SH_LOAD_TITLE),
        controls = {
            Text(GetString(SI_FURYSARMORY_SH_LOAD_1)),
            Text(GetString(SI_FURYSARMORY_N2_CLICK_LOAD_OR_DOUBLE_CLICK)),
            Text(GetString(SI_FURYSARMORY_SH_LOAD_3)),
            Box(GetString(SI_FURYSARMORY_SH_LOAD_SKIP), "good"),
            Text(GetString(SI_FURYSARMORY_SH_LOAD_AFTER)),
            OpenWindow(),
        } }
end

local function StepTrips()
    return { title = GetString(SI_FURYSARMORY_SH_TRIPS_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSARMORY_SH_TRIPS_INTRO),
        controls = {
            Switch(GetString(SI_FURYSARMORY_AUTO_LOAD_THE_BASE_AT_THE),
                GetString(SI_FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS_2),
                function() return A.SV().autoBase == true end,
                function(v) A.SV().autoBase = v A.AutoBaseListen() end, true),
            Switch(GetString(SI_FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT),
                GetString(SI_FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_AN_2),
                function() return A.SV().autoHelper == true end, function(v) A.SV().autoHelper = v end),
            Text(GetString(SI_FURYSARMORY_SH_TRIPS_NEWBASE)),
        } }
end

local function StepStorage()
    return { title = GetString(SI_FURYSARMORY_SH_BANK_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSARMORY_SH_BANK_INTRO),
        controls = {
            Switch(GetString(SI_FURYSARMORY_USE_THE_BANK_AND_STORAGE_CHESTS),
                GetString(SI_FURYSARMORY_SH_BANK_TIP),
                function() return A.Storage().on == true end, function(v) A.SetStorage(v) end),
            Text(GetString(SI_FURYSARMORY_SH_BANK_KEEP)),
            Switch(GetString(SI_FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT),
                GetString(SI_FURYSARMORY_WHEN_THE_CHECKLIST_S_GEAR_STEP),
                function() return A.SV().autoBanker == true end, function(v) A.SV().autoBanker = v end),
            Switch(GetString(SI_FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY),
                GetString(SI_FURYSARMORY_A_SMALL_FURY_S_ARMORY_TOOLSET_2),
                function() return LibFury.Gear.Opts().bagSide == true end,
                function(v) LibFury.Gear.SetOpt("bagSide", v) end),
            Text(GetString(SI_FURYSARMORY_SH_BANK_MORE)),
        } }
end

local function StepSets()
    return { title = GetString(SI_FURYSARMORY_GEAR_SETS_2),
        intro = GetString(SI_FURYSARMORY_WANT_TO_SWAP_JUST_ONE_SET),
        controls = {
            Text(GetString(SI_FURYSARMORY_SH_SETS_1)),
            Text(GetString(SI_FURYSARMORY_SH_SETS_2)),
            Text(GetString(SI_FURYSARMORY_SH_SETS_MORE)),
            OpenWindow(),
        } }
end

-- 2026.12.21.38: the missing gear help of 2026.12.21 (Missing gear list, the transmute window).
local function StepMissing()
    return { title = GetString(SI_FURYSARMORY_SH_MISSING_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSARMORY_SH_MISSING_INTRO),
        controls = {
            Text(GetString(SI_FURYSARMORY_SH_MISSING_1)),
            Text(GetString(SI_FURYSARMORY_SH_MISSING_2)),
            Switch(GetString(SI_FURYSARMORY_TM_SETTING_BOX),
                GetString(SI_FURYSARMORY_TM_SETTING_TIP),
                function() return A.SV().transmute == true end,
                function(v) A.SV().transmute = v A.TransmuteListen() end, true),
            Box(GetString(SI_FURYSARMORY_SH_MISSING_MORE), nil, GetString(SI_FURYSARMORY_SH_MORE_TITLE)),
        } }
end

local function StepExtras()
    return { title = GetString(SI_FURYSARMORY_SH_EXTRAS_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSARMORY_SH_EXTRAS_INTRO),
        controls = {
            Switch(GetString(SI_FURYSARMORY_SAVE_AND_PUT_BACK_MY_LOOK),
                GetString(SI_FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_3),
                function() return A.SV().look == true end, function(v) A.SV().look = v end),
            Switch(GetString(SI_FURYSARMORY_SAVE_AND_PUT_BACK_MY_QUICKSLOTS),
                GetString(SI_FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_4),
                function() return A.SV().quick == true end, function(v) A.SV().quick = v end),
            Text(GetString(SI_FURYSARMORY_SH_EXTRAS_GEAR)),
            Switch(GetString(SI_FURYSARMORY_LOCK_SAVED_GEAR),
                GetString(SI_FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A_2),
                function() return A.SV().lockSaved == true end,
                function(v) A.SV().lockSaved = v if v then A.LockSaved() end end, true),
            Switch(GetString(SI_FURYSARMORY_MARK_SAVED_GEAR_IN_MY_BAG),
                GetString(SI_FURYSARMORY_SAVED_PIECES_SHOW_A_SMALL_VIOLET),
                function() return A.SV().markSaved == true end,
                function(v) A.SV().markSaved = v A.MarksListen() A.RefreshMarks() end),
            Text(GetString(SI_FURYSARMORY_IF_YOU_HAVE_AN_ADDON_THAT)),
        } }
end

local function StepShare()
    return { title = GetString(SI_FURYSARMORY_SH_SHARE_TITLE),
        controls = {
            Box(GetString(SI_FURYSARMORY_SH_SHARE_TEXT), nil, GetString(SI_FURYSARMORY_SHARED_BUILDS)),
            Box(GetString(SI_FURYSARMORY_SH_HUB_TEXT), nil, GetString(SI_FURYSARMORY_ESO_HUB_BUILDS)),
            OpenWindow(),
        } }
end

local function StepDone()
    local function Line(on, name) return ((on) and zo_strformat(GetString(SI_FURYSARMORY_ON_4), tostring(name)) or zo_strformat(GetString(SI_FURYSARMORY_OFF_4), tostring(name))) end
    return { title = GetString(SI_LIBFURY_W_YOURE_SET), note = NOTE_LAST,
        controls = {
            Text(function()
                local lines = {
                    Line(A.IsOn(), "Fury's Armory Toolset"),
                    Line(A.SV().autoBase == true, GetString(SI_FURYSARMORY_AUTO_LOAD_THE_BASE)),
                    Line(A.SV().autoHelper == true, GetString(SI_FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT)),
                    Line(A.Storage().on == true, GetString(SI_FURYSARMORY_GEAR_IN_THE_BANK)),
                    Line(A.SV().autoBanker == true, GetString(SI_FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT)),
                    Line(LibFury.Gear.Opts().bagSide == true, GetString(SI_FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY)),
                    Line(A.SV().transmute == true, GetString(SI_FURYSARMORY_TM_SETTING_BOX)),
                    Line(A.SV().look == true, GetString(SI_LIBFURY_W_LOOK)),
                    Line(A.SV().quick == true, GetString(SI_FURYSARMORY_QUICKSLOTS_2)),
                    Line(A.SV().lockSaved == true, GetString(SI_FURYSARMORY_LOCK_SAVED_GEAR)),
                    Line(A.SV().markSaved == true, GetString(SI_FURYSARMORY_MARK_SAVED_GEAR)),
                }
                return table.concat(lines, "\n")
            end),
            Text(GetString(SI_FURYSARMORY_WANT_A_KEY_TO_OPEN_THE)),
            { type = "button", name = GetString(SI_FURYSARMORY_OPEN_FURY_S_ARMORY_TOOLSET), width = "half", disabled = Off,
              tooltip = GetString(SI_FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET),
              func = function() walk:Hide() A.ToggleWindow() end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(SI_FURYSARMORY_OPENS_FURY_S_ARMORY_TOOLSET_SETTINGS),
              func = function() walk:Hide() A.OpenSettings() end },
            { type = "button", name = GetString(SI_LIBFURY_W_VIDEO_TUTORIAL), width = "half",
              tooltip = GetString(SI_FURYSARMORY_OPENS_THE_VIDEO_TUTORIAL_ON_YOUTUBE),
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

function A.ShowWalkthrough(step)
    if not walk then
        walk = A.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSARMORY_FURY_S_ARMORY_TOOLSET_START_HERE), version = A.version,
            steps = { StepWelcome(), StepBase(), StepSetup(), StepFirst(), StepLoad(), StepTrips(),
                StepStorage(), StepSets(), StepMissing(), StepExtras(), StepShare(), StepDone() },
        })
    end
    -- 2026.12.21.56: seen on this character, so the first open of the window doesn't bring it up again
    A.Char().startShown = true
    walk:Show(step or 1)
end
