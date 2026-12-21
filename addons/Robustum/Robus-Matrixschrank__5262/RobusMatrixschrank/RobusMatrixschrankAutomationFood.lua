local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 21.3.6.2
-- ZENTRALE BUFFFOOD AUTOMATIKSPERRE
-- ========================================

RMS.AutomationFoodSettings = {

    reminderInterval = 300000,

}

RMS.AutomationFoodRuntime = {

    lastReminder = nil,

    wasDisabled = false,

}

local OriginalUpdateFoodConsumption =
    RMS.UpdateFoodConsumption

local OriginalCanAutomaticallyConsumeFood =
    RMS.CanAutomaticallyConsumeFood

local OriginalUpdateFoodReminder =
    RMS.UpdateFoodReminder

-- ========================================
-- HAUPTSCHALTER SICHER ABFRAGEN
-- ========================================

local function IsAutomationEnabled()

    if type(RMS.IsAutomationEnabled)
        ~= "function" then

        return false

    end

    local success, enabled = pcall(

        RMS.IsAutomationEnabled

    )

    return success and enabled == true

end

-- ========================================
-- EINNAHMEFREIGABE SCHLIESSEN
-- ========================================

local function CloseConsumptionPermission()

    if type(RMS.FoodSecuritySettings)
        == "table" then

        RMS.FoodSecuritySettings.consumptionEnabled =
            false

    end

end

-- ========================================
-- WARTEZUSTAENDE ZURUECKSETZEN
-- ========================================

local function ResetPendingConsumption()

    local runtime =
        RMS.FoodConsumeRuntime

    if type(runtime) ~= "table" then
        return
    end

    runtime.waitingForCombatEnd = false

    runtime.afterCombatPending = false

    runtime.lastState = nil

    -- Eine bereits angeforderte Einnahme
    -- wird weiterhin verifiziert.
    -- Fehlersperren bleiben erhalten.

end

-- ========================================
-- BUFFFOOD ERINNERUNG
-- BEI AUSGESCHALTETER AUTOMATIK
-- ========================================

local function UpdateDisabledReminder()

    local runtime =
        RMS.AutomationFoodRuntime

    if type(RMS.GetActiveFoodBuff)
        ~= "function" then

        return

    end

    local success, food, readable = pcall(

        RMS.GetActiveFoodBuff

    )

    if not success or readable ~= true then
        return
    end

    if food then

        runtime.lastReminder = nil

        return

    end

    local currentTime =
        GetFrameTimeMilliseconds()

    if runtime.lastReminder
        and currentTime -
            runtime.lastReminder <
            RMS.AutomationFoodSettings.reminderInterval then

        return

    end

    runtime.lastReminder = currentTime

    if type(d) == "function" then

        d(
            "|cFFD700[Robus´Matrixschrank]|r " ..
            RMS.TranslateDisplay("|cFF5555Bufffood abgelaufen!|r")
        )

    end

end

-- ========================================
-- ZENTRALE EINNAHMEFREIGABE ERWEITERN
-- ========================================

function RMS.CanAutomaticallyConsumeFood(...)

    if not IsAutomationEnabled() then

        CloseConsumptionPermission()

        return false,
            "Hauptautomatik deaktiviert."

    end

    if type(OriginalCanAutomaticallyConsumeFood)
        ~= "function" then

        CloseConsumptionPermission()

        return false,
            "Bufffood-Sicherheitsmodul fehlt."

    end

    return OriginalCanAutomaticallyConsumeFood(...)

end

-- ========================================
-- DOPPELTE ERINNERUNGEN VERHINDERN
-- ========================================

function RMS.UpdateFoodReminder(...)

    if not IsAutomationEnabled() then

        return

    end

    if type(OriginalUpdateFoodReminder)
        == "function" then

        return OriginalUpdateFoodReminder(...)

    end

end

-- ========================================
-- BUFFFOOD UEBERWACHUNG ERWEITERN
-- ========================================

function RMS.UpdateFoodConsumption(...)

    local runtime =
        RMS.FoodConsumeRuntime

    local automationRuntime =
        RMS.AutomationFoodRuntime

    if not IsAutomationEnabled() then

        CloseConsumptionPermission()

        if not automationRuntime.wasDisabled then

            automationRuntime.wasDisabled = true

            automationRuntime.lastReminder = nil

            ResetPendingConsumption()

        end

        if type(runtime) ~= "table"
            or not runtime.playerActive then

            return

        end

        if runtime.busy then

            return

        end

        UpdateDisabledReminder()

        return

    end

    -- ====================================
    -- AUTOMATIK WIEDER EINGESCHALTET
    -- ====================================

    if automationRuntime.wasDisabled then

        automationRuntime.wasDisabled = false

        automationRuntime.lastReminder = nil

        if type(runtime) == "table" then

            runtime.lastState = nil

            runtime.lastCombatReminder = nil

            -- Nach erneutem Einschalten
            -- Sicherheitsverzoegerung beachten.

            runtime.combatEndTime =
                GetFrameTimeMilliseconds()

        end

        if type(RMS.FoodRuntime) == "table" then

            RMS.FoodRuntime.lastReminder = nil

        end

    end

    -- ====================================
    -- ORIGINAL UEBERWACHUNG FORTSETZEN
    -- ====================================

    if type(OriginalUpdateFoodConsumption)
        ~= "function" then

        CloseConsumptionPermission()

        return

    end

    return OriginalUpdateFoodConsumption(...)

end

-- ========================================
-- SPIELER DEAKTIVIERT
-- ========================================

local AUTOMATION_FOOD_LOAD_NAMESPACE = "RMS_AutomationFood_AddonLoaded"

local function OnAutomationFoodAddonLoaded(_, addonName)
    if addonName ~= RMS.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(AUTOMATION_FOOD_LOAD_NAMESPACE, EVENT_ADD_ON_LOADED)

    EVENT_MANAGER:RegisterForEvent(

        "RobusMatrixschrankAutomationFood",

        EVENT_PLAYER_DEACTIVATED,

        function()

            CloseConsumptionPermission()

            RMS.AutomationFoodRuntime.lastReminder =
                nil

        end

    )
end

EVENT_MANAGER:RegisterForEvent(
    AUTOMATION_FOOD_LOAD_NAMESPACE,
    EVENT_ADD_ON_LOADED,
    OnAutomationFoodAddonLoaded
)

-- ========================================
-- DATEIENDE
-- ========================================