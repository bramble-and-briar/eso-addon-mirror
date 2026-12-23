-- Fury's Tank Toolset
-- Tools for tanks, each one a switch on the settings page. Every switch starts turned off, so
-- the addon does nothing until you pick what you want.
--
-- Features so far:
--   Crosshair.lua  a warning on the crosshair when your target isn't taunted
--   Meter.lua      a small meter: resistances (with the cap), block, stamina and magicka regen
--   Taunts.lua     a list of the mobs you taunted, with time left, taunt counter and immunity
--   Mini.lua       a small box with live fight numbers
--   MissedBlocks.lua  counts the big hits you took without blocking
--   FightDetails.lua  the deeper fight tables and graph on the tank page
--   Page.lua       the tank page: mitigation, caps, effective health, buffs, fight summary
--   Timers.lua     time left on your debuffs on the boss, and your proc sets' cooldowns
--   Warn.lua       a big Block / Dodge / Interrupt word when the game gives that combat tip

FurysTankTools = {}
local TT = FurysTankTools

TT.name    = "FurysTankTools"
TT.title   = "Fury's Tank Toolset"
TT.version = "2026.12.22.02"

-- The fight is read through LibFury's shared reader (LibFury.Fight): Fury's role toolsets ask the
-- game once between them. A handler keeps the game event's own shape (event code first). `keep`
-- is an optional list of ACTION_RESULT values: other results of the feed are dropped here.
function TT.Feed(owner, feed, handler, keep)
    if not keep then
        LibFury.Fight.On(owner, feed, function(...) handler(nil, ...) end)
        return
    end
    local wanted = {}
    for _, result in ipairs(keep) do wanted[result] = true end
    LibFury.Fight.On(owner, feed, function(result, ...)
        if wanted[result] then handler(nil, result, ...) end
    end)
end
function TT.FeedOff(owner, feed) LibFury.Fight.Off(owner, feed) end
-- Your own death and revive only (the shared feed carries every unit's).
function TT.FeedPlayerDeath(owner, handler)
    LibFury.Fight.On(owner, "death", function(unitTag, isDead)
        if unitTag == "player" then handler(nil, unitTag, isDead) end
    end)
end

-- Everything a new install starts with. Every feature is off.
local defaults = {
    welcomed = false,          -- the one-time welcome line was shown
    moving = false,            -- the crosshair icon and the meter can be dragged (not saved on purpose: see OnAddOnLoaded)

    -- Crosshair warning
    crossOn = false,           -- show the warning when your target isn't taunted
    crossTankOnly = false,     -- only while your group role is Tank
    crossShape = "shield",     -- "shield", "warning" or "square"
    crossSize = 40,
    crossColor = { 1, 0.25, 0.3, 1 },
    crossX = 0, crossY = -70,  -- offset from the middle of the screen

    -- Meter
    meterResist = false,       -- physical and spell resistance, colored against the cap
    meterExtra = false,        -- max health and critical resistance
    meterInventory = false,    -- also show the meter on the inventory screen
    meterBlock = false,        -- block mitigation and block cost
    meterMitigation = false,   -- damage stopped and the 100k hit, not blocking / blocking
    meterRegen = false,        -- stamina and magicka regen, red at 0
    meterWatchBar = false,     -- also call regen stopped when the bar isn't filling
    meterHide = {},            -- lines turned off one by one (key = true), inside the parts that are on
    meterCombatOnly = false,   -- hide the meter outside combat
    meterTankOnly = false,     -- show the meter only while your group role is Tank
    meterBg = true,            -- dark background behind the meter
    meterScale = 100,
    meterX = 0, meterY = 200,  -- offset from the middle of the screen

    -- Taunt list
    listOn = false,            -- one row per mob you taunted
    listPriority = false,      -- only bosses and big adds
    listMax = 6,               -- most rows shown
    tauntStolenBlue = false,   -- 1.0.15: a taunt another tank took flashes blue ("Taken") instead of red
    listAreaReady = false,     -- 2026.12.17.02: "N ready for area taunt" in the list's title
    listOthers = false,        -- 2026.12.21.05: a row for each mob another tank holds
    areaSoundOn = false,       -- 2026.12.21.05: a sound when 3 or more mobs are ready for an area taunt
    tauntIdsLearned = {},      -- 2026.12.17.02: taunt effect ids learned in game (area taunts)
    tauntSkillIds = {},        -- 2026.12.22.01: ability ids of your skills that proved to taunt
    tauntSoundOn = false,      -- a sound when one of your taunts has 5 seconds left
    tauntSound = "DUEL_BOUNDARY_WARNING",   -- which game sound (a key of the game's SOUNDS list)
    listX = -560, listY = -60, -- top left corner, from the middle of the screen

    -- Battle Box
    miniOn = false,            -- the small box with live fight numbers
    miniHide = {},             -- Battle Box lines turned off one by one (key = true)
    miniDebuffs = false,       -- debuff uptimes on your target in the Battle Box
    miniCombatOnly = false,    -- hide it outside combat
    miniBossOnly = false,      -- with miniCombatOnly: only in boss fights
    miniTankOnly = false,      -- show it only while your group role is Tank
    miniMissed = false,        -- the missed-blocks line in the Battle Box

    -- Timers box (2026.12.17.01)
    timersOn = false,          -- the box
    timersBoss = true,         -- part: your debuffs on the boss, and Off Balance
    timersSets = true,         -- part: your proc sets' cooldowns
    timersArea = false,        -- 2026.12.21.05 part: area taunt (how many mobs are ready, or when the next is)
    timersSynergies = false,   -- 2026.12.21.05 part: when each synergy you took can be taken again
    timersCombatOnly = true,   -- only in combat
    timersTankOnly = false,    -- only while your group role is Tank
    timersScale = 100,
    timersX = -560, timersY = 140,   -- top left corner, from the middle of the screen

    -- Combat warning (2026.12.17.01)
    warnOn = false,            -- a big word when the game gives a combat tip
    warnSize = 100,            -- %
    warnSound = "ACTIVE_COMBAT_TIP_SHOWN",   -- a key of the game's SOUNDS list, or "none"
    warnTimes = 1,             -- how many times the sound plays (1-3)
    warnX = 0, warnY = 120,    -- middle, from the middle of the screen

    -- After a fight (for the meter and the Battle Box when they show only in combat)
    afterFight = "hide",       -- "hide" right away, "minutes" for afterMinutes, "click" until closed
    afterMinutes = 3,

    -- Missed blocks
    missPercent = 30,          -- a hit counts as big above this % of max health (set at fight start)
    miniScale = 100,
    miniX = 300, miniY = 200,  -- offset from the middle of the screen

    -- Tank page
    pagePinned = false,        -- the page stays on the game screen instead of opening like a menu
    fightOn = false,           -- track fights for the page (last target's debuffs, taunt summary)
    fightTankOnly = false,     -- track fights only while your group role is Tank
    fightOffPvP = false,       -- no fight tracking in Cyrodil, Imperial City and battlegrounds
    namesAs = "account",       -- players on the tank page by "account" (@name, 1.0.22 default) or "character"

    -- Fights on the tank page (saving is by hand with the Save button)
    fights = {},               -- fights saved by hand, newest first (up to 50, kept until deleted)
    holdBoss = false,          -- hold the last boss fight until the next one
    -- lastBoss: that fight (nil until there is one)
    autoOn = false,            -- also keep the last few fights
    autoBossOnly = true,       -- ... only boss fights (false: all fights)
    autoMax = 10,              -- how many
    autoMinSeconds = 15,       -- leave out fights shorter than this (all fights)
    autoFights = {},           -- those fights, newest first
    -- compare: the numbers saved with "Save for compare" (nil until saved)
}

local sv
-- The saved file's main table: the settings every character shares. A character that picked
-- "This character only" has its own copy in shared.charSettings[character id], and sv is that
-- copy; otherwise sv is this table.
local shared

function TT.SV()
    return sv
end

------------------------------------------------------------------------------
-- All characters or this character only. The choice is made per character. A change reloads the
-- UI (after a confirm pop-up), so every part of the addon picks up the other settings.
------------------------------------------------------------------------------
-- Keys that are not settings: the per-character copies themselves, the saved-file version, and
-- "moving" (never saved on purpose).
local NOT_COPIED = { charSettings = true, version = true, dataVersion = true, moving = true }

local function DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = DeepCopy(inner) end
    return copy
end

local sharedRaw   -- the real table behind `shared` (set when the settings load)

-- A copy of every setting in `source` (places, switches, saved fights, everything).
local function CopySettings(source)
    local copy = {}
    for key, value in pairs(source) do
        if not NOT_COPIED[key] then copy[key] = DeepCopy(value) end
    end
    return copy
end

function TT.IsPerCharacter()
    return sv ~= shared
end

local function RefreshSettingsPanel()
    CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", TT.settingsPanel)
end

-- perChar true: this character gets its own copy, starting from the shared settings.
-- perChar false: this character goes back to the shared settings; its own copy is removed.
function TT.SetPerCharacter(perChar)
    if perChar == nil or perChar == TT.IsPerCharacter() then
        RefreshSettingsPanel()
        return
    end
    local id = GetCurrentCharacterId()
    if perChar then
        TT.Theme.Confirm(GetString(SI_FURYSTANKTOOLS_THIS_CHARACTER_ONLY),
            GetString(SI_FURYSTANKTOOLS_THIS_CHARACTER_GETS_ITS_OWN_TANK),
            GetString(SI_FURYSTANKTOOLS_SWITCH_AND_RELOAD),
            function()
                shared.charSettings = shared.charSettings or {}
                shared.charSettings[id] = CopySettings(sharedRaw)
                ReloadUI("ingame")
            end,
            RefreshSettingsPanel)
    else
        TT.Theme.Confirm(GetString(SI_FURYSTANKTOOLS_ALL_CHARACTERS),
            GetString(SI_FURYSTANKTOOLS_THIS_CHARACTER_GOES_BACK_TO_THE),
            GetString(SI_FURYSTANKTOOLS_SWITCH_AND_RELOAD),
            function()
                if shared.charSettings then
                    shared.charSettings[id] = nil
                    if next(shared.charSettings) == nil then shared.charSettings = nil end
                end
                ReloadUI("ingame")
            end,
            RefreshSettingsPanel)
    end
end

-- This character's own settings become the shared settings too. Characters on the shared
-- settings get them at their next login or reload; characters with their own keep theirs.
function TT.CopyToAllCharacters()
    if not TT.IsPerCharacter() then return end
    TT.Theme.Confirm(GetString(SI_FURYSTANKTOOLS_COPY_TO_ALL_CHARACTERS),
        GetString(SI_FURYSTANKTOOLS_YOUR_CHARACTERS_THAT_USE_THE_SHARED),
        GetString(SI_UI_ERROR_COPY),
        function()
            local gone = {}
            for key in pairs(sharedRaw) do
                if not NOT_COPIED[key] and sv[key] == nil then gone[#gone + 1] = key end
            end
            for _, key in ipairs(gone) do shared[key] = nil
            end
            for key, value in pairs(CopySettings(sv)) do shared[key] = value end
            TT.Msg(GetString(SI_FURYSTANKTOOLS_COPIED_YOUR_CHARACTERS_ON_THE_SHARED))
        end)
end

function TT.Msg(text)
    TT.Theme.Chat(text)
end
local Say = TT.Msg

------------------------------------------------------------------------------
-- Moving the crosshair icon, the meter, the Battle Box and the taunt list. While moving, all show
-- all the time so you can drag them; nothing is saved about it, so a reload always starts locked.
-- 2026.12.12.01: one shared "Move my windows" screen for every Fury addon (LibFury), so these
-- unlock together with the windows of your other Fury addons. Done or Esc locks them.
------------------------------------------------------------------------------
function TT.SetMoving(on)
    sv.moving = on
    TT.RefreshCrosshair()
    TT.RefreshMeter()
    TT.RefreshTaunts()
    TT.RefreshMini()
    TT.RefreshTimers()
    TT.RefreshWarn()
end

-- back: what runs after Done or Esc (the settings button reopens the settings)
function TT.StartMoving(back)
    TT.Theme.StartMoving(back)
end

-- /ftank move and the key: start the move screen, or end it (as Done does)
function TT.ToggleMove()
    if TT.Theme.IsMoving() then
        TT.Theme.StopMoving()
    else
        TT.StartMoving()
    end
end

function TT.ResetPlaces()
    sv.crossX, sv.crossY = defaults.crossX, defaults.crossY
    sv.meterX, sv.meterY = defaults.meterX, defaults.meterY
    sv.listX, sv.listY = defaults.listX, defaults.listY
    TT.RefreshCrosshair()
    TT.RefreshMeter()
    sv.miniX, sv.miniY = defaults.miniX, defaults.miniY
    sv.timersX, sv.timersY = defaults.timersX, defaults.timersY
    sv.warnX, sv.warnY = defaults.warnX, defaults.warnY
    TT.RefreshTaunts()
    TT.RefreshMini()
    TT.RefreshTimers()
    TT.RefreshWarn()
    Say(GetString(SI_FURYSTANKTOOLS_THE_CROSSHAIR_ICON_THE_METER_THE))
end

------------------------------------------------------------------------------
-- After a fight: the meter and the Battle Box (when set to show only in combat) can stay up for a
-- few minutes after the fight, or until you close them. A new fight always brings them back.
------------------------------------------------------------------------------
local held = false        -- the boxes stay up although the fight is over
local holdToken = 0       -- makes an older timer do nothing

function TT.BoxesHeld()
    return held
end

local function RefreshBoxes()
    TT.RefreshMeter()
    TT.RefreshMini()
end

function TT.CloseBoxes()
    if not held then return end
    held = false
    holdToken = holdToken + 1
    RefreshBoxes()
end

local function OnBoxesCombat(_, inCombat)
    holdToken = holdToken + 1
    if inCombat or sv.afterFight == "hide" then
        held = false
    else
        held = true
        if sv.afterFight == "minutes" then
            local token = holdToken
            zo_callLater(function()
                if token == holdToken and held then
                    held = false
                    RefreshBoxes()
                end
            end, sv.afterMinutes * 60000)
        end
    end
    RefreshBoxes()
end

-- 1.0.27: this only listens while it can matter: the meter or the Battle Box is on and set to
-- show only in combat. Before, it listened at every fight start and end with everything off.
local afterFightOn = false
function TT.WatchAfterFight()
    local want = (TT.MeterPartsOn() and sv.meterCombatOnly) or (sv.miniOn and sv.miniCombatOnly)
    want = want == true
    if want == afterFightOn then return end
    afterFightOn = want
    if want then
        TT.Feed(TT.name .. "AfterFight", "combat", OnBoxesCombat)
    else
        TT.FeedOff(TT.name .. "AfterFight", "combat")
        held = false
        holdToken = holdToken + 1
    end
end

-- A small X just above a box's top right corner. It shows only while the box is staying up after
-- a fight. Clicking it puts the meter and the Battle Box away until the next fight.
function TT.AddCloseX(box, name)
    local x = WINDOW_MANAGER:CreateControl(name, box, CT_LABEL)
    x:SetFont(TT.Theme.Font(LibFury.FONT_16))
    x:SetText("X")
    x:SetColor(TT.Theme.VIOLET:UnpackRGBA())
    x:SetAnchor(BOTTOMRIGHT, box, TOPRIGHT, -2, -1)
    x:SetMouseEnabled(true)
    x:SetHidden(true)
    x:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then TT.CloseBoxes() end
    end)
    TT.Theme.Tip(x, GetString(SI_FURYSTANKTOOLS_PUT_THE_METER_AND_THE_BATTLE))
    return x
end

-- Whether that X shows now.
function TT.CloseXShown()
    return held and not sv.moving and not IsUnitInCombat("player")
end

------------------------------------------------------------------------------
-- Start here: the one window of this addon. Its title carries the version and its gear opens
-- the settings.
------------------------------------------------------------------------------
local START_INTRO = GetString(SI_FURYSTANKTOOLS_TOOLS_FOR_TANKS_EVERYTHING_STARTS_TURNED)

-- 1.0.12: the intro video, opened from the Video tutorial button in this page's title row.
local VIDEO_URL = "https://youtube.com/live/JoKIYP2f_t8"
TT.videoUrl = VIDEO_URL   -- 1.0.40: the Start here walkthrough has the button too

local START_SECTIONS = {
    { title = GetString(SI_FURYSTANKTOOLS_N1_TURN_ON_WHAT_YOU_WANT),
      lines = {
          GetString(SI_FURYSTANKTOOLS_CLICK_THE_GEAR_AT_THE_TOP),
          GetString(SI_FURYSTANKTOOLS_EACH_FEATURE_HAS_ITS_OWN_BOX),
          GetString(SI_FURYSTANKTOOLS_TO_PLACE_THE_CROSSHAIR_ICON_THE),
          GetString(SI_FURYSTANKTOOLS_SETTINGS_ARE_SHARED_BY_ALL_YOUR),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N2_CROSSHAIR_WARNING),
      lines = {
          GetString(SI_FURYSTANKTOOLS_AN_ICON_SHOWS_NEAR_YOUR_CROSSHAIR),
          GetString(SI_FURYSTANKTOOLS_THE_GAME_DOESN_T_TELL_ADDONS),
          GetString(SI_FURYSTANKTOOLS_A_MOB_THAT_ANOTHER_TANK_HAS),
          GetString(SI_FURYSTANKTOOLS_PLAYERS_FRIENDLY_CHARACTERS_AND_DEAD_MOBS),
          GetString(SI_FURYSTANKTOOLS_THE_SETTINGS_LET_YOU_PICK_THE),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N3_TANK_METER),
      lines = {
          GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_WITH_THE_NUMBERS),
          GetString(SI_FURYSTANKTOOLS_RESISTANCES_PHYSICAL_AND_SPELL_RESISTANCE_THE),
          GetString(SI_FURYSTANKTOOLS_BLOCK_HOW_MUCH_DAMAGE_YOUR_BLOCK),
          GetString(SI_FURYSTANKTOOLS_MITIGATION_HOW_MUCH_OF_A_PHYSICAL),
          GetString(SI_FURYSTANKTOOLS_HEALTH_AND_CRIT_RESISTANCE_YOUR_MAXIMUM),
          GetString(SI_FURYSTANKTOOLS_SHOW_IT_IN_THE_INVENTORY_TOO),
          GetString(SI_FURYSTANKTOOLS_WITH_FURY_S_COMMAND_CENTER_INSTALLED),
          GetString(SI_FURYSTANKTOOLS_REGEN_YOUR_STAMINA_AND_MAGICKA_REGEN),
          GetString(SI_FURYSTANKTOOLS_ALSO_WATCH_THE_BAR_THE_LINE),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N4_TAUNT_LIST),
      lines = {
          GetString(SI_FURYSTANKTOOLS_ONE_ROW_FOR_EACH_MOB_YOU),
          GetString(SI_FURYSTANKTOOLS_WHEN_YOUR_TAUNT_DROPS_IT_RUNS),
          GetString(SI_FURYSTANKTOOLS_X3_IS_THE_MOB_S_TAUNT),
          GetString(SI_FURYSTANKTOOLS_SOUND_WITH_SOUND_WHEN_A_TAUNT),
          GetString(SI_FURYSTANKTOOLS_COUNT_MOBS_READY_FOR_AN_AREA),
          GetString(SI_FURYSTANKTOOLS_ONLY_BOSSES_AND_BIG_ADDS_LEAVES),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N5_BATTLE_BOX),
      lines = {
          GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_OF_ITS_OWN),
          GetString(SI_FURYSTANKTOOLS_TWO_OPTIONAL_LINES_DEBUFF_UPTIME_ON),
          GetString(SI_FURYSTANKTOOLS_THE_NUMBERS_START_OVER_WHEN_A),
          GetString(SI_FURYSTANKTOOLS_TURN_IT_ON_IN_TANK_TOOLSET),
          GetString(SI_FURYSTANKTOOLS_WHEN_THE_METER_OR_THE_BATTLE),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N6_MISSED_BLOCKS),
      lines = {
          GetString(SI_FURYSTANKTOOLS_A_LINE_IN_THE_BATTLE_BOX),
          GetString(SI_FURYSTANKTOOLS_THE_GAME_DOESN_T_MARK_WHICH),
          GetString(SI_FURYSTANKTOOLS_A_HIT_THAT_LANDS_WHILE_YOU),
          GetString(SI_FURYSTANKTOOLS_TURN_IT_ON_WITH_MISSED_BLOCKS),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N7_TANK_PAGE),
      lines = {
          GetString(SI_FURYSTANKTOOLS_TYPE_FTANK_OR_CLICK_FURY_S),
          GetString(SI_FURYSTANKTOOLS_YOUR_NUMBERS_AND_THE_CAPS_PHYSICAL),
          GetString(SI_FURYSTANKTOOLS_DAMAGE_YOU_TAKE_HOW_MUCH_OF),
          GetString(SI_FURYSTANKTOOLS_CHAMPION_POINTS_DEFENSE_YOUR_DEFENSIVE_STARS),
          GetString(SI_FURYSTANKTOOLS_EFFECTIVE_HEALTH_HOW_BIG_A_HIT),
          GetString(SI_FURYSTANKTOOLS_YOUR_DEFENSIVE_BUFFS_RESOLVE_PROTECTION_AND),
          GetString(SI_FURYSTANKTOOLS_WITH_TRACK_FIGHTS_FOR_THE_PAGE),
          GetString(SI_FURYSTANKTOOLS_PIN_TOP_RIGHT_OF_THE_PAGE),
          GetString(SI_FURYSTANKTOOLS_ONLY_TRACK_FIGHTS_WHEN_MY_ROLE),
          GetString(SI_FURYSTANKTOOLS_FIGHT_DETAILS_WITH_TRACK_FIGHTS_FOR),
          GetString(SI_FURYSTANKTOOLS_NAME_GIVES_A_SAVED_FIGHT_A),
          GetString(SI_FURYSTANKTOOLS_SAVING_FIGHTS_UNDER_YOUR_LAST_FIGHT),
          GetString(SI_FURYSTANKTOOLS_WITH_HOLD_MY_LAST_BOSS_FIGHT),
          GetString(SI_FURYSTANKTOOLS_COMPARE_GEAR_SAVE_FOR_COMPARE_KEEPS),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N8_QUALIFICATION_TEST),
      lines = {
          GetString(SI_FURYSTANKTOOLS_A_TANK_TEST_YOU_CAN_SHOW),
          GetString(SI_FURYSTANKTOOLS_PASS_AND_YOU_GET_A_QUALIFICATION),
          GetString(SI_FURYSTANKTOOLS_SYNERGIES_COUNT_TOO),
          GetString(SI_FURYSTANKTOOLS_KEEP_YOUR_BEST_CARDS_PRESS_KEEP),
          GetString(SI_FURYSTANKTOOLS_TAKE_A_SCREENSHOT_OF_THE_CARD),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N9_TIMERS_AND_COMBAT_WARNING),
      lines = {
          GetString(SI_FURYSTANKTOOLS_TIMERS_BOX_A_SMALL_BOX_WITH),
          GetString(SI_FURYSTANKTOOLS_YOUR_SETS_ONE_ROW_PER_PROC),
          GetString(SI_FURYSTANKTOOLS_COMBAT_WARNING_A_BIG_WORD_IN),
          GetString(SI_FURYSTANKTOOLS_TURN_THEM_ON_IN_TANK_TOOLSET),
      } },
    { title = GetString(SI_FURYSTANKTOOLS_N10_COMMANDS_AND_KEYS),
      lines = {
          GetString(SI_FURYSTANKTOOLS_FTANK_OPENS_THE_TANK_PAGE_FTANK),
          GetString(SI_FURYSTANKTOOLS_UNDER_CONTROLS_FURY_S_ADDONS_FURY),
      } },
}

local startReady = false

function TT.ShowStart()
    local win = FurysTankTools_StartHere
    local T = TT.Theme
    T.StartPage(win, START_INTRO, START_SECTIONS)
    if not startReady then
        startReady = true
        T.SetTitle(win, TT.title, TT.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), TT.OpenSettings, GetString(SI_FURYSTANKTOOLS_SETTINGS_TURN_FEATURES_ON_AND_OFF))
        -- 1.0.12: Video tutorial, right after the title and its version (where Start here sits
        -- in other windows), so the title bar icons start past it.
        local video = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("FurysTankTools_StartHereVideo", win, "ZO_DefaultButton"))
        video:SetDimensions(170, 28)
        video:SetAnchor(LEFT, win:GetNamedChild("Title"), RIGHT, T.StartOffset(win), 0)
        video:SetText(GetString(SI_LIBFURY_W_VIDEO_TUTORIAL))
        video:SetHandler("OnClicked", function() RequestOpenUnsafeURL(VIDEO_URL) end)
        T.Tip(video, GetString(SI_FURYSTANKTOOLS_OPENS_THE_VIDEO_TUTORIAL_ON_YOUTUBE))
        -- The other Fury addons, one click each, in the title bar (LibFury).
        T.TitleIcons(win, gear, video)
    end
end

function TT.HideStart()
    SCENE_MANAGER:HideTopLevel(FurysTankTools_StartHere)
end

function TT.ToggleStart()
    if FurysTankTools_StartHere:IsHidden() then
        TT.ShowStart()
    else
        TT.HideStart()
    end
end

------------------------------------------------------------------------------
-- Where are you as a tank? Three steps, picked in Start here (2026.12.21.08), the same as Fury's
-- other role toolsets. A step turns nothing on: its switches say (suggested) in Start here, and a
-- later step has everything in the steps before it.
------------------------------------------------------------------------------
TT.STEPS = {
    { key = "start",   name = GetString(SI_FURYSTANKTOOLS_STEP_STARTING_OUT), text = GetString(SI_FURYSTANKTOOLS_STEP_STARTING_OUT_TEXT),
      on = { "crossOn", "crossTankOnly", "listOn", "tauntSoundOn", "meterOn", "meterTankOnly", "meterResist",
             "timersTankOnly", "fightOn", "fightTankOnly", "miniTankOnly" } },
    { key = "dungeon", name = GetString(SI_FURYSTANKTOOLS_STEP_DUNGEONS), text = GetString(SI_FURYSTANKTOOLS_STEP_DUNGEONS_TEXT),
      on = { "timersOn", "meterBlock", "listAreaReady", "miniOn" } },
    { key = "trial",   name = GetString(SI_LIBFURY_W_TRIALS), text = GetString(SI_FURYSTANKTOOLS_STEP_TRIALS_TEXT),
      on = { "warnOn", "listPriority", "holdBoss", "autoOn" } },
}

function TT.PickStep(index)
    local step = TT.STEPS[index]
    if not step then return end
    TT.SV().step = step.key
    Say(string.format(GetString(SI_FURYSTANKTOOLS_STEP_DONE), step.name))
end

-- True when the step you picked (or an earlier one) suggests this switch. Before you pick, the
-- first step's switches are the suggested ones.
function TT.StepSuggests(field)
    local picked = TT.SV().step
    for _, step in ipairs(TT.STEPS) do
        for _, key in ipairs(step.on) do
            if key == field then return true end
        end
        if step.key == picked or not picked then return false end
    end
    return false
end

-- True when any step suggests this switch.
function TT.InAStep(field)
    for _, step in ipairs(TT.STEPS) do
        for _, key in ipairs(step.on) do
            if key == field then return true end
        end
    end
    return false
end

------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------
local function Help()
    Say(string.format(GetString(SI_LIBFURY_W_N_VN_COMMANDS_2), TT.title, TT.version))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_OPEN_OR_CLOSE_THE_TANK))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_START_THE_START_HERE_GUIDE))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_GUIDE_OPEN_OR_CLOSE_THE))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_SETTINGS_OPEN_THE_SETTINGS))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_TEST_THE_QUALIFICATION_TEST_VAS))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_CARD_YOUR_LAST_QUALIFICATION_CARD))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_CARDS_THE_LIST_OF_YOUR))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_FIGHTS))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_VERIFY_CODE_ACCOUNT_CHECK_SOMEONE))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_MOVE_PLACE_THE_CROSSHAIR_ICON))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_CLOSE_PUT_THE_METER_AND))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_TARGET_TURN_ON_OR_OFF))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_DEBUG_PRINT_REGEN_CHANGES_TO))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_MISSDEBUG_PRINT_EVERY_BIG_HIT))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_CPINFO_PRINT_THE_DEFENSIVE_CHAMPION))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_CCDEBUG_PRINT_A_LINE_FOR))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_TAUNTDEBUG_PRINT_A_LINE_EACH))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_PAGEINFO_PRINT_WHAT_THE_TANK))
    Say(GetString(SI_FURYSTANKTOOLS_FTANK_HELP_THIS_LIST))
end

local function Slash(args)
    local cmd = zo_strlower(args or "")
    cmd = string.gsub(cmd, "^%s+", "")
    cmd = string.gsub(cmd, "%s+$", "")
    -- 1.0.43: /ftank verify CODE @account keeps the rest of the line as typed.
    local first, rest = string.match(args or "", "^%s*(%S+)%s*(.-)%s*$")
    if first and zo_strlower(first) == "verify" then
        TT.Qualify.Verify(rest)
        return
    end
    if cmd == "" or cmd == "page" then
        TT.TogglePage()
    elseif cmd == "fights" or cmd == "overview" or cmd == "setup" or cmd == "learn" then
        TT.ShowPage(cmd)
    elseif cmd == "start" then
        TT.ShowWalkthrough()
    elseif cmd == "guide" then
        TT.ToggleStart()
    elseif cmd == "settings" then
        TT.OpenSettings()
    elseif cmd == "test" then
        TT.Qualify.ShowTest()
    elseif cmd == "card" then
        TT.Qualify.ShowLastCard()
    elseif cmd == "cards" then
        TT.Qualify.ShowCards()
    elseif cmd == "move" then
        TT.ToggleMove()
    elseif cmd == "close" then
        TT.CloseBoxes()
    elseif cmd == "debug" then
        TT.MeterDebug()
    elseif cmd == "ccdebug" then
        TT.CcDebug()
    elseif cmd == "tauntdebug" then
        TT.TauntDebug()
    elseif cmd == "missdebug" then
        TT.MissedDebug()
    elseif cmd == "cpinfo" then
        TT.ChampionInfo()
    elseif cmd == "pageinfo" then
        TT.PageInfo()
    elseif cmd == "target" then
        TT.TargetDebug()
    elseif TT.Theme.SlashWord(cmd) then
        return
    else
        Help()
    end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED)
    -- 1.0.40: on a new install the Start here walkthrough opens with the tank page the first time.
    if TT.Theme.Welcome(sv, "welcomed", GetString(SI_FURYSTANKTOOLS_WELCOME_EVERYTHING_STARTS_TURNED_OFF_TYPE)) then
        sv.walkthroughPending = true
    end
end

local function OnAddOnLoaded(_, name)
    if name ~= TT.name then return end
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_ADD_ON_LOADED)

    local newInstall
    shared, newInstall = TT.Theme.SavedVars("FurysTankTools_SV")
    sv = shared
    -- The saved-settings object is a doorway to the real table: pairs() over it finds nothing.
    -- Copies ("This character only", "Copy to all characters") walk the real table.
    local meta = getmetatable(shared)
    sharedRaw = meta and type(meta.__index) == "table" and meta.__index or shared
    -- 1.0.41 (Albert): the Battle Box is a lot on screen, so on a brand-new install it starts set
    -- to show only in combat, only in boss fights and only while your group role is Tank. It is
    -- still off until you turn it on. Settings that exist already are never changed.
    if newInstall then
        shared.miniCombatOnly, shared.miniBossOnly, shared.miniTankOnly = true, true, true
    end
    -- A character that picked "This character only" uses its own copy. Nobody has one until
    -- they pick it, so existing settings stay exactly as they were.
    local own = shared.charSettings and shared.charSettings[GetCurrentCharacterId()]
    if own then sv = own end
    -- "Which fights" once saved its label instead of off: a saved text means All fights was picked
    if type(sv.autoBossOnly) == "string" then sv.autoBossOnly = false end
    -- 1.0.29: one switch for the whole Tank meter. It is not in the defaults: a new install
    -- starts with it off, and settings made before it keep the meter as it was (on when any part
    -- of it was on).
    if sv.meterOn == nil then
        sv.meterOn = (sv.meterResist or sv.meterExtra or sv.meterBlock or sv.meterMitigation
            or sv.meterRegen or sv.meterMissed) == true
    end
    -- 2026.12.10.07 (Albert): missed blocks left the Tank meter (it shows only your own stats).
    -- Had it on the meter: the Battle Box line takes over, once.
    if sv.meterMissed then sv.miniMissed = true end
    sv.meterMissed = nil
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end
    sv.moving = false
    TT.Theme.AddMover(TT.SetMoving)   -- 2026.12.12.01: joins the shared Move my windows screen


    TT.InitCrosshair()
    TT.InitMeter()
    TT.InitTaunts()
    TT.InitPage()
    TT.InitMini()
    TT.InitMissed()
    TT.InitDetails()
    TT.InitTimers()
    TT.InitWarn()
    TT.InitSettings()
    TT.WatchAfterFight()

    TT.Theme.Slash(Slash, "/furytank", "/ftank")   -- 2026.12.08.01: /ftank only when it is free
    EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
