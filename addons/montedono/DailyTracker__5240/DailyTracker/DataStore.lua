-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- DataStore.lua: Shared multi-account, multi-server SavedVariables store.
-- Uses a single root global table (DailyTrackerData) so every account logged in on
-- the same PC can view Primary, Alternate, and Vanity accounts across NA and EU.
-- Load order: DataStore.lua -> DataStoreMigration.lua -> ViewConfig.lua.

local DT = DailyTracker

local DataStore = {}
DT.DataStore = DataStore

local internal = {}
DataStore._internal = internal

local SCHEMA_VERSION = 2

local DEFAULT_SETTINGS = {
    primaryAccounts = {},
    primaryAccountOrder = {},
    alternateAccounts = {},
    alternateAccountOrder = {},
    alternateTierAutoAssigned = false,
    lookbackDays = 14,
    mailWarnDays = 7,
    mailCriticalDays = 3,
    alertVanityLogin = false,
    alertVanityMail = true,
    enableLEJTab = true,
    showAllRows = false,
    showMaxedSkillRows = false,
    dateFormat = "MM/DD", -- "MM/DD" (default) or "DD/MM"
    defaultOptionalJewelryTraits = {
        triune = true,
        swift = true,
        protective = true,
    },
    setStationsFilter = "missing", -- "missing" (default), "available", or "all"
    hiddenSetStationCols = {},
    setStationColOrder = {},
    stickerbookFilter = "incomplete", -- "incomplete" (default), "summary", or "all"
    urgarlagCoffersAlphabetical = false,
    hiddenStickerbookCols = {},
    stickerbookColOrder = {},
    vanityAccountOrder = {},
    hiddenCharCols = {},
    hiddenTabs = {},
    pinnedRows = {},
    pinnedRowLabels = {},
    hiddenRows = {},
    hiddenTodoRows = {},
    sectionOrder = {},
    collapsedSections = {},
    tabOrder = {},
    window = {
        left = 120,
        top = 120,
        width = 1140,
        height = 700,
    },
}

DataStore.DEFAULT_SETTINGS = DEFAULT_SETTINGS

local ACCOUNT_MAP_KEYS = {
    primaryAccounts = true,
    alternateAccounts = true,
}

local STATION_KEYS = { "blacksmithing", "clothing", "woodworking", "jewelry" }
local RESEARCH_OPTIONAL_TRAITS = {
    { key = "nirnhoned",    label = "B/C/W: Nirnhoned",      shortLabel = "Nirnhoned",    abbrev = "Nirn",  group = "bcw" },
    { key = "triune",       label = "Jewelry: Triune",       shortLabel = "Triune",       abbrev = "Triune", group = "jewelry" },
    { key = "swift",        label = "Jewelry: Swift",        shortLabel = "Swift",        abbrev = "Swift", group = "jewelry" },
    { key = "protective",   label = "Jewelry: Protective",   shortLabel = "Protective",   abbrev = "Prot",  group = "jewelry" },
    { key = "bloodthirsty", label = "Jewelry: Bloodthirsty", shortLabel = "Bloodthirsty", abbrev = "Bloodthirsty", group = "jewelry" },
    { key = "harmony",      label = "Jewelry: Harmony",      shortLabel = "Harmony",      abbrev = "Harmony", group = "jewelry" },
    { key = "infused",      label = "Jewelry: Infused",      shortLabel = "Infused",      abbrev = "Infused", group = "jewelry" },
}
local VALID_OPTIONAL_RESEARCH_TRAIT = {}
local VALID_OPTIONAL_JEWELRY_TRAIT = {}
for _, spec in ipairs(RESEARCH_OPTIONAL_TRAITS) do
    VALID_OPTIONAL_RESEARCH_TRAIT[spec.key] = true
    if spec.group == "jewelry" then
        VALID_OPTIONAL_JEWELRY_TRAIT[spec.key] = true
    end
end
local DEFAULT_OPTIONAL_RESEARCH_TRAITS = {
    nirnhoned  = true,
    triune     = true,
    swift      = true,
    protective = true,
}
local EMPTY_OPTIONAL_RESEARCH_TRAITS = {}
local cachedDefaultOptionalTraits = nil

local function InvalidateDefaultOptionalResearchTraitsCache()
    cachedDefaultOptionalTraits = nil
end

DataStore.RESEARCH_OPTIONAL_TRAITS = RESEARCH_OPTIONAL_TRAITS
DataStore.DEFAULT_OPTIONAL_RESEARCH_TRAITS = DEFAULT_OPTIONAL_RESEARCH_TRAITS
local PREFERRED_SERVERS = { "NA", "EU", "PTS" }
local SERVER_RANK = { NA = 1, EU = 2, PTS = 3 }
local TIER_RANK = { primary = 1, alternate = 2, vanity = 3 }
local MERGE_CHAR_MAP_FIELDS = { "activeQuestNpcs", "overrides" }
local BOOLEAN_MAP_SETTING_KEYS = {
    "hiddenTabs",
    "hiddenRows",
    "hiddenTodoRows",
    "hiddenCharCols",
    "hiddenSetStationCols",
    "hiddenStickerbookCols",
    "collapsedSections",
    "pinnedRows",
}

local DICT_MAP_KEYS = {
    primaryAccounts = true,
    primaryAccountOrder = true,
    alternateAccounts = true,
    alternateAccountOrder = true,
    pinnedRows = true,
    pinnedRowLabels = true,
    hiddenRows = true,
    hiddenTodoRows = true,
    hiddenSetStationCols = true,
    setStationColOrder = true,
    hiddenStickerbookCols = true,
    stickerbookColOrder = true,
    vanityAccountOrder = true,
    hiddenCharCols = true,
    hiddenTabs = true,
    sectionOrder = true,
    collapsedSections = true,
    tabOrder = true,
    defaultOptionalJewelryTraits = true,
}

internal.SCHEMA_VERSION = SCHEMA_VERSION
internal.ACCOUNT_MAP_KEYS = ACCOUNT_MAP_KEYS
internal.DICT_MAP_KEYS = DICT_MAP_KEYS
internal.STATION_KEYS = STATION_KEYS
internal.PREFERRED_SERVERS = PREFERRED_SERVERS
internal.SERVER_RANK = SERVER_RANK
internal.TIER_RANK = TIER_RANK
internal.MERGE_CHAR_MAP_FIELDS = MERGE_CHAR_MAP_FIELDS
internal.BOOLEAN_MAP_SETTING_KEYS = BOOLEAN_MAP_SETTING_KEYS

local function DeepCopy(src)
    if type(src) ~= "table" then return src end
    local copy = {}
    for k, v in pairs(src) do
        copy[k] = DeepCopy(v)
    end
    return copy
end

local normAcctCache = {}
local normAcctCacheCount = 0
local NORM_ACCT_CACHE_MAX = 256

function DataStore.NormalizeAccountName(name)
    if type(name) ~= "string" or name == "" then return "" end
    local cached = normAcctCache[name]
    if cached ~= nil then return cached end
    local trimmed = zo_strtrim(name):lower()
    local result
    if trimmed == "" or trimmed == "@" then
        result = ""
    elseif trimmed:sub(1, 1) ~= "@" then
        result = "@" .. trimmed
    else
        result = trimmed
    end
    if normAcctCacheCount >= NORM_ACCT_CACHE_MAX then
        normAcctCache = {}
        normAcctCacheCount = 0
    end
    normAcctCache[name] = result
    normAcctCacheCount = normAcctCacheCount + 1
    return result
end

local cachedCurAccountRaw = nil
local cachedCurAccountKey = ""
local function GetCurrentAccountKey()
    local raw = DT.account
    if raw ~= cachedCurAccountRaw then
        cachedCurAccountRaw = raw
        cachedCurAccountKey = DataStore.NormalizeAccountName(raw)
    end
    return cachedCurAccountKey
end

local function NormalizeServerName(server)
    if type(server) ~= "string" or server == "" then return "" end
    if DT.NormalizeServerName then
        return DT.NormalizeServerName(server)
    end
    local lower = server:lower()
    if lower == "pts" or lower:find("pts", 1, true) then
        return "PTS"
    elseif lower == "eu" or lower:find("^eu%s") or lower:find("%-eu$") or lower:find("eu megaserver", 1, true) then
        return "EU"
    elseif lower == "na" or lower:find("^na%s") or lower:find("na megaserver", 1, true)
        or lower:find("^xb1live") or lower:find("^ps4live") or lower:find("^ps5live")
        or lower:find("live$")
    then
        return "NA"
    end
    return server
end

local function BuildAccountRankMap(orderList)
    local rank = {}
    if type(orderList) == "table" then
        for idx, acct in ipairs(orderList) do
            local norm = DataStore.NormalizeAccountName(acct)
            if norm ~= "" and not rank[norm] then
                rank[norm] = idx
            end
        end
    end
    return rank
end

local function NormalizeAccountOrder(map, rawOrder)
    local clean = {}
    local seen = {}
    if type(map) == "table" then
        if type(rawOrder) == "table" then
            for _, acct in ipairs(rawOrder) do
                local norm = DataStore.NormalizeAccountName(acct)
                if norm ~= "" and map[norm] and not seen[norm] then
                    seen[norm] = true
                    table.insert(clean, norm)
                end
            end
        end
        local extras = {}
        for acct, enabled in pairs(map) do
            if enabled then
                local norm = DataStore.NormalizeAccountName(acct)
                if norm ~= "" and not seen[norm] then
                    seen[norm] = true
                    table.insert(extras, norm)
                end
            end
        end
        table.sort(extras)
        for _, norm in ipairs(extras) do
            table.insert(clean, norm)
        end
    end
    return clean
end

-- Helper to serialize/parse comma-separated account lists for LAM settings
function DataStore.FormatAccountList(map, orderList)
    if type(map) ~= "table" then return "" end
    return table.concat(NormalizeAccountOrder(map, orderList), ", ")
end

function DataStore.ParseAccountList(str)
    local map = {}
    local order = {}
    for token in string.gmatch(str or "", "[^,;]+") do
        local norm = DataStore.NormalizeAccountName(token)
        if norm ~= "" and not map[norm] then
            map[norm] = true
            table.insert(order, norm)
        end
    end
    return map, order
end

local function EnsureAccountFields(acctRec, server, displayAccount)
    if type(acctRec) ~= "table" then return nil end

    local disp = (type(acctRec.displayName) == "string" and acctRec.displayName ~= "" and acctRec.displayName)
        or (type(acctRec.account) == "string" and acctRec.account ~= "" and acctRec.account)
        or displayAccount
        or ""

    acctRec.displayName = disp
    acctRec.account = disp
    acctRec.server = acctRec.server or server
    acctRec.dragonguardChestUnlocked = acctRec.dragonguardChestUnlocked == true
    if acctRec.dragonguardChestProgress ~= nil and type(acctRec.dragonguardChestProgress) ~= "number" then
        acctRec.dragonguardChestProgress = nil
    end
    if acctRec.dragonguardChestRequired ~= nil and type(acctRec.dragonguardChestRequired) ~= "number" then
        acctRec.dragonguardChestRequired = nil
    end
    acctRec.talesOfTributeUnlocked = acctRec.talesOfTributeUnlocked == true
    if acctRec.hasSummersetAccess ~= nil then
        acctRec.hasSummersetAccess = acctRec.hasSummersetAccess == true
    end
    if acctRec.transmuteCrystals ~= nil and type(acctRec.transmuteCrystals) ~= "number" then
        acctRec.transmuteCrystals = nil
    end
    if acctRec.transmuteCrystalsMax ~= nil and type(acctRec.transmuteCrystalsMax) ~= "number" then
        acctRec.transmuteCrystalsMax = nil
    end
    if acctRec.transmuteCrystalsUpdated ~= nil and type(acctRec.transmuteCrystalsUpdated) ~= "number" then
        acctRec.transmuteCrystalsUpdated = nil
    end
    if acctRec.undauntedKeys ~= nil and type(acctRec.undauntedKeys) ~= "number" then
        acctRec.undauntedKeys = nil
    end
    if acctRec.undauntedKeysUpdated ~= nil and type(acctRec.undauntedKeysUpdated) ~= "number" then
        acctRec.undauntedKeysUpdated = nil
    end

    if type(acctRec.mailUnreadCount) ~= "number" then
        acctRec.mailUnreadCount = 0
    end
    if type(acctRec.overrides) ~= "table" then
        acctRec.overrides = {}
    end
    if type(acctRec.companionBuffs) ~= "table" then
        acctRec.companionBuffs = {}
    end
    if type(acctRec.setStations) ~= "table" then
        acctRec.setStations = {}
    end
    local ss = acctRec.setStations
    if type(ss.primaryHouseId) ~= "number" then ss.primaryHouseId = 0 end
    if type(ss.primaryHouseName) ~= "string" then ss.primaryHouseName = "" end
    if type(ss.stations) ~= "table" then ss.stations = {} end
    for _, stKey in ipairs(STATION_KEYS) do
        if type(ss.stations[stKey]) ~= "table" then
            ss.stations[stKey] = {}
        end
        local st = ss.stations[stKey]
        if type(st.sets) ~= "table" then st.sets = {} end
        if type(st.unlockedCount) ~= "number" then st.unlockedCount = 0 end
        if type(st.totalCount) ~= "number" then st.totalCount = 0 end
        if type(st.lastScanned) ~= "number" then st.lastScanned = 0 end
    end
    if type(acctRec.characters) ~= "table" then
        acctRec.characters = {}
    end
    if type(acctRec.charOrder) ~= "table" then
        acctRec.charOrder = {}
    end

    return acctRec
end

local function EnsureCharacterFields(charRec, server, displayAccount, charId)
    if type(charRec) ~= "table" then return nil end

    charRec.charId = charRec.charId or charId
    if type(charRec.name) ~= "string" or charRec.name == "" then
        local useLiveName = (charId == DT.charId
            and DataStore.NormalizeAccountName(displayAccount) == GetCurrentAccountKey()
            and server == DT.server
            and type(DT.charName) == "string"
            and DT.charName ~= "")
        charRec.name = useLiveName and DT.charName or charId
    end
    charRec.account = displayAccount or charRec.account or ""
    charRec.server = charRec.server or server
    if type(charRec.classId) ~= "number" then charRec.classId = 0 end
    if type(charRec.className) ~= "string" then charRec.className = "" end
    if type(charRec.alliance) ~= "number" then charRec.alliance = 0 end
    if type(charRec.level) ~= "number" then charRec.level = 1 end
    if type(charRec.cp) ~= "number" then charRec.cp = 0 end
    if type(charRec.lastSeen) ~= "number" then charRec.lastSeen = 0 end

    -- Riding
    if type(charRec.riding) ~= "table" then charRec.riding = {} end
    local r = charRec.riding
    if type(r.speed) ~= "number" then r.speed = 0 end
    if type(r.maxSpeed) ~= "number" then r.maxSpeed = 60 end
    if type(r.stamina) ~= "number" then r.stamina = 0 end
    if type(r.maxStamina) ~= "number" then r.maxStamina = 60 end
    if type(r.capacity) ~= "number" then r.capacity = 0 end
    if type(r.maxCapacity) ~= "number" then r.maxCapacity = 60 end
    r.maxed = r.maxed == true
    if type(r.nextTrainTime) ~= "number" then r.nextTrainTime = 0 end

    -- LFG daily transmute rewards (Random Dungeon / Battleground)
    if type(charRec.lfg) ~= "table" then charRec.lfg = {} end

    -- Crafting certifications & daily writ progress
    if type(charRec.crafting) ~= "table" then charRec.crafting = {} end
    local c = charRec.crafting
    if type(c.certified) ~= "table" then c.certified = {} end
    if type(c.certifiedCount) ~= "number" then c.certifiedCount = 0 end
    if type(c.started) ~= "table" then c.started = {} end
    if type(c.done) ~= "table" then c.done = {} end
    if type(c.bankedDone) ~= "table" then c.bankedDone = {} end

    -- Crafting leveled (BCWJAEP): [craftKey] = { rank, passive, maxPassive, leveled }
    if type(charRec.craftingLeveled) ~= "table" then charRec.craftingLeveled = {} end

    -- Trait research (BS, CL, WW, JW): active finish timestamps & missing counts
    if type(charRec.traitResearch) ~= "table" then charRec.traitResearch = {} end
    local tr = charRec.traitResearch
    tr.allMaxed = tr.allMaxed == true
    tr.onlyNirnhoned = tr.onlyNirnhoned == true
    if type(tr.totalMissing) ~= "number" then tr.totalMissing = 0 end
    if type(tr.nonNirnhonedMissing) ~= "number" then tr.nonNirnhonedMissing = 0 end
    if type(tr.unstartedTotal) ~= "number" then tr.unstartedTotal = 0 end
    if type(tr.unstartedNonNirnhoned) ~= "number" then tr.unstartedNonNirnhoned = 0 end
    if type(tr.crafts) ~= "table" then tr.crafts = {} end

    -- Optional research traits per character (nil = column default; {} = all traits required)
    if charRec.researchOptionalTraits ~= nil then
        if type(charRec.researchOptionalTraits) ~= "table" then
            charRec.researchOptionalTraits = nil
        else
            for k, v in pairs(charRec.researchOptionalTraits) do
                if not VALID_OPTIONAL_RESEARCH_TRAIT[k] or v ~= true then
                    charRec.researchOptionalTraits[k] = nil
                end
            end
        end
    end

    -- Research scroll cooldown (20h per craft / overall)
    if type(charRec.researchScroll) ~= "table" then charRec.researchScroll = {} end
    local rs = charRec.researchScroll
    if type(rs.readyAt) ~= "number" then rs.readyAt = 0 end
    if type(rs.byCraft) ~= "table" then rs.byCraft = {} end
    if type(rs.allReadyAt) ~= "number" then
        local maxCraft = 0
        for _, ts in pairs(rs.byCraft) do
            if type(ts) == "number" and ts > maxCraft then
                maxCraft = ts
            end
        end
        -- Preserve legacy manual / "all" scroll cooldown when upgrading pre-allReadyAt SavedVariables
        rs.allReadyAt = (rs.readyAt > maxCraft) and rs.readyAt or 0
    end

    -- Summonable companions on this character: [compKey] = true/false
    if type(charRec.companions) ~= "table" then charRec.companions = {} end

    -- Legerdemain fence & launder daily counters
    if type(charRec.legerdemain) ~= "table" then charRec.legerdemain = {} end
    local leg = charRec.legerdemain
    if type(leg.fenceUsed) ~= "number" then leg.fenceUsed = 0 end
    if type(leg.fenceMax) ~= "number" then leg.fenceMax = 0 end
    if type(leg.launderUsed) ~= "number" then leg.launderUsed = 0 end
    if type(leg.launderMax) ~= "number" then leg.launderMax = 0 end

    -- Hireling passives ([craftKey] = rank 0..3)
    if type(charRec.hirelings) ~= "table" then charRec.hirelings = {} end

    -- Character unlocks (auto-detected)
    if type(charRec.unlocks) ~= "table" then charRec.unlocks = {} end
    local u = charRec.unlocks
    u.shadowySupplier = u.shadowySupplier == true
    u.dragonguard = u.dragonguard == true
    u.talesOfTribute = u.talesOfTribute == true
    u.dragonguardChest = u.dragonguardChest == true
    if u.dragonguardChestProgress ~= nil and type(u.dragonguardChestProgress) ~= "number" then
        u.dragonguardChestProgress = nil
    end
    if u.dragonguardChestRequired ~= nil and type(u.dragonguardChestRequired) ~= "number" then
        u.dragonguardChestRequired = nil
    end

    -- Skill lines snapshot
    if type(charRec.skills) ~= "table" then charRec.skills = {} end
    local sk = charRec.skills
    if type(sk.classLines) ~= "table" then sk.classLines = {} end
    sk.classMasteryUnlocked = sk.classMasteryUnlocked == true
    if type(sk.subclasses) ~= "table" then sk.subclasses = {} end
    if type(sk.lines) ~= "table" then sk.lines = {} end

    -- Fixed daily task states, dynamic dailies, manual per-cell overrides, and active quest NPC attribution
    if type(charRec.tasks) ~= "table" then charRec.tasks = {} end
    if type(charRec.eventDailies) ~= "table" then charRec.eventDailies = {} end
    if type(charRec.zoneDailies) ~= "table" then charRec.zoneDailies = {} end
    if type(charRec.overrides) ~= "table" then charRec.overrides = {} end
    if type(charRec.activeQuestNpcs) ~= "table" then charRec.activeQuestNpcs = {} end

    return charRec
end

local function HasActiveOverrideFields(ov, todayKey)
    if type(ov) ~= "table" then return false end
    for k, v in pairs(ov) do
        if v ~= nil then
            if k == "manualDoneDay" then
                if type(v) == "number" and (type(todayKey) ~= "number" or v >= todayKey) then
                    return true
                end
            elseif v ~= false then
                return true
            end
        end
    end
    return false
end

local function PruneExpiredOverrides(overrides, todayKey)
    if type(overrides) ~= "table" or type(todayKey) ~= "number" then return end
    for rowId, ov in pairs(overrides) do
        if type(ov) ~= "table" then
            overrides[rowId] = nil
        else
            if ov.manualDoneDay ~= nil then
                if type(ov.manualDoneDay) ~= "number" or ov.manualDoneDay < todayKey then
                    ov.manualDoneDay = nil
                end
            end
            if not HasActiveOverrideFields(ov, todayKey) then
                overrides[rowId] = nil
            end
        end
    end
end

local function BuildOrderedCharIds(acctRec, seedLists)
    local order = {}
    local seen = {}
    local chars = acctRec.characters
    if type(seedLists) == "table" then
        for _, list in ipairs(seedLists) do
            if type(list) == "table" then
                for _, cid in ipairs(list) do
                    if type(chars[cid]) == "table" and not seen[cid] then
                        seen[cid] = true
                        table.insert(order, cid)
                    end
                end
            end
        end
    end
    local extras = {}
    for cid, rec in pairs(chars) do
        if not seen[cid] and type(rec) == "table" then
            seen[cid] = true
            table.insert(extras, { id = cid, name = rec.name or "" })
        end
    end
    table.sort(extras, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.id) < tostring(b.id)
    end)
    for _, item in ipairs(extras) do
        table.insert(order, item.id)
    end
    return order
end

local function NormalizeCharOrder(acctRec)
    acctRec.charOrder = BuildOrderedCharIds(acctRec, { acctRec.charOrder })
    return acctRec.charOrder
end

internal.DeepCopy = DeepCopy
internal.GetCurrentAccountKey = GetCurrentAccountKey
internal.NormalizeServerName = NormalizeServerName
internal.BuildAccountRankMap = BuildAccountRankMap
internal.NormalizeAccountOrder = NormalizeAccountOrder
internal.EnsureAccountFields = EnsureAccountFields
internal.EnsureCharacterFields = EnsureCharacterFields
internal.HasActiveOverrideFields = HasActiveOverrideFields
internal.PruneExpiredOverrides = PruneExpiredOverrides
internal.BuildOrderedCharIds = BuildOrderedCharIds
internal.NormalizeCharOrder = NormalizeCharOrder
internal.VALID_OPTIONAL_JEWELRY_TRAIT = VALID_OPTIONAL_JEWELRY_TRAIT
internal.InvalidateDefaultOptionalResearchTraitsCache = InvalidateDefaultOptionalResearchTraitsCache

function DataStore.GetSettings()
    return DataStore.settings
end

function DataStore.GetServers()
    return DataStore.root and DataStore.root.servers or nil
end

function DataStore.GetDateFormat()
    local s = DataStore.settings
    if type(s) == "table" and s.dateFormat == "DD/MM" then
        return "DD/MM"
    end
    return "MM/DD"
end

function DataStore.SetDateFormat(fmt)
    local s = DataStore.settings
    if type(s) ~= "table" then return end
    s.dateFormat = (fmt == "DD/MM") and "DD/MM" or "MM/DD"
end

-- Classify an account into "primary", "alternate", or "vanity"
function DataStore.GetAccountTier(accountName)
    local norm = DataStore.NormalizeAccountName(accountName)
    local settings = DataStore.settings
    if not settings or norm == "" then return "vanity" end
    if settings.primaryAccounts and settings.primaryAccounts[norm] then
        return "primary"
    end
    if settings.alternateAccounts and settings.alternateAccounts[norm] then
        return "alternate"
    end
    return "vanity"
end

function DataStore.GetServerRecord(server, create)
    if not DataStore.root or type(DataStore.root.servers) ~= "table" then return nil end
    server = server or DT.server
    local servers = DataStore.root.servers
    if type(servers[server]) ~= "table" then
        if not create then return nil end
        servers[server] = {
            accounts = {},
        }
    end
    if type(servers[server].accounts) ~= "table" then
        servers[server].accounts = {}
    end
    return servers[server]
end

function DataStore.GetAccountRecord(server, accountName, create)
    server = server or DT.server
    local rawAccount = accountName or DT.account
    local acctKey = DataStore.NormalizeAccountName(rawAccount)
    if acctKey == "" then return nil end

    local srv = DataStore.GetServerRecord(server, create)
    if not srv then return nil end

    local rec = srv.accounts[acctKey]
    local needsEnsure = false
    if not rec and rawAccount ~= acctKey and type(srv.accounts[rawAccount]) == "table" then
        -- Lazily migrate mixed-case legacy key if encountered
        rec = srv.accounts[rawAccount]
        srv.accounts[acctKey] = rec
        srv.accounts[rawAccount] = nil
        needsEnsure = true
    end

    if type(rec) ~= "table" then
        if not create then return nil end
        rec = {
            account = rawAccount,
            displayName = rawAccount,
            server = server,
        }
        srv.accounts[acctKey] = rec
        needsEnsure = true
    end

    if create or needsEnsure then
        EnsureAccountFields(rec, server, rawAccount)
    end

    -- Keep user-facing casing fresh for the currently logged-in account
    if acctKey == GetCurrentAccountKey() and type(DT.account) == "string" and DT.account ~= "" then
        if rec.displayName ~= DT.account then
            rec.displayName = DT.account
            rec.account = DT.account
        end
    end

    return rec
end

function DataStore.GetCharacterRecord(server, accountName, charId, create)
    server = server or DT.server
    accountName = accountName or DT.account
    charId = charId or DT.charId
    if not charId or charId == "" then return nil end

    local acct = DataStore.GetAccountRecord(server, accountName, create)
    if not acct then return nil end

    local charRec = acct.characters[charId]
    local created = false
    if type(charRec) ~= "table" then
        if not create then return nil end
        charRec = {}
        acct.characters[charId] = charRec
        created = true

        -- Insert into charOrder only if not already present
        local existsInOrder = false
        for _, existingId in ipairs(acct.charOrder) do
            if existingId == charId then
                existsInOrder = true
                break
            end
        end
        if not existsInOrder then
            table.insert(acct.charOrder, charId)
        end
    end

    if create or created then
        EnsureCharacterFields(charRec, server, acct.displayName or acct.account, charId)
    end
    return charRec
end

-- Update or clear a character's Research Scroll cooldown (single-craft or "all"/nil).
-- Passing readyAt <= 0 (or nil) clears the specified craft (or all cooldowns when craftType is nil/"all").
function DataStore.SetResearchScrollCooldown(charRec, craftType, readyAt)
    if type(charRec) ~= "table" then return false end
    if type(charRec.researchScroll) ~= "table" then
        charRec.researchScroll = { readyAt = 0, allReadyAt = 0, byCraft = {} }
    end
    local rs = charRec.researchScroll
    if type(rs.byCraft) ~= "table" then
        rs.byCraft = {}
    end

    local ts = tonumber(readyAt) or 0
    if ts < 0 then ts = 0 end

    if craftType == nil or craftType == "all" then
        if ts <= 0 then
            rs.readyAt = 0
            rs.allReadyAt = 0
            rs.byCraft = {}
        else
            rs.allReadyAt = ts
            if ts > (rs.readyAt or 0) then
                rs.readyAt = ts
            end
        end
    else
        if ts <= 0 then
            rs.byCraft[craftType] = nil
        else
            rs.byCraft[craftType] = ts
        end
        local maxReady = tonumber(rs.allReadyAt) or 0
        for _, craftTs in pairs(rs.byCraft) do
            if type(craftTs) == "number" and craftTs > maxReady then
                maxReady = craftTs
            end
        end
        rs.readyAt = maxReady
    end

    return true
end

-- Return true if charRec is the 1st character in a Primary or Alternate account's order (column 1).
function DataStore.IsFirstPrimaryOrAltChar(charRec, server)
    if type(charRec) ~= "table" or type(charRec.charId) ~= "string" or charRec.charId == "" then
        return false
    end
    local acctName = charRec.account
    if type(acctName) ~= "string" or acctName == "" then return false end
    local tier = DataStore.GetAccountTier(acctName)
    if tier ~= "primary" and tier ~= "alternate" then
        return false
    end
    local srv = server or charRec.server or DT.server
    local acctRec = DataStore.GetAccountRecord(srv, acctName, false)
    if not acctRec or type(acctRec.characters) ~= "table" then return false end
    local ordered = BuildOrderedCharIds(acctRec, { acctRec.charOrder })
    return ordered[1] == charRec.charId
end

function DataStore.GetDefaultOptionalResearchTraits()
    if cachedDefaultOptionalTraits then
        return cachedDefaultOptionalTraits
    end
    local res = { nirnhoned = true }
    local s = DataStore.settings
    local src = (type(s) == "table" and type(s.defaultOptionalJewelryTraits) == "table")
        and s.defaultOptionalJewelryTraits
        or DEFAULT_SETTINGS.defaultOptionalJewelryTraits
    for k, enabled in pairs(src) do
        if enabled == true and VALID_OPTIONAL_JEWELRY_TRAIT[k] then
            res[k] = true
        end
    end
    cachedDefaultOptionalTraits = res
    return res
end

function DataStore.GetDefaultOptionalJewelryTrait(traitKey)
    if not VALID_OPTIONAL_JEWELRY_TRAIT[traitKey] then return false end
    local s = DataStore.settings
    local src = (type(s) == "table" and type(s.defaultOptionalJewelryTraits) == "table")
        and s.defaultOptionalJewelryTraits
        or DEFAULT_SETTINGS.defaultOptionalJewelryTraits
    return src[traitKey] == true
end

function DataStore.SetDefaultOptionalJewelryTrait(traitKey, isOptional)
    if not VALID_OPTIONAL_JEWELRY_TRAIT[traitKey] then return false end
    local s = DataStore.settings
    if type(s) ~= "table" then return false end
    if type(s.defaultOptionalJewelryTraits) ~= "table" then
        s.defaultOptionalJewelryTraits = DeepCopy(DEFAULT_SETTINGS.defaultOptionalJewelryTraits)
    end
    s.defaultOptionalJewelryTraits[traitKey] = (isOptional == true) and true or nil
    InvalidateDefaultOptionalResearchTraitsCache()
    return true
end

function DataStore.ResetDefaultOptionalJewelryTraits()
    local s = DataStore.settings
    if type(s) ~= "table" then return false end
    s.defaultOptionalJewelryTraits = DeepCopy(DEFAULT_SETTINGS.defaultOptionalJewelryTraits)
    InvalidateDefaultOptionalResearchTraitsCache()
    return true
end

function DataStore.FormatDefaultOptionalTraitsLabel()
    local defaultsMap = DataStore.GetDefaultOptionalResearchTraits()
    local totalJewelry = 0
    local enabled = {}
    for _, spec in ipairs(RESEARCH_OPTIONAL_TRAITS) do
        if spec.group == "jewelry" then
            totalJewelry = totalJewelry + 1
            if defaultsMap[spec.key] == true then
                table.insert(enabled, spec.abbrev or spec.shortLabel or spec.key)
            end
        end
    end
    if #enabled == 0 then
        return "Default Optional (Nirn)"
    elseif #enabled >= totalJewelry then
        return "Default Optional (Nirn + All Jewelry)"
    end
    return "Default Optional (Nirn + " .. table.concat(enabled, "/") .. ")"
end

function DataStore.HasCustomResearchOptionalTraits(charRec)
    return type(charRec) == "table" and type(charRec.researchOptionalTraits) == "table"
end

function DataStore.GetEffectiveOptionalResearchTraits(charRec, isFirstPrimaryOrAlt)
    if type(charRec) == "table" and type(charRec.researchOptionalTraits) == "table" then
        return charRec.researchOptionalTraits
    end
    if isFirstPrimaryOrAlt == nil and type(charRec) == "table" then
        isFirstPrimaryOrAlt = DataStore.IsFirstPrimaryOrAltChar(charRec)
    end
    if isFirstPrimaryOrAlt then
        return EMPTY_OPTIONAL_RESEARCH_TRAITS
    end
    return DataStore.GetDefaultOptionalResearchTraits()
end

function DataStore.SetResearchOptionalTrait(charRec, traitKey, isOptional, isFirstPrimaryOrAlt)
    if type(charRec) ~= "table" or not VALID_OPTIONAL_RESEARCH_TRAIT[traitKey] then
        return false
    end
    if type(charRec.researchOptionalTraits) ~= "table" then
        if isFirstPrimaryOrAlt == nil then
            isFirstPrimaryOrAlt = DataStore.IsFirstPrimaryOrAltChar(charRec)
        end
        charRec.researchOptionalTraits = isFirstPrimaryOrAlt and {} or DeepCopy(DataStore.GetDefaultOptionalResearchTraits())
    end
    charRec.researchOptionalTraits[traitKey] = (isOptional == true) and true or nil
    return true
end

function DataStore.SetResearchOptionalPreset(charRec, preset)
    if type(charRec) ~= "table" then return false end
    if preset == "reset" then
        charRec.researchOptionalTraits = nil
        return true
    elseif preset == "all_required" then
        charRec.researchOptionalTraits = {}
        return true
    elseif preset == "default_optional" then
        charRec.researchOptionalTraits = DeepCopy(DataStore.GetDefaultOptionalResearchTraits())
        return true
    end
    return false
end

-- Prune deleted characters and sync character-select order for the active account/server.
-- Only runs when GetNumCharacters() > 0 to avoid accidental wipes on unavailable API state.
function DataStore.PruneDeletedCharacters(server, accountName)
    server = server or DT.server
    accountName = accountName or DT.account
    if server ~= DT.server then return end
    if DataStore.NormalizeAccountName(accountName) ~= GetCurrentAccountKey() then return end
    if not GetNumCharacters or not GetCharacterInfo then return end

    local numChars = GetNumCharacters()
    if numChars <= 0 then return end

    local acct = DataStore.GetAccountRecord(server, accountName, false)
    if not acct or type(acct.characters) ~= "table" then return end

    local liveIds = {}
    local liveOrder = {}
    for i = 1, numChars do
        local rawName, _, _, _, _, _, id = GetCharacterInfo(i)
        if id and id ~= "" then
            liveIds[id] = true
            table.insert(liveOrder, id)
            local existing = acct.characters[id]
            if type(existing) == "table" and rawName and rawName ~= "" then
                existing.name = zo_strformat("<<1>>", rawName)
            end
        end
    end

    -- Abort pruning if GetCharacterInfo returned an incomplete roster
    if #liveOrder ~= numChars then return end

    -- Never prune the currently logged-in character
    if DT.charId and DT.charId ~= "" then
        liveIds[DT.charId] = true
    end

    for charId in pairs(acct.characters) do
        if not liveIds[charId] then
            acct.characters[charId] = nil
            DataStore.SetCharColHidden(server, accountName, charId, false)
        end
    end

    -- Preserve existing relative order of still-live characters in acct.charOrder,
    -- then append any newly created live characters in ESO character-select order.
    acct.charOrder = BuildOrderedCharIds(acct, { acct.charOrder, liveOrder })
end

-- Manual cell override helpers (works uniformly on both charRec and acctRec)
function DataStore.GetOverride(rec, rowId, todayKey)
    if type(rec) ~= "table" or type(rec.overrides) ~= "table" or not rowId then return nil end
    local ov = rec.overrides[rowId]
    if type(ov) ~= "table" then return nil end

    if todayKey == nil and DT.ResetTime and DT.ResetTime.GetTodayKey then
        todayKey = DT.ResetTime.GetTodayKey(rec.server or DT.server)
    end

    if ov.manualDoneDay ~= nil and type(todayKey) == "number" then
        if type(ov.manualDoneDay) ~= "number" or ov.manualDoneDay < todayKey then
            ov.manualDoneDay = nil
        end
    end

    if not HasActiveOverrideFields(ov, todayKey) then
        rec.overrides[rowId] = nil
        return nil
    end

    return ov
end

function DataStore.SetOverrideField(rec, rowId, field, value)
    if type(rec) ~= "table" or not rowId or not field then return end
    if type(rec.overrides) ~= "table" then
        rec.overrides = {}
    end

    local ov = rec.overrides[rowId]
    if type(ov) ~= "table" then
        ov = {}
        rec.overrides[rowId] = ov
    end

    -- Normalize false -> nil so SavedVariables never stores stale false flags
    if value == false then
        value = nil
    end

    -- Mutual exclusion between manualDoneDay and manualNA
    if field == "manualDoneDay" and value ~= nil then
        ov.manualNA = nil
    elseif field == "manualNA" and value == true then
        ov.manualDoneDay = nil
    end

    ov[field] = value

    -- Prune expired manualDoneDay so empty override tables get cleaned up
    local todayKey = (DT.ResetTime and DT.ResetTime.GetTodayKey) and DT.ResetTime.GetTodayKey(rec.server or DT.server) or nil
    if ov.manualDoneDay ~= nil then
        if type(ov.manualDoneDay) ~= "number" then
            ov.manualDoneDay = nil
        elseif type(todayKey) == "number" and ov.manualDoneDay < todayKey then
            ov.manualDoneDay = nil
        end
    end

    -- Clean empty table
    if not HasActiveOverrideFields(ov, todayKey) then
        rec.overrides[rowId] = nil
    end
end

function DataStore.ClearOverride(rec, rowId)
    if type(rec) == "table" and type(rec.overrides) == "table" and rowId then
        rec.overrides[rowId] = nil
    end
end

function DataStore.DeleteAccount(server, accountName)
    if not DataStore.root or type(DataStore.root.servers) ~= "table" then return false end
    if type(server) ~= "string" or server == "" then return false end
    local acctKey = DataStore.NormalizeAccountName(accountName)
    if acctKey == "" then return false end
    local srv = DataStore.root.servers[server]
    if type(srv) ~= "table" or type(srv.accounts) ~= "table" then return false end
    if srv.accounts[acctKey] == nil then return false end
    srv.accounts[acctKey] = nil

    -- Prune orphaned per-account and per-character UI keys in settings
    local settings = DataStore.settings
    if type(settings) == "table" then
        local acctColKey = string.format("%s:%s", server, acctKey)
        local charPrefix = acctColKey .. ":"

        if type(settings.hiddenTabs) == "table" then
            settings.hiddenTabs[acctColKey] = nil
        end
        if type(settings.tabOrder) == "table" then
            for i = #settings.tabOrder, 1, -1 do
                if settings.tabOrder[i] == acctColKey then
                    table.remove(settings.tabOrder, i)
                end
            end
        end
        if type(settings.hiddenSetStationCols) == "table" then
            settings.hiddenSetStationCols[acctColKey] = nil
        end
        if type(settings.setStationColOrder) == "table" then
            for i = #settings.setStationColOrder, 1, -1 do
                if settings.setStationColOrder[i] == acctColKey then
                    table.remove(settings.setStationColOrder, i)
                end
            end
        end
        local stillInLMAS = false
        if DataStore.GetStickerbookColumns then
            local allSBCols = DataStore.GetStickerbookColumns(true)
            if type(allSBCols) == "table" then
                for _, col in ipairs(allSBCols) do
                    if col and col.colId == acctColKey and col.inLMAS then
                        stillInLMAS = true
                        break
                    end
                end
            end
        end
        if stillInLMAS then
            -- Account still exists in LibMultiAccountSets: leave/mark it hidden on the
            -- Stickerbook tab instead of unhiding it (user can still unhide it later).
            if type(settings.hiddenStickerbookCols) ~= "table" then
                settings.hiddenStickerbookCols = {}
            end
            settings.hiddenStickerbookCols[acctColKey] = true
        else
            if type(settings.hiddenStickerbookCols) == "table" then
                settings.hiddenStickerbookCols[acctColKey] = nil
            end
            if type(settings.stickerbookColOrder) == "table" then
                for i = #settings.stickerbookColOrder, 1, -1 do
                    if settings.stickerbookColOrder[i] == acctColKey then
                        table.remove(settings.stickerbookColOrder, i)
                    end
                end
            end
        end
        if type(settings.hiddenCharCols) == "table" then
            local toRemove = {}
            for k in pairs(settings.hiddenCharCols) do
                if type(k) == "string" and k:sub(1, #charPrefix) == charPrefix then
                    table.insert(toRemove, k)
                end
            end
            for i = 1, #toRemove do
                settings.hiddenCharCols[toRemove[i]] = nil
            end
        end
        if type(settings.vanityAccountOrder) == "table" and type(settings.vanityAccountOrder[server]) == "table" then
            local vOrder = settings.vanityAccountOrder[server]
            for i = #vOrder, 1, -1 do
                if DataStore.NormalizeAccountName(vOrder[i]) == acctKey then
                    table.remove(vOrder, i)
                end
            end
            if #vOrder == 0 then
                settings.vanityAccountOrder[server] = nil
            end
        end
    end

    return true
end
