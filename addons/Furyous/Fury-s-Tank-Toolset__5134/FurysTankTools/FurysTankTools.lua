-- Fury's Tank Toolset
-- Tools for tanks, each one a switch on the settings page. Every switch starts turned off, so
-- the addon does nothing until you pick what you want.

FurysTankTools = {}
local TT = FurysTankTools

TT.name    = "FurysTankTools"
TT.title   = "Fury's Tank Toolset"
TT.version = "2026.12.25.01"

TT.defaults = {
    welcomed = false,          -- the one-time welcome line was shown
    moving = false,            -- the boxes can be dragged (off again at every load)
    namesAs = "account",       -- players by "account" (@name) or "character"
    fightOffPvP = false,       -- no fights read in Cyrodiil, Imperial City and battlegrounds

    -- The Battle Box is a lot on screen: it starts set to show only in boss fights. It is still off until you turn it on.
    liveCombatOnly = true, liveBossOnly = true, liveTankOnly = true,

    -- Test
    qualifyCards = {},         -- Qualification Cards, newest first
    qualifyCount = 0,
}

-- "What each part does" (/ftank guide). The Video tutorial button sits right after the title.
local VIDEO_URL = "https://youtube.com/live/JoKIYP2f_t8"
local function OpenVideo() RequestOpenUnsafeURL(VIDEO_URL) end

local function VideoButton(win)
    local T = TT.Theme
    local video = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("FurysTankTools_StartHereVideo", win, "ZO_DefaultButton"))
    video:SetDimensions(170, 28)
    video:SetAnchor(LEFT, win:GetNamedChild("Title"), RIGHT, T.StartOffset(win), 0)
    video:SetText(GetString(SI_LIBFURY_W_VIDEO_TUTORIAL))
    video:SetHandler("OnClicked", OpenVideo)
    T.Tip(video, GetString(SI_FURYSTANKTOOLS_OPENS_THE_VIDEO_TUTORIAL_ON_YOUTUBE))
    return video
end

local START_SECTIONS = {
    { title = GetString(SI_FURYSTANKTOOLS_N1_TURN_ON_WHAT_YOU_WANT), lines = {
        GetString(SI_FURYSTANKTOOLS_CLICK_THE_GEAR_AT_THE_TOP),
        GetString(SI_FURYSTANKTOOLS_EACH_FEATURE_HAS_ITS_OWN_BOX),
        GetString(SI_FURYSTANKTOOLS_SETTINGS_ARE_SHARED_BY_ALL_YOUR),
    } },
    { title = GetString(SI_LIBFURY_CROSS_TITLE), lines = {
        GetString(SI_FURYSTANKTOOLS_AN_ICON_SHOWS_NEAR_YOUR_CROSSHAIR),
        GetString(SI_FURYSTANKTOOLS_THE_GAME_DOESN_T_TELL_ADDONS),
        GetString(SI_FURYSTANKTOOLS_A_MOB_THAT_ANOTHER_TANK_HAS),
        GetString(SI_FURYSTANKTOOLS_PLAYERS_FRIENDLY_CHARACTERS_AND_DEAD_MOBS),
    } },
    { title = GetString(SI_LIBFURY_LIST_TITLE), lines = {
        GetString(SI_FURYSTANKTOOLS_ONE_ROW_FOR_EACH_MOB_YOU),
        GetString(SI_FURYSTANKTOOLS_WHEN_YOUR_TAUNT_DROPS_IT_RUNS),
        GetString(SI_FURYSTANKTOOLS_X3_IS_THE_MOB_S_TAUNT),
        GetString(SI_FURYSTANKTOOLS_SOUND_WITH_SOUND_WHEN_A_TAUNT),
        GetString(SI_FURYSTANKTOOLS_ONLY_BOSSES_AND_BIG_ADDS_LEAVES),
    } },
    { title = GetString(SI_LIBFURY_METER_TITLE), lines = {
        GetString(SI_FURYSTANKTOOLS_RESISTANCES_PHYSICAL_AND_SPELL_RESISTANCE_THE),
        GetString(SI_FURYSTANKTOOLS_BLOCK_HOW_MUCH_DAMAGE_YOUR_BLOCK),
        GetString(SI_FURYSTANKTOOLS_MITIGATION_HOW_MUCH_OF_A_PHYSICAL),
        GetString(SI_FURYSTANKTOOLS_REGEN_YOUR_STAMINA_AND_MAGICKA_REGEN),
        GetString(SI_FURYSTANKTOOLS_ALSO_WATCH_THE_BAR_THE_LINE),
        GetString(SI_FURYSTANKTOOLS_SHOW_IT_IN_THE_INVENTORY_TOO),
        GetString(SI_FURYSTANKTOOLS_WITH_FURY_S_COMMAND_CENTER_INSTALLED),
    } },
    { title = GetString(SI_LIBFURY_LIVE_TITLE), lines = {
        GetString(SI_FURYSTANKTOOLS_A_SMALL_BOX_OF_ITS_OWN),
        GetString(SI_FURYSTANKTOOLS_THE_NUMBERS_START_OVER_WHEN_A),
        GetString(SI_FURYSTANKTOOLS_A_LINE_IN_THE_BATTLE_BOX),
        GetString(SI_FURYSTANKTOOLS_THE_GAME_DOESN_T_MARK_WHICH),
        GetString(SI_FURYSTANKTOOLS_A_HIT_THAT_LANDS_WHILE_YOU),
    } },
    { title = GetString(SI_FURYSTANKTOOLS_N7_TANK_PAGE), lines = {
        GetString(SI_FURYSTANKTOOLS_TYPE_FTANK_OR_CLICK_FURY_S),
        GetString(SI_FURYSTANKTOOLS_YOUR_NUMBERS_AND_THE_CAPS_PHYSICAL),
        GetString(SI_FURYSTANKTOOLS_DAMAGE_YOU_TAKE_HOW_MUCH_OF),
        GetString(SI_FURYSTANKTOOLS_CHAMPION_POINTS_DEFENSE_YOUR_DEFENSIVE_STARS),
        GetString(SI_FURYSTANKTOOLS_EFFECTIVE_HEALTH_HOW_BIG_A_HIT),
        GetString(SI_FURYSTANKTOOLS_YOUR_DEFENSIVE_BUFFS_RESOLVE_PROTECTION_AND),
        GetString(SI_FURYSTANKTOOLS_COMPARE_GEAR_SAVE_FOR_COMPARE_KEEPS),
        GetString(SI_FURYSTANKTOOLS_FIGHT_DETAILS_WITH_TRACK_FIGHTS_FOR),
        GetString(SI_FURYSTANKTOOLS_SAVING_FIGHTS_UNDER_YOUR_LAST_FIGHT),
        GetString(SI_FURYSTANKTOOLS_NAME_GIVES_A_SAVED_FIGHT_A),
        GetString(SI_FURYSTANKTOOLS_PIN_TOP_RIGHT_OF_THE_PAGE),
    } },
    { title = GetString(SI_FURYSTANKTOOLS_N8_QUALIFICATION_TEST), lines = {
        GetString(SI_FURYSTANKTOOLS_A_TANK_TEST_YOU_CAN_SHOW),
        GetString(SI_FURYSTANKTOOLS_PASS_AND_YOU_GET_A_QUALIFICATION),
        GetString(SI_FURYSTANKTOOLS_SYNERGIES_COUNT_TOO),
        GetString(SI_FURYSTANKTOOLS_KEEP_YOUR_BEST_CARDS_PRESS_KEEP),
        GetString(SI_FURYSTANKTOOLS_TAKE_A_SCREENSHOT_OF_THE_CARD),
    } },
    { title = GetString(SI_FURYSTANKTOOLS_N10_COMMANDS_AND_KEYS), lines = {
        GetString(SI_FURYSTANKTOOLS_FTANK_OPENS_THE_TANK_PAGE_FTANK),
        GetString(SI_FURYSTANKTOOLS_UNDER_CONTROLS_FURY_S_ADDONS_FURY),
    } },
}

-- "Where are you as a tank?"
local STEPS = {
    { key = "start",   name = GetString(SI_LIBFURY_STEP_STARTING_OUT), text = GetString(SI_FURYSTANKTOOLS_SH2_1_1),
      on = { "crossOn", "listOn", "tauntSoundOn", "meterOn", "fightsOn", "fightsOpen" } },
    { key = "dungeon", name = GetString(SI_LIBFURY_STEP_DUNGEONS), text = GetString(SI_FURYSTANKTOOLS_SH2_1_2),
      on = { "debOn", "setsOn", "liveOn" } },
    { key = "trial",   name = GetString(SI_LIBFURY_W_TRIALS), text = GetString(SI_FURYSTANKTOOLS_SH2_1_3),
      on = { "warnOn", "listPriority", "keepOn", "trkOn" } },
}

-- /ftank target: a watch for testing. Typing in chat hides the crosshair target, so the command only
-- switches the watch on; then close chat and look at mobs.
local watchLast, watchListed, watchOn = nil, {}, false

local function ListEffects(name)
    local list = LibFury.Fight.Buffs("reticleover")
    if watchListed[name] == #list then return end
    watchListed[name] = #list
    for _, e in ipairs(list) do
        TT.Msg(string.format("  %s (id %d, type %d, stacks %d%s)", e.name, e.id, e.abilityType, e.stacks, e.byMe and ", yours" or ""))
    end
end

local WatchLoop = LibFury.Fight.Every(300, function()
    local unit = "reticleover"
    if not DoesUnitExist(unit) then return end
    local name = zo_strformat("<<1>>", GetUnitName(unit))
    local health, healthMax = GetUnitPower(unit, POWERTYPE_HEALTH)
    local facts = {}
    for _, fact in ipairs({
        { "hostile", GetUnitReaction(unit) == UNIT_REACTION_HOSTILE }, { "in combat", IsUnitInCombat(unit) },
        { "hurt", healthMax > 0 and health < healthMax }, { "dead", IsUnitDead(unit) },
        { "needs a taunt", LibFury.Roles.Taunts.TargetFree() == true }, { "you in combat", IsUnitInCombat("player") },
        { "warning on", TT.SV().crossOn }, { "role ok", TT.RoleOk("crossTankOnly") } }) do
        facts[#facts + 1] = fact[1] .. " " .. tostring(fact[2])
    end
    local line = name .. ": " .. table.concat(facts, ", ")
    if line == watchLast then return end
    watchLast = line
    TT.Msg(line)
    ListEffects(name)
end)
local function TargetDebug()
    watchOn = not watchOn
    watchLast, watchListed = nil, {}
    WatchLoop(watchOn)
    TT.Msg(GetString(watchOn and SI_FURYSTANKTOOLS_TARGET_WATCH_ON_CLOSE_CHAT_AND or SI_FURYSTANKTOOLS_TARGET_WATCH_OFF))
end

-- Boxes, windows, moving, when a box shows, steps, Start here, slash command, settings page and load are
-- the same in Fury's Tank, Healer and DPS Toolset: LibFury.Roles.Toolset adds them to TT.
LibFury.Roles.Toolset(TT, {
    key = "tank", role = LFG_ROLE_TANK, short = "Tank Toolset",
    video = VIDEO_URL,   -- the intro video in Start here
    slash = "/ftank", longSlash = "/furytank", saved = "FurysTankTools_SV", cards = "qualifyCards",
    only = "TankOnly", test = SI_FURYSTANKTOOLS_TANK_TEST, testTip = SI_FURYSTANKTOOLS_OPENS_THE_QUALIFICATION_TEST_HOLD_THE,
    fightsTip = SI_FURYSTANKTOOLS_FIGHT_NUMBERS_ON_THE_TANK_PAGE,
    steps = STEPS, stepPicked = function() TT.RefreshPage() end,
    prepare = function(shared) TT.JoinCards(shared) end, upgrade = function(sv) TT.Upgrade(sv) end,
    guide = { intro = GetString(SI_FURYSTANKTOOLS_TOOLS_FOR_TANKS_EVERYTHING_STARTS_TURNED), sections = START_SECTIONS,
        extra = VideoButton },
    -- On a new install Start here opens with the window the first time.
    activated = function(first)
        if first then TT.SV().walkthroughPending = true end
    end,
    help = { SI_FURYSTANKTOOLS_FTANK_TEST_THE_QUALIFICATION_TEST_VAS, SI_FURYSTANKTOOLS_FTANK_TARGET_TURN_ON_OR_OFF,
        SI_FURYSTANKTOOLS_FTANK_CPINFO_PRINT_THE_DEFENSIVE_CHAMPION, SI_FURYSTANKTOOLS_FTANK_CCDEBUG_PRINT_A_LINE_FOR,
        SI_FURYSTANKTOOLS_FTANK_TAUNTDEBUG_PRINT_A_LINE_EACH },
    commands = {
        ccdebug = function() TT.CcDebug() end,
        tauntdebug = function()
            local on = LibFury.Roles.Taunts.Debug(TT.Msg)
            TT.Msg(GetString(on and SI_FURYSTANKTOOLS_TAUNT_DEBUG_ON_A_LINE_SHOWS or SI_FURYSTANKTOOLS_TAUNT_DEBUG_OFF))
        end,
        cpinfo = function() TT.ChampionInfo() end,
        target = TargetDebug,
    },
})
