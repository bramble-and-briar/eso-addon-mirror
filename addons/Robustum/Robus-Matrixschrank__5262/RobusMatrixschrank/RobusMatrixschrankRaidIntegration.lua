local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.4.4.1
-- ZENTRALE RAID INTEGRATION
-- ========================================

RMS.RaidIntegrationSettings = {

    enabled = true,

    autoSelectRaid = true,

}

RMS.RaidIntegrationRuntime = {

    ready = false,

    lastError = nil,

    initializing = false,

}

-- ========================================
-- ORIGINALFUNKTIONEN SICHERN
-- ========================================

local OriginalInitializeRaidSetups =
    RMS.InitializeRaidSetups

local OriginalGetCurrentRaidSetups =
    RMS.GetCurrentRaidSetups

-- ========================================
-- LAUFENDE VORGAENGE PRUEFEN
-- ========================================

local function IsBusy()

    if RMS.isApplyingComplete
        or RMS.isApplyingEquipment
        or RMS.isApplyingSkills
        or RMS.isApplyingChampion then

        return true

    end

    if RMS.FoodConsumeRuntime
        and RMS.FoodConsumeRuntime.busy then

        return true

    end

    return false

end

-- ========================================
-- FEHLERMELDUNG
-- ========================================

local function IntegrationError(message)

    local runtime =
        RMS.RaidIntegrationRuntime

    runtime.ready = false

    runtime.initializing = false

    runtime.lastError =
        tostring(message)

    if type(d) == "function" then

        d(

            "|cFF3333[Robus´Matrixschrank] " ..
            "Raid-Integration: " ..
            runtime.lastError ..
            "|r"

        )

    end

    return false, runtime.lastError

end

-- ========================================
-- SICHERE API ABFRAGE
-- ========================================

local function SafeRead(functionName, ...)

    local apiFunction =
        _G[functionName]

    if type(apiFunction) ~= "function" then

        return false, nil

    end

    if type(IsPrivateFunction) == "function" then

        local success, private =
            pcall(
                IsPrivateFunction,
                functionName
            )

        if not success or private then

            return false, nil

        end

    end

    if type(IsProtectedFunction) == "function" then

        local success, protected =
            pcall(
                IsProtectedFunction,
                functionName
            )

        if not success or protected then

            return false, nil

        end

    end

    return pcall(apiFunction, ...)

end

-- ========================================
-- INTEGRATION PRUEFEN
-- ========================================

function RMS.IsRaidIntegrationReady()

    return RMS.RaidIntegrationSettings.enabled
        and RMS.RaidIntegrationRuntime.ready
        and RMS.RaidPageRuntime
        and RMS.RaidPageRuntime.ready

end

-- ========================================
-- AKTUELLEN RAID ERKENNEN
-- ========================================

function RMS.DetectCurrentRaid()

    if not RMS.RaidDatabase
        or not RMS.RaidDatabase.ready then

        return nil

    end

    local indexSuccess, zoneIndex =
        SafeRead(

            "GetUnitZoneIndex",

            "player"

        )

    if not indexSuccess
        or type(zoneIndex) ~= "number"
        or zoneIndex <= 0 then

        return nil

    end

    local zoneSuccess, zoneId =
        SafeRead(

            "GetZoneId",

            zoneIndex

        )

    if not zoneSuccess
        or type(zoneId) ~= "number"
        or zoneId <= 0 then

        return nil

    end

    local raid =
        RMS.GetRaidByZoneId(zoneId)

    if type(raid) ~= "table" then

        return nil

    end

    return raid

end

-- ========================================
-- RAID UEBER SPEICHERSCHLUESSEL AUSWAEHLEN
-- ========================================

local function SelectRaidByKey(raidKey)

    if not RMS.IsRaidIntegrationReady() then

        return false, "Raid-Verwaltung nicht bereit."

    end

    if IsBusy() then

        return false, "Vorgang laeuft."

    end

    local raid =
        RMS.GetRaidByName(raidKey)

    if not raid then

        return false, "Raid fehlt."

    end

    for index, key in ipairs(RMS.raids) do

        if key == raid.storageKey then

            RMS.savedVariables.selectedRaid =
                index

            RMS.savedVariables.selectedRaidZoneId =
                raid.zoneId

            return true

        end

    end

    return false, "Raid nicht gefunden."

end

-- ========================================
-- RAID UEBER ZONEN ID AUSWAEHLEN
-- ========================================

function RMS.SelectRaidByZoneId(zoneId)

    if not RMS.IsRaidIntegrationReady() then

        return false, "Raid-Verwaltung nicht bereit."

    end

    if IsBusy() then

        return false, "Vorgang laeuft."

    end

    local raid =
        RMS.GetRaidByZoneId(zoneId)

    if not raid then

        return false, "Raid nicht gefunden."

    end

    return SelectRaidByKey(
        raid.storageKey
    )

end

-- ========================================
-- AUTOMATISCHE RAID AUSWAHL
-- ========================================

function RMS.AutoSelectCurrentRaid()

    if not RMS.RaidIntegrationSettings.autoSelectRaid
        or not RMS.IsRaidIntegrationReady()
        or IsBusy() then

        return false

    end

    local raid =
        RMS.DetectCurrentRaid()

    if not raid then

        return false

    end

    return RMS.SelectRaidByZoneId(
        raid.zoneId
    )

end

-- ========================================
-- RAID INTEGRATION INITIALISIEREN
-- ========================================

function RMS.InitializeRaidIntegration()

    local settings =
        RMS.RaidIntegrationSettings

    local runtime =
        RMS.RaidIntegrationRuntime

    if not settings.enabled then

        return false

    end

    if runtime.ready then

        return true

    end

    if runtime.initializing
        or IsBusy() then

        return false

    end

    runtime.initializing = true

    runtime.lastError = nil

    if type(RMS.savedVariables) ~= "table" then

        return IntegrationError(
            "Speicherdaten fehlen."
        )

    end

    -- ====================================
    -- BISHERIGE AUSWAHL SICHERN
    -- ====================================

    local previousIndex =
        RMS.savedVariables.selectedRaid

    local previousRaid =
        RMS.raids[previousIndex]

    local previousZoneId =
        RMS.savedVariables.selectedRaidZoneId

    -- ====================================
    -- RAID DATENBANK ERSTELLEN
    -- ====================================

    if type(RMS.BuildRaidDatabase)
        ~= "function" then

        return IntegrationError(
            "Raid-Datenbank fehlt."
        )

    end

    local buildSuccess, buildResult =
        pcall(
            RMS.BuildRaidDatabase
        )

    if not buildSuccess then

        return IntegrationError(
            buildResult
        )

    end

    if buildResult ~= true then

        local reason =
            RMS.RaidDatabase
            and RMS.RaidDatabase.lastError

        return IntegrationError(

            reason or
            "Raid-Datenbank nicht bereit."

        )

    end

    -- ====================================
    -- NEUE RAID LISTE VORBEREITEN
    -- ====================================

    local raidEntries =
        RMS.GetRaidDatabase()

    if type(raidEntries) ~= "table"
        or #raidEntries == 0 then

        return IntegrationError(
            "Raid-Liste ist leer."
        )

    end

    local raidList = {}

    local usedKeys = {}

    for _, raid in ipairs(raidEntries) do

        if type(raid.storageKey) ~= "string"
            or raid.storageKey == "" then

            return IntegrationError(
                "Ungueltiger Raid-Schluessel."
            )

        end

        if usedKeys[raid.storageKey] then

            return IntegrationError(
                "Doppelter Raid-Schluessel."
            )

        end

        usedKeys[raid.storageKey] = true

        raidList[#raidList + 1] =
            raid.storageKey

    end

    -- ====================================
    -- SEITENSPEICHER INITIALISIEREN
    -- ====================================

    if type(RMS.InitializeRaidPages)
        ~= "function" then

        return IntegrationError(
            "Seitenverwaltung fehlt."
        )

    end

    local pageSuccess, pageResult =
        pcall(
            RMS.InitializeRaidPages
        )

    if not pageSuccess then

        return IntegrationError(
            pageResult
        )

    end

    if pageResult ~= true then

        local reason =
            RMS.RaidPageRuntime
            and RMS.RaidPageRuntime.lastError

        return IntegrationError(

            reason or
            "Seitenverwaltung nicht bereit."

        )

    end

    -- ====================================
    -- NEUE RAID LISTE AKTIVIEREN
    -- ====================================

    RMS.raids = raidList

    RMS.savedVariables.selectedRaid = 1

    RMS.savedVariables.selectedRaidZoneId =
        raidEntries[1].zoneId

    runtime.ready = true

    runtime.initializing = false

    runtime.lastError = nil

    -- ====================================
    -- BISHERIGE AUSWAHL WIEDERHERSTELLEN
    -- ====================================

    local restored = false

    if type(previousZoneId) == "number" then

        restored =
            RMS.SelectRaidByZoneId(
                previousZoneId
            ) == true

    end

    if not restored
        and type(previousRaid) == "string" then

        SelectRaidByKey(previousRaid)

    end

    -- ====================================
    -- AKTUELLEN RAID AUSWAEHLEN
    -- ====================================

    RMS.AutoSelectCurrentRaid()

    return true

end

-- ========================================
-- ORIGINAL INITIALISIERUNG ERWEITERN
-- ========================================

function RMS.InitializeRaidSetups(...)

    local result =
        OriginalInitializeRaidSetups(...)

    if RMS.RaidIntegrationSettings.enabled then

        RMS.InitializeRaidIntegration()

    end

    return result

end

-- ========================================
-- AKTUELLE SEITE ABRUFEN
-- ========================================

function RMS.GetCurrentRaidPage()

    if not RMS.IsRaidIntegrationReady() then

        return nil

    end

    local raidKey =
        RMS.GetSelectedRaid()

    return RMS.GetSelectedRaidPage(
        raidKey
    )

end

-- ========================================
-- AKTUELLE SETUPS ABRUFEN
-- ========================================

function RMS.GetCurrentRaidSetups(...)

    if not RMS.IsRaidIntegrationReady() then

        return OriginalGetCurrentRaidSetups(...)

    end

    local page =
        RMS.GetCurrentRaidPage()

    if not page
        or type(page.setups) ~= "table" then

        return nil

    end

    return page.setups

end

-- ========================================
-- SICHTBARE SETUP ANZAHL
-- ========================================

function RMS.GetVisibleSetupCount()

    if not RMS.IsRaidIntegrationReady() then

        return RMS.matrix.maxSetups

    end

    local setups =
        RMS.GetCurrentRaidSetups()

    if type(setups) ~= "table" then

        return 0

    end

    return #setups

end

-- ========================================
-- RAID ANZEIGENAME
-- ========================================

function RMS.GetCurrentRaidDisplayName()

    local raidKey =
        RMS.GetSelectedRaid()

    if not RMS.IsRaidIntegrationReady() then

        return raidKey

    end

    local raid =
        RMS.GetRaidByName(raidKey)

    if raid
        and type(raid.name) == "string" then

        return raid.name

    end

    return raidKey

end

-- ========================================
-- MATRIX AKTUALISIEREN
-- ========================================

local function RefreshMatrix()

    if RMS.UI
        and type(RMS.UI.RefreshMatrix)
            == "function" then

        RMS.UI.RefreshMatrix()

    end

end

-- ========================================
-- WEITERES SETUP HINZUFUEGEN
-- ========================================

function RMS.AddCurrentRaidSetup(name)

    if not RMS.IsRaidIntegrationReady() then

        return false, "Raid-Verwaltung nicht bereit."

    end

    if IsBusy() then

        return false, "Vorgang laeuft."

    end

    local raidKey =
        RMS.GetSelectedRaid()

    local page =
        RMS.GetCurrentRaidPage()

    if not page then

        return false, "Seite fehlt."

    end

    local success, result =
        RMS.AddRaidPageSetup(

            raidKey,

            page.id,

            name

        )

    if success then

        RefreshMatrix()

    end

    return success, result

end

-- ========================================
-- WEITERE SEITE HINZUFUEGEN
-- ========================================

function RMS.AddCurrentRaidPage(name)

    if not RMS.IsRaidIntegrationReady() then

        return false, "Raid-Verwaltung nicht bereit."

    end

    if IsBusy() then

        return false, "Vorgang laeuft."

    end

    local raidKey =
        RMS.GetSelectedRaid()

    local success, result =
        RMS.CreateRaidPage(

            raidKey,

            name

        )

    if success then

        RefreshMatrix()

    end

    return success, result

end

-- ========================================
-- AKTUELLE SEITE WECHSELN
-- ========================================

function RMS.ChangeCurrentRaidPage(pageId)

    if not RMS.IsRaidIntegrationReady() then

        return false, "Raid-Verwaltung nicht bereit."

    end

    if IsBusy() then

        return false, "Vorgang laeuft."

    end

    local raidKey =
        RMS.GetSelectedRaid()

    local success, result =
        RMS.SelectRaidPage(

            raidKey,

            pageId

        )

    if success then

        RefreshMatrix()

    end

    return success, result

end

-- ========================================
-- INTEGRATIONSSTATUS
-- ========================================

function RMS.GetRaidIntegrationStatus()

    return {

        ready =
            RMS.RaidIntegrationRuntime.ready,

        initializing =
            RMS.RaidIntegrationRuntime.initializing,

        lastError =
            RMS.RaidIntegrationRuntime.lastError,

    }

end

-- ========================================
-- ERNEUTE INITIALISIERUNG BEI SPIELERSTART
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_RaidIntegration_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_RaidIntegration_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        "RMS_RaidIntegration_PlayerActivated",

        EVENT_PLAYER_ACTIVATED,

        function()

            if not RMS.savedVariables then

                return

            end

            if not RMS.RaidIntegrationSettings.enabled then

                return

            end

            if RMS.RaidIntegrationRuntime.ready then

        if not IsBusy() then
            if RMS.AutoSelectCurrentRaid() then
                RefreshMatrix()
            end
        end

        return

    end

            if IsBusy() then

                return

            end

            local success =
                RMS.InitializeRaidIntegration()

            if not success then

                return

            end

            if RMS.UI then

                if type(RMS.UI.UpdateRaid)
                    == "function" then

                    RMS.UI.UpdateRaid()

                end

                if type(RMS.UI.UpdateScrollLayout)
                    == "function" then

                    RMS.UI.UpdateScrollLayout()

                end

            end

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================