-- Fury's Armory Toolset: Start here, the first-time guide in LibFury's guide window.
--   Step 1 turns Fury's Armory Toolset on with your own click. Start here in the settings, /farmory start, and /farmory
--   while it is off open it. Nothing changes without a click.
local A = FurysArmory
local walk
local G   -- LibFury's guide parts; the theme is made after this file ran

local VIDEO_URL = "https://youtube.com/live/IZMRIGZ4n1k"
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall
-- Visit the hall the way the game's own house link does. JumpToSpecificHouse is for other people's
-- houses; for your own the game uses RequestJumpToHouse. VisitHouse picks the right one.

local function Off() return not A.IsOn() end

-- A switch on a field of the saved settings, the same field Fury's Armory Toolset settings uses.
local function Switch(name, hint, tooltip, get, set, suggested)
    return { type = "checkbox", name = GetString(name), hint = hint, tooltip = tooltip, suggested = suggested, disabled = Off,
             getFunc = get, setFunc = set }
end

-- Lines that carry their own numbers.
local function Steps(...)
    local lines = { ... }
    for i, line in ipairs(lines) do lines[i] = GetString(line) end
    return G.Text(table.concat(lines, "\n"), "TEXT")
end

local function OpenArmory()
    if FurysArmoryWindow:IsHidden() then A.ToggleWindow() end
end

-- The guide comes back on the same step when the Armory window closes.
local function OpenWindow()
    return { type = "button", name = SI_FURYSARMORY_OPEN_FURY_S_ARMORY_TOOLSET, disabled = Off, hint = SI_FURYSARMORY_SH4_5,
             tooltip = GetString(SI_FURYSARMORY_SH_OPEN_TIP),
             func = function() A.Theme.WalkAway(walk, OpenArmory, FurysArmoryWindow) end }
end

local function StepWelcome()
    return G.Welcome(SI_FURYSARMORY_WELCOME_TO_FURY_S_ARMORY_TOOLSET, SI_FURYSARMORY_SH1_IDEA,
        { SI_FURYSARMORY_SH1_2_1, SI_FURYSARMORY_SH1_2_2, SI_FURYSARMORY_SH1_2_3, SI_FURYSARMORY_SH1_2_4, SI_FURYSARMORY_SH1_2_5 },
        {
            { type = "checkbox", name = GetString(SI_FURYSARMORY_TURN_ON_FURY_S_ARMORY_TOOLSET), suggested = true,
              tooltip = GetString(SI_FURYSARMORY_OFF_IT_DOES_NOTHING_AT_ALL), hint = SI_FURYSARMORY_SH1_3,
              getFunc = function() return A.IsOn() end,
              setFunc = function(v) A.SetOn(v) walk:Refresh() end },
        })
end

local function StepWords()
    return { title = SI_FURYSARMORY_SH2_TITLE, idea = SI_FURYSARMORY_SH2_IDEA, controls = {
        G.Word(SI_FURYSARMORY_SH2_1),
        G.Word(SI_FURYSARMORY_SH2_2),
        G.Text(SI_FURYSARMORY_SH_WORDS_FREE),
        G.Know(SI_FURYSARMORY_SH2_4),
    } }
end

-- Which plan fits your armory slots: 1 = 2 slots, 2 = 4, 3 = 6, 4 = 10.
local function Tier()
    local slots = GetNumUnlockedArmoryBuilds()
    if slots >= 10 then
        return 4
    elseif slots >= 6 then
        return 3
    elseif slots >= 4 then
        return 2
    end
    return 1
end

local PLANS = { GetString(SI_FURYSARMORY_SH_PLAN_2), GetString(SI_FURYSARMORY_SH_PLAN_4),
    GetString(SI_FURYSARMORY_SH_PLAN_6), GetString(SI_FURYSARMORY_SH_PLAN_10) }

local SETUP_STEP = 3   -- where "Set up my bases" sits in the steps below
local function StepSetup()
    return { title = SI_FURYSARMORY_SH_SETUP_TITLE, idea = SI_FURYSARMORY_SH3_IDEA, controls = {
        Steps(SI_FURYSARMORY_SH_SETUP_1, SI_FURYSARMORY_SH_SETUP_2, SI_FURYSARMORY_SH_SETUP_3),
        G.Text(function()
            local slots = GetNumUnlockedArmoryBuilds()
            return zo_strformat(GetString((slots == 1) and SI_FURYSARMORY_SH_PLAN_SLOT or SI_FURYSARMORY_SH_PLAN_SLOTS), slots)
                .. " " .. zo_strformat(GetString(SI_FURYSARMORY_SH3_2), PLANS[Tier()])
        end),
        { type = "button", name = SI_FURYSARMORY_SETUP_TITLE, disabled = Off, hint = SI_FURYSARMORY_SH3_3,
          tooltip = GetString(SI_FURYSARMORY_SETUP_STARTHERE_TIP),
          func = function()
              -- The guide closes this window; it comes back when the guide closes
              A.walkBack = SETUP_STEP
              A.ShowSetup()
          end },
        { type = "button", name = SI_FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL, hint = SI_FURYSARMORY_SH3_4,
          tooltip = GetString(SI_FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL_2),
          func = function() HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER) end },
        G.Know(SI_FURYSARMORY_SH3_5),
    } }
end

local function StepBuilds()
    return { title = SI_FURYSARMORY_SH4_TITLE, idea = SI_FURYSARMORY_SH4_IDEA, controls = {
        G.Text(SI_FURYSARMORY_SH4_1),
        G.List(SI_FURYSARMORY_SH4_2_1, SI_FURYSARMORY_SH4_2_2, SI_FURYSARMORY_SH4_2_3),
        G.Text(SI_FURYSARMORY_SH4_3),
        Steps(SI_FURYSARMORY_SH_LOAD_1, SI_FURYSARMORY_N2_CLICK_LOAD_OR_DOUBLE_CLICK, SI_FURYSARMORY_SH_LOAD_3),
        OpenWindow(),
        G.Know(SI_FURYSARMORY_SH4_6),
    } }
end

local function StepGear()
    return { title = SI_FURYSARMORY_SH5_TITLE, idea = SI_FURYSARMORY_SH5_IDEA, controls = {
        Switch(SI_FURYSARMORY_LOCK_SAVED_GEAR, SI_FURYSARMORY_SH5_1,
            GetString(SI_FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A_2) .. "\n" .. GetString(SI_FURYSARMORY_IF_YOU_HAVE_AN_ADDON_THAT),
            function() return A.SV().lockSaved == true end,
            function(v)
                A.SV().lockSaved = v
                if v then A.LockSaved() end
            end, true),
        Switch(SI_FURYSARMORY_AUTO_LOAD_THE_BASE_AT_THE, SI_FURYSARMORY_SH5_2, GetString(SI_FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS_2),
            function() return A.SV().autoBase == true end,
            function(v) A.SV().autoBase = v A.AutoBaseListen() end, true),
        Switch(SI_FURYSARMORY_TM_SETTING_BOX, SI_FURYSARMORY_SH5_3, GetString(SI_FURYSARMORY_TM_SETTING_TIP),
            function() return A.SV().transmute == true end,
            function(v) A.SV().transmute = v A.TransmuteListen() end, true),
        Switch(SI_FURYSARMORY_USE_THE_BANK_AND_STORAGE_CHESTS, SI_FURYSARMORY_SH5_4, GetString(SI_FURYSARMORY_SH_BANK_TIP),
            function() return A.Storage().on == true end, function(v) A.SetStorage(v) end),
        Switch(SI_FURYSARMORY_MARK_SAVED_GEAR_IN_MY_BAG, SI_FURYSARMORY_SH5_5, GetString(SI_FURYSARMORY_SAVED_PIECES_SHOW_A_SMALL_VIOLET),
            function() return A.SV().markSaved == true end,
            function(v) A.SV().markSaved = v A.MarksListen() A.RefreshMarks() end),
    } }
end

local function StepMore()
    return { title = SI_FURYSARMORY_SH6_TITLE, idea = SI_FURYSARMORY_SH6_IDEA, controls = {
        G.Know(SI_FURYSARMORY_SH6_1),
        G.Know(SI_FURYSARMORY_SH6_2),
        G.Know(SI_FURYSARMORY_SH6_3),
        Switch(SI_FURYSARMORY_SAVE_AND_PUT_BACK_MY_LOOK, SI_FURYSARMORY_SH6_4, GetString(SI_FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_3),
            function() return A.SV().look == true end, function(v) A.SV().look = v end),
        Switch(SI_FURYSARMORY_SAVE_AND_PUT_BACK_MY_QUICKSLOTS, SI_FURYSARMORY_SH6_5,
            GetString(SI_FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_4),
            function() return A.SV().quick == true end, function(v) A.SV().quick = v end),
        OpenWindow(),
    } }
end

-- Every feature with a switch, also the ones this guide leaves to the settings.
local function RecapRows()
    local function Row(on, label) return { on = on == true, label = label } end
    local sv = A.SV()
    return {
        Row(A.IsOn(), "Fury's Armory Toolset"),
        Row(sv.autoBase, SI_FURYSARMORY_AUTO_LOAD_THE_BASE),
        Row(sv.autoHelper, SI_FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT),
        Row(A.Storage().on, SI_FURYSARMORY_GEAR_IN_THE_BANK),
        Row(sv.autoBanker, SI_FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT),
        Row(LibFury.Gear.Opts().bagSide, SI_FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY),
        Row(sv.transmute, SI_FURYSARMORY_TM_SETTING_BOX),
        Row(sv.look, SI_LIBFURY_W_LOOK),
        Row(sv.quick, SI_FURYSARMORY_QUICKSLOTS_2),
        Row(sv.lockSaved, SI_FURYSARMORY_LOCK_SAVED_GEAR),
        Row(sv.markSaved, SI_FURYSARMORY_MARK_SAVED_GEAR),
    }
end

local function StepDone()
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_LIBFURY_SH_GOOD_WORK, controls = {
        { type = "recap", rows = RecapRows },
        G.Remember(SI_FURYSARMORY_SH7_2_1, SI_FURYSARMORY_SH7_2_2, SI_FURYSARMORY_SH7_2_3),
        OpenWindow(),
        { type = "button", name = SI_LIBFURY_W_OPEN_SETTINGS, hint = SI_FURYSARMORY_SH7_4,
          func = function() walk:Hide() A.OpenSettings() end },
    } }
end

function A.HideWalkthrough()
    if not walk then return end
    walk.away = nil   -- it does not come back by itself either
    walk:Hide()
end

function A.ShowWalkthrough(step)
    if not walk then
        G = A.Theme.Guide
        walk = A.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSARMORY_FURY_S_ARMORY_TOOLSET_START_HERE), version = A.version,
            dots = true, video = VIDEO_URL,
            steps = { StepWelcome(), StepWords(), StepSetup(), StepBuilds(), StepGear(), StepMore(), StepDone() },
        })
    end
    -- Seen on this character, so the first open of the window doesn't bring it up again
    A.Char().startShown = true
    walk:Show(step or 1)
end
