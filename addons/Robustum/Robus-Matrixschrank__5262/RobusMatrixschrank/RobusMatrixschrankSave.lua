local RMS = RobusMatrixschrank
local UI = RMS.UI

-- ========================================
-- ROBUS MATRIXSCHRANK
-- GESAMTSPEICHERUNG
-- VERSION 0.0.3
-- SCHRITT 19.2
-- ========================================

RMS.SaveSettings = {
    statusDuration = 8000,
    chatEnabled = true,
    chatPrefix = "|cFFD700[Robus´Matrixschrank]|r ",
}

-- ========================================
-- SPEICHERKATEGORIEN
-- ========================================

RMS.SaveCategories = {

    {
        key = "food",
        name = "Bufffood",
        callback = "SaveSetupFood",
    },

    {
        key = "equipment",
        name = "Ausrüstung",
        callback = "SaveSetupEquipment",
    },

    {
        key = "skills",
        name = "Waffenleisten",
        callback = "SaveSetupAbilities",
    },

    {
        key = "champion",
        name = "Championpunkte",
        callback = "SaveSetupChampion",
    },

}

-- ========================================
-- CHAT-RUECKMELDUNG
-- ========================================

function RMS.ShowSaveChat(text, success)

    if not RMS.SaveSettings.chatEnabled then
        return
    end

    local color

    if success then
        color = "|c33FF33"
    else
        color = "|cFF5555"
    end

    local message =
        RMS.SaveSettings.chatPrefix ..
        color ..
        tostring(text) ..
        "|r"

    if type(d) == "function" then

        d(message)

    elseif CHAT_SYSTEM
        and CHAT_SYSTEM.AddMessage then

        CHAT_SYSTEM:AddMessage(message)

    end

end

-- ========================================
-- GEMEINSAME STATUSMELDUNG
-- ========================================

function RMS.ShowCompleteSaveStatus(text, success)

    RMS.ShowStatus(text, success)

    RMS.ShowSaveChat(text, success)

end

-- ========================================
-- SPEICHERDATEN KOPIEREN
-- ========================================

local function CopyData(value, visited)

    if type(value) ~= "table" then
        return value
    end

    visited = visited or {}

    if visited[value] then
        return visited[value]
    end

    local copy = {}

    visited[value] = copy

    for key, entry in pairs(value) do

        copy[key] = CopyData(entry, visited)

    end

    return copy

end

-- ========================================
-- SPEICHERDATEN WIEDERHERSTELLEN
-- ========================================

local function RestoreData(setup, backup)

    for key in pairs(setup) do

        setup[key] = nil

    end

    for key, value in pairs(backup) do

        setup[key] = value

    end

end

-- ========================================
-- EINZELNE KATEGORIE SICHER SPEICHERN
-- ========================================

function RMS.SaveCategoryProtected(index, category)

    local setup = RMS.GetSetup(index)

    if not setup then

        return false, "Ungültiger Speicherplatz"

    end

    local callback = RMS[category.callback]

    if type(callback) ~= "function" then

        return false, "Speicherfunktion fehlt"

    end

    -- Bisherige Daten sichern

    local backup = CopyData(setup)

    -- Speicherfunktion ausführen

    local success, result = pcall(
        callback,
        index
    )

    -- Bei Fehler bisherige Daten wiederherstellen

    if not success or result ~= true then

        RestoreData(setup, backup)

        if not success then

            return false, tostring(result)

        end

        return false, "Erfassung fehlgeschlagen"

    end

    return true

end

-- ========================================
-- GESAMTES SETUP SPEICHERN
-- ========================================

function RMS.SaveCompleteSetup(index)

    local setup = RMS.GetSetup(index)

    if not setup then

        RMS.ShowCompleteSaveStatus(
            "Ungültiger Speicherplatz.",
            false
        )

        return false

    end

    if RMS.isSavingCompleteSetup then
        return false
    end

    RMS.isSavingCompleteSetup = true

    local saved = {}
    local failed = {}
    local details = {}

    local total = #RMS.SaveCategories

    -- Einzelne Statusmeldungen vorübergehend
    -- unterdrücken

    local originalStatus = RMS.ShowStatus
    local originalUIStatus = UI.ShowStatus
    local originalRefresh = UI.RefreshMatrix

    RMS.ShowStatus = function()
    end

    UI.ShowStatus = function()
    end

    UI.RefreshMatrix = function()
    end

    -- Alle vier Bereiche speichern

    local executionSuccess, executionError = pcall(
        function()

            for _, category in ipairs(
                RMS.SaveCategories
            ) do

                local success, reason =
                    RMS.SaveCategoryProtected(
                        index,
                        category
                    )

                if success then

                    table.insert(
                        saved,
                        category.name
                    )

                else

                    table.insert(
                        failed,
                        category.name
                    )

                    details[category.key] = reason

                end

            end

        end
    )

    -- Ursprüngliche Funktionen wiederherstellen

    RMS.ShowStatus = originalStatus
    UI.ShowStatus = originalUIStatus
    UI.RefreshMatrix = originalRefresh

    RMS.isSavingCompleteSetup = false

    -- Ergebnis für spätere Auswertungen

    RMS.lastCompleteSave = {

        setupIndex = index,

        raid = RMS.GetSelectedRaid(),

        savedCount = #saved,

        totalCount = total,

        saved = saved,

        failed = failed,

        details = details,

        complete =
            executionSuccess and #saved == total,

    }

    if #saved > 0 then

        setup.occupied = true

    end

    -- Matrix aktualisieren

    UI.RefreshMatrix()

    -- Unerwarteten Fehler behandeln

    if not executionSuccess then

        RMS.lastCompleteSave.error =
            tostring(executionError)

        RMS.ShowCompleteSaveStatus(

            setup.name ..
            " - Gesamtspeicherung abgebrochen. " ..
            tostring(#saved) ..
            "/" ..
            tostring(total) ..
            " gespeichert.",

            false

        )

        return false

    end

    -- ========================================
    -- VOLLSTAENDIGER ERFOLG
    -- ========================================

    if #saved == total then

        RMS.ShowCompleteSaveStatus(

            setup.name ..
            " - " ..
            tostring(total) ..
            "/" ..
            tostring(total) ..
            " Bereiche erfolgreich gespeichert.",

            true

        )

        return true

    end

    -- ========================================
    -- TEILWEISE ERFOLGREICHE SPEICHERUNG
    -- ========================================

    if #saved > 0 then

        RMS.ShowCompleteSaveStatus(

            setup.name ..
            " - " ..
            tostring(#saved) ..
            "/" ..
            tostring(total) ..
            " gespeichert. Fehler: " ..
            table.concat(failed, ", "),

            false

        )

        return false

    end

    -- ========================================
    -- KEINE KATEGORIE GESPEICHERT
    -- ========================================

    RMS.ShowCompleteSaveStatus(

        setup.name ..
        " - Kein Bereich gespeichert.",

        false

    )

    return false

end

-- ========================================
-- UI GESAMTSPEICHERUNG
-- ========================================

function UI.SaveCompleteSetup(index)

    UI.HideTooltip()

    local previousDuration = UI.statusDuration

    UI.statusDuration =
        RMS.SaveSettings.statusDuration

    local success, result = pcall(
        RMS.SaveCompleteSetup,
        index
    )

    if not success then

        RMS.ShowCompleteSaveStatus(

            "Fehler bei der Gesamtspeicherung.",

            false

        )

    end

    UI.statusDuration = previousDuration

    return success and result == true

end

-- ========================================
-- SPEICHERN-BUTTON TOOLTIP
-- ========================================

local OriginalCreateSaveButton =
    UI.CreateSaveButton

function UI.CreateSaveButton(name, parent, index)

    local button = OriginalCreateSaveButton(
        name,
        parent,
        index
    )

    local originalMouseEnter =
        button:GetHandler("OnMouseEnter")

    button:SetHandler(

        "OnMouseEnter",

        function(self, ...)

            if originalMouseEnter then

                originalMouseEnter(self, ...)

            end

            UI.ShowTooltip(

                button,

                "|c33FF33Gesamtes Setup speichern|r\n\n" ..

                "Bufffood\n" ..
                "Ausrüstung\n" ..
                "Beide Waffenleisten\n" ..
                "Championpunkte\n\n" ..

                "|cFFD700Vorhandene Daten werden ersetzt.|r\n" ..

                "Bei Erfassungsfehlern bleiben\n" ..
                "bisherige Daten erhalten.\n\n" ..

                "|c33FF33Speicherbestätigung im Chat|r"

            )

        end

    )

    return button

end

-- ========================================
-- RMS GESAMTSPEICHERUNG DATEIENDE
-- ========================================