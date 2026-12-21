local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.8
-- ALLGEMEINE BUFFFOOD FREIGABESTEUERUNG
-- ========================================

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodRelease"

RMS.FoodReleaseSettings = {

    enabled = true,
    debugMode = false,
    generalFoodEnabled = true,

}

RMS.FoodReleaseActive = false
RMS.GeneralFoodReleaseActive = false

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

    if success
        and not RMS.FoodReleaseSettings.debugMode then

        return

    end

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    d(
        "|cFFD700[Robus´Matrixschrank]|r " ..
        color ..
        tostring(message) ..
        "|r"
    )

end

-- ========================================
-- MODULE PRUEFEN
-- ========================================

local function CheckRequiredModules()

    if type(RMS.FoodConsumeSettings)
        ~= "table" then

        return false,
            "Bufffood-Einnahmemodul fehlt."

    end

    if type(RMS.FoodSecuritySettings)
        ~= "table" then

        return false,
            "Bufffood-Sicherheitsmodul fehlt."

    end

    if type(RMS.CheckDynamicFoodZone)
        ~= "function" then

        return false,
            "Dynamische Gebietsprüfung fehlt."

    end

    if type(RMS.CanAutomaticallyConsumeFood)
        ~= "function" then

        return false,
            "Zentrale Sicherheitsfreigabe fehlt."

    end

    if type(RMS.FoodTargetRuntime)
        ~= "table" then

        return false,
            "Charakterbezogener Zielspeicher fehlt."

    end

    if type(RMS.IsStoredFoodVerified)
        ~= "function" then

        return false,
            "Bufffood-Zuordnungsprüfung fehlt."

    end

    if type(RMS.IsLearnedFoodVerified)
        ~= "function" then

        return false,
            "Sichere Lernprüfung fehlt."

    end

    if type(RMS.FindStoredFoodItem)
        ~= "function" then

        return false,
            "Bufffood-Rucksacksuche fehlt."

    end

    if type(RMS.GetActiveFoodBuff)
        ~= "function" then

        return false,
            "Bufffood-Effektprüfung fehlt."

    end

    local library = LIB_FOOD_DRINK_BUFF

    if type(library) ~= "table"
        or type(library.ConsumeItemFromInventory)
            ~= "function" then

        return false,
            "LibFoodDrinkBuff-Einnahmefunktion fehlt."

    end

    return true

end

-- ========================================
-- ZENTRALE FREIGABE SCHLIESSEN
-- ========================================

local function CloseConsumptionPermission()

    if type(RMS.FoodSecuritySettings)
        == "table" then

        RMS.FoodSecuritySettings.consumptionEnabled =
            false

    end

end

-- ========================================
-- AUTOMATIK SICHER DEAKTIVIEREN
-- ========================================

local function DisableFoodRelease()

    RMS.FoodReleaseActive = false
    RMS.GeneralFoodReleaseActive = false

    CloseConsumptionPermission()

    if type(RMS.FoodConsumeSettings)
        == "table" then

        RMS.FoodConsumeSettings.enabled =
            false

    end

end

-- ========================================
-- GEBIETSFREIGABE AKTIVIEREN
-- ========================================

local function EnableDynamicFoodRelease()

    CloseConsumptionPermission()

    local valid, reason =
        CheckRequiredModules()

    if not valid then

        return false, reason

    end

    if not RMS.FoodReleaseSettings.enabled then

        return false,
            "Bufffood-Gebietsfreigabe deaktiviert."

    end

    -- Dynamische Gebietssicherheit verwenden.

    RMS.FoodConsumeSettings.testMode =
        false

    -- Keine automatische Auswahl von Setup 1.

    RMS.FoodConsumeSettings.testSetupIndex =
        nil

    return true

end

-- ========================================
-- ALLGEMEINE FREIGABE PRUEFEN
-- ========================================

local function CheckGeneralFoodRelease()

    if not RMS.FoodReleaseActive then

        return false

    end

    if not RMS.FoodReleaseSettings
        .generalFoodEnabled then

        return false

    end

    if RMS.FoodConsumeSettings
        .generalFoodSupported ~= true then

        return false

    end

    return true

end

-- ========================================
-- EINZELNES BUFFFOOD PRUEFEN
-- ========================================

function RMS.IsFoodReleasedForConsumption(food)

    if not RMS.FoodReleaseActive then

        return false,
            "Bufffood-Freigabe nicht aktiv."

    end

    if type(food) ~= "table" then

        return false,
            "Bufffood-Daten fehlen."

    end

    local success, verified = pcall(

        RMS.IsStoredFoodVerified,

        food

    )

    if not success or verified ~= true then

        return false,
            "Bufffood-Zuordnung nicht bestätigt."

    end

    if not RMS.GeneralFoodReleaseActive then

        if food.abilityId == 89957
            and food.itemId == 120763 then

            return true

        end

        return false,
            "Allgemeine Bufffood-Freigabe noch gesperrt."

    end

    return true

end

-- ========================================
-- FREIGABE INITIALISIEREN
-- ========================================

local success, result, reason =
    pcall(EnableDynamicFoodRelease)

RMS.FoodReleaseActive =
    success and result == true

if not RMS.FoodReleaseActive then

    DisableFoodRelease()

else

    RMS.GeneralFoodReleaseActive =
        CheckGeneralFoodRelease()

end

-- ========================================
-- STARTMELDUNGEN
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodRelease_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodRelease_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            EVENT_MANAGER:UnregisterForEvent(

                EVENT_NAMESPACE,

                EVENT_PLAYER_ACTIVATED

            )

            if not RMS.FoodReleaseActive then

                ShowChat(

                    "Bufffood-Gebietsfreigabe fehlgeschlagen: " ..
                    tostring(reason or result),

                    false

                )

                return

            end

            ShowChat(
                "Bufffood-Freigabesteuerung 20.5.26.8.8: AKTIV.",
                true
            )

            ShowChat(
                "Dynamische Gebietssicherheit aktiv.",
                true
            )

            ShowChat(
                "Gruppenverliese und Raids freigegeben.",
                true
            )

            ShowChat(
                "Sichere Bufffood-Zuordnungsprüfung aktiv.",
                true
            )

            ShowChat(
                "Charakterbezogene Zielauswahl bleibt erhalten.",
                true
            )

            if RMS.GeneralFoodReleaseActive then

                ShowChat(
                    "Allgemeine Bufffood-Einnahme: AKTIV.",
                    true
                )

            else

                ShowChat(
                    "Allgemeine Bufffood-Einnahme vorbereitet.",
                    true
                )

                ShowChat(
                    "Einnahmemodul noch im Referenzmodus.",
                    true
                )

            end

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================