local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.9
-- ALLGEMEINE BUFFFOOD EINNAHME
-- ========================================

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodConsume"

RMS.FoodConsumeSettings = {

    enabled = true,
    debugMode = false,

    generalFoodSupported = true,

    testMode = true,
    testSetupIndex = nil,

    checkInterval = 500,
    verificationDelay = 3000,
    startDelay = 8000,

    reminderInterval = 300000,
    combatEndDelay = 3000,

}

RMS.FoodConsumeRuntime = {

    playerActive = false,
    busy = false,
    blocked = false,

    activationId = 0,

    targetFood = nil,
    targetSetupName = nil,

    lastState = nil,
    lastCombatReminder = nil,

    waitingForCombatEnd = false,
    combatActive = false,
    combatEndTime = nil,
    afterCombatPending = false,

    blockReason = nil,

}

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

    message = tostring(message)

    if not RMS.FoodConsumeSettings.debugMode then

        if success
            and message ~= "Bufffood automatisch erneuert." then

            return

        end

        if message ==
            "Wartezeit nach Kampfende." then

            return

        end

        if message:find(
            "Bufffood-Überwachung pausiert: ",
            1,
            true
        ) == 1 then

            return

        end

    end

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    d(
        "|cFFD700[Robus´Matrixschrank]|r " ..
        color ..
        message ..
        "|r"
    )

end

local function ShowState(message, success)

    local runtime = RMS.FoodConsumeRuntime

    if runtime.lastState == message then
        return
    end

    runtime.lastState = message

    ShowChat(message, success)

end

-- ========================================
-- ZENTRALE EINNAHMEFREIGABE SCHLIESSEN
-- ========================================

local function CloseConsumptionPermission()

    if type(RMS.FoodSecuritySettings)
        == "table" then

        RMS.FoodSecuritySettings.consumptionEnabled =
            false

    end

end

-- ========================================
-- BUFFFOOD WARNUNG
-- ========================================

local function ShowCombatReminder()

    local runtime = RMS.FoodConsumeRuntime

    local currentTime =
        GetFrameTimeMilliseconds()

    if runtime.lastCombatReminder
        and currentTime -
            runtime.lastCombatReminder <
            RMS.FoodConsumeSettings.reminderInterval then

        return

    end

    runtime.lastCombatReminder = currentTime

    d(
        "|cFFD700[Robus´Matrixschrank]|r " ..
        "|cFF5555Bufffood abgelaufen!|r"
    )

end

-- ========================================
-- KAMPFSTATUS VERWALTEN
-- ========================================

local function UpdateCombatState(inCombat)

    local runtime = RMS.FoodConsumeRuntime

    inCombat = inCombat == true

    if runtime.combatActive == inCombat then
        return
    end

    runtime.combatActive = inCombat

    if inCombat then

        runtime.combatEndTime = nil

        CloseConsumptionPermission()

        return

    end

    runtime.combatEndTime =
        GetFrameTimeMilliseconds()

    if runtime.waitingForCombatEnd then

        runtime.afterCombatPending = true

    end

    runtime.waitingForCombatEnd = false

    if runtime.afterCombatPending
        and not runtime.blocked then

        ShowChat(
            "Kampf beendet. Bufffood-Prüfung in 3 Sekunden.",
            true
        )

    end

end

local function SynchronizeCombatState()

    local inCombat =
        IsUnitInCombat("player")

    UpdateCombatState(inCombat)

    return inCombat

end

local function IsCombatDelayActive()

    local runtime = RMS.FoodConsumeRuntime

    if runtime.combatActive then
        return true
    end

    if not runtime.combatEndTime then
        return false
    end

    return GetFrameTimeMilliseconds() -
        runtime.combatEndTime <
        RMS.FoodConsumeSettings.combatEndDelay

end

-- ========================================
-- BUFFFOOD FREIGABE PRUEFEN
-- ========================================

local function CheckFoodRelease(food)

    if type(food) ~= "table" then

        return false,
            "Bufffood-Daten fehlen."

    end

    if type(RMS.IsFoodReleasedForConsumption)
        ~= "function" then

        return false,
            "Bufffood-Freigabesteuerung fehlt."

    end

    local success, allowed, reason = pcall(

        RMS.IsFoodReleasedForConsumption,

        food

    )

    if not success then

        return false,
            "Bufffood-Freigabeprüfung fehlgeschlagen."

    end

    if allowed ~= true then

        return false,
            reason or "Bufffood nicht freigegeben."

    end

    return true

end

-- ========================================
-- ZIEL BUFFFOOD FESTLEGEN
-- ========================================

function RMS.SetFoodTarget(index)

    local runtime = RMS.FoodConsumeRuntime

    if runtime.busy then

        return false,
            "Einnahme läuft bereits."

    end

    local setup = RMS.GetSetup(index)

    if not setup
        or type(setup.food) ~= "table" then

        runtime.targetFood = nil
        runtime.targetSetupName = nil

        return false,
            "Kein Bufffood gespeichert."

    end

    local food = setup.food

    if type(RMS.IsStoredFoodVerified)
        ~= "function"
        or not RMS.IsStoredFoodVerified(food) then

        runtime.targetFood = nil
        runtime.targetSetupName = nil

        return false,
            "Bufffood-Zuordnung nicht bestätigt."

    end

    runtime.targetFood = {

        name = food.name,

        abilityId = food.abilityId,

        itemId = food.itemId,

        itemLink = food.itemLink,

        itemName = food.itemName,

        itemVerified = food.itemVerified,

        itemMatchType = food.itemMatchType,

        itemResolvedAt = food.itemResolvedAt,

    }

    runtime.targetSetupName = setup.name

    runtime.lastState = nil
    runtime.lastCombatReminder = nil
    runtime.waitingForCombatEnd = false
    runtime.afterCombatPending = false

    ShowChat(
        "Bufffood-Ziel: " ..
        tostring(food.name),
        true
    )

    ShowChat(
        "Ziel-Setup: " ..
        tostring(setup.name),
        true
    )

    return true

end

-- ========================================
-- GEBIETSSICHERHEIT
-- ========================================

local function CheckMonitoringSafety()

    local runtime = RMS.FoodConsumeRuntime
    local settings = RMS.FoodConsumeSettings

    if not settings.enabled then

        return false,
            "Automatik deaktiviert."

    end

    if not runtime.playerActive then

        return false,
            "Ladebildschirm."

    end

    if type(RMS.CheckDynamicFoodZone)
        ~= "function" then

        return false,
            "Sicherheitsmodul fehlt."

    end

    local allowed, reason =
        RMS.CheckDynamicFoodZone()

    if not allowed then
        return false, reason
    end

    if settings.testMode then

        local zoneIndex =
            GetUnitZoneIndex("player")

        local zoneId =
            GetZoneId(zoneIndex)

        if zoneId ~= 283 then

            return false,
                "Außerhalb des Testgebiets."

        end

    end

    if IsUnitDead("player") then

        return false,
            "Spieler ist tot."

    end

    return true

end

-- ========================================
-- EINNAHMESICHERHEIT
-- ========================================

local function CheckConsumptionSafety()

    local runtime = RMS.FoodConsumeRuntime

    local allowed, reason =
        CheckMonitoringSafety()

    if not allowed then
        return false, reason
    end

    if runtime.blocked then

        return false,
            "Einnahme nach Fehler gesperrt."

    end

    if SynchronizeCombatState() then

        return false,
            "Kampf aktiv."

    end

    if IsCombatDelayActive() then

        return false,
            "Wartezeit nach Kampfende."

    end

    return true

end

-- ========================================
-- BUFFFOOD VORBEREITEN
-- ========================================

local function PrepareConsumption()

    local runtime = RMS.FoodConsumeRuntime

    if runtime.busy then

        return nil,
            "Einnahme läuft bereits."

    end

    local allowed, reason =
        CheckConsumptionSafety()

    if not allowed then
        return nil, reason
    end

    local food = runtime.targetFood

    local released, releaseReason =
        CheckFoodRelease(food)

    if not released then

        return nil, releaseReason

    end

    -- Aktives Bufffood niemals ersetzen.

    local activeFood, readable =
        RMS.GetActiveFoodBuff()

    if not readable then

        return nil,
            "Bufffood-Abfrage fehlgeschlagen."

    end

    if activeFood then

        return nil,
            "Aktives Bufffood bleibt erhalten."

    end

    local item, count =
        RMS.FindStoredFoodItem(food)

    if not item
        or type(count) ~= "number"
        or count < 1 then

        return nil,
            "Gespeichertes Bufffood fehlt im Rucksack."

    end

    if type(food.itemLink) ~= "string"
        or food.itemLink == ""
        or item.itemLink ~= food.itemLink then

        return nil,
            "Gegenstandslink stimmt nicht überein."

    end

    if item.itemId ~= food.itemId then

        return nil,
            "Gegenstands-ID stimmt nicht überein."

    end

    local library = LIB_FOOD_DRINK_BUFF

    if type(library) ~= "table"
        or type(library.ConsumeItemFromInventory)
            ~= "function" then

        return nil,
            "Einnahme-API fehlt."

    end

    return {

        food = food,

        item = item,

        countBefore = count,

        afterCombat =
            runtime.afterCombatPending,

    }

end

-- ========================================
-- EINNAHME NACH FEHLER SPERREN
-- ========================================

local function BlockConsumption(reason)

    local runtime = RMS.FoodConsumeRuntime

    runtime.busy = false

    CloseConsumptionPermission()

    if runtime.blocked then
        return
    end

    runtime.blocked = true

    runtime.blockReason = tostring(reason)

    runtime.waitingForCombatEnd = false
    runtime.afterCombatPending = false

    ShowChat(
        "Bufffood-Fehler: " ..
        runtime.blockReason,
        false
    )

    ShowState(
        "Weitere automatische Einnahme gesperrt.",
        false
    )

end

-- ========================================
-- EINNAHME ERGEBNIS UEBERPRUEFEN
-- ========================================

local function VerifyConsumption(prepared)

    local runtime = RMS.FoodConsumeRuntime

    local activeFood, readable =
        RMS.GetActiveFoodBuff()

    local _, countAfter =
        RMS.FindStoredFoodItem(prepared.food)

    local correctBuff =
        readable
        and activeFood ~= nil
        and activeFood.abilityId ==
            prepared.food.abilityId

    local correctCount =
        type(countAfter) == "number"
        and countAfter ==
            prepared.countBefore - 1

    ShowChat(
        "Rucksackbestand vorher: " ..
        tostring(prepared.countBefore),
        true
    )

    ShowChat(
        "Rucksackbestand nachher: " ..
        tostring(countAfter),
        correctCount
    )

    ShowChat(
        "Korrekter Bufffood-Effekt: " ..
        (correctBuff and "JA" or "NEIN"),
        correctBuff
    )

    if not correctBuff
        or not correctCount then

        BlockConsumption(
            "Einnahme konnte nicht bestätigt werden."
        )

        return

    end

    runtime.busy = false
    runtime.lastState = nil
    runtime.lastCombatReminder = nil
    runtime.waitingForCombatEnd = false
    runtime.afterCombatPending = false

    ShowChat(
        "Bufffood automatisch erneuert.",
        true
    )

    ShowChat(
        "Aktives Bufffood: " ..
        tostring(activeFood.name),
        true
    )

    if prepared.afterCombat then

        ShowChat(
            "Bufffood-Einnahme nach Kampfende: BESTANDEN.",
            true
        )

    end

    ShowChat(
        "Überwachung wird fortgesetzt.",
        true
    )

end

-- ========================================
-- BUFFFOOD EINNEHMEN
-- ========================================

local function ConsumePreparedFood(prepared)

    local runtime = RMS.FoodConsumeRuntime

    if runtime.busy
        or runtime.blocked then

        return false

    end

    local allowed, reason =
        CheckConsumptionSafety()

    if not allowed then

        ShowState(reason, false)

        return false

    end

    local released, releaseReason =
        CheckFoodRelease(prepared.food)

    if not released then

        ShowState(releaseReason, false)

        return false

    end

    local activeFood, readable =
        RMS.GetActiveFoodBuff()

    if not readable or activeFood then
        return false
    end

    local slotIndex =
        prepared.item.slotIndex

    if GetItemLink(
        BAG_BACKPACK,
        slotIndex
    ) ~= prepared.item.itemLink then

        ShowState(
            "Rucksackplatz hat sich verändert.",
            false
        )

        return false

    end

    if GetSlotStackSize(
        BAG_BACKPACK,
        slotIndex
    ) < 1 then

        return false

    end

    if type(RMS.FoodSecuritySettings)
        ~= "table"
        or type(RMS.CanAutomaticallyConsumeFood)
            ~= "function" then

        BlockConsumption(
            "Zentrale Sicherheitsfreigabe fehlt."
        )

        return false

    end

    runtime.busy = true

    RMS.FoodSecuritySettings.consumptionEnabled =
        true

    local requested = false

    local success, result, failureReason =
        pcall(function()

            if SynchronizeCombatState() then

                return false, "COMBAT_ACTIVE"

            end

            if IsCombatDelayActive() then

                return false, "COMBAT_DELAY"

            end

            if IsUnitDead("player") then

                return false, "PLAYER_DEAD"

            end

            if runtime.targetFood
                ~= prepared.food then

                return false, "TARGET_CHANGED"

            end

            local foodAllowed =
                CheckFoodRelease(prepared.food)

            if not foodAllowed then

                return false, "FOOD_NOT_RELEASED"

            end

            local zoneAllowed, zoneReason =
                RMS.CanAutomaticallyConsumeFood()

            if not zoneAllowed then

                return false,
                    zoneReason or
                    "Sicherheitsfreigabe verweigert."

            end

            if IsUnitInCombat("player") then

                return false, "COMBAT_ACTIVE"

            end

            if IsUnitDead("player") then

                return false, "PLAYER_DEAD"

            end

            -- Aktives Bufffood niemals entfernen.

            local latestFood, buffReadable =
                RMS.GetActiveFoodBuff()

            if not buffReadable then

                return false, "BUFF_UNREADABLE"

            end

            if latestFood then

                return false, "BUFF_ACTIVE"

            end

            local currentLink =
                GetItemLink(
                    BAG_BACKPACK,
                    slotIndex
                )

            if currentLink
                ~= prepared.food.itemLink then

                return false, "ITEM_CHANGED"

            end

            if GetItemLinkItemId(currentLink)
                ~= prepared.food.itemId then

                return false, "ITEM_CHANGED"

            end

            local itemType =
                GetItemType(
                    BAG_BACKPACK,
                    slotIndex
                )

            if itemType ~= ITEMTYPE_FOOD
                and itemType ~= ITEMTYPE_DRINK then

                return false, "ITEM_CHANGED"

            end

            if GetSlotStackSize(
                BAG_BACKPACK,
                slotIndex
            ) < 1 then

                return false, "ITEM_CHANGED"

            end

            -- Letzte Kampfpruefung unmittelbar
            -- vor dem offiziellen Einnahmeaufruf.

            if IsUnitInCombat("player") then

                return false, "COMBAT_ACTIVE"

            end

            requested = true

            return LIB_FOOD_DRINK_BUFF:
                ConsumeItemFromInventory(slotIndex)

        end)

    CloseConsumptionPermission()

    -- ====================================
    -- EINNAHME NOCH NICHT AUSGELOEST
    -- ====================================

    if success
        and result == false
        and not requested then

        runtime.busy = false

        if failureReason == "COMBAT_ACTIVE" then

            runtime.waitingForCombatEnd = true
            runtime.afterCombatPending = true

            SynchronizeCombatState()

            ShowState(
                "Bufffood-Einnahme wartet auf Kampfende.",
                false
            )

        elseif failureReason == "COMBAT_DELAY" then

            ShowState(
                "Wartezeit nach Kampfende.",
                false
            )

        elseif failureReason == "PLAYER_DEAD" then

            ShowState(
                "Bufffood-Einnahme pausiert: Spieler ist tot.",
                false
            )

        elseif failureReason == "BUFF_ACTIVE" then

            ShowState(
                "Aktives Bufffood bleibt erhalten.",
                true
            )

        elseif failureReason == "BUFF_UNREADABLE" then

            ShowState(
                "Bufffood-Abfrage fehlgeschlagen.",
                false
            )

        elseif failureReason == "ITEM_CHANGED" then

            ShowState(
                "Rucksackplatz hat sich verändert.",
                false
            )

        elseif failureReason == "TARGET_CHANGED" then

            ShowState(
                "Bufffood-Ziel hat sich verändert.",
                false
            )

        elseif failureReason == "FOOD_NOT_RELEASED" then

            ShowState(
                "Bufffood-Zuordnung nicht freigegeben.",
                false
            )

        else

            ShowState(
                "Einnahme wartet: " ..
                tostring(failureReason),
                false
            )

        end

        return false

    end

    -- ====================================
    -- FEHLER BEI DER EINNAHME
    -- ====================================

    if not success or result ~= true then

        BlockConsumption(
            failureReason or result
        )

        return false

    end

    ShowChat(
        "Bufffood-Einnahme angefordert.",
        true
    )

    ShowChat(
        "Freigegebenes Bufffood: " ..
        tostring(prepared.food.name),
        true
    )

    ShowChat(
        "Gegenstands-ID: " ..
        tostring(prepared.food.itemId),
        true
    )

    ShowChat(
        "Erwartete Effekt-ID: " ..
        tostring(prepared.food.abilityId),
        true
    )

    -- ====================================
    -- EINNAHME VERIFIZIEREN
    -- ====================================

    local activationId =
        runtime.activationId

    zo_callLater(

        function()

            if activationId
                ~= runtime.activationId then

                return

            end

            local verifySuccess, verifyError =
                pcall(
                    VerifyConsumption,
                    prepared
                )

            if not verifySuccess then

                BlockConsumption(verifyError)

            end

        end,

        RMS.FoodConsumeSettings.verificationDelay

    )

    return true

end

-- ========================================
-- DAUERHAFTE BUFFFOOD UEBERWACHUNG
-- ========================================

function RMS.UpdateFoodConsumption()

    local runtime = RMS.FoodConsumeRuntime

    if not RMS.FoodConsumeSettings.enabled
        or not runtime.playerActive then

        return

    end

    local inCombat =
        SynchronizeCombatState()

    if runtime.busy
        or not runtime.targetFood then

        return

    end

    local allowed, reason =
        CheckMonitoringSafety()

    if not allowed then

        runtime.waitingForCombatEnd = false
        runtime.afterCombatPending = false
        runtime.lastCombatReminder = nil

        if reason == "Sicherheitsmodul fehlt." then

            ShowState(reason, false)

        else

            ShowState(
                "Bufffood-Überwachung pausiert: " ..
                tostring(reason),
                false
            )

        end

        return

    end

    local activeFood, readable =
        RMS.GetActiveFoodBuff()

    if not readable then

        ShowState(
            "Bufffood-Abfrage fehlgeschlagen.",
            false
        )

        return

    end

    -- ====================================
    -- AKTIVES BUFFFOOD ERHALTEN
    -- ====================================

    if activeFood then

        runtime.lastCombatReminder = nil
        runtime.waitingForCombatEnd = false
        runtime.afterCombatPending = false

        if runtime.blocked then

            ShowState(
                "Bufffood aktiv. Automatische Einnahme gesperrt.",
                false
            )

        else

            ShowState(
                "Bufffood aktiv. Überwachung läuft.",
                true
            )

        end

        return

    end

    -- ====================================
    -- FEHLERSPERRE
    -- ====================================

    if runtime.blocked then

        runtime.waitingForCombatEnd = false
        runtime.afterCombatPending = false

        ShowState(
            "Weitere automatische Einnahme gesperrt.",
            false
        )

        ShowCombatReminder()

        return

    end

    -- ====================================
    -- BUFFFOOD FEHLT IM KAMPF
    -- ====================================

    if inCombat then

        runtime.waitingForCombatEnd = true
        runtime.afterCombatPending = true

        ShowState(
            "Bufffood-Einnahme wartet auf Kampfende.",
            false
        )

        ShowCombatReminder()

        return

    end

    -- ====================================
    -- WARTEZEIT NACH KAMPFENDE
    -- ====================================

    if IsCombatDelayActive() then

        ShowState(
            "Bufffood-Einnahme wartet auf Sicherheitsverzögerung.",
            true
        )

        return

    end

    runtime.waitingForCombatEnd = false

    -- ====================================
    -- BUFFFOOD VORBEREITEN
    -- ====================================

    local prepared, prepareReason =
        PrepareConsumption()

    if not prepared then

        ShowState(
            "Einnahme wartet: " ..
            tostring(prepareReason),
            false
        )

        ShowCombatReminder()

        return

    end

    ConsumePreparedFood(prepared)

end

-- ========================================
-- GESCHUETZTE UEBERWACHUNG
-- ========================================

local function RunFoodUpdate()

    local success, errorMessage =
        pcall(RMS.UpdateFoodConsumption)

    if not success then

        BlockConsumption(errorMessage)

    end

end

-- ========================================
-- UEBERWACHUNG STARTEN
-- ========================================

local function StartFoodMonitoring()

    local runtime = RMS.FoodConsumeRuntime

    if not runtime.playerActive
        or not RMS.FoodConsumeSettings.enabled then

        return

    end

    if RMS.FoodConsumeSettings.testMode
        and not runtime.targetFood
        and RMS.FoodConsumeSettings.testSetupIndex
            ~= nil then

        local success, reason =
            RMS.SetFoodTarget(

                RMS.FoodConsumeSettings.testSetupIndex

            )

        if not success then

            ShowChat(reason, false)

            return

        end

    end

    SynchronizeCombatState()

    EVENT_MANAGER:UnregisterForUpdate(
        EVENT_NAMESPACE
    )

    EVENT_MANAGER:RegisterForUpdate(

        EVENT_NAMESPACE,

        RMS.FoodConsumeSettings.checkInterval,

        RunFoodUpdate

    )

    ShowChat(
        "Dauerhafte Bufffood-Überwachung gestartet.",
        true
    )

    ShowChat(
        "Bufffood-Einnahmemodul 20.8.9: AKTIV.",
        true
    )

    ShowChat(
        "Bufffood-Kampfschutz: AKTIV.",
        true
    )

    ShowChat(
        "Sicherheitsverzögerung nach Kampfende: 3 Sekunden.",
        true
    )

    if RMS.GeneralFoodReleaseActive then

        ShowChat(
            "Allgemeines Bufffood-Einnahmemodul: AKTIV.",
            true
        )

        ShowChat(
            "Feste Camoran-Thron-Beschränkung aufgehoben.",
            true
        )

    else

        ShowChat(
            "Allgemeine Bufffood-Freigabe nicht aktiv.",
            false
        )

    end

    RunFoodUpdate()

end

-- ========================================
-- KAMPFSTATUS AENDERUNG
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodConsume_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodConsume_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_COMBAT_STATE,

        function(_, inCombat)

            local runtime =
                RMS.FoodConsumeRuntime

            if not runtime.playerActive then
                return
            end

            local success, errorMessage =
                pcall(

                    UpdateCombatState,

                    inCombat

                )

            if not success then

                BlockConsumption(errorMessage)

            end

        end

    )
end)

-- ========================================
-- LADEBILDSCHIRME
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodConsume_AddonLoaded_2", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodConsume_AddonLoaded_2", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_DEACTIVATED,

        function()

            local runtime =
                RMS.FoodConsumeRuntime

            runtime.activationId =
                runtime.activationId + 1

            runtime.playerActive = false

            if runtime.busy then

                BlockConsumption(
                    "Einnahmeprüfung durch Gebietswechsel unterbrochen."
                )

            end

            runtime.busy = false
            runtime.lastState = nil
            runtime.lastCombatReminder = nil
            runtime.waitingForCombatEnd = false
            runtime.afterCombatPending = false
            runtime.combatActive = false
            runtime.combatEndTime = nil

            EVENT_MANAGER:UnregisterForUpdate(
                EVENT_NAMESPACE
            )

            CloseConsumptionPermission()

        end

    )
end)

-- ========================================
-- SPIELER AKTIVIERUNG
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodConsume_AddonLoaded_3", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodConsume_AddonLoaded_3", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            local runtime =
                RMS.FoodConsumeRuntime

            runtime.activationId =
                runtime.activationId + 1

            runtime.playerActive = true

            runtime.combatActive =
                IsUnitInCombat("player") == true

            runtime.combatEndTime = nil

            CloseConsumptionPermission()

            local activationId =
                runtime.activationId

            zo_callLater(

                function()

                    if activationId
                        ~= runtime.activationId then

                        return

                    end

                    local success, errorMessage =
                        pcall(StartFoodMonitoring)

                    if not success then

                        BlockConsumption(errorMessage)

                    end

                end,

                RMS.FoodConsumeSettings.startDelay

            )

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================