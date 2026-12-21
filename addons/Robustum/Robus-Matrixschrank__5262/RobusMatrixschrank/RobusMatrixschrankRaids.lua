local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 21.1.3
-- VERBUNDENE RAID DATENBANK
-- ========================================

RMS.RaidDatabase = {

    ready = false,

    entries = {},
    byZoneId = {},
    byName = {},

    count = 0,
    knownBossCount = 0,
    unknownRaidCount = 0,
    setupCount = 0,

    lastError = nil,

}

-- ========================================
-- SICHERE API ABFRAGE
-- ========================================

local function SafeAPI(name, ...)

    return pcall(

        function(...)

            if type(IsPrivateFunction) == "function"
                and IsPrivateFunction(name) then

                error("Private API")

            end

            if type(IsProtectedFunction) == "function"
                and IsProtectedFunction(name) then

                error("Geschuetzte API")

            end

            local callback = _G[name]

            if type(callback) ~= "function" then

                error("API nicht verfuegbar")

            end

            return callback(...)

        end,

        ...

    )

end

-- ========================================
-- NAMEN BEREINIGEN
-- ========================================

local function CleanName(name)

    return tostring(name or "")
        :gsub("%^%a+", "")
        :gsub("^%s+", "")
        :gsub("%s+$", "")

end

-- ========================================
-- DATENBANK FEHLER
-- ========================================

local function DatabaseError(reason)

    local database = RMS.RaidDatabase

    database.ready = false
    database.lastError = reason

    return false, reason

end

-- ========================================
-- RAID EINTRAG ERSTELLEN
-- ========================================

local function CreateRaidEntry(zoneId, zoneName)

    local bossData = RMS.GetRaidBossData(zoneId)

    local defaultSetups =
        RMS.GetRaidDefaultSetupNames(zoneId)

    local bosses = {}

    for _, name in ipairs(defaultSetups) do

        if name ~= "Trash" then

            bosses[#bosses + 1] = name

        end

    end

    local raid = {

        zoneId = zoneId,

        name = zoneName,

        storageKey = bossData
            and bossData.name
            or zoneName,

        tag = bossData
            and bossData.tag
            or tostring(zoneId),

        activityIds = {},

        bosses = bosses,

        defaultSetups = defaultSetups,

        defaultSetupCount = #defaultSetups,

        hasBossData = bossData ~= nil,

    }

    return raid

end

-- ========================================
-- RAID DATENBANK ERSTELLEN
-- ========================================

function RMS.BuildRaidDatabase()

    local database = RMS.RaidDatabase

    database.ready = false
    database.lastError = nil

    if type(RMS.GetRaidBossData) ~= "function"
        or type(RMS.GetRaidDefaultSetupNames)
            ~= "function" then

        return DatabaseError(
            "Bossdatenbank fehlt."
        )

    end

    local entries = {}
    local byZoneId = {}
    local byName = {}

    local knownBossCount = 0
    local unknownRaidCount = 0
    local setupCount = 0

    local activityType = LFG_ACTIVITY_TRIAL

    if type(activityType) ~= "number" then

        return DatabaseError(
            "Raid-Aktivitaet fehlt."
        )

    end

    local success, count = SafeAPI(

        "GetNumActivitiesByType",
        activityType

    )

    if not success
        or type(count) ~= "number"
        or count <= 0
        or count > 5000 then

        return DatabaseError(
            "Raid-Liste nicht verfuegbar."
        )

    end

    for index = 1, count do

        local idSuccess, activityId = SafeAPI(

            "GetActivityIdByTypeAndIndex",
            activityType,
            index

        )

        if not idSuccess
            or type(activityId) ~= "number"
            or activityId <= 0 then

            return DatabaseError(
                "Ungueltige Aktivitaets-ID."
            )

        end

        local typeSuccess, actualType = SafeAPI(

            "GetActivityType",
            activityId

        )

        if not typeSuccess
            or actualType ~= activityType then

            return DatabaseError(
                "Ungueltiger Aktivitaetstyp."
            )

        end

        local zoneSuccess, zoneId = SafeAPI(

            "GetActivityZoneId",
            activityId

        )

        if not zoneSuccess
            or type(zoneId) ~= "number"
            or zoneId <= 0 then

            return DatabaseError(
                "Ungueltige Raid-Gebiets-ID."
            )

        end

        if not byZoneId[zoneId] then

            local nameSuccess, zoneName = SafeAPI(

                "GetZoneNameById",
                zoneId

            )

            if not nameSuccess
                or type(zoneName) ~= "string" then

                return DatabaseError(
                    "Raid-Name nicht lesbar."
                )

            end

            zoneName = CleanName(zoneName)

            if zoneName == "" then

                return DatabaseError(
                    "Raid-Name fehlt."
                )

            end

            local raid = CreateRaidEntry(
                zoneId,
                zoneName
            )

            byZoneId[zoneId] = raid

            byName[zoneName] = raid
            byName[raid.storageKey] = raid

            entries[#entries + 1] = raid

            setupCount =
                setupCount + raid.defaultSetupCount

            if raid.hasBossData then

                knownBossCount =
                    knownBossCount + 1

            else

                unknownRaidCount =
                    unknownRaidCount + 1

            end

        end

        local raid = byZoneId[zoneId]

        raid.activityIds[
            #raid.activityIds + 1
        ] = activityId

    end

    table.sort(

        entries,

        function(a, b)

            if a.name == b.name then

                return a.zoneId < b.zoneId

            end

            return a.name < b.name

        end

    )

    database.entries = entries
    database.byZoneId = byZoneId
    database.byName = byName

    database.count = #entries

    database.knownBossCount =
        knownBossCount

    database.unknownRaidCount =
        unknownRaidCount

    database.setupCount =
        setupCount

    database.ready = #entries > 0

    return database.ready

end

-- ========================================
-- RAID DATENBANK ABRUFEN
-- ========================================

function RMS.GetRaidDatabase()

    if not RMS.RaidDatabase.ready then

        return {}

    end

    return RMS.RaidDatabase.entries

end

-- ========================================
-- RAID UEBER GEBIETS-ID ABRUFEN
-- ========================================

function RMS.GetRaidByZoneId(zoneId)

    if not RMS.RaidDatabase.ready then

        return nil

    end

    return RMS.RaidDatabase.byZoneId[zoneId]

end

-- ========================================
-- RAID UEBER NAMEN ABRUFEN
-- ========================================

function RMS.GetRaidByName(name)

    if not RMS.RaidDatabase.ready then

        return nil

    end

    return RMS.RaidDatabase.byName[
        CleanName(name)
    ]

end

-- ========================================
-- RAID STANDARD SETUPS ABRUFEN
-- ========================================

function RMS.GetRaidSetupNames(zoneId)

    local raid = RMS.GetRaidByZoneId(zoneId)

    if not raid then

        return {}

    end

    local names = {}

    for index, name in ipairs(
        raid.defaultSetups
    ) do

        names[index] = name

    end

    return names

end

-- ========================================
-- RAID DATENBANK STATUS
-- ========================================

function RMS.GetRaidDatabaseStatus()

    local database = RMS.RaidDatabase

    return {

        ready = database.ready,

        raids = database.count,

        knownRaids = database.knownBossCount,

        unknownRaids = database.unknownRaidCount,

        setups = database.setupCount,

        lastError = database.lastError,

    }

end

-- ========================================
-- DATEIENDE
-- ========================================