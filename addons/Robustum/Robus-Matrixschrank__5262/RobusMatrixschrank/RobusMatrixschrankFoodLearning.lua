local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.13
-- SICHERE BUFFFOOD LERNBESTAETIGUNG
-- ========================================

RMS.FoodLearningSettings = {
    enabled = true,
    debugMode = false,
    checkInterval = 500,
    maxTimeDifference = 2000,
    requiredObservations = 2,
    verificationVersion = 1,
}

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodLearning"

local previousInventory = nil
local previousFood = nil
local previousTime = nil

local pendingItem = nil
local pendingFood = nil

local initialized = false
local playerActive = false
local activationId = 0
local lastError = nil

-- ========================================
-- CHAT MELDUNGEN
-- ========================================

local function ShowChat(message, success, force)

    if not RMS.FoodLearningSettings.debugMode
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
-- NAMEN BEREINIGEN
-- ========================================

local function CleanName(name)

    return tostring(name or "")
        :gsub("%^%a+", "")

end

local function NormalizeName(name)

    name = CleanName(name)

    name = name:lower()

    name = name:gsub("^%s+", "")
    name = name:gsub("%s+$", "")

    return name

end

-- ========================================
-- LERNDATEN VORBEREITEN
-- ========================================

function RMS.InitializeFoodLearningData()

    if type(RMS.savedVariables) ~= "table" then
        return false
    end

    if type(RMS.savedVariables.foodLearning)
        ~= "table" then

        RMS.savedVariables.foodLearning = {}

    end

    return true

end

-- ========================================
-- BEKANNTEN EFFEKT PRUEFEN
-- ========================================

local function IsKnownFoodEffect(abilityId)

    if type(abilityId) ~= "number"
        or abilityId <= 0 then

        return false

    end

    local library = LIB_FOOD_DRINK_BUFF

    if type(library) ~= "table"
        or type(library.IsAbilityAFoodOrDrinkBuff)
            ~= "function" then

        return false

    end

    local success, result = pcall(

        library.IsAbilityAFoodOrDrinkBuff,

        library,

        abilityId

    )

    return success and result == true

end

-- ========================================
-- GEGENSTANDSLINK PRUEFEN
-- ========================================

local function IsValidFoodItemLink(
    itemLink,
    itemId
)

    if type(itemLink) ~= "string"
        or itemLink == ""
        or type(itemId) ~= "number"
        or itemId <= 0 then

        return false

    end

    if type(GetItemLinkItemId) ~= "function"
        or type(GetItemLinkItemType)
            ~= "function" then

        return false

    end

    local success, linkId = pcall(
        GetItemLinkItemId,
        itemLink
    )

    if not success or linkId ~= itemId then
        return false
    end

    local typeSuccess, itemType = pcall(
        GetItemLinkItemType,
        itemLink
    )

    if not typeSuccess then
        return false
    end

    return itemType == ITEMTYPE_FOOD
        or itemType == ITEMTYPE_DRINK

end

-- ========================================
-- RUCKSACKBESTAND ERFASSEN
-- ========================================

function RMS.CaptureFoodInventory()

    local inventory = {}

    local bagSize =
        GetBagSize(BAG_BACKPACK)

    for slotIndex = 0, bagSize - 1 do

        local itemLink = GetItemLink(
            BAG_BACKPACK,
            slotIndex
        )

        if itemLink and itemLink ~= "" then

            local itemType = GetItemType(
                BAG_BACKPACK,
                slotIndex
            )

            if itemType == ITEMTYPE_FOOD
                or itemType == ITEMTYPE_DRINK then

                local itemId =
                    GetItemLinkItemId(itemLink)

                local count = GetSlotStackSize(
                    BAG_BACKPACK,
                    slotIndex
                )

                if type(itemId) == "number"
                    and itemId > 0
                    and count > 0 then

                    if not inventory[itemId] then

                        inventory[itemId] = {

                            itemId = itemId,

                            name = CleanName(
                                GetItemName(
                                    BAG_BACKPACK,
                                    slotIndex
                                )
                            ),

                            itemLink = itemLink,
                            itemType = itemType,
                            count = 0,
                            ambiguous = false,

                        }

                    end

                    local entry =
                        inventory[itemId]

                    if entry.itemLink ~= itemLink then

                        entry.ambiguous = true

                    end

                    entry.count =
                        entry.count + count

                end

            end

        end

    end

    return inventory

end

-- ========================================
-- BESTANDSVERAENDERUNG ERKENNEN
-- ========================================

local function FindConsumedFood(
    before,
    after
)

    local changedItem = nil
    local changes = 0

    for itemId, oldItem in pairs(before) do

        local newItem = after[itemId]

        local newCount =
            newItem and newItem.count or 0

        local difference =
            oldItem.count - newCount

        if newItem
            and oldItem.itemLink
                ~= newItem.itemLink then

            return nil, true

        end

        if difference ~= 0 then

            changes = changes + 1

            if difference == 1
                and not oldItem.ambiguous
                and not (
                    newItem
                    and newItem.ambiguous
                ) then

                changedItem = oldItem

            end

        end

    end

    for itemId in pairs(after) do

        if not before[itemId] then

            changes = changes + 1

        end

    end

    if changes == 1 and changedItem then

        return changedItem, false

    end

    return nil, changes > 0

end

-- ========================================
-- NEUEN ODER ERNEUERTEN BUFF ERKENNEN
-- ========================================

local function HasFoodChanged(before, after)

    if not after then
        return false
    end

    if not before then
        return true
    end

    if before.abilityId ~= after.abilityId then
        return true
    end

    local oldEnding =
        before.timeEnding or 0

    local newEnding =
        after.timeEnding or 0

    if newEnding > oldEnding + 5 then
        return true
    end

    return false

end

-- ========================================
-- WIDERSPRUECHLICHE ZUORDNUNGEN PRUEFEN
-- ========================================

local function HasConflictingMapping(
    abilityId,
    itemId
)

    if type(RMS.savedVariables) ~= "table" then
        return true
    end

    local learning =
        RMS.savedVariables.foodLearning

    if type(learning) ~= "table" then
        return true
    end

    for otherAbilityId, entries in pairs(learning) do

        if tostring(otherAbilityId)
            ~= tostring(abilityId)
            and type(entries) == "table" then

            local otherEntry =
                entries[itemId]

            if type(otherEntry) == "table"
                and (
                    tonumber(otherEntry.observations)
                    or 0
                ) > 0 then

                return true

            end

        end

    end

    if type(RMS.VerifiedFoodItems) == "table" then

        for otherAbilityId, entries in
            pairs(RMS.VerifiedFoodItems) do

            if tostring(otherAbilityId)
                ~= tostring(abilityId)
                and type(entries) == "table"
                and entries[itemId] == true then

                return true

            end

        end

    end

    return false

end

-- ========================================
-- GELERNTE ZUORDNUNG PRUEFEN
-- ========================================

function RMS.IsLearnedFoodVerified(
    abilityId,
    itemId,
    itemLink
)

    if not RMS.InitializeFoodLearningData() then
        return false
    end

    if not IsKnownFoodEffect(abilityId) then
        return false
    end

    if not IsValidFoodItemLink(
        itemLink,
        itemId
    ) then

        return false

    end

    local entries =
        RMS.savedVariables.foodLearning[abilityId]

    if type(entries) ~= "table" then
        return false
    end

    local entry = entries[itemId]

    if type(entry) ~= "table" then
        return false
    end

    if entry.abilityId ~= abilityId
        or entry.itemId ~= itemId
        or entry.itemLink ~= itemLink then

        return false

    end

    if entry.verificationVersion
        ~= RMS.FoodLearningSettings.verificationVersion then

        return false

    end

    if entry.verified ~= true then
        return false
    end

    local observations =
        tonumber(entry.safeObservations) or 0

    if observations <
        RMS.FoodLearningSettings.requiredObservations then

        return false

    end

    local itemName =
        NormalizeName(entry.itemName)

    local foodName =
        NormalizeName(entry.foodName)

    if itemName == ""
        or itemName ~= foodName then

        return false

    end

    if HasConflictingMapping(
        abilityId,
        itemId
    ) then

        return false

    end

    return true

end

-- ========================================
-- BEOBACHTETE ZUORDNUNG SPEICHERN
-- ========================================

function RMS.StoreLearnedFood(item, food)

    if not RMS.InitializeFoodLearningData() then
        return false
    end

    if type(item) ~= "table"
        or type(food) ~= "table" then

        return false

    end

    local itemId = item.itemId
    local abilityId = food.abilityId

    if not IsKnownFoodEffect(abilityId) then
        return false
    end

    if not IsValidFoodItemLink(
        item.itemLink,
        itemId
    ) then

        return false

    end

    if item.ambiguous then
        return false
    end

    local learning =
        RMS.savedVariables.foodLearning

    if type(learning[abilityId]) ~= "table" then

        learning[abilityId] = {}

    end

    local entries =
        learning[abilityId]

    if type(entries[itemId]) ~= "table" then

        entries[itemId] = {

            itemId = itemId,
            abilityId = abilityId,
            observations = 0,
            safeObservations = 0,
            verified = false,

        }

    end

    local entry = entries[itemId]

    -- Alte Beobachtungen bleiben erhalten.
    -- Nur neue Sicherheitsbeobachtungen
    -- werden fuer die Freigabe verwendet.

    if entry.verificationVersion
        ~= RMS.FoodLearningSettings.verificationVersion
        or entry.itemLink ~= item.itemLink then

        entry.safeObservations = 0
        entry.verified = false
        entry.lastSafeObserved = nil

    end

    entry.verificationVersion =
        RMS.FoodLearningSettings.verificationVersion

    entry.itemId = itemId
    entry.abilityId = abilityId
    entry.itemName = item.name
    entry.foodName = food.name
    entry.itemLink = item.itemLink

    entry.observations =
        (tonumber(entry.observations) or 0) + 1

    local now = GetTimeStamp()

    entry.lastObserved = now

    local itemName =
        NormalizeName(item.name)

    local foodName =
        NormalizeName(food.name)

    local namesMatch =
        itemName ~= ""
        and itemName == foodName

    local conflict =
        HasConflictingMapping(
            abilityId,
            itemId
        )

    ShowChat(
        "Food-Lernen: Kandidat erkannt.",
        true
    )

    ShowChat(
        "Gegenstand: " ..
        tostring(item.name),
        true
    )

    ShowChat(
        "Gegenstands-ID: " ..
        tostring(itemId),
        true
    )

    ShowChat(
        "Effekt-ID: " ..
        tostring(abilityId),
        true
    )

    ShowChat(
        "Beobachtungen insgesamt: " ..
        tostring(entry.observations),
        true
    )

    if not namesMatch then

        entry.verified = false
        entry.safeObservations = 0
        entry.lastSafeObserved = nil

        ShowChat(
            "Lernfreigabe gesperrt: Namen unterschiedlich.",
            false
        )

        return true

    end

    if conflict then

        entry.verified = false
        entry.safeObservations = 0
        entry.lastSafeObserved = nil

        ShowChat(
            "Lernfreigabe gesperrt: Widerspruch.",
            false
        )

        return true

    end

    -- Dieselbe Beobachtung darf nicht
    -- unmittelbar mehrfach gezaehlt werden.

    local lastSafe =
        tonumber(entry.lastSafeObserved)

    if not lastSafe or now - lastSafe >= 3 then

        entry.safeObservations =
            (tonumber(entry.safeObservations) or 0) + 1

        entry.lastSafeObserved = now

    end

    ShowChat(
        "Sichere Lernbeobachtungen: " ..
        tostring(entry.safeObservations) ..
        "/" ..
        tostring(
            RMS.FoodLearningSettings.requiredObservations
        ),
        true
    )

    local wasVerified =
        entry.verified == true

    entry.verified =
        entry.safeObservations >=
        RMS.FoodLearningSettings.requiredObservations

    if entry.verified then

        if not wasVerified then

            entry.verifiedAt = now

            ShowChat(
                "Bufffood-Lernzuordnung bestätigt.",
                true
            )

        else

            ShowChat(
                "Bestätigte Lernzuordnung erneut erkannt.",
                true
            )

        end

    else

        ShowChat(
            "Weitere Lernbeobachtung erforderlich.",
            false
        )

    end

    return true

end

-- ========================================
-- BEOBACHTUNG ZURUECKSETZEN
-- ========================================

local function ResetObservation()

    previousInventory = nil
    previousFood = nil
    previousTime = nil

    pendingItem = nil
    pendingFood = nil

end

-- ========================================
-- BUFFFOOD LERNEN
-- ========================================

function RMS.UpdateFoodLearning()

    if not RMS.FoodLearningSettings.enabled
        or not playerActive then

        ResetObservation()

        return

    end

    if type(RMS.GetActiveFoodBuff)
        ~= "function" then

        ResetObservation()

        return

    end

    local inventory =
        RMS.CaptureFoodInventory()

    local food, readable =
        RMS.GetActiveFoodBuff()

    if not readable then

        ResetObservation()

        return

    end

    local currentTime =
        GetFrameTimeMilliseconds()

    if previousTime
        and currentTime - previousTime >
            RMS.FoodLearningSettings.maxTimeDifference then

        ResetObservation()

    end

    if not previousInventory then

        previousInventory = inventory
        previousFood = food
        previousTime = currentTime

        return

    end

    local consumedItem, ambiguous =
        FindConsumedFood(
            previousInventory,
            inventory
        )

    local foodChanged =
        HasFoodChanged(
            previousFood,
            food
        )

    previousInventory = inventory
    previousFood = food
    previousTime = currentTime

    local maxDifference =
        RMS.FoodLearningSettings.maxTimeDifference

    -- Alte Beobachtungen verwerfen.

    if pendingItem
        and currentTime - pendingItem.time >
            maxDifference then

        pendingItem = nil

    end

    if pendingFood
        and currentTime - pendingFood.time >
            maxDifference then

        pendingFood = nil

    end

    -- Mehrdeutige Aenderungen verwerfen.

    if ambiguous then

        pendingItem = nil
        pendingFood = nil

        return

    end

    if consumedItem then

        if pendingItem then

            pendingItem = nil
            pendingFood = nil

            return

        end

        pendingItem = {

            data = consumedItem,
            time = currentTime,

        }

    end

    if foodChanged then

        if pendingFood then

            pendingItem = nil
            pendingFood = nil

            return

        end

        pendingFood = {

            data = food,
            time = currentTime,

        }

    end

    -- Verbrauch und Effekt muessen
    -- zeitlich zusammenpassen.

    if pendingItem and pendingFood then

        local difference = math.abs(

            pendingItem.time -
            pendingFood.time

        )

        local observedItem =
            pendingItem.data

        local observedFood =
            pendingFood.data

        pendingItem = nil
        pendingFood = nil

        if difference <= maxDifference then

            RMS.StoreLearnedFood(

                observedItem,

                observedFood

            )

        end

    end

end

-- ========================================
-- FEHLERSCHUTZ
-- ========================================

local function RunFoodLearning()

    local success, errorMessage = pcall(

        RMS.UpdateFoodLearning

    )

    if not success then

        ResetObservation()

        local message =
            tostring(errorMessage)

        if lastError ~= message then

            lastError = message

            -- Echte Laufzeitfehler auch bei
            -- deaktiviertem Debug-Modus anzeigen.

            ShowChat(
                "Food-Lernen Fehler: " ..
                message,
                false,
                true
            )

        end

    else

        lastError = nil

    end

end

-- ========================================
-- LERNMECHANISMUS STARTEN
-- ========================================

function RMS.InitializeFoodLearning()

    if initialized or not playerActive then
        return
    end

    if not RMS.InitializeFoodLearningData() then
        return
    end

    initialized = true

    EVENT_MANAGER:UnregisterForUpdate(

        EVENT_NAMESPACE

    )

    EVENT_MANAGER:RegisterForUpdate(

        EVENT_NAMESPACE,

        RMS.FoodLearningSettings.checkInterval,

        RunFoodLearning

    )

    RunFoodLearning()

    ShowChat(
        "Food-Lernmechanismus gestartet.",
        true
    )

    ShowChat(
        "Sichere Bufffood-Lernbestätigung: AKTIV.",
        true
    )

    ShowChat(
        "Erforderliche Lernbeobachtungen: " ..
        tostring(
            RMS.FoodLearningSettings.requiredObservations
        ),
        true
    )

end

-- ========================================
-- LADEBILDSCHIRME
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodLearning_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodLearning_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_DEACTIVATED,

        function()

            activationId = activationId + 1

            playerActive = false

            ResetObservation()

            initialized = false

            EVENT_MANAGER:UnregisterForUpdate(

                EVENT_NAMESPACE

            )

        end

    )
end)

-- ========================================
-- SPIELER AKTIVIERUNG
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodLearning_AddonLoaded_2", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodLearning_AddonLoaded_2", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            activationId = activationId + 1

            playerActive = true

            local currentActivation =
                activationId

            zo_callLater(

                function()

                    if currentActivation
                        ~= activationId then

                        return

                    end

                    RMS.InitializeFoodLearning()

                end,

                2000

            )

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================