local ST = {
    name = "SkyshardTracker",
    displayName = "Skyshard Tracker",
    version = "1.0.5",
    author = "AI / PE Cepheus74",
    dbVersion = 1,
    hasPrintedOnLoad = false,
    rescanAfterReset = false,
}

local defaults = {
    characters = {},
    muteLoginReport = false,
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

local function GetServerName()
    local server = GetWorldName()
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
        DeduplicateCharacters(ST.db, nil, nil, nil)
    end
    return ST.db
end

function ST:ResetSavedVariables(rescanCurrent)
    local db = EnsureDB()
    local preserveMute = db.muteLoginReport and true or false
    local freshDefaults = DeepCopy(defaults)

    for k in pairs(db) do
        db[k] = nil
    end
    for k, v in pairs(freshDefaults) do
        db[k] = v
    end
    db.muteLoginReport = preserveMute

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

    local charId = NormalizeCharId(GetCurrentCharacterId())
    local rawCharName = GetUnitName("player")
    local charName = (rawCharName and rawCharName ~= "") and zo_strformat("<<1>>", rawCharName) or nil

    -- Avoid saving incomplete/fallback character records before ESO finishes loading character state
    if not charId or not charName then
        return nil
    end

    local server = GetServerName()
    local charKey = GetCharKey(server, charId)
    local gender = GetUnitGender("player")
    local classId = GetUnitClassId("player")
    local className = zo_strformat("<<1>>", GetClassName(gender, classId))
    local level = GetUnitLevel("player")
    local cp = GetUnitChampionPoints("player")

    local byZone = {}
    local totalCollected = 0
    local totalSkyshards = 0

    local completionType = ZONE_COMPLETION_TYPE_SKYSHARDS
    local numZones = GetNumZones()

    for zoneIndex = 1, numZones do
        local zoneId = GetZoneId(zoneIndex)
        if zoneId and zoneId > 0 then
            local total = GetNumZoneActivitiesForZoneCompletionType(zoneId, completionType) or 0
            if total > 0 then
                local collected = GetNumCompletedZoneActivitiesForZoneCompletionType(zoneId, completionType) or 0
                local remaining = math.max(0, total - collected)

                local rawZoneName = GetZoneNameById(zoneId)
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

    db.characters[charKey] = {
        charKey = charKey,
        characterId = charId,
        characterName = charName,
        server = server,
        class = className,
        level = level,
        championPoints = cp,
        lastUpdated = GetTimeStamp(),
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

local function GetTopLeastRemainingZones(charRecord, maxCount)
    local candidates = {}
    for zoneName, zStats in pairs(charRecord.byZone or {}) do
        if type(zStats) == "table" and (zStats.remaining or 0) > 0 then
            table.insert(candidates, {
                name = tostring(zoneName),
                stats = zStats,
            })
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

local function GetTopMostCollectedZones(charRecord, maxCount)
    local candidates = {}
    for zoneName, zStats in pairs(charRecord.byZone or {}) do
        if type(zStats) == "table" and (zStats.remaining or 0) > 0 then
            table.insert(candidates, {
                name = tostring(zoneName),
                stats = zStats,
            })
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

    local top = {}
    local limit = math.min(maxCount or 4, #candidates)
    for i = 1, limit do
        table.insert(top, candidates[i])
    end
    return top
end

function ST:PrintTopZones(onlyCharKey)
    local db = EnsureDB()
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
        local charLabel = tostring(charRecord.characterName or entry.charKey)
        if charRecord.server and charRecord.server ~= "" then
            charLabel = string.format("%s (%s)", charLabel, tostring(charRecord.server))
        end

        local topZones = GetTopLeastRemainingZones(charRecord, 4)
        d(string.format("|c00FF88[SkyshardTracker]|r %s - Top %d zones with fewest remaining:",
            charLabel, #topZones))

        if #topZones == 0 then
            d("  |c55FF55No zones with remaining skyshards (> 0).|r")
        else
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
        local charLabel = tostring(charRecord.characterName or entry.charKey)
        if charRecord.server and charRecord.server ~= "" then
            charLabel = string.format("%s (%s)", charLabel, tostring(charRecord.server))
        end

        local topZones = GetTopMostCollectedZones(charRecord, 4)
        d(string.format("|c00FF88[SkyshardTracker]|r %s - Top %d incomplete zones with most collected:",
            charLabel, #topZones))

        if #topZones == 0 then
            d("  |c55FF55No incomplete zones with remaining skyshards (> 0).|r")
        else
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
    local server = GetServerName()
    local charId = NormalizeCharId(GetCurrentCharacterId())
    self:PrintTopZones(charId and GetCharKey(server, charId) or nil)
end

function ST:PrintAllCharactersMostCollectedZones()
    self:PrintMostCollectedZones(nil)
end

function ST:PrintCurrentCharacterMostCollectedZones()
    local server = GetServerName()
    local charId = NormalizeCharId(GetCurrentCharacterId())
    self:PrintMostCollectedZones(charId and GetCharKey(server, charId) or nil)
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
            name = "Chat & Login Output",
        },
        {
            type = "checkbox",
            name = "Mute Login Report",
            tooltip = "Suppress the full skyshard summary printed to chat on login and only display a short loaded confirmation message.",
            getFunc = function()
                return EnsureDB().muteLoginReport
            end,
            setFunc = function(value)
                EnsureDB().muteLoginReport = value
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
                ST.rescanAfterReset = value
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

local function RegisterSlashCommands()
    SLASH_COMMANDS["/shardtracker"] = function(args)
        ST:SaveByCharacterAndZone()
        local normalized = args and string.lower(zo_strtrim(args)):gsub("%s+", " ") or ""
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

local function OnSkyshardUsed()
    zo_callLater(function()
        ST:SaveByCharacterAndZone()
    end, 500)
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
    EVENT_MANAGER:UnregisterForEvent(ST.name, EVENT_ADD_ON_LOADED)
    EnsureDB()
    InitAddonMenu()
    RegisterSlashCommands()
    EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_SKYSHARD_USE_SUCCESS, OnSkyshardUsed)
end

EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
