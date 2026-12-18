local ST = {
    name = "SkyshardTracker",
    displayName = "Skyshard Tracker",
    version = "0.51.48",
    author = "AI / PE Cepheus74",
    dbVersion = 1,
    hasPrintedOnLoad = false,
    rescanAfterReset = false,
    collectUpdateDelayMs = 1500, -- 1 to 2 second delay (1000ms - 2000ms)
    pendingCollectionTimerActive = false,
    pendingPrevSnapshot = nil,
    pendingPrevTotalCollected = 0,
}

local defaults = {
    characters = {},
    muteLoginReport = false,
    ignorePvpZones = false,
}

-- Known ESO PvP zone IDs (Cyrodiil = 181, Imperial City = 584) used as a fallback if IsZoneInPvP is unavailable
local KNOWN_PVP_ZONE_IDS = {
    [181] = true,
    [584] = true,
}

local function DeepCopy(orig)
    if type(orig) ~= "table" then
        return orig
    end
    local copy = {}
    for k, v in pairs(orig) do
        copy[DeepCopy(k)] = DeepCopy(v)
    end
    return copy
end

local function ClampCollectDelayMs(delayMs)
    local num = tonumber(delayMs) or 1500
    if num < 1000 then
        return 1000
    end
    if num > 2000 then
        return 2000
    end
    return math.floor(num)
end

local function ScheduleLater(fn, delayMs)
    if type(fn) ~= "function" then
        return
    end
    local delay = math.max(0, tonumber(delayMs) or 0)
    if type(zo_callLater) == "function" then
        zo_callLater(fn, delay)
    else
        fn()
    end
end

local function IsPvpZone(zoneId)
    if not zoneId or zoneId <= 0 then
        return false
    end
    if type(IsZoneInPvP) == "function" then
        if IsZoneInPvP(zoneId) then
            return true
        end
    end
    if KNOWN_PVP_ZONE_IDS[zoneId] then
        return true
    end
    if type(GetZoneId) == "function" and type(GetUnitZoneIndex) == "function" then
        local playerZoneId = GetZoneId(GetUnitZoneIndex("player"))
        if playerZoneId == zoneId then
            if type(IsInAvAZone) == "function" and IsInAvAZone() then
                return true
            end
            if type(IsPlayerInAvAWorld) == "function" and IsPlayerInAvAWorld() then
                return true
            end
        end
    end
    return false
end

local function GetServerName()
    local server = (type(GetWorldName) == "function") and GetWorldName() or nil
    if not server or server == "" then
        return "UnknownServer"
    end
    return server
end

local function NormalizeCharId(rawId)
    if rawId == nil then
        return nil
    end
    local str = tostring(rawId)
    if str == "" or str == "0" or string.lower(str) == "unknown" then
        return nil
    end
    return str
end

local function GetCharKey(server, charId)
    return string.format("%s:%s", server, tostring(charId))
end

local function GetCurrentCharKey()
    local server = GetServerName()
    local charId = (type(GetCurrentCharacterId) == "function") and NormalizeCharId(GetCurrentCharacterId()) or nil
    if not server or not charId then
        return nil
    end
    return GetCharKey(server, charId)
end

local function FormatCharLabel(charRecord, fallbackKey)
    local label = tostring((charRecord and charRecord.characterName) or fallbackKey or "Unknown")
    if charRecord and charRecord.server and charRecord.server ~= "" then
        label = string.format("%s (%s)", label, tostring(charRecord.server))
    end
    return label
end

-- Removes duplicate records for the same character (by charId or same server + characterName),
-- keeping the record with the highest lastUpdated timestamp.
local function DeduplicateCharacters(db, activeServer, activeCharId, activeCharName)
    if type(db.characters) ~= "table" then
        db.characters = {}
        return
    end

    local canonicalKey = (activeServer and activeCharId) and GetCharKey(activeServer, activeCharId) or nil
    local bestByIdentity = {}

    for key, record in pairs(db.characters) do
        if type(record) == "table" then
            local recServer = tostring(record.server or GetServerName())
            local recCharId = NormalizeCharId(record.characterId)
            local recName = record.characterName and tostring(record.characterName) or nil

            -- Group by server + charId if available, otherwise server + characterName
            local identity
            if recCharId then
                identity = string.format("id:%s:%s", recServer, recCharId)
            elseif recName and recName ~= "" then
                identity = string.format("name:%s:%s", recServer, string.lower(recName))
            else
                identity = "key:" .. tostring(key)
            end

            -- Also collapse a matching active character name on the same server onto its canonical ID
            if activeServer and activeCharId and recName and activeCharName
                and recServer == activeServer
                and string.lower(recName) == string.lower(activeCharName) then
                identity = string.format("id:%s:%s", activeServer, activeCharId)
            end

            local existing = bestByIdentity[identity]
            if not existing then
                bestByIdentity[identity] = { key = key, record = record }
            else
                local existingTs = existing.record.lastUpdated or 0
                local currentTs = record.lastUpdated or 0
                local currentIsCanonical = (canonicalKey and key == canonicalKey)
                local existingIsCanonical = (canonicalKey and existing.key == canonicalKey)

                if currentIsCanonical and not existingIsCanonical then
                    bestByIdentity[identity] = { key = key, record = record }
                elseif currentIsCanonical == existingIsCanonical and currentTs >= existingTs then
                    bestByIdentity[identity] = { key = key, record = record }
                end
            end
        end
    end

    local cleaned = {}
    for _, entry in pairs(bestByIdentity) do
        local rec = entry.record
        local recServer = tostring(rec.server or GetServerName())
        local recCharId = NormalizeCharId(rec.characterId)
        local finalKey = recCharId and GetCharKey(recServer, recCharId) or entry.key
        rec.charKey = finalKey
        cleaned[finalKey] = rec
    end

    db.characters = cleaned
end

local function EnsureDB()
    if not ST.db then
        ST.db = ZO_SavedVars:NewAccountWide("SkyshardTrackerDB", ST.dbVersion, nil, defaults)
        ST.db.characters = ST.db.characters or {}
        if ST.db.muteLoginReport == nil then
            ST.db.muteLoginReport = false
        end
        if ST.db.ignorePvpZones == nil then
            ST.db.ignorePvpZones = false
        end
        DeduplicateCharacters(ST.db, nil, nil, nil)
    end
    return ST.db
end

function ST:ResetSavedVariables(rescanCurrent)
    local db = EnsureDB()
    local preserveMute = db.muteLoginReport and true or false
    local preserveIgnorePvp = db.ignorePvpZones and true or false
    local freshDefaults = DeepCopy(defaults)

    for k in pairs(db) do
        db[k] = nil
    end
    for k, v in pairs(freshDefaults) do
        db[k] = v
    end
    db.muteLoginReport = preserveMute
    db.ignorePvpZones = preserveIgnorePvp

    if rescanCurrent then
        self:SaveByCharacterAndZone()
        d("|c00FF88[SkyshardTracker]|r SavedVariables reset to defaults and rescanned current character. Use /reloadui to write changes to disk.")
    else
        d("|c00FF88[SkyshardTracker]|r SavedVariables reset to defaults (all saved character data cleared). Use /reloadui to write changes to disk.")
    end
end

-- Scans all zones using ESO's Zone Guide Skyshard completion API and saves per server & character
function ST:SaveByCharacterAndZone()
    local db = EnsureDB()

    local charId = (type(GetCurrentCharacterId) == "function") and NormalizeCharId(GetCurrentCharacterId()) or nil
    local rawCharName = (type(GetUnitName) == "function") and GetUnitName("player") or nil
    local charName = (rawCharName and rawCharName ~= "") and zo_strformat("<<1>>", rawCharName) or nil

    -- Avoid saving incomplete/fallback character records before ESO finishes loading character state
    if not charId or not charName then
        return nil
    end

    local server = GetServerName()
    local charKey = GetCharKey(server, charId)
    local gender = (type(GetUnitGender) == "function") and GetUnitGender("player") or nil
    local classId = (type(GetUnitClassId) == "function") and GetUnitClassId("player") or nil
    local className = (type(GetClassName) == "function" and gender and classId)
        and zo_strformat("<<1>>", GetClassName(gender, classId))
        or "Unknown"
    local level = (type(GetUnitLevel) == "function") and GetUnitLevel("player") or 0
    local cp = (type(GetUnitChampionPoints) == "function") and GetUnitChampionPoints("player") or 0
    local ignorePvp = db.ignorePvpZones and true or false

    local byZone = {}
    local totalCollected = 0
    local totalSkyshards = 0

    local completionType = ZONE_COMPLETION_TYPE_SKYSHARDS
    local numZones = (type(GetNumZones) == "function") and GetNumZones() or 0

    for zoneIndex = 1, numZones do
        local zoneId = (type(GetZoneId) == "function") and GetZoneId(zoneIndex) or nil
        if zoneId and zoneId > 0 and not (ignorePvp and IsPvpZone(zoneId)) then
            local total = (type(GetNumZoneActivitiesForZoneCompletionType) == "function")
                and (GetNumZoneActivitiesForZoneCompletionType(zoneId, completionType) or 0)
                or 0
            if total > 0 then
                local collected = (type(GetNumCompletedZoneActivitiesForZoneCompletionType) == "function")
                    and (GetNumCompletedZoneActivitiesForZoneCompletionType(zoneId, completionType) or 0)
                    or 0
                local remaining = math.max(0, total - collected)

                local rawZoneName = (type(GetZoneNameById) == "function") and GetZoneNameById(zoneId) or nil
                local zoneName = (rawZoneName and rawZoneName ~= "")
                    and zo_strformat("<<1>>", rawZoneName)
                    or ("Zone " .. tostring(zoneId))

                -- Avoid double-counting if multiple zoneIndex entries map to the same zoneName
                if not byZone[zoneName] then
                    byZone[zoneName] = {
                        zoneId = zoneId,
                        collected = collected,
                        remaining = remaining,
                        total = total,
                    }
                    totalCollected = totalCollected + collected
                    totalSkyshards = totalSkyshards + total
                end
            end
        end
    end

    local lastUpdated = (type(GetTimeStamp) == "function") and GetTimeStamp() or 0

    db.characters[charKey] = {
        charKey = charKey,
        characterId = charId,
        characterName = charName,
        server = server,
        class = className,
        level = level,
        championPoints = cp,
        lastUpdated = lastUpdated,
        totalCollected = totalCollected,
        totalRemaining = math.max(0, totalSkyshards - totalCollected),
        totalSkyshards = totalSkyshards,
        byZone = byZone,
    }

    DeduplicateCharacters(db, server, charId, charName)

    return db.characters[charKey]
end

local function GetSortedCharRecords(db, onlyCharKey)
    local list = {}
    for key, record in pairs(db.characters) do
        if type(record) == "table" and (not onlyCharKey or key == onlyCharKey) then
            table.insert(list, {
                charKey = key,
                record = record,
            })
        end
    end

    table.sort(list, function(a, b)
        local nameA = tostring(a.record.characterName or a.charKey)
        local nameB = tostring(b.record.characterName or b.charKey)
        if nameA ~= nameB then
            return nameA < nameB
        end
        return a.charKey < b.charKey
    end)

    return list
end

local function ShouldIncludeZone(zStats, ignorePvp)
    if type(zStats) ~= "table" then
        return false
    end
    if ignorePvp and IsPvpZone(zStats.zoneId) then
        return false
    end
    return true
end

-- Incomplete zones ordered by: most collected first, then fewest remaining, then zone name
local function GetIncompleteZonesMostCollectedFewestRemaining(charRecord, maxCount, ignorePvp)
    local candidates = {}
    if type(charRecord) == "table" and type(charRecord.byZone) == "table" then
        for zoneName, zStats in pairs(charRecord.byZone) do
            if ShouldIncludeZone(zStats, ignorePvp) and (zStats.remaining or 0) > 0 then
                table.insert(candidates, {
                    name = tostring(zoneName),
                    stats = zStats,
                })
            end
        end
    end

    table.sort(candidates, function(a, b)
        local colA = a.stats.collected or 0
        local colB = b.stats.collected or 0
        if colA ~= colB then
            return colA > colB
        end
        local remA = a.stats.remaining or 0
        local remB = b.stats.remaining or 0
        if remA ~= remB then
            return remA < remB
        end
        return a.name < b.name
    end)

    if not maxCount or maxCount <= 0 or maxCount >= #candidates then
        return candidates
    end

    local top = {}
    for i = 1, maxCount do
        table.insert(top, candidates[i])
    end
    return top
end

local function GetTopLeastRemainingZones(charRecord, maxCount, ignorePvp)
    local candidates = {}
    if type(charRecord) == "table" and type(charRecord.byZone) == "table" then
        for zoneName, zStats in pairs(charRecord.byZone) do
            if ShouldIncludeZone(zStats, ignorePvp) and (zStats.remaining or 0) > 0 then
                table.insert(candidates, {
                    name = tostring(zoneName),
                    stats = zStats,
                })
            end
        end
    end

    table.sort(candidates, function(a, b)
        local remA = a.stats.remaining or 0
        local remB = b.stats.remaining or 0
        if remA ~= remB then
            return remA < remB
        end
        return a.name < b.name
    end)

    local top = {}
    local limit = math.min(maxCount or 4, #candidates)
    for i = 1, limit do
        table.insert(top, candidates[i])
    end
    return top
end

function ST:PrintSkyshardCollectedReport(previousRecord, currentRecord, isManualTest)
    if type(currentRecord) ~= "table" then
        return
    end

    local db = EnsureDB()
    local ignorePvp = db.ignorePvpZones and true or false
    local charLabel = FormatCharLabel(currentRecord, currentRecord.charKey)
    local prevByZone = (type(previousRecord) == "table" and type(previousRecord.byZone) == "table")
        and previousRecord.byZone
        or {}

    local gainedZones = {}
    for zoneName, currStats in pairs(currentRecord.byZone or {}) do
        if ShouldIncludeZone(currStats, ignorePvp) then
            local prevStats = prevByZone[zoneName]
            local prevCol = (type(prevStats) == "table" and prevStats.collected) or 0
            local currCol = currStats.collected or 0
            if currCol > prevCol then
                table.insert(gainedZones, {
                    name = tostring(zoneName),
                    gained = currCol - prevCol,
                    stats = currStats,
                })
            end
        end
    end

    table.sort(gainedZones, function(a, b)
        if a.gained ~= b.gained then
            return a.gained > b.gained
        end
        return a.name < b.name
    end)

    local totalCol = currentRecord.totalCollected or 0
    local totalShards = currentRecord.totalSkyshards or 0
    local totalRem = currentRecord.totalRemaining or math.max(0, totalShards - totalCol)

    if #gainedZones > 0 then
        for _, z in ipairs(gainedZones) do
            local col = z.stats.collected or 0
            local tot = z.stats.total or 0
            local rem = z.stats.remaining or math.max(0, tot - col)
            local completeTag = (rem == 0) and " |c55FF55(COMPLETE!)|r" or ""
            d(string.format(
                "|c00FF88[SkyshardTracker]|r New skyshard collected for |cFFFFFF%s|r in |cFFCC44%s|r (+%d): %d/%d collected, %d remaining%s",
                charLabel, z.name, z.gained, col, tot, rem, completeTag
            ))
        end
    elseif isManualTest then
        d(string.format(
            "|c00FF88[SkyshardTracker]|r Test report for |cFFFFFF%s|r (no new shard delta since last scan).",
            charLabel
        ))
    else
        d(string.format(
            "|c00FF88[SkyshardTracker]|r Skyshard collected for |cFFFFFF%s|r.",
            charLabel
        ))
    end

    d(string.format(
        "|c00FF88[SkyshardTracker]|r |cFFFFFF%s|r updated total: %d/%d collected (%d remaining).",
        charLabel, totalCol, totalShards, totalRem
    ))

    local incompleteZones = GetIncompleteZonesMostCollectedFewestRemaining(currentRecord, 5, ignorePvp)
    if #incompleteZones == 0 then
        d(string.format("  |c55FF55%s has completed all tracked skyshards!|r", charLabel))
    else
        d(string.format(
            "  Incomplete zones for |cFFFFFF%s|r (most collected, then fewest remaining):",
            charLabel
        ))
        for i, zEntry in ipairs(incompleteZones) do
            local col = zEntry.stats.collected or 0
            local tot = zEntry.stats.total or 0
            local rem = zEntry.stats.remaining or math.max(0, tot - col)
            d(string.format(
                "  %d. |cFFCC44%s|r: %d/%d collected (%d remaining)",
                i, zEntry.name, col, tot, rem
            ))
        end
    end
end

function ST:PrintTopZones(onlyCharKey)
    local db = EnsureDB()
    local ignorePvp = db.ignorePvpZones and true or false
    local chars = GetSortedCharRecords(db, onlyCharKey)

    if #chars == 0 then
        if onlyCharKey then
            d("|c00FF88[SkyshardTracker]|r No saved data found for the current character.")
        else
            d("|c00FF88[SkyshardTracker]|r No character data found in SavedVariables.")
        end
        return
    end

    for _, entry in ipairs(chars) do
        local charRecord = entry.record
        local charLabel = FormatCharLabel(charRecord, entry.charKey)

        local topZones = GetTopLeastRemainingZones(charRecord, 4, ignorePvp)
        if #topZones == 0 then
            d(string.format("|c00FF88[SkyshardTracker]|r %s - |c55FF55No zones with remaining skyshards (> 0).|r", charLabel))
        else
            d(string.format("|c00FF88[SkyshardTracker]|r %s - Top %d zones with fewest remaining:", charLabel, #topZones))
            for i, zEntry in ipairs(topZones) do
                local rem = zEntry.stats.remaining or 0
                local col = zEntry.stats.collected or 0
                local tot = zEntry.stats.total or (col + rem)
                d(string.format("  %d. |cFFCC44%s|r: %d remaining (%d / %d collected)",
                    i, zEntry.name, rem, col, tot))
            end
        end
    end
end

function ST:PrintMostCollectedZones(onlyCharKey)
    local db = EnsureDB()
    local ignorePvp = db.ignorePvpZones and true or false
    local chars = GetSortedCharRecords(db, onlyCharKey)

    if #chars == 0 then
        if onlyCharKey then
            d("|c00FF88[SkyshardTracker]|r No saved data found for the current character.")
        else
            d("|c00FF88[SkyshardTracker]|r No character data found in SavedVariables.")
        end
        return
    end

    for _, entry in ipairs(chars) do
        local charRecord = entry.record
        local charLabel = FormatCharLabel(charRecord, entry.charKey)

        local topZones = GetIncompleteZonesMostCollectedFewestRemaining(charRecord, 4, ignorePvp)
        if #topZones == 0 then
            d(string.format("|c00FF88[SkyshardTracker]|r %s - |c55FF55No incomplete zones with remaining skyshards (> 0).|r", charLabel))
        else
            d(string.format(
                "|c00FF88[SkyshardTracker]|r %s - Top %d incomplete zones (most collected, then fewest remaining):",
                charLabel, #topZones
            ))
            for i, zEntry in ipairs(topZones) do
                local rem = zEntry.stats.remaining or 0
                local col = zEntry.stats.collected or 0
                local tot = zEntry.stats.total or (col + rem)
                d(string.format("  %d. |cFFCC44%s|r: %d / %d collected (%d remaining)",
                    i, zEntry.name, col, tot, rem))
            end
        end
    end
end

function ST:PrintAllCharactersTopZones()
    self:PrintTopZones(nil)
end

function ST:PrintCurrentCharacterTopZones()
    local charKey = GetCurrentCharKey()
    self:PrintTopZones(charKey)
end

function ST:PrintAllCharactersMostCollectedZones()
    self:PrintMostCollectedZones(nil)
end

function ST:PrintCurrentCharacterMostCollectedZones()
    local charKey = GetCurrentCharKey()
    self:PrintMostCollectedZones(charKey)
end

local function InitAddonMenu()
    local LAM = LibAddonMenu2
    if not LAM then
        return
    end

    local panelName = ST.name .. "OptionsPanel"
    local panelData = {
        type = "panel",
        name = ST.displayName,
        displayName = "|c00FF88" .. ST.displayName .. "|r",
        author = ST.author,
        version = ST.version,
        registerForRefresh = true,
    }

    LAM:RegisterAddonPanel(panelName, panelData)

    local optionsData = {
        {
            type = "header",
            name = "Zone & Chat Options",
        },
        {
            type = "checkbox",
            name = "Ignore PvP Zones",
            tooltip = "Exclude PvP zones (such as Cyrodiil and Imperial City) from tracked skyshard counts and reports.",
            getFunc = function()
                return EnsureDB().ignorePvpZones
            end,
            setFunc = function(value)
                local db = EnsureDB()
                db.ignorePvpZones = value and true or false
                ST:SaveByCharacterAndZone()
            end,
        },
        {
            type = "checkbox",
            name = "Mute Login Report",
            tooltip = "Suppress the full skyshard summary printed to chat on login and only display a short loaded confirmation message.",
            getFunc = function()
                return EnsureDB().muteLoginReport
            end,
            setFunc = function(value)
                EnsureDB().muteLoginReport = value and true or false
            end,
        },
        {
            type = "header",
            name = "SavedVariables Management",
        },
        {
            type = "description",
            text = "Clears all stored character skyshard progress in SkyshardTrackerDB. Reloading the UI writes the reset file to disk.",
        },
        {
            type = "checkbox",
            name = "Rescan Current Character After Reset",
            tooltip = "Immediately scan and save the currently active character right after resetting SavedVariables.",
            getFunc = function()
                return ST.rescanAfterReset
            end,
            setFunc = function(value)
                ST.rescanAfterReset = value and true or false
            end,
        },
        {
            type = "button",
            name = "Reset SavedVariables",
            tooltip = "Erase all saved character skyshard data and reset SavedVariables to defaults.",
            warning = "This will remove all saved character skyshard records from SkyshardTrackerDB.",
            dangerous = true,
            func = function()
                ST:ResetSavedVariables(ST.rescanAfterReset)
            end,
        },
        {
            type = "button",
            name = "Reload UI",
            tooltip = "Reload the ESO user interface to flush SavedVariables changes to disk.",
            func = function()
                ReloadUI("ingame")
            end,
        },
    }

    LAM:RegisterOptionControls(panelName, optionsData)
end

local function RunDelayedCollectionUpdate(hasRetried)
    local prevSnapshot = ST.pendingPrevSnapshot
    local prevTotalCollected = ST.pendingPrevTotalCollected or 0

    local updatedRecord = ST:SaveByCharacterAndZone()
    if not updatedRecord then
        ST.pendingCollectionTimerActive = false
        ST.pendingPrevSnapshot = nil
        ST.pendingPrevTotalCollected = 0
        return
    end

    local updatedTotal = updatedRecord.totalCollected or 0
    if updatedTotal <= prevTotalCollected and not hasRetried then
        ScheduleLater(function()
            RunDelayedCollectionUpdate(true)
        end, 500)
        return
    end

    ST.pendingCollectionTimerActive = false
    ST.pendingPrevSnapshot = nil
    ST.pendingPrevTotalCollected = 0

    ST:PrintSkyshardCollectedReport(prevSnapshot, updatedRecord, false)
end

local function TriggerSkyshardCollectionUpdate()
    if ST.pendingCollectionTimerActive then
        return
    end

    local db = EnsureDB()
    local charKey = GetCurrentCharKey()
    local existingRecord = (charKey and db.characters[charKey]) or ST:SaveByCharacterAndZone()
    local prevSnapshot = existingRecord and DeepCopy(existingRecord) or nil
    local prevTotalCollected = (prevSnapshot and prevSnapshot.totalCollected) or 0
    local delayMs = ClampCollectDelayMs(ST.collectUpdateDelayMs)

    ST.pendingCollectionTimerActive = true
    ST.pendingPrevSnapshot = prevSnapshot
    ST.pendingPrevTotalCollected = prevTotalCollected

    ScheduleLater(function()
        RunDelayedCollectionUpdate(false)
    end, delayMs)
end

local function OnZoneCompletionUpdated(eventCode, zoneId, completionType)
    if completionType and completionType ~= ZONE_COMPLETION_TYPE_SKYSHARDS then
        return
    end
    TriggerSkyshardCollectionUpdate()
end

local function OnSkyshardRelatedEvent()
    TriggerSkyshardCollectionUpdate()
end

local function RegisterSkyshardEvents()
    if not EVENT_MANAGER or type(EVENT_MANAGER.RegisterForEvent) ~= "function" then
        return
    end

    if EVENT_ZONE_COMPLETION_TYPE_COMPLETED then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_ZONE_COMPLETION_TYPE_COMPLETED, OnZoneCompletionUpdated)
    end
    if EVENT_ZONE_COMPLETION_ACTIVITY_COMPLETED then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_ZONE_COMPLETION_ACTIVITY_COMPLETED, OnZoneCompletionUpdated)
    end
    if EVENT_ACHIEVEMENT_UPDATED then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_ACHIEVEMENT_UPDATED, OnSkyshardRelatedEvent)
    end
    if EVENT_ACHIEVEMENT_AWARDED then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_ACHIEVEMENT_AWARDED, OnSkyshardRelatedEvent)
    end
    if EVENT_SKILL_POINTS_CHANGED then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_SKILL_POINTS_CHANGED, OnSkyshardRelatedEvent)
    end
    if EVENT_SKYSHARD_USE_SUCCESS then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_SKYSHARD_USE_SUCCESS, OnSkyshardRelatedEvent)
    end
end

local function RegisterSlashCommands()
    if type(SLASH_COMMANDS) ~= "table" then
        return
    end

    SLASH_COMMANDS["/shardtracker"] = function(args)
        local normalized = args and string.lower(zo_strtrim(args)):gsub("%s+", " ") or ""
        if normalized == "pvp" then
            local db = EnsureDB()
            db.ignorePvpZones = not (db.ignorePvpZones and true or false)
            ST:SaveByCharacterAndZone()
            d(string.format(
                "|c00FF88[SkyshardTracker]|r Ignore PvP Zones is now %s.",
                db.ignorePvpZones and "|c55FF55ENABLED|r" or "|cFF5555DISABLED|r"
            ))
            ST:PrintCurrentCharacterTopZones()
            return
        elseif normalized == "test" then
            local updatedRecord = ST:SaveByCharacterAndZone()
            if updatedRecord then
                ST:PrintSkyshardCollectedReport(updatedRecord, updatedRecord, true)
            else
                d("|c00FF88[SkyshardTracker]|r Unable to read current character data yet.")
            end
            return
        end

        ST:SaveByCharacterAndZone()
        if normalized == "me" then
            ST:PrintCurrentCharacterTopZones()
        elseif normalized == "most" then
            ST:PrintAllCharactersMostCollectedZones()
        elseif normalized == "me most" or normalized == "most me" then
            ST:PrintCurrentCharacterMostCollectedZones()
        else
            ST:PrintAllCharactersTopZones()
        end
    end
end

local function OnPlayerActivated()
    ST:SaveByCharacterAndZone()
    if ST.hasPrintedOnLoad then
        return
    end
    ST.hasPrintedOnLoad = true

    local db = EnsureDB()
    if db.muteLoginReport then
        d(string.format("|c00FF88[SkyshardTracker]|r v%s loaded OK.", ST.version))
        return
    end

    ST:PrintAllCharactersTopZones()
    ST:PrintAllCharactersMostCollectedZones()
end

local function OnAddOnLoaded(event, addonName)
    if addonName ~= ST.name then
        return
    end
    if EVENT_MANAGER and type(EVENT_MANAGER.UnregisterForEvent) == "function" then
        EVENT_MANAGER:UnregisterForEvent(ST.name, EVENT_ADD_ON_LOADED)
    end
    EnsureDB()
    InitAddonMenu()
    RegisterSlashCommands()
    if EVENT_MANAGER and type(EVENT_MANAGER.RegisterForEvent) == "function" and EVENT_PLAYER_ACTIVATED then
        EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    end
    RegisterSkyshardEvents()
end

if EVENT_MANAGER and type(EVENT_MANAGER.RegisterForEvent) == "function" and EVENT_ADD_ON_LOADED then
    EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
end