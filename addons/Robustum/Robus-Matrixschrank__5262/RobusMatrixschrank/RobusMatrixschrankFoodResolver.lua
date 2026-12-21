local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 20.8.14
-- FOOD RESOLVER MIT LERNFREIGABE
-- ========================================

RMS.FoodResolverSettings = {
    enabled = true,
    debugMode = false,
    storageTest = false,
    learnedVerification = true,
}

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodResolver"

local storageTestDone = false

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)

    if success
        and not RMS.FoodResolverSettings.debugMode then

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
-- NAMEN NORMALISIEREN
-- ========================================

local function NormalizeName(name)

    name = tostring(name or "")

    name = name:gsub("%^%a+", "")
    name = name:lower()
    name = name:gsub("^%s+", "")
    name = name:gsub("%s+$", "")

    return name

end

-- ========================================
-- BESTAETIGTE REFERENZZUORDNUNGEN
-- ========================================

RMS.VerifiedFoodItems = {

    [89957] = {

        [120763] = true,

    },

}

-- ========================================
-- LERNDATEN ABRUFEN
-- ========================================

function RMS.GetLearnedFoodItems(abilityId)

    if type(RMS.savedVariables) ~= "table" then
        return {}
    end

    local learning =
        RMS.savedVariables.foodLearning

    if type(learning) ~= "table" then
        return {}
    end

    local entries =
        learning[abilityId]

    if type(entries) ~= "table" then
        return {}
    end

    return entries

end

-- ========================================
-- EINZELNEN LERNKANDIDATEN ABRUFEN
-- ========================================

function RMS.GetLearnedFoodItem(
    abilityId,
    itemId
)

    local entries =
        RMS.GetLearnedFoodItems(abilityId)

    local entry = entries[itemId]

    if type(entry) ~= "table" then
        return nil
    end

    if entry.abilityId ~= abilityId
        or entry.itemId ~= itemId then

        return nil

    end

    return entry

end

-- ========================================
-- BEKANNTEN BUFFFOOD EFFEKT PRUEFEN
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
    itemId,
    itemLink
)

    if type(itemId) ~= "number"
        or itemId <= 0
        or type(itemLink) ~= "string"
        or itemLink == "" then

        return false

    end

    if type(GetItemLinkItemId) ~= "function"
        or type(GetItemLinkItemType)
            ~= "function" then

        return false

    end

    local success, linkItemId = pcall(

        GetItemLinkItemId,

        itemLink

    )

    if not success
        or linkItemId ~= itemId then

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
-- GEGENSTAND IM RUCKSACK SUCHEN
-- ========================================

function RMS.FindFoodItemById(
    itemId,
    requiredLink
)

    if type(itemId) ~= "number"
        or itemId <= 0 then

        return nil, 0

    end

    local firstMatch = nil
    local totalCount = 0

    for slotIndex = 0,
        GetBagSize(BAG_BACKPACK) - 1 do

        local itemLink =
            GetItemLink(
                BAG_BACKPACK,
                slotIndex
            )

        if itemLink
            and itemLink ~= ""
            and GetItemLinkItemId(itemLink)
                == itemId then

            local itemType =
                GetItemType(
                    BAG_BACKPACK,
                    slotIndex
                )

            if itemType == ITEMTYPE_FOOD
                or itemType == ITEMTYPE_DRINK then

                local linkMatches =
                    not requiredLink
                    or requiredLink == itemLink

                if linkMatches then

                    local count =
                        GetSlotStackSize(
                            BAG_BACKPACK,
                            slotIndex
                        )

                    if count > 0 then

                        -- Unterschiedliche Links nicht
                        -- ungeprueft zusammenfassen.

                        if firstMatch
                            and firstMatch.itemLink
                                ~= itemLink then

                            return nil, 0

                        end

                        totalCount =
                            totalCount + count

                        if not firstMatch then

                            firstMatch = {

                                bagId = BAG_BACKPACK,

                                slotIndex = slotIndex,

                                itemId = itemId,

                                itemLink = itemLink,

                                name = GetItemName(
                                    BAG_BACKPACK,
                                    slotIndex
                                ):gsub("%^%a+", ""),

                                count = count,

                            }

                        end

                    end

                end

            end

        end

    end

    return firstMatch, totalCount

end

-- ========================================
-- WIDERSPRUECHLICHE ZUORDNUNGEN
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

    if type(learning) == "table" then

        for otherAbilityId, entries
            in pairs(learning) do

            if tostring(otherAbilityId)
                ~= tostring(abilityId)
                and type(entries) == "table" then

                local entry =
                    entries[itemId]
                    or entries[tostring(itemId)]

                if type(entry) == "table"
                    and (
                        tonumber(entry.observations)
                        or 0
                    ) > 0 then

                    return true

                end

            end

        end

    end

    for otherAbilityId, entries
        in pairs(RMS.VerifiedFoodItems) do

        if otherAbilityId ~= abilityId
            and type(entries) == "table"
            and entries[itemId] == true then

            return true

        end

    end

    return false

end

-- ========================================
-- BESTAETIGTE ZUORDNUNG PRUEFEN
-- ========================================

local function IsVerifiedItem(
    abilityId,
    itemId,
    itemLink
)

    if not RMS.FoodResolverSettings.enabled then

        return false, nil

    end

    if not IsKnownFoodEffect(abilityId) then

        return false, nil

    end

    if not IsValidFoodItemLink(
        itemId,
        itemLink
    ) then

        return false, nil

    end

    if HasConflictingMapping(
        abilityId,
        itemId
    ) then

        return false, nil

    end

    -- Bisherige Referenzzuordnungen
    -- bleiben weiterhin gueltig.

    local entries =
        RMS.VerifiedFoodItems[abilityId]

    if type(entries) == "table"
        and entries[itemId] == true then

        return true, "verified"

    end

    -- Allgemeine Lernfreigabe.

    if not RMS.FoodResolverSettings
        .learnedVerification then

        return false, nil

    end

    if type(RMS.IsLearnedFoodVerified)
        ~= "function" then

        return false, nil

    end

    local success, verified = pcall(

        RMS.IsLearnedFoodVerified,

        abilityId,

        itemId,

        itemLink

    )

    if success and verified == true then

        return true, "learnedVerified"

    end

    return false, nil

end

-- ========================================
-- OEFFENTLICHE ZUORDNUNGSPRUEFUNG
-- ========================================

function RMS.IsFoodItemVerified(
    abilityId,
    itemId,
    itemLink
)

    return IsVerifiedItem(

        abilityId,

        itemId,

        itemLink

    )

end

-- ========================================
-- ERGEBNIS ERSTELLEN
-- ========================================

local function CreateResult(
    food,
    item,
    count,
    matchType
)

    local learned =
        RMS.GetLearnedFoodItem(

            food.abilityId,

            item.itemId

        )

    local verified, verificationType =
        IsVerifiedItem(

            food.abilityId,

            item.itemId,

            item.itemLink

        )

    return {

        name = item.name,

        abilityId = food.abilityId,

        itemId = item.itemId,

        itemLink = item.itemLink,

        count = count,

        verified = verified,

        matchType = verified
            and verificationType
            or matchType,

        observations = learned
            and learned.observations
            or 0,

        safeObservations = learned
            and learned.safeObservations
            or 0,

    }

end

-- ========================================
-- PASSENDEN NAMEN PRUEFEN
-- ========================================

local function CandidateNameMatches(
    food,
    item
)

    local foodName =
        NormalizeName(food.name)

    local itemName =
        NormalizeName(item.name)

    return foodName ~= ""
        and foodName == itemName

end

-- ========================================
-- BUFFFOOD GEGENSTAND ERMITTELN
-- ========================================

function RMS.ResolveFoodItem(food)

    if not RMS.FoodResolverSettings.enabled then

        return nil, "Zuordnung deaktiviert."

    end

    if type(food) ~= "table"
        or type(food.abilityId) ~= "number"
        or type(food.name) ~= "string" then

        return nil, "Bufffood-Daten fehlen."

    end

    if not IsKnownFoodEffect(
        food.abilityId
    ) then

        return nil, "Bufffood-Effekt unbekannt."

    end

    local candidates = {}

    -- ====================================
    -- BESTAETIGTE REFERENZGEGENSTAENDE
    -- ====================================

    local verifiedItems =
        RMS.VerifiedFoodItems[food.abilityId]

    if type(verifiedItems) == "table" then

        for itemId, verified
            in pairs(verifiedItems) do

            if verified == true then

                local item, count =
                    RMS.FindFoodItemById(itemId)

                if item
                    and CandidateNameMatches(
                        food,
                        item
                    ) then

                    candidates[itemId] =
                        CreateResult(

                            food,

                            item,

                            count,

                            "verified"

                        )

                end

            end

        end

    end

    -- ====================================
    -- ERLERNTE GEGENSTAENDE
    -- ====================================

    local learnedItems =
        RMS.GetLearnedFoodItems(

            food.abilityId

        )

    for itemId, entry in pairs(learnedItems) do

        if type(entry) == "table"
            and type(itemId) == "number"
            and type(entry.itemLink) == "string"
            and entry.itemLink ~= ""
            and not candidates[itemId] then

            local item, count =
                RMS.FindFoodItemById(

                    itemId,

                    entry.itemLink

                )

            if item
                and CandidateNameMatches(
                    food,
                    item
                ) then

                candidates[itemId] =
                    CreateResult(

                        food,

                        item,

                        count,

                        "learnedCandidate"

                    )

            end

        end

    end

    -- ====================================
    -- BISHERIGE NAMENSSUCHE
    -- ====================================

    if type(RMS.FindFoodCandidates)
        == "function" then

        local nameCandidates =
            RMS.FindFoodCandidates(food)

        if type(nameCandidates) == "table" then

            for _, candidate
                in ipairs(nameCandidates) do

                if type(candidate) == "table"
                    and type(candidate.itemId)
                        == "number"
                    and not candidates[
                        candidate.itemId
                    ] then

                    local item, count =
                        RMS.FindFoodItemById(

                            candidate.itemId,

                            candidate.itemLink

                        )

                    if item
                        and CandidateNameMatches(
                            food,
                            item
                        ) then

                        candidates[
                            candidate.itemId
                        ] = CreateResult(

                            food,

                            item,

                            count,

                            "nameCandidate"

                        )

                    end

                end

            end

        end

    end

    -- ====================================
    -- EINDEUTIGKEIT PRUEFEN
    -- ====================================

    local result = nil
    local candidateCount = 0

    for _, candidate in pairs(candidates) do

        candidateCount =
            candidateCount + 1

        result = candidate

    end

    if candidateCount == 0 then

        return nil,
            "Passendes Bufffood nicht im Rucksack."

    end

    if candidateCount > 1 then

        return nil,
            "Bufffood-Zuordnung nicht eindeutig."

    end

    return result

end

-- ========================================
-- GEGENSTANDSDATEN ZURUECKSETZEN
-- ========================================

local function ClearFoodItemData(food)

    food.itemId = nil
    food.itemLink = nil
    food.itemName = nil
    food.itemVerified = false
    food.itemMatchType = nil
    food.itemObservations = nil
    food.itemSafeObservations = nil
    food.itemResolvedAt = nil

end

-- ========================================
-- GEGENSTANDSDATEN SPEICHERN
-- ========================================

function RMS.StoreFoodItemData(food)

    if type(food) ~= "table" then

        return false,
            "Bufffood-Daten fehlen."

    end

    ClearFoodItemData(food)

    local resolved, reason =
        RMS.ResolveFoodItem(food)

    if not resolved then

        return false, reason

    end

    food.itemId =
        resolved.itemId

    food.itemLink =
        resolved.itemLink

    food.itemName =
        resolved.name

    food.itemVerified =
        resolved.verified

    food.itemMatchType =
        resolved.matchType

    food.itemObservations =
        resolved.observations

    food.itemSafeObservations =
        resolved.safeObservations

    food.itemResolvedAt =
        GetTimeStamp()

    return true, resolved

end

-- ========================================
-- GESPEICHERTEN GEGENSTAND SUCHEN
-- ========================================

function RMS.FindStoredFoodItem(food)

    if type(food) ~= "table"
        or type(food.itemId) ~= "number"
        or type(food.itemLink) ~= "string"
        or food.itemLink == "" then

        return nil, 0

    end

    if not IsValidFoodItemLink(

        food.itemId,

        food.itemLink

    ) then

        return nil, 0

    end

    return RMS.FindFoodItemById(

        food.itemId,

        food.itemLink

    )

end

-- ========================================
-- GESPEICHERTE ZUORDNUNG PRUEFEN
-- ========================================

function RMS.IsStoredFoodVerified(food)

    if type(food) ~= "table"
        or food.itemVerified ~= true then

        return false

    end

    local verified, verificationType =
        IsVerifiedItem(

            food.abilityId,

            food.itemId,

            food.itemLink

        )

    if not verified then
        return false
    end

    -- Gelernte Zuordnungen zusaetzlich
    -- mit dem gespeicherten Namen vergleichen.

    if verificationType == "learnedVerified" then

        local learned =
            RMS.GetLearnedFoodItem(

                food.abilityId,

                food.itemId

            )

        if not learned then
            return false
        end

        local foodName =
            NormalizeName(food.name)

        local itemName =
            NormalizeName(food.itemName)

        local learnedFoodName =
            NormalizeName(learned.foodName)

        local learnedItemName =
            NormalizeName(learned.itemName)

        if foodName == ""
            or foodName ~= learnedFoodName
            or itemName ~= learnedItemName then

            return false

        end

    end

    return true

end

-- ========================================
-- BUFFFOOD SPEICHERFUNKTION ERWEITERN
-- ========================================

local originalSaveSetupFood =
    RMS.SaveSetupFood

function RMS.SaveSetupFood(index)

    local success =
        originalSaveSetupFood(index)

    if success ~= true then

        return success

    end

    if not RMS.FoodResolverSettings.enabled then

        return true

    end

    local setup =
        RMS.GetSetup(index)

    if not setup
        or type(setup.food) ~= "table" then

        return true

    end

    local callSuccess,
          resolved,
          result = pcall(

        RMS.StoreFoodItemData,

        setup.food

    )

    if not callSuccess then

        ClearFoodItemData(setup.food)

        ShowChat(
            "Bufffood gespeichert. Zuordnungsfehler.",
            false
        )

        return true

    end

    if not resolved then

        ShowChat(
            "Bufffood gespeichert. " ..
            tostring(result),
            false
        )

        return true

    end

    ShowChat(
        "Bufffood-Gegenstand: " ..
        tostring(result.name),
        true
    )

    ShowChat(
        "Effekt-ID: " ..
        tostring(result.abilityId),
        true
    )

    ShowChat(
        "Gegenstands-ID: " ..
        tostring(result.itemId),
        true
    )

    ShowChat(
        "Rucksackbestand: " ..
        tostring(result.count),
        true
    )

    ShowChat(
        "Lernbeobachtungen: " ..
        tostring(result.observations),
        true
    )

    ShowChat(
        "Sichere Lernbeobachtungen: " ..
        tostring(result.safeObservations),
        true
    )

    if result.verified then

        ShowChat(
            "Bufffood-Zuordnung bestätigt.",
            true
        )

        if result.matchType
            == "learnedVerified" then

            ShowChat(
                "Zuordnungsquelle: Lernmechanismus.",
                true
            )

        else

            ShowChat(
                "Zuordnungsquelle: Referenzzuordnung.",
                true
            )

        end

    else

        ShowChat(
            "Bufffood-Kandidat gespeichert. " ..
            "Bestätigung erforderlich.",
            false
        )

    end

    return true

end

-- ========================================
-- SPEICHERTEST
-- STANDARDMAESSIG DEAKTIVIERT
-- ========================================

function RMS.RunFoodStorageTest()

    if not RMS.FoodResolverSettings.storageTest
        or storageTestDone then

        return

    end

    storageTestDone = true

    ShowChat(
        "FoodResolver 20.8.14: AKTIV.",
        true
    )

    ShowChat(
        "Allgemeine Lernfreigabe: " ..
        (
            RMS.FoodResolverSettings
                .learnedVerification
            and "AKTIV."
            or "DEAKTIVIERT."
        ),
        RMS.FoodResolverSettings
            .learnedVerification == true
    )

    local learningAvailable =
        type(RMS.IsLearnedFoodVerified)
            == "function"

    ShowChat(
        "Lernmechanismus verbunden: " ..
        (learningAvailable and "JA" or "NEIN"),
        learningAvailable
    )

    -- ====================================
    -- BESTAETIGTE LERNZUORDNUNGEN ZAEHLEN
    -- ====================================

    local confirmedCount = 0

    local learning =
        type(RMS.savedVariables) == "table"
        and RMS.savedVariables.foodLearning
        or nil

    if learningAvailable
        and type(learning) == "table" then

        for abilityId, entries
            in pairs(learning) do

            if type(entries) == "table" then

                for itemId, entry
                    in pairs(entries) do

                    if type(entry) == "table" then

                        local success, verified =
                            pcall(

                                RMS.IsLearnedFoodVerified,

                                abilityId,

                                itemId,

                                entry.itemLink

                            )

                        if success
                            and verified == true then

                            confirmedCount =
                                confirmedCount + 1

                        end

                    end

                end

            end

        end

    end

    ShowChat(
        "Bestätigte Lernzuordnungen: " ..
        tostring(confirmedCount),
        true
    )

    -- ====================================
    -- GESPEICHERTES SETUP PRUEFEN
    -- ====================================

    local setup =
        RMS.GetSetup(1)

    if not setup
        or type(setup.food) ~= "table"
        or not setup.food.name then

        ShowChat(
            "Speichertest: Kein Bufffood in Setup 1.",
            false
        )

        return

    end

    local food = setup.food

    ShowChat(
        "Gespeichertes Setup: " ..
        tostring(setup.name),
        true
    )

    ShowChat(
        "Gespeichertes Bufffood: " ..
        tostring(food.name),
        true
    )

    ShowChat(
        "Gespeicherte Effekt-ID: " ..
        tostring(food.abilityId),
        type(food.abilityId) == "number"
    )

    ShowChat(
        "Gespeicherte Gegenstands-ID: " ..
        tostring(food.itemId),
        type(food.itemId) == "number"
    )

    local linkValid =
        IsValidFoodItemLink(

            food.itemId,

            food.itemLink

        )

    ShowChat(
        "Gegenstandslink gültig: " ..
        (linkValid and "JA" or "NEIN"),
        linkValid
    )

    local verified =
        RMS.IsStoredFoodVerified(food)

    ShowChat(
        "Gespeicherte Zuordnung bestätigt: " ..
        (verified and "JA" or "NEIN"),
        verified
    )

    local item, count =
        RMS.FindStoredFoodItem(food)

    ShowChat(
        "ID-Rucksackbestand: " ..
        tostring(count or 0),
        item ~= nil
    )

    local learned =
        RMS.GetLearnedFoodItem(

            food.abilityId,

            food.itemId

        )

    if learned then

        ShowChat(
            "Gespeicherte Beobachtungen: " ..
            tostring(learned.observations),
            true
        )

        ShowChat(
            "Sichere Lernbeobachtungen: " ..
            tostring(learned.safeObservations or 0),
            true
        )

        local learnedVerified = false

        if learningAvailable then

            local success, result = pcall(

                RMS.IsLearnedFoodVerified,

                food.abilityId,

                food.itemId,

                food.itemLink

            )

            learnedVerified =
                success and result == true

        end

        ShowChat(
            "Lernzuordnung bestätigt: " ..
            (learnedVerified and "JA" or "NEIN"),
            learnedVerified
        )

    end

    local complete =
        linkValid and verified

    ShowChat(
        "FoodResolver-Speichertest: " ..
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
-- ========================================

EVENT_MANAGER:RegisterForEvent("RMS_FoodResolver_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodResolver_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(

        EVENT_NAMESPACE,

        EVENT_PLAYER_ACTIVATED,

        function()

            zo_callLater(

                function()

                    local success, errorMessage =
                        pcall(

                            RMS.RunFoodStorageTest

                        )

                    if not success then

                        ShowChat(
                            "FoodResolver Fehler: " ..
                            tostring(errorMessage),
                            false
                        )

                    end

                end,

                3500

            )

        end

    )
end)

-- ========================================
-- DATEIENDE
-- ========================================