local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.12
-- LIBFOODDRINKBUFF INTEGRATION
-- ========================================

RMS.FoodLibrarySettings = {
    enabled = true,
    debugMode = false,
    fallbackEnabled = true,
}

RMS.FoodLibraryRuntime = {
    available = false,
    initialized = false,
    version = nil,
    foodCount = 0,
    drinkCount = 0,
}

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodLibrary"

-- ========================================
-- CHAT MELDUNGEN
-- ========================================

local function ShowChat(message, success)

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
-- BIBLIOTHEK ABRUFEN
-- ========================================

function RMS.GetFoodLibrary()

    if not RMS.FoodLibrarySettings.enabled then

        return nil

    end

    local library = LIB_FOOD_DRINK_BUFF

    if type(library) ~= "table" then

        return nil

    end

    if type(library.IsAbilityAFoodOrDrinkBuff)
        ~= "function" then

        return nil

    end

    return library

end

-- ========================================
-- BISHERIGE ERKENNUNG SICHERN
-- ========================================

local originalIsFoodAbility =
    RMS.IsFoodAbility

-- ========================================
-- ERWEITERTE BUFFFOOD ERKENNUNG
-- ========================================

function RMS.IsFoodAbility(abilityId)

    if type(abilityId) ~= "number"
        or abilityId <= 0 then

        return false

    end

    local library =
        RMS.GetFoodLibrary()

    if library then

        local success, result = pcall(

            library.IsAbilityAFoodOrDrinkBuff,

            library,

            abilityId

        )

        if success and result == true then

            return true

        end

    end

    -- Bisherige Erkennung als Reserve

    if RMS.FoodLibrarySettings.fallbackEnabled
        and type(originalIsFoodAbility)
            == "function" then

        local success, result = pcall(

            originalIsFoodAbility,

            abilityId

        )

        if success and result == true then

            return true

        end

    end

    return false

end

-- ========================================
-- TABELLEN EINTRAEGE ZAEHLEN
-- ========================================

local function CountEntries(data)

    if type(data) ~= "table" then

        return 0

    end

    local count = 0

    for _ in pairs(data) do

        count = count + 1

    end

    return count

end

-- ========================================
-- BIBLIOTHEK INITIALISIEREN
-- ========================================

function RMS.InitializeFoodLibrary()

    if RMS.FoodLibraryRuntime.initialized then

        return

    end

    RMS.FoodLibraryRuntime.initialized = true

    local library =
        RMS.GetFoodLibrary()

    if not library then

        RMS.FoodLibraryRuntime.available = false

        ShowChat(
            "Bufffood-Bibliothek nicht verfügbar.",
            false
        )

        return

    end

    RMS.FoodLibraryRuntime.available = true

    -- Bibliotheksversion auslesen

    if type(library.GetVersion) == "function" then

        local success, version = pcall(

            library.GetVersion,

            library

        )

        if success then

            RMS.FoodLibraryRuntime.version =
                version

        end

    end

    -- Speisen Effekt IDs auslesen

    if type(library.GetFoodBuffAbilityData)
        == "function" then

        local success, data = pcall(

            library.GetFoodBuffAbilityData,

            library

        )

        if success then

            RMS.FoodLibraryRuntime.foodCount =
                CountEntries(data)

        end

    end

    -- Getraenke Effekt IDs auslesen

    if type(library.GetDrinkBuffAbilityData)
        == "function" then

        local success, data = pcall(

            library.GetDrinkBuffAbilityData,

            library

        )

        if success then

            RMS.FoodLibraryRuntime.drinkCount =
                CountEntries(data)

        end

    end

    -- Diagnose Meldungen
    -- Standardmaessig deaktiviert

    if not RMS.FoodLibrarySettings.debugMode then

        return

    end

    ShowChat(
        "LibFoodDrinkBuff verbunden.",
        true
    )

    ShowChat(
        "Bibliotheksversion: " ..
        tostring(
            RMS.FoodLibraryRuntime.version
            or "Unbekannt"
        ),
        true
    )

    ShowChat(
        "Speisen-Effekte: " ..
        tostring(
            RMS.FoodLibraryRuntime.foodCount
        ),
        true
    )

    ShowChat(
        "Getränke-Effekte: " ..
        tostring(
            RMS.FoodLibraryRuntime.drinkCount
        ),
        true
    )

    local totalCount =
        RMS.FoodLibraryRuntime.foodCount +
        RMS.FoodLibraryRuntime.drinkCount

    ShowChat(
        "Bufffood-Effekte insgesamt: " ..
        tostring(totalCount),
        totalCount > 0
    )

    -- Camoran Thron Referenztest

    local success, recognized = pcall(

        library.IsAbilityAFoodOrDrinkBuff,

        library,

        89957

    )

    if success and recognized == true then

        ShowChat(
            "Camoran-Thron: Bibliothek erkennt Effekt.",
            true
        )

    else

        ShowChat(
            "Camoran-Thron: Bibliothek erkennt Effekt nicht.",
            false
        )

    end

end

-- ========================================
-- BIBLIOTHEK BEIM SPIELSTART PRUEFEN
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodLibrary_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodLibrary_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            zo_callLater(

                function()

                    RMS.InitializeFoodLibrary()

                end,

                500

            )

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================