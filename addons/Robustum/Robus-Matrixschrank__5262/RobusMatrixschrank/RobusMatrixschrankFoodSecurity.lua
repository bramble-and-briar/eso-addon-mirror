local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.15
-- BUFFFOOD GEBIETSSICHERHEIT
-- ========================================

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodSecurity"

RMS.FoodSecuritySettings = {

    debugMode = false,
    consumptionEnabled = false,

}

RMS.FoodSecurityRuntime = {

    ready = false,
    playerActive = false,
    zones = {},
    excludedZones = {},
    zoneCount = 0,

}

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success, force)

    if not RMS.FoodSecuritySettings.debugMode
        and not force then

        return

    end

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    if type(d) == "function" then

        d(
            "|cFFD700[Robus´Matrixschrank]|r " ..
            color ..
            tostring(message) ..
            "|r"
        )

    end

end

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
-- ID PRUEFEN
-- ========================================

local function IsValidId(value)

    return type(value) == "number"
        and value > 0
        and value == math.floor(value)

end

-- ========================================
-- AKTIVITAETEN AUSLESEN
-- ========================================

local function ReadActivityType(
    activityType,
    category,
    excluded
)

    if type(activityType) ~= "number" then
        return false
    end

    local success, count = SafeAPI(

        "GetNumActivitiesByType",
        activityType

    )

    if not success
        or not IsValidId(count)
        or count > 5000 then

        return false

    end

    local runtime =
        RMS.FoodSecurityRuntime

    for index = 1, count do

        local idSuccess, activityId = SafeAPI(

            "GetActivityIdByTypeAndIndex",
            activityType,
            index

        )

        if not idSuccess
            or not IsValidId(activityId) then

            return false

        end

        local zoneSuccess, zoneId = SafeAPI(

            "GetActivityZoneId",
            activityId

        )

        local typeSuccess, actualType = SafeAPI(

            "GetActivityType",
            activityId

        )

        if not zoneSuccess
            or not IsValidId(zoneId)
            or not typeSuccess
            or actualType ~= activityType then

            return false

        end

        if excluded then

            runtime.excludedZones[zoneId] = true

        else

            if not runtime.zones[zoneId] then

                runtime.zones[zoneId] = {

                    normal = false,
                    veteran = false,
                    raid = false,

                }

            end

            runtime.zones[zoneId][category] = true

        end

    end

    return true

end

-- ========================================
-- DYNAMISCHE GEBIETSLISTE
-- ========================================

function RMS.BuildFoodSecurityZones()

    local runtime =
        RMS.FoodSecurityRuntime

    runtime.ready = false
    runtime.zones = {}
    runtime.excludedZones = {}
    runtime.zoneCount = 0

    local normalSuccess = ReadActivityType(

        LFG_ACTIVITY_DUNGEON,
        "normal",
        false

    )

    local veteranSuccess = ReadActivityType(

        LFG_ACTIVITY_MASTER_DUNGEON,
        "veteran",
        false

    )

    local raidSuccess = ReadActivityType(

        LFG_ACTIVITY_TRIAL,
        "raid",
        false

    )

    local endlessSuccess = ReadActivityType(

        LFG_ACTIVITY_ENDLESS_DUNGEON,
        "endless",
        true

    )

    -- Bekannte Arenen zusaetzlich sperren.

    runtime.excludedZones[635] = true
    runtime.excludedZones[677] = true
    runtime.excludedZones[1082] = true

    if type(RMS.FoodExcludedZones) == "table" then

        for zoneId, excluded in
            pairs(RMS.FoodExcludedZones) do

            if excluded == true then

                runtime.excludedZones[zoneId] = true

            end

        end

    end

    for zoneId in pairs(runtime.excludedZones) do

        runtime.zones[zoneId] = nil

    end

    local normalCount = 0
    local veteranCount = 0
    local raidCount = 0

    for _, zone in pairs(runtime.zones) do

        runtime.zoneCount =
            runtime.zoneCount + 1

        if zone.normal then
            normalCount = normalCount + 1
        end

        if zone.veteran then
            veteranCount = veteranCount + 1
        end

        if zone.raid then
            raidCount = raidCount + 1
        end

    end

    runtime.ready =
        normalSuccess
        and veteranSuccess
        and raidSuccess
        and endlessSuccess
        and normalCount > 0
        and veteranCount > 0
        and raidCount > 0

    return runtime.ready

end

-- ========================================
-- AKTUELLE GEBIETS-ID
-- ========================================

local function GetPlayerZoneId()

    local success, zoneIndex = SafeAPI(

        "GetUnitZoneIndex",
        "player"

    )

    if not success
        or not IsValidId(zoneIndex) then

        return nil

    end

    local idSuccess, zoneId = SafeAPI(

        "GetZoneId",
        zoneIndex

    )

    if not idSuccess
        or not IsValidId(zoneId) then

        return nil

    end

    return zoneId

end

-- ========================================
-- GEBIETSSICHERHEIT PRUEFEN
-- ========================================

-- A setup application is a bounded request, not background renewal.
function RMS.IsSetupFoodSwitchPending()
    local apply = RMS.ApplyCompleteRuntime
    local consume = RMS.FoodConsumeRuntime
    local food = apply and apply.setup and apply.setup.food
    local target = consume and consume.targetFood
    return apply and apply.busy and apply.waitingForFood == true
        and food and target and food.itemId == target.itemId
        and food.itemLink == target.itemLink and food.abilityId == target.abilityId
end

function RMS.CheckDynamicFoodZone()

    local runtime =
        RMS.FoodSecurityRuntime

    if not runtime.playerActive then

        return false, "Ladebildschirm"

    end

    if not runtime.ready then

        return false, "Gebietsliste nicht bereit"

    end

    -- Spielerhaeuser

    local houseSuccess, houseId =
        SafeAPI("GetCurrentZoneHouseId")

    if not houseSuccess
        or type(houseId) ~= "number" then

        return false, "Haus-API Fehler"

    end

    if houseId ~= 0 then

        return false, "Spielerhaus"

    end

    -- PvP

    local pvpSuccess, isPvP =
        SafeAPI("IsPlayerInAvAWorld")

    if not pvpSuccess
        or isPvP ~= false then

        return false, "PvP oder API-Fehler"

    end

    -- Schlachtfelder

    local bgSuccess, isBattleground =
        SafeAPI("IsActiveWorldBattleground")

    if not bgSuccess
        or isBattleground ~= false then

        return false, "Schlachtfeld oder API-Fehler"

    end

    -- Gebiets-ID

    local zoneId =
        GetPlayerZoneId()

    if not zoneId then

        return false, "Unbekanntes Gebiet"

    end

    -- Ausschlussliste

    if runtime.excludedZones[zoneId] then

        return false, "Arena oder ausgeschlossenes Gebiet"

    end

    -- Dynamische Freigabeliste

    local zone =
        runtime.zones[zoneId]

    if not zone then
        -- Only allow the bounded setup request in ordinary open world.
        -- House, PvP, battleground and excluded-zone checks above still apply.
        if RMS.IsSetupFoodSwitchPending() then
            local ok, inDungeon = SafeAPI("IsUnitInDungeon", "player")
            if ok and inDungeon == false then
                return true, "Setup-Wechsel in offener Welt"
            end
        end
        return false, "Nicht zugelassenes Gebiet"
    end

    -- Instanz pruefen

    local dungeonSuccess, inDungeon = SafeAPI(

        "IsUnitInDungeon",
        "player"

    )

    if not dungeonSuccess
        or inDungeon ~= true then

        return false, "Keine bestaetigte Instanz"

    end

    -- Schwierigkeit pruefen

    local difficultySuccess, difficulty =
        SafeAPI("GetCurrentZoneDungeonDifficulty")

    if not difficultySuccess then

        return false, "Schwierigkeits-API Fehler"

    end

    local normal =
        difficulty == DUNGEON_DIFFICULTY_NORMAL

    local veteran =
        difficulty == DUNGEON_DIFFICULTY_VETERAN

    if not normal and not veteran then

        return false, "Ungueltige Schwierigkeit"

    end

    -- Mehrdeutige Kategorien sperren

    if zone.raid
        and (zone.normal or zone.veteran) then

        return false, "Mehrdeutige Gebietskategorie"

    end

    -- Raid

    if zone.raid then

        if veteran then

            return true, "Raid Veteran"

        end

        return true, "Raid Normal"

    end

    -- Gruppenverlies

    if zone.normal and normal then

        return true, "Gruppenverlies Normal"

    end

    if zone.veteran and veteran then

        return true, "Gruppenverlies Veteran"

    end

    return false, "Gebiet nicht eindeutig"

end

-- ========================================
-- ZENTRALE EINNAHMEFREIGABE
-- ========================================

function RMS.CanAutomaticallyConsumeFood()

    if not RMS.FoodSecuritySettings.consumptionEnabled then

        return false, "Einnahme deaktiviert"

    end

    local success, allowed, reason =
        pcall(RMS.CheckDynamicFoodZone)

    if not success then

        return false, "Sicherheitsfehler"

    end

    return allowed == true, reason

end

-- ========================================
-- SICHERHEITSLISTE INITIALISIEREN
-- OPTIONALE DEBUG-DIAGNOSE
-- ========================================

function RMS.RunFoodSecurityTest()

    local ready =
        RMS.BuildFoodSecurityZones()

    -- Echte Initialisierungsfehler bleiben
    -- auch ohne Debug-Modus sichtbar.

    if not ready then

        ShowChat(

            "Bufffood-Sicherheitsliste konnte nicht erstellt werden. Automatische Einnahme gesperrt.",

            false,

            true

        )

    end

    -- Die Gebietsliste muss immer aufgebaut
    -- werden. Nur die Diagnose ist optional.

    if not RMS.FoodSecuritySettings.debugMode then

        return

    end

    ShowChat(

        "Food-Sicherheitsliste: " ..
        (ready and "BEREIT" or "FEHLER"),

        ready

    )

    ShowChat(

        "Erfasste Gebiete: " ..
        tostring(RMS.FoodSecurityRuntime.zoneCount),

        ready

    )

    local allowed, reason =
        RMS.CheckDynamicFoodZone()

    ShowChat(

        "Gebietsprüfung: " ..
        tostring(reason),

        allowed

    )

    ShowChat(

        "Gebietsfreigabe: " ..
        (allowed and "JA" or "NEIN"),

        allowed

    )

    local consumeAllowed =
        RMS.CanAutomaticallyConsumeFood()

    ShowChat(

        "Tatsächliche Einnahmefreigabe: " ..
        (consumeAllowed and "JA" or "NEIN"),

        consumeAllowed

    )

    ShowChat(

        "Food-Sicherheitstest beendet.",

        true

    )

end

-- ========================================
-- LADEBILDSCHIRME ABSICHERN
-- ========================================

local activationId = 0

EVENT_MANAGER:RegisterForEvent("RMS_FoodSecurity_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodSecurity_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_DEACTIVATED,

        function()

            activationId = activationId + 1

            RMS.FoodSecurityRuntime.playerActive = false
            RMS.FoodSecurityRuntime.ready = false

        end

    )
end)

-- ========================================
-- SPIELER AKTIVIERUNG
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodSecurity_AddonLoaded_2", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodSecurity_AddonLoaded_2", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            activationId = activationId + 1

            local currentActivation =
                activationId

            RMS.FoodSecurityRuntime.playerActive = true
            RMS.FoodSecurityRuntime.ready = false

            zo_callLater(

                function()

                    if currentActivation ~= activationId then
                        return
                    end

                    local success, errorMessage =
                        pcall(RMS.RunFoodSecurityTest)

                    if not success then

                        RMS.FoodSecurityRuntime.ready = false

                        ShowChat(

                            "Food-Sicherheitsfehler: " ..
                            tostring(errorMessage),

                            false,

                            true

                        )

                    end

                end,

                5000

            )

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================