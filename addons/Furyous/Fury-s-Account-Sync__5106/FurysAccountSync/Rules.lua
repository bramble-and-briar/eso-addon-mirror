-- Fury's Account Sync - what each addon keeps in its saved data
-- Keyed by the name of the addon's saved variable (the "## SavedVariables:" line of its manifest).
--   "settings"        the main's account-wide settings are copied to the other accounts
--   { keep = {...} }  the same, but these parts stay as each account has them (stats, logs, history)
--   { layout = "harvest", keep = {} }  HarvestMap's own layout, see AddonCopy.lua
--   "data"            never copied (inventories, knowledge, history, guild data)
--   "own"             this addon, the base game, or an addon this one replaces
--   A kept part can be a path into the settings, "modules.bank.ledger", and "*" stands for any key
--   at that step ("modules.*.settingsVersion"). Only the in-game copy reads paths (2026.12.19.04).
-- An addon that isn't listed is left alone. The Windows tool uses the same list.
-- Fury's own addons are not copied (see AS.Rule below), except Guild Toolset's settings.

local AS = FurysAccountSync

AS.RULES = {
    AddonSelectorSavedVars                 = "settings",
    AdvancedFilters_Settings               = "settings",
    ArchiveHelperSavedVars                 = "settings",
    AsquartOsseinCageHelperSavedVariables  = "settings",
    AutoBindVariables                      = "settings",
    AutoCategorySavedVars                  = "settings",
    AutoCatRules                           = "settings",
    AutoInviteSettings                     = "settings",
    AutoRecruitSavedVars                   = "settings",
    BSCHTKASaved                           = "settings",
    BanditsCompanions_SavedVars            = "settings",
    BUI_VARS                               = "settings",
    CombatInsightsSavedVariables           = "settings",
    CombatMetrics_Save                     = "settings",
    CombatMetronomeSavedVars               = "settings",
    CrutchAlertsSavedVariables             = "settings",
    DDPositions_SavedVars                  = "settings",
    DDPositions_Mirror_SavedVars           = "settings",
    dolgubonslazysetcraftersavedvars       = "settings",
    DryzlerElderGeekNetTauntSavedVariables = "settings",
    FancyActionBarSV                       = "settings",
    GroupFinderPlus_SavedVariables         = "settings",
    GroupManager_Data                      = "settings",
    HodorReflexesSavedVars                 = "settings",
    HowToCloudrestVariables                = "settings",
    HowToKyneVariables                     = "settings",
    HowToSunspireVariables                 = "settings",
    ILeadListVars                          = "settings",
    InsatiableHungerBlocker_SV             = "settings",
    LBooks_SavedVariables                  = "settings",
    LibCustomIconsSV                       = "settings",
    LibScrollableMenu_SavedVars            = "settings",
    LPNSavedVars                           = "settings",
    MeterskullSettings                     = "settings",
    MP_SavedGlobal                         = "settings",
    NowhereVaultSecretSeekerSavedVars      = "settings",
    OSIStore                               = "settings",
    OsseinCageHelperSavedVariables         = "settings",
    PerfectPixel                           = "settings",
    PerfectWeaveSV                         = "settings",
    PersonalAssistant_SavedVariables       = "settings",
    PersonalAssistantBanking_SavedVariables     = "settings",
    PersonalAssistantConsume_SavedVariables     = "settings",
    PersonalAssistantIntegration_SavedVariables = "settings",
    PersonalAssistantJunk_SavedVariables        = "settings",
    PersonalAssistantLoot_SavedVariables        = "settings",
    PersonalAssistantRepair_SavedVariables      = "settings",
    PersonalAssistantWorker_SavedVariables      = "settings",
    PotionMaker_Data                       = "settings",
    PowerfulAssaultTrackerSavedVars        = "settings",
    QcellDreadsailReefHelperSavedVariables = "settings",
    QcellRockgroveHelperSavedVariables     = "settings",
    QuestMap_SavedVariables                = "settings",
    RDLVars                                = "settings",
    ResistOMeterSettings                   = "settings",
    RNVars                                 = "settings",
    SanitysEdgeHelperSavedVariables        = "settings",
    StudsGroupFinderTweaksVars             = "settings",
    SurveyZoneListSavedVariables           = "settings",
    Untaunted_Save                         = "settings",
    VotansMiniMap_Data                     = "settings",   -- 2026.12.12.03: minimap place, size and look
    WhoPulledVariables                     = "settings",
    WritWorthyVars                         = "settings",

    BeamMeUp_SV                       = { keep = { "portCounterPerZone", "lastPortedZones", "savedGold", "initialTimeStamp", "houseFurnitureCount_LII", "lastofflineReminder" } },
    CSPSSavedVariables                = { keep = { "charData" } },
    DolgubonsWritCrafterSavedVars     = { keep = { "rewards", "craftLog", "writLocations", "skipItemQuests", "totalCraftsCount" } },
    EzStalking_SavedVars              = { keep = { "log" } },
    MagicCarpetSavedVars              = { keep = { "EarnedTrophies", "LastOogyBoogy" } },
    MagicSorter                       = { keep = { "Data" } },
    PCHAT_OPTS                        = { keep = { "LineStrings", "history", "chatConfSync" } },   -- 2026.12.22.03: chatConfSync = each character's chat window, by character id
    PortToFriendsHouseVars            = { keep = { "myHousesFavorites" } },
    ResearchAssistant_Settings_Server = { keep = { "acquiredTraits", "blacksmithCharacter", "clothierCharacter", "leatherworkerCharacter", "weaponsmithCharacter", "woodworkingCharacter", "jewelryCraftingCharacter" } },
    SkillLinesSavedVars               = { keep = { "NA Megaserver", "EU Megaserver" } },
    TamrielTradeCentreVars            = { keep = { "NAData", "EUData" } },
    WizardsWardrobeSV                 = { keep = { "accountWideStorage" } },
    XLGearBankerSavedVariables        = { keep = { "gearSetList", "pages", "displayingSet", "displayingPage" } },

    -- 2026.12.19.04 (Albert): Guild Toolset keeps its settings per account, in one table with the
    -- account's guild records. Its settings are copied; the records stay as each account has them.
    -- So does everything that acts or sends mail by itself: auto-demote, raffle confirmation mails
    -- sent without a click, welcome mails sent without a click. Each account turns those on itself.
    FuryGMT_SV = { keep = {
        "historyCursor", "historyCursorTime", "historyBackfill", "historyBackfillOld", "gapChecked",
        "firstRunLookbackDays", "welcomeShown", "mailQueue", "version",
        "modules.*.settingsVersion",
        "modules.auto.entries", "modules.auto.nextId",
        "modules.bank.ledger", "modules.bank.cases", "modules.bank.oldAlertsSeen",
        "modules.bank.autoDemote", "modules.bank.autoDemoteSince", "modules.bank.autoDemoteMail", "modules.bank.autoDemoteNote",
        "modules.bank.guilds.*.autoDemote", "modules.bank.guilds.*.autoDemoteSince",
        "modules.bank.guilds.*.autoDemoteMail", "modules.bank.guilds.*.autoDemoteNote",
        "modules.bankjunk.decon",
        "modules.blacklistby",
        "modules.capacity.snapshots", "modules.capacity.alerted",
        "modules.crier.round", "modules.crier.timerLastAt", "modules.crier.lastPosted",
        "modules.crier.importedFromStandalone", "modules.crier.tipsRenamed",
        "modules.events.event", "modules.events.mail",
        "modules.fgh",
        "modules.hoppers.joins", "modules.hoppers.records", "modules.hoppers.rejoins", "modules.hoppers.watchlist",
        "modules.hoppers.hopperFix", "modules.hoppers.watchFix",
        "modules.log.packed", "modules.log.entries", "modules.log.oldLogSince",
        "modules.members.dismissed", "modules.members.rankInfo", "modules.members.oldest",
        -- 2026.12.23.01 (full review A3): the rank snapshot and the who-left records are each
        -- account's own; copied, the other account lost its records and compared its rosters
        -- with the main's snapshot.
        "modules.members.lastRank", "modules.members.lastRankAt", "modules.members.removed",
        "modules.milestones.done", "modules.milestones.waiting",
        "modules.raffle.deposits", "modules.raffle.raffles", "modules.raffle.current", "modules.raffle.nextId",
        "modules.raffle.assign", "modules.raffle.locked", "modules.raffle.mailCheckedAt", "modules.raffle.past",
        "modules.raffle.confirmMode", "modules.raffle.confirmSince",
        "modules.recruit.adPosts", "modules.recruit.adJoins", "modules.recruit.adNames", "modules.recruit.posted",
        "modules.recruit.leadList", "modules.recruit.invited", "modules.recruit.contactAt", "modules.recruit.mailWaiting",
        "modules.recruit.apps", "modules.recruit.welcomeMailAuto",
        "modules.restack.last",
        "modules.trader.bankGold", "modules.trader.flipAnchor", "modules.trader.weeks", "modules.trader.days",
        "modules.trader.detailsDone",
    } },

    ArmoryStyleManagerData              = "data",
    AutomateSavedVars                   = "data",
    AwesomeGuildStore_Data              = "data",
    BUI_REPORTS                         = "data",
    CombatInsightsFightDataSV           = "data",
    CombatMetricsFightData              = "data",
    CraftStore_Account                  = "data",
    CraftStore_Character                = "data",
    DecoTrackSavedVars                  = "data",
    DSSTSavedVariables                  = "data",
    EssentialHousingCommunitySavedVars  = "data",
    FCOItemSaver_Settings               = "data",
    FurnitureCatalogue_Settings         = "data",
    -- HarvestMap keeps its settings in its own layout: account.<name without @>. Its pins are in other files.
    Harvest_SavedVars                   = { layout = "harvest", keep = {} },
    IIFA_DATABASE                       = "data",
    LeoAltholicSavedVariables           = "data",
    LibCharacterKnowledgeData           = "data",
    LibCustomNamesSV                    = "data",
    USPF_Settings                       = "data",   -- Urich's Skill Point Finder stopped working after a copy (0.4.1)
    LibDebugLoggerLog                   = "data",
    LibDebugLoggerSettings              = "data",
    LibHistoire_GuildHistoryCache       = "data",
    LibHistoire_Settings                = "data",
    MP_ChestData                        = "data",
    MP_ThievesTrove                     = "data",
    PithkaSavedVariables                = "data",
    SUPERSTAR                           = "data",
    WPamA_SV_Debug                      = "data",
    WPamA_SV_Main                       = "data",
    ZO_InternalIngame_SavedVariables    = "data",

    AccountSettings_SV          = "own",
    FurysAccountSync_SV         = "own",
    ZO_Ingame_SavedVariables    = "own",
    ZO_Pregame_SavedVariables   = "own",
}

-- 1.0.4: the rule for one saved-data name. Fury's own addons keep their data and their settings in one
-- place, so every saved-data name that starts with "Fury" counts as data and is never copied. They
-- are no longer listed one by one above. Guild Toolset (FuryGMT_SV) is listed, so its rule wins.
function AS.Rule(name)
    local rule = AS.RULES[name]
    if rule == nil and string.sub(name, 1, 4) == "Fury" then return "data" end
    return rule
end

-- Returns whether the saved variable is copied, and the set of parts that stay as they are.
function AS.CopyRule(name)
    local rule = AS.Rule(name)
    -- addons the player added in the settings are copied whole
    if rule == nil and AS.SV().extra[name] then return true, {} end
    if rule == "settings" then return true, {} end
    if type(rule) == "table" then
        -- The kept parts as a tree: { key = true } keeps that part, { key = { ... } } goes one step
        -- in. Worked out once per rule.
        if not rule.tree then
            local tree = {}
            for _, path in ipairs(rule.keep) do
                local node, steps = tree, {}
                for step in string.gmatch(path, "[^%.]+") do steps[#steps + 1] = step end
                for i, step in ipairs(steps) do
                    if i == #steps then
                        node[step] = true
                    else
                        if type(node[step]) ~= "table" then node[step] = {} end
                        node = node[step]
                    end
                end
            end
            rule.tree = tree
        end
        return true, rule.tree
    end
    return false, {}
end

-- Every saved-data name whose settings are copied: the list above plus what the player added.
function AS.CopiedNames()
    local names = {}
    for name in pairs(AS.RULES) do names[#names + 1] = name end
    for name in pairs(AS.SV().extra) do
        if AS.Rule(name) == nil then names[#names + 1] = name end
    end
    return names
end

-- Running addons that keep account-wide settings for the main but aren't on the list, so this
-- addon can't tell their settings from their data. Found by looking at what is loaded: saved data
-- with a "Default" profile that has a section for the main account. Worked out once per session.
local unlisted, unlistedFor
-- 2026.12.22.02 (ESO Profiler after a /reloadui: the walk was 0.3 s in one frame): the walk is
-- made ahead in pieces of WALK_STEP globals, one piece per LibFury.Prebuild tick. Opening the
-- settings page before it is done finishes the rest at once, as before.
local WALK_STEP = 1000
local walk   -- the walk in progress: { main =, key = the last global looked at, found = { name = true } }

-- Looks at up to `count` more globals. Answers true when every global has been looked at.
local function Walk(count)
    local main = AS.SV().main
    if not walk or walk.main ~= main then walk = { main = main, found = {} } end
    if not main then return true end
    local key = walk.key
    -- the global it stopped at is gone: start over (names already found are kept). The walk only
    -- stops on a global that held a table, so this look never touches one of the game's private
    -- functions (reading one from addon code is an error). 2026.12.22.05: .04 stopped on anything
    -- but a function, and the game hands private functions to the walk as something else.
    if key ~= nil and rawget(_G, key) == nil then key = nil end
    local value
    local looked = 0
    while true do
        key, value = zo_insecureNext(_G, key)
        if key == nil then
            walk.key = nil
            return true
        end
        if type(key) == "string" and type(value) == "table" and AS.Rule(key) == nil then
            local profile = rawget(value, "Default")
            local node = type(profile) == "table" and rawget(profile, main)
            if type(node) == "table" and type(rawget(node, "$AccountWide")) == "table" then
                walk.found[key] = true
            end
        end
        looked = looked + 1
        if looked >= count and type(value) == "table" then break end
    end
    walk.key = key
    return false
end

local function FinishWalk()
    unlisted, unlistedFor = {}, walk.main
    for name in pairs(walk.found) do unlisted[#unlisted + 1] = name end
    table.sort(unlisted)
    walk = nil
end

function AS.UnlistedAddons()
    local main = AS.SV().main
    if unlisted and unlistedFor == main then return unlisted end
    while not Walk(math.huge) do end
    FinishWalk()
    return unlisted
end

-- 2026.12.21.03 (ESO Profiler: the settings page's first open spent about 0.3 s on this walk):
-- the walk is done ahead of time, once you stand idle after login (LibFury.Prebuild).
-- 2026.12.23.01 (full review B3): only where its result will be shown without asking (addon
-- copying on, on an account that is not the main), and last in the line (order 9), so the other
-- addons' windows no longer wait behind it. The settings page and the report still finish the
-- walk on demand (AS.UnlistedAddons).
LibFury.Prebuild({ function()
    local sv = AS.SV()
    if not (sv.what and sv.what.addons) or AS.IsMain() then return end
    if unlisted and unlistedFor == sv.main then return end
    if not Walk(WALK_STEP) then return true end
    FinishWalk()
end }, { order = 9 })

-- Adds a saved-data name to the player's own list. Returns true, or false and why not.
function AS.AddExtra(name)
    name = zo_strtrim(name or "")
    if name == "" then return false, GetString(SI_FURYSACCOUNTSYNC_TYPE_THE_SAVED_DATA_NAME_FIRST) end
    local rule = AS.Rule(name)
    if rule == "data" or rule == "own" then return false, string.format(GetString(SI_FURYSACCOUNTSYNC_SV_ONLY_HOLDS_DATA_SO_IT_IS_NEVER), name) end
    if rule ~= nil then return false, string.format(GetString(SI_FURYSACCOUNTSYNC_SV_IS_ALREADY_ON_THE_BUILT_IN_LIST), name) end
    if type(_G[name]) ~= "table" then
        return false, string.format(GetString(SI_FURYSACCOUNTSYNC_NO_ADDON_THAT_IS_RUNNING_HERE_SAVES), name)
    end
    AS.SV().extra[name] = true
    return true
end

------------------------------------------------------------------------------
-- Which of the listed addons are ticked
------------------------------------------------------------------------------
-- Ticked to begin with: a short set of widely used addons whose saved data is settings only.
-- Everything else on the list is there to tick, one at a time, once these are seen to work.
AS.STARTER = {
    BUI_VARS = true, FancyActionBarSV = true, CombatMetrics_Save = true, HodorReflexesSavedVars = true,
    CrutchAlertsSavedVariables = true, RNVars = true, PerfectPixel = true, AdvancedFilters_Settings = true,
    AutoCategorySavedVars = true, AutoCatRules = true, OSIStore = true, CombatMetronomeSavedVars = true,
    PersonalAssistant_SavedVariables = true, PersonalAssistantBanking_SavedVariables = true,
    PersonalAssistantConsume_SavedVariables = true, PersonalAssistantIntegration_SavedVariables = true,
    PersonalAssistantJunk_SavedVariables = true, PersonalAssistantLoot_SavedVariables = true,
    PersonalAssistantRepair_SavedVariables = true, PersonalAssistantWorker_SavedVariables = true,
    FuryGMT_SV = true,   -- 2026.12.19.04: Guild Toolset's settings
}

-- Is this addon ticked? The player's own choice wins; without one, the starter set and the
-- addons the player added are ticked.
function AS.IsPicked(name)
    local sv = AS.SV()
    local choice = sv.pick[name]
    if choice ~= nil then return choice end
    return AS.STARTER[name] == true or sv.extra[name] == true
end

function AS.SetPicked(name, on)
    AS.SV().pick[name] = on
end

-- The hover tip of an addon's tick box: the usual one, plus what stays per account where that
-- isn't the whole addon (2026.12.19.04).
function AS.PickTip(name, tip)
    if name == "FuryGMT_SV" then return tip .. "\n\n" .. GetString(SI_FURYSACCOUNTSYNC_GUILD_TOOLSET_COPY_TIP) end
    return tip
end

-- Every copied name, sorted, for the tick list in the settings.
function AS.SortedCopiedNames()
    local names = {}
    for _, name in ipairs(AS.CopiedNames()) do
        if AS.CopyRule(name) then names[#names + 1] = name end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end
