local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.18
-- OPTIONALE LERNDIAGNOSE
-- ========================================

RMS.FoodDiagnosticSettings = {
    enabled = false,
}

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodDiagnostic"

local diagnosticDone = false

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

    if not RMS.FoodDiagnosticSettings.enabled then
        return
    end

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    if type(d) == "function" then

        d(
            "|cFFD700[Robus´Matrixschrank]|r " ..
            color ..
            "Lern-Speichertest: " ..
            tostring(message) ..
            "|r"
        )

    end

end

-- ========================================
-- GESPEICHERTE LERNDATEN PRUEFEN
-- ========================================

local function RunDiagnostic()

    if not RMS.FoodDiagnosticSettings.enabled
        or diagnosticDone then

        return

    end

    diagnosticDone = true

    ShowChat("Prüfung gestartet.", true)

    if type(RMS.savedVariables) ~= "table" then

        ShowChat("SavedVariables fehlen.", false)
        return

    end

    local learning =
        RMS.savedVariables.foodLearning

    if type(learning) ~= "table" then

        ShowChat("Lerndaten fehlen.", false)
        return

    end

    local abilityId = 89957
    local itemId = 120763

    local entries = learning[abilityId]

    if type(entries) ~= "table" then

        ShowChat("Effekt-ID nicht gespeichert.", false)
        return

    end

    local entry = entries[itemId]

    if type(entry) ~= "table" then

        ShowChat("Gegenstands-ID nicht gespeichert.", false)
        return

    end

    ShowChat(
        "Bufffood: " ..
        tostring(entry.foodName),
        true
    )

    ShowChat(
        "Effekt-ID: " ..
        tostring(entry.abilityId),
        entry.abilityId == abilityId
    )

    ShowChat(
        "Gegenstands-ID: " ..
        tostring(entry.itemId),
        entry.itemId == itemId
    )

    local observations =
        tonumber(entry.observations) or 0

    local safeObservations =
        tonumber(entry.safeObservations) or 0

    ShowChat(
        "Beobachtungen insgesamt: " ..
        tostring(observations),
        observations >= 1
    )

    ShowChat(
        "Sichere Lernbeobachtungen: " ..
        tostring(safeObservations) ..
        "/" .. tostring(RMS.FoodLearningSettings.requiredObservations),
        safeObservations >= RMS.FoodLearningSettings.requiredObservations
    )

    ShowChat(
        "Sicherheitsversion: " ..
        tostring(entry.verificationVersion),
        entry.verificationVersion == 1
    )

    ShowChat(
        "Gespeicherte Bestätigung: " ..
        (entry.verified == true and "JA" or "NEIN"),
        entry.verified == true
    )

    local verified = false

    if type(RMS.IsLearnedFoodVerified)
        == "function" then

        local success, result = pcall(

            RMS.IsLearnedFoodVerified,

            abilityId,

            itemId,

            entry.itemLink

        )

        verified =
            success and result == true

        if not success then

            ShowChat(
                "Prüffehler: " .. tostring(result),
                false
            )

        end

    end

    ShowChat(
        "Erneute Sicherheitsprüfung: " ..
        (verified and "BESTANDEN" or "FEHLGESCHLAGEN"),
        verified
    )

    local complete =
        entry.abilityId == abilityId
        and entry.itemId == itemId
        and observations >= 1
        and safeObservations >= RMS.FoodLearningSettings.requiredObservations
        and entry.verificationVersion == 1
        and entry.verified == true
        and verified

    ShowChat(
        "Dauerhafte Lernbestätigung: " ..
        (
            complete
            and "BESTANDEN."
            or "NICHT BESTANDEN."
        ),
        complete
    )

end

-- ========================================
-- SPIELER AKTIVIERUNG
-- NUR BEI AKTIVIERTER DIAGNOSE
-- ========================================

if RMS.FoodDiagnosticSettings.enabled then

    EVENT_MANAGER:RegisterForEvent("RMS_FoodDiagnostic_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
        if addonName ~= RMS.name then return end
        EVENT_MANAGER:UnregisterForEvent("RMS_FoodDiagnostic_AddonLoaded_1", EVENT_ADD_ON_LOADED)
        EVENT_MANAGER:RegisterForEvent(

            EVENT_NAMESPACE,

            EVENT_PLAYER_ACTIVATED,

            function()

                zo_callLater(

                    function()

                        local success, errorMessage =
                            pcall(RunDiagnostic)

                        if not success then

                            ShowChat(
                                "Diagnosefehler: " ..
                                tostring(errorMessage),
                                false
                            )

                        end

                    end,

                    10000

                )

            end

        )
    end)

end

-- ========================================
-- DATEIENDE
-- ========================================