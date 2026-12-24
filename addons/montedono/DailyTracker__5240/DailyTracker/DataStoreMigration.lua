-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- DataStoreMigration.lua: SavedVariables defaults, schema v1->v2 migration,
-- startup orphan hygiene, stale-daily GC, and DataStore.Initialize.

local DT = DailyTracker
local DataStore = DT.DataStore
local internal = DataStore._internal

local SCHEMA_VERSION = internal.SCHEMA_VERSION
local DEFAULT_SETTINGS = DataStore.DEFAULT_SETTINGS
local ACCOUNT_MAP_KEYS = internal.ACCOUNT_MAP_KEYS
local DICT_MAP_KEYS = internal.DICT_MAP_KEYS
local STATION_KEYS = internal.STATION_KEYS
local MERGE_CHAR_MAP_FIELDS = internal.MERGE_CHAR_MAP_FIELDS
local BOOLEAN_MAP_SETTING_KEYS = internal.BOOLEAN_MAP_SETTING_KEYS
local VALID_OPTIONAL_JEWELRY_TRAIT = internal.VALID_OPTIONAL_JEWELRY_TRAIT
local InvalidateDefaultOptionalResearchTraitsCache = internal.InvalidateDefaultOptionalResearchTraitsCache

local DeepCopy = internal.DeepCopy
local NormalizeAccountOrder = internal.NormalizeAccountOrder
local EnsureAccountFields = internal.EnsureAccountFields
local EnsureCharacterFields = internal.EnsureCharacterFields
local PruneExpiredOverrides = internal.PruneExpiredOverrides

local function ApplyDefaults(target, defaults, allowLegacyAccountStrings)
    for k, v in pairs(defaults) do
        local cur = target[k]
        if cur == nil then
            target[k] = DeepCopy(v)
        elseif allowLegacyAccountStrings and ACCOUNT_MAP_KEYS[k] and type(cur) == "string" then
            local parsedMap, parsedOrder = DataStore.ParseAccountList(cur)
            target[k] = parsedMap
            local orderKey = (k == "primaryAccounts") and "primaryAccountOrder" or "alternateAccountOrder"
            if type(target[orderKey]) ~= "table" or #target[orderKey] == 0 then
                target[orderKey] = parsedOrder
            end
        elseif type(cur) ~= type(v) then
            target[k] = DeepCopy(v)
        elseif type(v) == "table" then
            -- Do not overwrite user-edited dictionary tables if already populated
            if not DICT_MAP_KEYS[k] then
                ApplyDefaults(cur, v, allowLegacyAccountStrings)
            end
        end
    end
end

local function MergeAccountRecords(dst, src)
    if type(src) ~= "table" then return end
    if not dst.displayName or dst.displayName == "" then
        dst.displayName = src.displayName or src.account
        dst.account = dst.displayName
    end
    if (src.lastLoginTime or 0) > (dst.lastLoginTime or 0) then
        dst.lastLoginTime = src.lastLoginTime
        dst.lastLoginDay = src.lastLoginDay
        if src.hasSummersetAccess ~= nil then
            dst.hasSummersetAccess = src.hasSummersetAccess == true
        end
    elseif dst.hasSummersetAccess == nil and src.hasSummersetAccess ~= nil then
        dst.hasSummersetAccess = src.hasSummersetAccess == true
    end
    if (src.dailyRewardClaimedDay or 0) > (dst.dailyRewardClaimedDay or 0) then
        dst.dailyRewardClaimedDay = src.dailyRewardClaimedDay
    end
    if type(src.transmuteCrystals) == "number"
        and ((src.transmuteCrystalsUpdated or 0) > (dst.transmuteCrystalsUpdated or 0) or type(dst.transmuteCrystals) ~= "number")
    then
        dst.transmuteCrystals = src.transmuteCrystals
        dst.transmuteCrystalsMax = src.transmuteCrystalsMax
        dst.transmuteCrystalsUpdated = src.transmuteCrystalsUpdated
    end
    if type(src.undauntedKeys) == "number"
        and ((src.undauntedKeysUpdated or 0) > (dst.undauntedKeysUpdated or 0) or type(dst.undauntedKeys) ~= "number")
    then
        dst.undauntedKeys = src.undauntedKeys
        dst.undauntedKeysUpdated = src.undauntedKeysUpdated
    end
    local dstScan = dst.mailLastScanTime or 0
    local srcScan = src.mailLastScanTime or 0
    if srcScan > dstScan then
        dst.mailCount = src.mailCount
        dst.mailUnreadCount = src.mailUnreadCount or dst.mailUnreadCount
        dst.mailLastScanTime = src.mailLastScanTime
        dst.mailEarliestExpiresAt = src.mailEarliestExpiresAt
        dst.mailEarliestSubject = src.mailEarliestSubject
        dst.mailSubDayAtScan = src.mailSubDayAtScan
        dstScan = srcScan
    end
    if src.mailInferredExpiresAt
        and (srcScan >= dstScan or (src.lastLoginTime or 0) > dstScan)
        and (not dst.mailInferredExpiresAt or src.mailInferredExpiresAt < dst.mailInferredExpiresAt) then
        dst.mailInferredExpiresAt = src.mailInferredExpiresAt
        dst.mailInferredFromChar = src.mailInferredFromChar
    end
    if src.dragonguardChestUnlocked then
        dst.dragonguardChestUnlocked = true
    end
    if type(src.dragonguardChestProgress) == "number"
        and (type(dst.dragonguardChestProgress) ~= "number" or src.dragonguardChestProgress > dst.dragonguardChestProgress)
    then
        dst.dragonguardChestProgress = src.dragonguardChestProgress
        if type(src.dragonguardChestRequired) == "number" and src.dragonguardChestRequired > 0 then
            dst.dragonguardChestRequired = src.dragonguardChestRequired
        end
    end
    if src.talesOfTributeUnlocked then
        dst.talesOfTributeUnlocked = true
    end
    if (src.dragonguardChestDoneDay or 0) > (dst.dragonguardChestDoneDay or 0) then
        dst.dragonguardChestDoneDay = src.dragonguardChestDoneDay
        dst.dragonguardChestLootedBy = src.dragonguardChestLootedBy
    end
    if type(src.overrides) == "table" then
        for rowId, ov in pairs(src.overrides) do
            if dst.overrides[rowId] == nil then
                dst.overrides[rowId] = ov
            end
        end
    end
    if type(src.companionBuffs) == "table" then
        for compKey, unlocked in pairs(src.companionBuffs) do
            if unlocked then
                dst.companionBuffs[compKey] = true
            end
        end
    end
    if type(src.setStations) == "table" and type(src.setStations.stations) == "table" then
        for _, stKey in ipairs(STATION_KEYS) do
            local sSt = src.setStations.stations[stKey]
            local dSt = dst.setStations.stations[stKey]
            if type(sSt) == "table" and (sSt.lastScanned or 0) > (dSt.lastScanned or 0) then
                dst.setStations.stations[stKey] = DeepCopy(sSt)
                if (src.setStations.primaryHouseId or 0) > 0 then
                    dst.setStations.primaryHouseId = src.setStations.primaryHouseId
                    dst.setStations.primaryHouseName = src.setStations.primaryHouseName or dst.setStations.primaryHouseName
                end
            end
        end
    end
    if type(src.characters) == "table" then
        for charId, cRec in pairs(src.characters) do
            if type(cRec) == "table" then
                local existing = dst.characters[charId]
                if type(existing) ~= "table" then
                    dst.characters[charId] = cRec
                else
                    local newer, older = existing, cRec
                    if (cRec.lastSeen or 0) > (existing.lastSeen or 0) then
                        newer, older = cRec, existing
                    end
                    for _, field in ipairs(MERGE_CHAR_MAP_FIELDS) do
                        if type(older[field]) == "table" then
                            if type(newer[field]) ~= "table" then
                                newer[field] = {}
                            end
                            for k, v in pairs(older[field]) do
                                if newer[field][k] == nil then
                                    newer[field][k] = v
                                end
                            end
                        end
                    end
                    if type(older.unlocks) == "table" then
                        if type(newer.unlocks) ~= "table" then
                            newer.unlocks = {}
                        end
                        if older.unlocks.dragonguardChest then
                            newer.unlocks.dragonguardChest = true
                        end
                        if type(older.unlocks.dragonguardChestProgress) == "number"
                            and (type(newer.unlocks.dragonguardChestProgress) ~= "number"
                                or older.unlocks.dragonguardChestProgress > newer.unlocks.dragonguardChestProgress)
                        then
                            newer.unlocks.dragonguardChestProgress = older.unlocks.dragonguardChestProgress
                            if type(older.unlocks.dragonguardChestRequired) == "number" and older.unlocks.dragonguardChestRequired > 0 then
                                newer.unlocks.dragonguardChestRequired = older.unlocks.dragonguardChestRequired
                            end
                        end
                    end
                    if newer.researchOptionalTraits == nil and type(older.researchOptionalTraits) == "table" then
                        newer.researchOptionalTraits = DeepCopy(older.researchOptionalTraits)
                    end
                    dst.characters[charId] = newer
                end
            end
        end
    end
    if type(src.charOrder) == "table" then
        local seen = {}
        for _, cid in ipairs(dst.charOrder) do seen[cid] = true end
        for _, cid in ipairs(src.charOrder) do
            if not seen[cid] and dst.characters[cid] then
                seen[cid] = true
                table.insert(dst.charOrder, cid)
            end
        end
    end
end

local function PruneStaleDailies(dailiesMap, charRec, todayKey, maxAgeDays, pinnedRows)
    if type(dailiesMap) ~= "table" or type(todayKey) ~= "number" then return end
    local daysBetween = DT.ResetTime and DT.ResetTime.DaysBetweenKeys
    if not daysBetween then return end
    local overrides = type(charRec) == "table" and type(charRec.overrides) == "table" and charRec.overrides or nil

    for key, rec in pairs(dailiesMap) do
        if type(rec) ~= "table" then
            dailiesMap[key] = nil
        elseif not (pinnedRows and pinnedRows[key])
            and not (overrides and overrides[key] ~= nil)
            and not rec.hasActiveQuest
            and not rec.readyToTurnIn
            and not rec.inProgress
            and not (type(rec.activeQuests) == "table" and next(rec.activeQuests) ~= nil)
        then
            local latestDay = nil
            if type(rec.doneDay) == "number" and rec.doneDay > 0 then
                latestDay = rec.doneDay
            end
            if type(rec.lastSeenDay) == "number" and rec.lastSeenDay > 0 then
                if not latestDay or rec.lastSeenDay > latestDay then
                    latestDay = rec.lastSeenDay
                end
            end
            if type(rec.startedDay) == "number" and rec.startedDay > 0 then
                if not latestDay or rec.startedDay > latestDay then
                    latestDay = rec.startedDay
                end
            end
            if not latestDay or daysBetween(todayKey, latestDay) > maxAgeDays then
                dailiesMap[key] = nil
            end
        end
    end
end

-- One-time migration for pre-v1.1.0 aggregate "evt_new_life" records/overrides/pins.
-- Splits any known Breda / Anicus Novius quest into its individual "evt_nl_*" bucket
-- and removes the obsolete aggregate row so it no longer shows "AVAIL" alongside the
-- individual rows. Runs once per SavedVariables root so future unknown New Life quests
-- that legitimately fall back to "evt_new_life" are unaffected.
local function MigrateLegacyNewLifeEvent(root)
    if type(root) ~= "table" then return end
    if type(root.migrations) ~= "table" then root.migrations = {} end
    if root.migrations.evtNewLifeSplit then return end

    local classify = DT.QuestCatalog and DT.QuestCatalog.ClassifyQuest
    if type(root.servers) == "table" then
        for _, srvRec in pairs(root.servers) do
            if type(srvRec) == "table" and type(srvRec.accounts) == "table" then
                for _, acctRec in pairs(srvRec.accounts) do
                    if type(acctRec) == "table" and type(acctRec.characters) == "table" then
                        for _, charRec in pairs(acctRec.characters) do
                            if type(charRec) == "table" then
                                local evts = charRec.eventDailies
                                if type(evts) == "table" and type(evts.evt_new_life) == "table" then
                                    local oldRec = evts.evt_new_life
                                    if classify then
                                        local target = classify({
                                            questId = tonumber(oldRec.questId) or 0,
                                            questName = type(oldRec.questName) == "string" and oldRec.questName or "",
                                            repeatType = QUEST_REPEAT_DAILY,
                                            questType = QUEST_TYPE_HOLIDAY_EVENT,
                                        })
                                        if target and target.kind == "event"
                                            and type(target.key) == "string"
                                            and target.key:sub(1, 7) == "evt_nl_"
                                        then
                                            local dst = evts[target.key]
                                            if type(dst) ~= "table" then
                                                oldRec.label = target.label
                                                evts[target.key] = oldRec
                                            else
                                                if (tonumber(oldRec.doneDay) or 0) > (tonumber(dst.doneDay) or 0) then
                                                    dst.doneDay = oldRec.doneDay
                                                end
                                                if (tonumber(oldRec.acceptedDay) or 0) > (tonumber(dst.acceptedDay) or 0) then
                                                    dst.acceptedDay = oldRec.acceptedDay
                                                end
                                                if oldRec.hasActiveQuest and not dst.hasActiveQuest then
                                                    dst.hasActiveQuest = true
                                                    dst.startedDay = oldRec.startedDay
                                                    dst.activeQuests = oldRec.activeQuests
                                                    dst.readyQuests = oldRec.readyQuests
                                                    dst.readyToTurnIn = oldRec.readyToTurnIn
                                                end
                                            end
                                        end
                                    end
                                    evts.evt_new_life = nil
                                end
                                if type(charRec.overrides) == "table" then
                                    charRec.overrides.evt_new_life = nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local settings = root.settings
    if type(settings) == "table" then
        if type(settings.pinnedRows) == "table" then settings.pinnedRows.evt_new_life = nil end
        if type(settings.pinnedRowLabels) == "table" then settings.pinnedRowLabels.evt_new_life = nil end
        if type(settings.hiddenRows) == "table" then settings.hiddenRows.evt_new_life = nil end
        if type(settings.hiddenTodoRows) == "table" then settings.hiddenTodoRows.evt_new_life = nil end
    end

    root.migrations.evtNewLifeSplit = true
end

local function MigrateAndValidateRoot(root, prevVersion)
    -- Normalize account maps in settings to canonical lowercase keys
    for mapKey in pairs(ACCOUNT_MAP_KEYS) do
        local rawMap = root.settings[mapKey]
        if type(rawMap) == "table" then
            local clean = {}
            for k, v in pairs(rawMap) do
                if v then
                    local norm = DataStore.NormalizeAccountName(k)
                    if norm ~= "" then
                        clean[norm] = true
                    end
                end
            end
            root.settings[mapKey] = clean
        end
    end

    -- Enforce mutual exclusion: Primary accounts always take precedence over Alternate accounts
    if type(root.settings.primaryAccounts) == "table" and type(root.settings.alternateAccounts) == "table" then
        for norm, enabled in pairs(root.settings.primaryAccounts) do
            if enabled then
                root.settings.alternateAccounts[norm] = nil
            end
        end
    end

    -- One-time alternate auto-assignment guard: mark already assigned if alternateAccounts is populated
    root.settings.alternateTierAutoAssigned = (root.settings.alternateTierAutoAssigned == true)
        or (type(root.settings.alternateAccounts) == "table" and next(root.settings.alternateAccounts) ~= nil)

    -- Normalize & backfill account tier order arrays (preserving existing user order; alphabetical fallback)
    root.settings.primaryAccountOrder = NormalizeAccountOrder(root.settings.primaryAccounts, root.settings.primaryAccountOrder)
    root.settings.alternateAccountOrder = NormalizeAccountOrder(root.settings.alternateAccounts, root.settings.alternateAccountOrder)

    -- Ensure mail threshold invariant, debug/order flags, and boolean/label map hygiene
    if root.settings.mailCriticalDays > root.settings.mailWarnDays then
        root.settings.mailCriticalDays = root.settings.mailWarnDays
    end
    root.settings.showAllRows = root.settings.showAllRows == true
    root.settings.urgarlagCoffersAlphabetical = root.settings.urgarlagCoffersAlphabetical == true
    if root.settings.dateFormat ~= "DD/MM" then
        root.settings.dateFormat = "MM/DD"
    end
    if type(root.settings.defaultOptionalJewelryTraits) ~= "table" then
        root.settings.defaultOptionalJewelryTraits = DeepCopy(DEFAULT_SETTINGS.defaultOptionalJewelryTraits)
    elseif type(VALID_OPTIONAL_JEWELRY_TRAIT) == "table" then
        for k, v in pairs(root.settings.defaultOptionalJewelryTraits) do
            if not VALID_OPTIONAL_JEWELRY_TRAIT[k] or v ~= true then
                root.settings.defaultOptionalJewelryTraits[k] = nil
            end
        end
    end
    if type(root.settings.tabOrder) ~= "table" then
        root.settings.tabOrder = {}
    end
    for _, mapKey in ipairs(BOOLEAN_MAP_SETTING_KEYS) do
        local map = root.settings[mapKey]
        if type(map) == "table" then
            for k, v in pairs(map) do
                if v ~= true then
                    map[k] = nil
                end
            end
        end
    end
    if type(root.settings.pinnedRowLabels) == "table" then
        local pinned = type(root.settings.pinnedRows) == "table" and root.settings.pinnedRows or nil
        for rowId, lbl in pairs(root.settings.pinnedRowLabels) do
            if not (pinned and pinned[rowId] == true) or type(lbl) ~= "string" or lbl == "" then
                root.settings.pinnedRowLabels[rowId] = nil
            end
        end
    end

    -- Canonicalize srv.accounts keys to lowercase (schema v1 -> v2) and backfill records
    for server, srvRec in pairs(root.servers) do
        if type(srvRec) ~= "table" then
            root.servers[server] = { accounts = {} }
            srvRec = root.servers[server]
        end
        if type(srvRec.accounts) ~= "table" then
            srvRec.accounts = {}
        end

        if prevVersion < 2 then
            local toMigrate = {}
            for rawKey, acctRec in pairs(srvRec.accounts) do
                if type(acctRec) ~= "table" then
                    srvRec.accounts[rawKey] = nil
                else
                    local canonKey = DataStore.NormalizeAccountName(rawKey)
                    if canonKey == "" then
                        srvRec.accounts[rawKey] = nil
                    elseif canonKey ~= rawKey then
                        table.insert(toMigrate, { rawKey = rawKey, canonKey = canonKey, rec = acctRec })
                    end
                end
            end

            for _, item in ipairs(toMigrate) do
                local src = item.rec
                local disp = (type(src.displayName) == "string" and src.displayName ~= "" and src.displayName)
                    or (type(src.account) == "string" and src.account ~= "" and src.account)
                    or item.rawKey
                EnsureAccountFields(src, server, disp)
                local existing = srvRec.accounts[item.canonKey]
                if existing and type(existing) == "table" then
                    EnsureAccountFields(existing, server, existing.displayName or disp)
                    MergeAccountRecords(existing, src)
                else
                    srvRec.accounts[item.canonKey] = src
                end
                srvRec.accounts[item.rawKey] = nil
            end
        else
            for acctKey, acctRec in pairs(srvRec.accounts) do
                if type(acctRec) ~= "table" then
                    srvRec.accounts[acctKey] = nil
                end
            end
        end

        local todayKey = (DT.ResetTime and DT.ResetTime.GetTodayKey) and DT.ResetTime.GetTodayKey(server) or nil
        local maxDailyAgeDays = math.max(tonumber(root.settings.lookbackDays) or 14, 45)
        local pinnedRows = type(root.settings.pinnedRows) == "table" and root.settings.pinnedRows or nil

        -- Backfill all existing character records under each account, prune expired overrides & stale dailies
        for acctKey, acctRec in pairs(srvRec.accounts) do
            EnsureAccountFields(acctRec, server, acctRec.displayName or acctKey)
            if todayKey then
                PruneExpiredOverrides(acctRec.overrides, todayKey)
            end
            for charId, charRec in pairs(acctRec.characters) do
                if type(charRec) ~= "table" then
                    acctRec.characters[charId] = nil
                else
                    EnsureCharacterFields(charRec, server, acctRec.displayName, charId)
                    if charRec.unlocks and charRec.unlocks.talesOfTribute then
                        acctRec.talesOfTributeUnlocked = true
                    end
                    if todayKey then
                        PruneExpiredOverrides(charRec.overrides, todayKey)
                        PruneStaleDailies(charRec.eventDailies, charRec, todayKey, maxDailyAgeDays, pinnedRows)
                        PruneStaleDailies(charRec.zoneDailies, charRec, todayKey, maxDailyAgeDays, pinnedRows)
                    end
                end
            end
        end
    end

    MigrateLegacyNewLifeEvent(root)

    -- Schema version marker updated only after migration completes
    root.schemaVersion = math.max(prevVersion, SCHEMA_VERSION)
end

-- Auto-assign the currently logged-in account on login:
--   1) If no primary accounts are set, make the current account the first primary account.
--   2) Else if alternate accounts is empty and this account is not a primary account,
--      make it the first alternate account.
local function AutoAssignAccountTierOnLogin(accountName)
    local settings = DataStore.settings
    if not settings then return nil end

    local norm = DataStore.NormalizeAccountName(accountName or DT.account)
    if norm == "" then return nil end

    if type(settings.primaryAccounts) ~= "table" then settings.primaryAccounts = {} end
    if type(settings.primaryAccountOrder) ~= "table" then settings.primaryAccountOrder = {} end
    if type(settings.alternateAccounts) ~= "table" then settings.alternateAccounts = {} end
    if type(settings.alternateAccountOrder) ~= "table" then settings.alternateAccountOrder = {} end

    local hasPrimary = false
    local isAlreadyPrimary = false
    for k, enabled in pairs(settings.primaryAccounts) do
        if enabled then
            local kNorm = DataStore.NormalizeAccountName(k)
            if kNorm ~= "" then
                hasPrimary = true
                if kNorm == norm then
                    isAlreadyPrimary = true
                end
            end
        end
    end

    if not hasPrimary then
        settings.primaryAccounts[norm] = true
        settings.primaryAccountOrder = { norm }
        -- Defensive: prevent an account from appearing in both tiers simultaneously
        if settings.alternateAccounts[norm] then
            settings.alternateAccounts[norm] = nil
            for i = #settings.alternateAccountOrder, 1, -1 do
                if DataStore.NormalizeAccountName(settings.alternateAccountOrder[i]) == norm then
                    table.remove(settings.alternateAccountOrder, i)
                end
            end
        end
        return "primary"
    end

    if not isAlreadyPrimary and not settings.alternateTierAutoAssigned then
        local hasAlternate = false
        for k, enabled in pairs(settings.alternateAccounts) do
            if enabled and DataStore.NormalizeAccountName(k) ~= "" then
                hasAlternate = true
                break
            end
        end
        settings.alternateTierAutoAssigned = true
        if not hasAlternate then
            settings.alternateAccounts[norm] = true
            settings.alternateAccountOrder = { norm }
            return "alternate"
        end
    end

    return nil
end

function DataStore.Initialize()
    if type(DailyTrackerData) ~= "table" then
        DailyTrackerData = {}
    end
    local root = DailyTrackerData

    local prevVersion = tonumber(root.schemaVersion) or 0
    if type(root.settings) ~= "table" then
        root.settings = {}
    end
    -- Migrate legacy setStationsMissingOnly BEFORE ApplyDefaults seeds setStationsFilter = "missing"
    if prevVersion < 2 and root.settings.setStationsMissingOnly ~= nil then
        if root.settings.setStationsFilter == nil then
            root.settings.setStationsFilter = root.settings.setStationsMissingOnly and "missing" or "all"
        end
        root.settings.setStationsMissingOnly = nil
    end
    ApplyDefaults(root.settings, DEFAULT_SETTINGS, prevVersion < 2)

    if type(root.servers) ~= "table" then
        root.servers = {}
    end
    if type(root.craftableSets) ~= "table" then
        root.craftableSets = {}
    end

    MigrateAndValidateRoot(root, prevVersion)

    DataStore.root = root
    DataStore.settings = root.settings
    if InvalidateDefaultOptionalResearchTraitsCache then
        InvalidateDefaultOptionalResearchTraitsCache()
    end

    -- Auto-assign current account into Primary / Alternate tier on login if those lists are empty
    AutoAssignAccountTierOnLogin(DT.account)

    -- Ensure current server/account/character records exist
    DataStore.GetAccountRecord(DT.server, DT.account, true)
    DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
end
