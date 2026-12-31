local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.10
-- BUFFFOOD UEBERWACHUNG
-- ========================================

RMS.ApplyFoodSettings = {
    enabled = true,
    checkInterval = 500,
    reminderInterval = 300000,
    refreshRemainingSeconds = 1,
    debugMode = false,
    inventoryTest = false,
}

RMS.FoodRuntime = {
    initialized = false,
    allowed = false,
    lastZoneType = nil,
    lastReminder = nil,
    activeFood = nil,
    foodActive = false,
    remainingSeconds = 0,
    zoneId = nil,
    inventoryTestDone = false,
}

local EVENT_NAMESPACE =
    "RobusMatrixschrankApplyFood"

-- ========================================
-- RAID GEBIETS IDS
-- ========================================

RMS.FoodRaidZones = {
    [636] = true,
    [638] = true,
    [639] = true,
    [725] = true,
    [975] = true,
    [1000] = true,
    [1051] = true,
    [1121] = true,
    [1196] = true,
    [1263] = true,
    [1344] = true,
    [1427] = true,
}

-- ========================================
-- ARENEN AUSSCHLIESSEN
-- ========================================

RMS.FoodExcludedZones = {
    [635] = true,
    [677] = true,
    [1082] = true,
}

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    if type(d) == "function" then

        d(
            "|cFFD700[Robus´Matrixschrank]|r " ..
            color ..
            RMS.TranslateDisplay(tostring(message)) ..
            "|r"
        )

    end

end

-- ========================================
-- NAMEN BEREINIGEN
-- ========================================

local function CleanName(name)

    name = tostring(name or "")

    return name:gsub("%^%a+", "")

end

local function NormalizeName(name)

    name = CleanName(name)

    name = name:lower()

    name = name:gsub("^%s+", "")
    name = name:gsub("%s+$", "")

    return name

end

-- ========================================
-- AKTUELLE GEBIETS ID
-- ========================================

function RMS.GetFoodZoneId()

    if type(GetUnitZoneIndex) ~= "function"
        or type(GetZoneId) ~= "function" then

        return nil

    end

    local zoneIndex =
        GetUnitZoneIndex("player")

    if type(zoneIndex) ~= "number"
        or zoneIndex <= 0 then

        return nil

    end

    local zoneId =
        GetZoneId(zoneIndex)

    if type(zoneId) ~= "number"
        or zoneId <= 0 then

        return nil

    end

    return zoneId

end

-- ========================================
-- INSTANZERKENNUNG
-- ========================================

function RMS.IsFoodZoneAllowed()

    if not RMS.ApplyFoodSettings.enabled then

        return false, "Deaktiviert"

    end

    if type(GetCurrentZoneHouseId) == "function" then

        local houseId =
            GetCurrentZoneHouseId()

        if houseId and houseId > 0 then

            return false, "Spielerhaus"

        end

    end

    if type(IsPlayerInAvAWorld) == "function"
        and IsPlayerInAvAWorld() then

        return false, "PvP"

    end

    if type(IsActiveWorldBattleground) == "function"
        and IsActiveWorldBattleground() then

        return false, "Schlachtfeld"

    end

    local zoneId =
        RMS.GetFoodZoneId()

    RMS.FoodRuntime.zoneId =
        zoneId

    if not zoneId then

        return false, "API-Fehler"

    end

    if RMS.FoodExcludedZones[zoneId] then

        return false, "Arena"

    end

    if RMS.FoodRaidZones[zoneId] then

        return true, "Raid"

    end

    if type(IsUnitInDungeon) ~= "function"
        or type(GetCurrentZoneDungeonDifficulty)
            ~= "function" then

        return false, "API-Fehler"

    end

    if not IsUnitInDungeon("player") then

        return false, "Offene Welt"

    end

    local difficulty =
        GetCurrentZoneDungeonDifficulty()

    if DUNGEON_DIFFICULTY_NORMAL ~= nil
        and difficulty ==
            DUNGEON_DIFFICULTY_NORMAL then

        return true, "Verlies Normal"

    end

    if DUNGEON_DIFFICULTY_VETERAN ~= nil
        and difficulty ==
            DUNGEON_DIFFICULTY_VETERAN then

        return true, "Verlies Veteran"

    end

    return false, "Sonstiges Gebiet"

end

-- ========================================
-- GEBIETSSTATUS
-- ========================================

function RMS.UpdateFoodZoneState()

    local success, allowed, zoneType = pcall(
        RMS.IsFoodZoneAllowed
    )

    if not success then

        allowed = false
        zoneType = "API-Fehler"

    end

    RMS.FoodRuntime.allowed =
        allowed == true

    if RMS.FoodRuntime.lastZoneType
        == zoneType then

        return

    end

    RMS.FoodRuntime.lastZoneType =
        zoneType

    RMS.FoodRuntime.lastReminder = nil

    -- API-FEHLER IMMER ANZEIGEN

    if zoneType == "API-Fehler" then

        ShowChat(
            "Bufffood: Gebiets-API prüfen.",
            false
        )

        return

    end

    -- NORMALE GEBIETSMELDUNGEN
    -- NUR IM DEBUG-MODUS

    if not RMS.ApplyFoodSettings.debugMode then

        return

    end

    if allowed then

        ShowChat(
            "Bufffood-Automatik: " ..
            zoneType ..
            " erkannt.",
            true
        )

    else

        ShowChat(
            "Bufffood-Automatik: Aus (" ..
            tostring(zoneType) ..
            ").",
            false
        )

    end

end

-- ========================================
-- AKTIVES BUFFFOOD ERKENNEN
-- ========================================

-- Only a verified observation of this exact buff instance identifies its item.
local function FoodObservationStore()
    if type(RMS.savedVariables) ~= "table" or type(GetCurrentCharacterId) ~= "function" then return nil end
    local id = GetCurrentCharacterId()
    if not id then return nil end
    RMS.savedVariables.activeFoodObservations = RMS.savedVariables.activeFoodObservations or {}
    return RMS.savedVariables.activeFoodObservations, tostring(id)
end

function RMS.RememberActiveFoodItem(observed, food)
    RMS.lastObservedFoodItem = observed
    local store, key = FoodObservationStore()
    if store and type(food.remaining) == "number" and food.remaining > 0 then
        store[key] = { abilityId = observed.abilityId, itemId = observed.itemId,
            itemLink = observed.itemLink, name = observed.name,
            expiresAt = GetTimeStamp() + food.remaining,
            duration = food.timeEnding - food.timeStarted }
    end
end

function RMS.GetObservedActiveFoodItem(food)
    local observed = RMS.lastObservedFoodItem
    if not observed and type(food) == "table" then
        local store, key = FoodObservationStore()
        local saved = store and store[key]
        if type(saved) == "table" and saved.abilityId == food.abilityId
            and type(saved.expiresAt) == "number" and type(food.remaining) == "number"
            and saved.expiresAt > GetTimeStamp()
            and math.abs(saved.expiresAt - (GetTimeStamp() + food.remaining)) <= 3
            and type(saved.duration) == "number"
            and math.abs(saved.duration - (food.timeEnding - food.timeStarted)) <= 3
            and RMS.IsLearnedFoodVerified(saved.abilityId, saved.itemId, saved.itemLink) then
            observed = { abilityId = saved.abilityId, itemId = saved.itemId,
                itemLink = saved.itemLink, name = saved.name, timeEnding = food.timeEnding }
            RMS.lastObservedFoodItem = observed
        end
    end
    if type(food) ~= "table" or type(observed) ~= "table"
        or food.abilityId ~= observed.abilityId
        or food.timeEnding ~= observed.timeEnding
        or type(food.remaining) ~= "number" or food.remaining <= 0
        or type(observed.itemId) ~= "number" or observed.itemId <= 0
        or type(RMS.IsLearnedFoodVerified) ~= "function"
        or not RMS.IsLearnedFoodVerified(observed.abilityId, observed.itemId, observed.itemLink) then
        return nil
    end
    return observed
end

-- Compare actual effects rather than cosmetic food item identities.
local function FoodEffectText(fn, value, item)
    if type(fn) ~= "function" or value == nil then return nil end
    local ok, first, _, description = pcall(fn, value)
    if not ok then return nil end
    local text
    if item then
        if first ~= true then return nil end
        text = description
    else
        text = first
    end
    if type(text) ~= "string" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("%s+", " "):match("^%s*(.-)%s*$")
    -- Do not equate empty or generic descriptions.
    if not text or not text:find("%d") then return nil end
    return text
end

function RMS.IsActiveFoodItemMatching(active, target)
    if type(active) ~= "table" or type(target) ~= "table"
        or type(active.remaining) ~= "number" or active.remaining <= 0
        or type(target.abilityId) ~= "number" or target.abilityId <= 0 then
        return false
    end
    if active.abilityId == target.abilityId then return true end
    local observed = RMS.GetObservedActiveFoodItem(active)
    local activeText = observed and FoodEffectText(GetItemLinkOnUseAbilityInfo, observed.itemLink, true)
    local targetText = FoodEffectText(GetItemLinkOnUseAbilityInfo, target.itemLink, true)
    if activeText and targetText and activeText == targetText then return true end
    activeText = FoodEffectText(GetAbilityDescription, active.abilityId, false)
    targetText = FoodEffectText(GetAbilityDescription, target.abilityId, false)
    return activeText ~= nil and targetText ~= nil and activeText == targetText
end

-- Renewal policy is separate from effect identity and setup success.
function RMS.GetFoodRenewalMinutes()
    local prefs = RMS.savedVariables and RMS.savedVariables.hdPreferences
    local value = type(prefs) == "table" and prefs.foodRenewalMinutes
    if value == 0 or value == 1 or value == 3 or value == 5 or value == 10 then
        return value
    end
    return 5
end

function RMS.IsActiveFoodSufficient(active, target)
    return RMS.IsActiveFoodItemMatching(active, target)
        and active.remaining > RMS.GetFoodRenewalMinutes() * 60
end

function RMS.GetActiveFoodBuff()

    if type(GetNumBuffs) ~= "function"
        or type(GetUnitBuffInfo) ~= "function"
        or type(RMS.IsFoodAbility) ~= "function" then

        return nil, false

    end

    local currentTime =
        GetFrameTimeSeconds()

    local buffCount =
        GetNumBuffs("player")

    local activeFood = nil

    for buffIndex = 1, buffCount do

        local buffName,
            timeStarted,
            timeEnding,
            buffSlot,
            stackCount,
            iconFilename,
            buffType,
            effectType,
            abilityType,
            statusEffectType,
            abilityId = GetUnitBuffInfo(
                "player",
                buffIndex
            )

        if abilityId then

            local success, isFood = pcall(
                RMS.IsFoodAbility,
                abilityId
            )

            if not success then

                return nil, false

            end

            if isFood then

                local remaining = math.max(
                    0,
                    (timeEnding or 0) - currentTime
                )

                if remaining > 0 then

                    if not activeFood
                        or remaining >
                            activeFood.remaining then

                        activeFood = {
                            name = CleanName(buffName),
                            abilityId = abilityId,
                            icon = iconFilename,
                            timeStarted = timeStarted,
                            timeEnding = timeEnding,
                            remaining = remaining,
                        }

                    end

                end

            end

        end

    end

    return activeFood, true

end

-- ========================================
-- BUFFFOOD STATUS
-- ========================================

function RMS.UpdateActiveFoodState()

    local success, activeFood, readable = pcall(
        RMS.GetActiveFoodBuff
    )

    if not success or not readable then

        return false

    end

    RMS.FoodRuntime.activeFood =
        activeFood

    RMS.FoodRuntime.foodActive =
        activeFood ~= nil

    if activeFood then

        RMS.FoodRuntime.remainingSeconds =
            activeFood.remaining

        RMS.FoodRuntime.lastReminder = nil

    else

        RMS.FoodRuntime.remainingSeconds = 0

    end

    return true

end

-- ========================================
-- BUFFFOOD IM RUCKSACK SUCHEN
-- NUR LESEN - NICHT VERBRAUCHEN
-- ========================================

function RMS.FindFoodCandidates(food)

    if type(food) ~= "table"
        or not food.name then

        return nil, "Bufffood-Daten fehlen."

    end

    if type(GetBagSize) ~= "function"
        or type(GetItemLink) ~= "function"
        or type(GetItemLinkItemId) ~= "function"
        or type(GetItemName) ~= "function"
        or type(GetItemType) ~= "function"
        or type(GetSlotStackSize) ~= "function" then

        return nil, "Rucksack-API fehlt."

    end

    local targetName =
        NormalizeName(food.name)

    local candidates = {}

    local totalCount = 0

    local bagSize =
        GetBagSize(BAG_BACKPACK)

    for slotIndex = 0, bagSize - 1 do

        local itemLink =
            GetItemLink(
                BAG_BACKPACK,
                slotIndex
            )

        if itemLink and itemLink ~= "" then

            local itemType =
                GetItemType(
                    BAG_BACKPACK,
                    slotIndex
                )

            local isFood =
                ITEMTYPE_FOOD ~= nil
                and itemType == ITEMTYPE_FOOD

            local isDrink =
                ITEMTYPE_DRINK ~= nil
                and itemType == ITEMTYPE_DRINK

            if isFood or isDrink then

                local itemName =
                    CleanName(
                        GetItemName(
                            BAG_BACKPACK,
                            slotIndex
                        )
                    )

                if NormalizeName(itemName)
                    == targetName then

                    local itemId =
                        GetItemLinkItemId(itemLink)

                    local stackCount =
                        GetSlotStackSize(
                            BAG_BACKPACK,
                            slotIndex
                        )

                    if type(itemId) == "number"
                        and itemId > 0
                        and stackCount > 0 then

                        table.insert(candidates, {

                            bagId = BAG_BACKPACK,

                            slotIndex = slotIndex,

                            itemId = itemId,

                            itemLink = itemLink,

                            name = itemName,

                            count = stackCount,

                            itemType = itemType,

                        })

                        totalCount =
                            totalCount + stackCount

                    end

                end

            end

        end

    end

    return candidates, totalCount

end

-- ========================================
-- EINMALIGER RUCKSACK TEST
-- STANDARDMAESSIG DEAKTIVIERT
-- ========================================

function RMS.RunFoodInventoryTest()

    if not RMS.ApplyFoodSettings.inventoryTest then

        return

    end

    if RMS.FoodRuntime.inventoryTestDone then

        return

    end

    local food =
        RMS.FoodRuntime.activeFood

    if not food then

        return

    end

    RMS.FoodRuntime.inventoryTestDone = true

    ShowChat(
        "Food-Test: " ..
        tostring(food.name),
        true
    )

    ShowChat(
        "Effekt-ID: " ..
        tostring(food.abilityId),
        true
    )

    local success, candidates, totalCount = pcall(
        RMS.FindFoodCandidates,
        food
    )

    if not success then

        ShowChat(
            "Food-Test: Rucksackfehler.",
            false
        )

        return

    end

    if not candidates then

        ShowChat(
            tostring(totalCount),
            false
        )

        return

    end

    if #candidates == 0 then

        ShowChat(
            "Food-Test: Kein Namens-Treffer.",
            false
        )

        return

    end

    RMS.FoodRuntime.inventoryCandidates =
        candidates

    RMS.FoodRuntime.inventoryCount =
        totalCount

    local uniqueIds = {}

    local uniqueCount = 0

    for _, candidate in ipairs(candidates) do

        if not uniqueIds[candidate.itemId] then

            uniqueIds[candidate.itemId] = true

            uniqueCount = uniqueCount + 1

            ShowChat(
                "Gegenstands-ID: " ..
                tostring(candidate.itemId),
                true
            )

        end

    end

    ShowChat(
        "Rucksackbestand: " ..
        tostring(totalCount),
        true
    )

    if uniqueCount == 1 then

        ShowChat(
            "Food-Test: 1 ID-Kandidat.",
            true
        )

    else

        ShowChat(
            "Food-Test: Mehrere ID-Kandidaten.",
            false
        )

    end

end

-- ========================================
-- ROTE ERINNERUNG
-- ALLE 30 SEKUNDEN
-- ========================================

function RMS.UpdateFoodReminder()

    if not RMS.ApplyFoodSettings.enabled then

        return

    end

    if RMS.FoodRuntime.allowed then

        RMS.FoodRuntime.lastReminder = nil

        return

    end

    if RMS.FoodRuntime.foodActive then

        RMS.FoodRuntime.lastReminder = nil

        return

    end

    local currentTime =
        GetFrameTimeMilliseconds()

    local lastReminder =
        RMS.FoodRuntime.lastReminder

    if lastReminder ~= nil then

        if currentTime - lastReminder <
            RMS.ApplyFoodSettings.reminderInterval then

            return

        end

    end

    RMS.FoodRuntime.lastReminder =
        currentTime

    ShowChat(
        "Bufffood abgelaufen!",
        false
    )

end

-- ========================================
-- BUFFFOOD UEBERWACHUNG
-- ========================================

function RMS.UpdateFoodAutomation()

    if not RMS.ApplyFoodSettings.enabled then

        return

    end

    RMS.UpdateFoodZoneState()

    if not RMS.UpdateActiveFoodState() then

        return

    end

    RMS.UpdateFoodReminder()

    RMS.RunFoodInventoryTest()

    -- DIE AUTOMATISCHE EINNAHME ERFOLGT
    -- IM SEPARATEN FOODCONSUME MODUL.

end

-- ========================================
-- FEHLERSCHUTZ
-- ========================================

local lastError = nil

local function RunFoodUpdate()

    local success, errorMessage = pcall(
        RMS.UpdateFoodAutomation
    )

    if not success then

        RMS.FoodRuntime.allowed = false

        local message = tostring(errorMessage)

        message = message:match("^[^\r\n]+")
            or message

        if lastError ~= message then

            lastError = message

            ShowChat(
                "Bufffood-Fehler: " .. message,
                false
            )

        end

    else

        lastError = nil

    end

end

-- ========================================
-- UEBERWACHUNG STARTEN
-- ========================================

function RMS.InitializeFoodAutomation()

    if RMS.FoodRuntime.initialized then

        return

    end

    RMS.FoodRuntime.initialized = true

    EVENT_MANAGER:UnregisterForUpdate(
        EVENT_NAMESPACE
    )

    EVENT_MANAGER:RegisterForUpdate(
        EVENT_NAMESPACE,
        RMS.ApplyFoodSettings.checkInterval,
        RunFoodUpdate
    )

    RunFoodUpdate()

end

-- ========================================
-- SPIELER AKTIVIERUNG
-- ========================================

local function OnApplyFoodAddonLoaded(_, addonName)
    if addonName ~= RMS.name then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(EVENT_NAMESPACE, EVENT_ADD_ON_LOADED)

    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            zo_callLater(

                function()

                    RMS.InitializeFoodAutomation()

                end,

                1500

            )

        end

    )
end

EVENT_MANAGER:RegisterForEvent(
    EVENT_NAMESPACE,
    EVENT_ADD_ON_LOADED,
    OnApplyFoodAddonLoaded
)


-- ========================================
-- DATEIENDE
-- ========================================