local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.3.2
-- ALLGEMEINER SETUP BEREICH
-- ========================================

RMS.GeneralSettings = {

    enabled = true,

    storageKey = "Allgemein",

    displayName = "Allgemein",

    zoneId = 0,

    defaultSetups = {

        "Trash",
        "Boss",

    },

}

-- ========================================
-- ALLGEMEINEN EINTRAG ERSTELLEN
-- ========================================

local function CreateGeneralEntry()

    return {

        zoneId = RMS.GeneralSettings.zoneId,

        name = RMS.GeneralSettings.displayName,

        storageKey = RMS.GeneralSettings.storageKey,

        tag = "GENERAL",

        isGeneral = true,

        activityIds = {},

        bosses = { "Boss" },

        defaultSetups = {

            "Trash",
            "Boss",

        },

        defaultSetupCount = 2,

        hasBossData = false,

    }

end

RMS.GeneralEntry = CreateGeneralEntry()

-- ========================================
-- ALLGEMEINEN EINTRAG ABRUFEN
-- ========================================

function RMS.GetGeneralEntry()

    return RMS.GeneralEntry

end

-- ========================================
-- ALLGEMEINEN BEREICH PRUEFEN
-- ========================================

function RMS.IsGeneralSelected()

    return RMS.GetSelectedRaid()
        == RMS.GeneralSettings.storageKey

end

-- ========================================
-- ORIGINALFUNKTIONEN SICHERN
-- ========================================

local OriginalGetRaidDatabase =
    RMS.GetRaidDatabase

local OriginalGetRaidByName =
    RMS.GetRaidByName

local OriginalSelectRaidByZoneId =
    RMS.SelectRaidByZoneId

local OriginalAutoSelectCurrentRaid =
    RMS.AutoSelectCurrentRaid

-- ========================================
-- AUSWAHLLISTE ERWEITERN
-- ========================================

function RMS.GetRaidDatabase()

    local entries =
        OriginalGetRaidDatabase()

    if not RMS.GeneralSettings.enabled then

        return entries

    end

    if not RMS.RaidDatabase
        or not RMS.RaidDatabase.ready then

        return entries

    end

    local result = {

        RMS.GetGeneralEntry(),

    }

    for _, raid in ipairs(entries) do

        result[#result + 1] = raid

    end

    return result

end

-- ========================================
-- ALLGEMEIN UEBER NAMEN ABRUFEN
-- ========================================

function RMS.GetRaidByName(name)

    if RMS.GeneralSettings.enabled
        and name == RMS.GeneralSettings.storageKey then

        return RMS.GetGeneralEntry()

    end

    return OriginalGetRaidByName(name)

end

-- ========================================
-- ALLGEMEIN AUSWAEHLEN
-- ========================================

function RMS.SelectGeneral()

    if not RMS.GeneralSettings.enabled then

        return false

    end

    if not RMS.RaidIntegrationRuntime
        or not RMS.RaidIntegrationRuntime.ready then

        return false

    end

    if RMS.isApplyingComplete
        or RMS.isApplyingEquipment
        or RMS.isApplyingSkills
        or RMS.isApplyingChampion then

        return false

    end

    if RMS.FoodConsumeRuntime
        and RMS.FoodConsumeRuntime.busy then

        return false

    end

    for index, raidKey in ipairs(RMS.raids) do

        if raidKey ==
            RMS.GeneralSettings.storageKey then

            RMS.savedVariables.selectedRaid =
                index

            RMS.savedVariables.selectedRaidZoneId =
                RMS.GeneralSettings.zoneId

            return true

        end

    end

    return false

end

-- ========================================
-- MANUELLE AUSWAHL ERWEITERN
-- ========================================

function RMS.SelectRaidByZoneId(zoneId)

    if zoneId == RMS.GeneralSettings.zoneId
        and RMS.GeneralSettings.enabled then

        return RMS.SelectGeneral()

    end

    return OriginalSelectRaidByZoneId(zoneId)

end

-- ========================================
-- AUTOMATISCHE AUSWAHL ERWEITERN
-- ========================================

function RMS.AutoSelectCurrentRaid()

    if not RMS.RaidIntegrationSettings.autoSelectRaid then

        return false

    end

    if not RMS.GeneralSettings.enabled then

        return OriginalAutoSelectCurrentRaid()

    end

    local raid =
        RMS.DetectCurrentRaid()

    if raid then

        return RMS.SelectRaidByZoneId(
            raid.zoneId
        )

    end

    return RMS.SelectGeneral()

end

-- ========================================
-- DATEIENDE
-- ========================================