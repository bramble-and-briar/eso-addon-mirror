local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION: 0.0.3
-- SCHRITT 22.8.2.2
-- SICHERE BUFFFOOD-NEUZUORDNUNG
-- ========================================

local EVENT_NAMESPACE =
    "RobusMatrixschrankFoodTarget"

RMS.FoodTargetSettings = {
    enabled = true,
    debugMode = false,
    schemaVersion = 2,
}

RMS.FoodTargetRuntime = {
    selected = false,
    setupIndex = nil,
    setupName = nil,
    raidName = nil,
    pageId = nil,
    characterId = nil,
    restored = false,
}

RMS.FoodConsumeSettings.testSetupIndex = nil

local OriginalSetFoodTarget =
    RMS.SetFoodTarget

local OriginalUpdateFoodConsumption =
    RMS.UpdateFoodConsumption

-- ========================================
-- CHAT
-- ========================================

local function ShowChat(message, success)
    if success
        and not RMS.FoodTargetSettings.debugMode then
        return
    end

    local color = success
        and "|c33FF33"
        or "|cFF5555"

    if type(d) == "function" then
        d(
            "|cFFD700[Robus´Matrixschrank]|r "
            .. color
            .. RMS.TranslateDisplay(tostring(message))
            .. "|r"
        )
    end
end

-- ========================================
-- CHARAKTER IDENTIFIZIEREN
-- ========================================

local function GetCharacterKey()
    if type(GetCurrentCharacterId)
        ~= "function" then
        return nil
    end

    local success, characterId =
        pcall(GetCurrentCharacterId)

    if not success
        or characterId == nil then
        return nil
    end

    local key = tostring(characterId)

    if key == "" or key == "0" then
        return nil
    end

    return key
end

-- ========================================
-- CHARAKTERSPEICHER
-- ========================================

local function GetStorage()
    if type(RMS.savedVariables)
        ~= "table" then
        return nil
    end

    if type(
        RMS.savedVariables.characterFoodTargets
    ) ~= "table" then
        RMS.savedVariables.characterFoodTargets = {}
    end

    return RMS.savedVariables.characterFoodTargets
end

-- ========================================
-- BUFFFOOD KOPIEREN
-- ========================================

local function CopyFood(food)
    if type(food) ~= "table" then
        return nil
    end

    return {
        name = food.name,
        abilityId = food.abilityId,
        itemId = food.itemId,
        itemLink = food.itemLink,
        itemName = food.itemName,
        itemVerified = food.itemVerified,
        itemMatchType = food.itemMatchType,
        itemResolvedAt = food.itemResolvedAt,
    }
end

-- ========================================
-- BUFFFOOD PRUEFEN
-- ========================================

local function ValidateFood(food)
    if type(food) ~= "table" then
        return false,
            "Bufffood-Daten fehlen."
    end

    if type(food.abilityId) ~= "number"
        or food.abilityId <= 0 then
        return false,
            "Ungültige Bufffood-Effekt-ID."
    end

    if type(food.itemId) ~= "number"
        or food.itemId <= 0 then
        return false,
            "Ungültige Bufffood-Gegenstands-ID."
    end

    if type(food.itemLink) ~= "string"
        or food.itemLink == "" then
        return false,
            "Bufffood-Gegenstandslink fehlt."
    end

    if type(RMS.IsStoredFoodVerified)
        ~= "function" then
        return false,
            "Bufffood-Prüfmodul fehlt."
    end

    local success, verified = pcall(
        RMS.IsStoredFoodVerified,
        food
    )

    if not success or verified ~= true then
        return false,
            "Bufffood-Zuordnung nicht bestätigt."
    end

    return true
end

-- ========================================
-- SEITENVERWALTUNG PRUEFEN
-- ========================================

local function IsPageSystemReady()
    return RMS.RaidIntegrationRuntime
        and RMS.RaidIntegrationRuntime.ready
        and RMS.RaidPageRuntime
        and RMS.RaidPageRuntime.ready
end

-- ========================================
-- SETUP EINDEUTIG IDENTIFIZIEREN
-- ========================================

local function GetSetupIdentity(index)
    if not IsPageSystemReady() then
        return nil
    end

    if type(index) ~= "number"
        or index < 1
        or index ~= math.floor(index) then
        return nil
    end

    local raidName =
        RMS.GetSelectedRaid()

    local page =
        RMS.GetSelectedRaidPage(raidName)

    local setup =
        RMS.GetSetup(index)

    if not page
        or type(page.id) ~= "number"
        or not setup
        or not page.setups
        or page.setups[index] ~= setup then
        return nil
    end

    return {
        raidName = raidName,
        pageId = page.id,
        setupIndex = index,
        setupName = setup.name,
        setup = setup,
    }
end

-- ========================================
-- GESPEICHERTES SETUP FINDEN
-- UNABHAENGIG VON DER AKTUELLEN AUSWAHL
-- ========================================

local function FindStoredSetup(target)
    if not IsPageSystemReady()
        or type(target) ~= "table"
        or type(target.raidName) ~= "string"
        or type(target.pageId) ~= "number"
        or type(target.setupIndex) ~= "number"
        or target.setupIndex < 1
        or target.setupIndex
            ~= math.floor(target.setupIndex) then
        return nil
    end

    local pages =
        RMS.GetRaidPages(target.raidName)

    if type(pages) ~= "table" then
        return nil
    end

    for _, page in ipairs(pages) do
        if page.id == target.pageId then
            return page.setups
                and page.setups[target.setupIndex]
        end
    end

    return nil
end

-- ========================================
-- BUFFFOOD IDENTITAET VERGLEICHEN
-- ========================================

local function IsSameFood(first, second)
    if type(first) ~= "table"
        or type(second) ~= "table" then
        return false
    end

    return first.abilityId == second.abilityId
        and first.itemId == second.itemId
        and first.itemLink == second.itemLink
end

-- ========================================
-- LAUFENDES ZIEL ZURUECKSETZEN
-- ========================================

local function ClearRuntimeTarget()
    local runtime =
        RMS.FoodConsumeRuntime

    if not runtime or runtime.busy then
        return false
    end

    if RMS.FoodSecuritySettings then
        RMS.FoodSecuritySettings.consumptionEnabled =
            false
    end

    runtime.targetFood = nil
    runtime.targetSetupName = nil

    runtime.lastState = nil
    runtime.lastCombatReminder = nil

    runtime.waitingForCombatEnd = false
    runtime.afterCombatPending = false

    local target =
        RMS.FoodTargetRuntime

    target.selected = false
    target.setupIndex = nil
    target.setupName = nil
    target.raidName = nil
    target.pageId = nil
    target.characterId = nil

    return true
end

-- ========================================
-- AKTUELLES ZIEL VOLLSTAENDIG ENTFERNEN
-- ========================================

function RMS.ClearAppliedFoodTarget()
    local storage = GetStorage()

    local characterId =
        GetCharacterKey()

    if not storage or not characterId then
        return false
    end

    if not ClearRuntimeTarget() then
        return false
    end

    storage[characterId] = nil

    return true
end

-- ========================================
-- BUFFFOOD-ZIEL DAUERHAFT SPEICHERN
-- ========================================

function RMS.SaveAppliedFoodTarget()
    local storage = GetStorage()

    local characterId =
        GetCharacterKey()

    local runtime =
        RMS.FoodConsumeRuntime

    local target =
        RMS.FoodTargetRuntime

    if not storage
        or not characterId
        or not runtime then
        return false,
            "Charakterspeicher nicht verfügbar."
    end

    if not target.selected then
        return false,
            "Kein Bufffood-Ziel ausgewählt."
    end

    local setup =
        FindStoredSetup(target)

    if not setup
        or not setup.foodSaved
        or not IsSameFood(
            setup.food,
            runtime.targetFood
        ) then
        return false,
            "Bufffood-Setup nicht eindeutig."
    end

    local valid, reason =
        ValidateFood(runtime.targetFood)

    if not valid then
        return false, reason
    end

    storage[characterId] = {
        schemaVersion =
            RMS.FoodTargetSettings.schemaVersion,

        characterId = characterId,

        characterName =
            GetUnitName("player"),

        raidName = target.raidName,
        pageId = target.pageId,

        setupIndex = target.setupIndex,
        setupName = setup.name,

        food = CopyFood(runtime.targetFood),

        savedAt = GetTimeStamp(),
    }

    target.characterId = characterId

    ShowChat(
        "Bufffood-Ziel dauerhaft gespeichert.",
        true
    )

    return true
end

-- ========================================
-- ALTE ZIELE SICHER BEHANDELN
-- ========================================

local function ArchiveLegacyTarget(
    characterId,
    target
)
    local saved =
        RMS.savedVariables

    if type(saved.legacyCharacterFoodTargets)
        ~= "table" then
        saved.legacyCharacterFoodTargets = {}
    end

    saved.legacyCharacterFoodTargets[characterId] =
        target
end

-- ========================================
-- BUFFFOOD-ZIEL WIEDERHERSTELLEN
-- ========================================

function RMS.RestoreAppliedFoodTarget()
    if not IsPageSystemReady() then
        return false,
            "Seitenverwaltung nicht bereit."
    end

    local storage = GetStorage()

    local characterId =
        GetCharacterKey()

    if not storage or not characterId then
        return false,
            "Charakterspeicher nicht verfügbar."
    end

    if not ClearRuntimeTarget() then
        return false,
            "Bufffood-Einnahme läuft bereits."
    end

    local savedTarget =
        storage[characterId]

    if type(savedTarget) ~= "table" then
        return true
    end

    -- Alte Ziele besitzen keine Seiten-ID.
    -- Keine automatische Zuordnung erraten.

    if savedTarget.schemaVersion == 1 then
        ArchiveLegacyTarget(
            characterId,
            savedTarget
        )

        storage[characterId] = nil

        ShowChat(
            "Bitte dein gewünschtes Setup einmal anwenden, "
            .. "um das Bufffood-Ziel neu zuzuordnen.",
            false
        )

        return true
    end

    if savedTarget.schemaVersion
        ~= RMS.FoodTargetSettings.schemaVersion
        or savedTarget.characterId
            ~= characterId then
        return false,
            "Ungültige gespeicherte Zieldaten."
    end

    local setup =
        FindStoredSetup(savedTarget)

    if not setup
        or not setup.foodSaved
        or not IsSameFood(
            setup.food,
            savedTarget.food
        ) then
        storage[characterId] = nil
        return true
    end

    local valid, reason =
        ValidateFood(savedTarget.food)

    if not valid then
        return false, reason
    end

    local runtime =
        RMS.FoodConsumeRuntime

    runtime.targetFood =
        CopyFood(savedTarget.food)

    runtime.targetSetupName =
        setup.name

    runtime.lastState = nil
    runtime.lastCombatReminder = nil

    runtime.waitingForCombatEnd = false
    runtime.afterCombatPending = false

    local target =
        RMS.FoodTargetRuntime

    target.selected = true

    target.characterId = characterId

    target.raidName =
        savedTarget.raidName

    target.pageId =
        savedTarget.pageId

    target.setupIndex =
        savedTarget.setupIndex

    target.setupName =
        setup.name

    ShowChat(
        "Bufffood-Ziel wiederhergestellt.",
        true
    )

    return true
end

-- ========================================
-- TESTAUSWAHL ABFANGEN
-- ========================================

function RMS.SetFoodTarget(index)
    if index == nil then
        return true
    end

    return OriginalSetFoodTarget(index)
end

-- ========================================
-- BUFFFOOD AUS SETUP UEBERNEHMEN
-- ========================================

function RMS.SelectAppliedFoodTarget(index)
    if not RMS.FoodTargetSettings.enabled then
        return false,
            "Bufffood-Zielauswahl deaktiviert."
    end

    local runtime =
        RMS.FoodConsumeRuntime

    if not runtime or runtime.busy then
        return false,
            "Bufffood-Einnahme läuft bereits."
    end

    if IsUnitInCombat("player")
        or IsUnitDead("player") then
        return false,
            "Bufffood-Zielwechsel derzeit nicht möglich."
    end

    local identity =
        GetSetupIdentity(index)

    if not identity then
        return false,
            "Setup nicht eindeutig zugeordnet."
    end

    if not GetStorage()
        or not GetCharacterKey() then
        return false,
            "Charakterspeicher nicht verfügbar."
    end

    if not RMS.ClearAppliedFoodTarget() then
        return false,
            "Altes Bufffood-Ziel konnte nicht gelöscht werden."
    end

    local setup =
        identity.setup

    if not setup.foodSaved then
        return false,
            "Kein Bufffood gespeichert."
    end

    local valid, reason =
        ValidateFood(setup.food)

    if not valid and type(setup.food) == "table"
        and not setup.food.itemId
        and type(RMS.ResolveFoodItem) == "function" then
        -- Retry inventory resolution without changing the saved setup on failure.
        local ok, resolved = pcall(RMS.ResolveFoodItem, setup.food)
        if ok and type(resolved) == "table" and resolved.verified == true then
            local candidate = {}
            for key, value in pairs(setup.food) do candidate[key] = value end
            candidate.itemId = resolved.itemId
            candidate.itemLink = resolved.itemLink
            candidate.itemName = resolved.name
            candidate.itemVerified = resolved.verified
            candidate.itemMatchType = resolved.matchType
            candidate.itemObservations = resolved.observations
            candidate.itemSafeObservations = resolved.safeObservations
            candidate.itemResolvedAt = GetTimeStamp()
            if ValidateFood(candidate) then
                setup.food = candidate
                valid = true
            end
        end
    end

    if not valid then
        -- An active effect can be verified without a verified inventory item.
        -- Never grant consumption permission or persist an unverified target.
        local food = setup.food
        if type(food) == "table"
            and type(food.abilityId) == "number"
            and food.abilityId > 0
            and type(RMS.GetActiveFoodBuff) == "function" then
            local ok, active, readable = pcall(RMS.GetActiveFoodBuff)
            if ok and readable == true and type(active) == "table"
                and RMS.IsActiveFoodItemMatching(active, food)
                and type(active.remaining) == "number"
                and active.remaining > 0 then
                return true, "Bufffood bereits aktiv. Automatische Einnahme nicht freigegeben."
            end
        end
        return false, reason
    end

    local success, errorMessage =
        OriginalSetFoodTarget(index)

    if success ~= true then
        ClearRuntimeTarget()
        return false, errorMessage
    end

    local target =
        RMS.FoodTargetRuntime

    target.selected = true

    target.setupIndex =
        identity.setupIndex

    target.setupName =
        identity.setupName

    target.raidName =
        identity.raidName

    target.pageId =
        identity.pageId

    target.characterId =
        GetCharacterKey()

    local saved, saveError =
        RMS.SaveAppliedFoodTarget()

    if not saved then
        ClearRuntimeTarget()
        return false, saveError
    end

    return true
end

-- ========================================
-- EINDEUTIGER ZIELVERGLEICH
-- ========================================

local function MatchesSetup(
    target,
    raidName,
    pageId,
    setupIndex
)
    return type(target) == "table"
        and target.raidName == raidName
        and target.pageId == pageId
        and target.setupIndex == setupIndex
end

-- ========================================
-- BUFFFOOD-ZIELE EINES SETUPS ENTFERNEN
-- ========================================

function RMS.ClearFoodTargetsForSetup(
    raidName,
    pageId,
    setupIndex
)
    if not IsPageSystemReady() then
        return false
    end

    if type(raidName) ~= "string"
        or type(pageId) ~= "number"
        or type(setupIndex) ~= "number" then
        return false
    end

    local runtime =
        RMS.FoodConsumeRuntime

    if not runtime or runtime.busy then
        return false
    end

    local storage = GetStorage()

    local characterId =
        GetCharacterKey()

    if not storage or not characterId then
        return false
    end

    local target =
        RMS.FoodTargetRuntime

    if target.selected
        and MatchesSetup(
            target,
            raidName,
            pageId,
            setupIndex
        ) then
        if not RMS.ClearAppliedFoodTarget() then
            return false
        end
    end

    local matchingCharacters = {}

    for key, savedTarget in pairs(storage) do
        if type(savedTarget) == "table"
            and savedTarget.schemaVersion == 2
            and MatchesSetup(
                savedTarget,
                raidName,
                pageId,
                setupIndex
            ) then
            matchingCharacters[
                #matchingCharacters + 1
            ] = key
        end
    end

    for _, key in ipairs(
        matchingCharacters
    ) do
        storage[key] = nil
    end

    return true
end

-- ========================================
-- SICHERE BUFFFOOD-NEUZUORDNUNG
-- BEI SETUP-LOESCHUNG
-- SCHRITT 22.8.2.2
-- ========================================

-- Unmittelbar vor table.remove aufrufen.
-- Nur bei Rueckgabewert true darf das
-- Setup anschliessend entfernt werden.
-- Kein zeitversetzter Aufruf.

function RMS.ReindexFoodTargetsAfterSetupDeletion(
    raidName,
    pageId,
    setupIndex
)
    if not IsPageSystemReady() then
        return false,
            "Seitenverwaltung nicht bereit."
    end

    if type(raidName) ~= "string"
        or raidName == ""
        or type(pageId) ~= "number"
        or type(setupIndex) ~= "number"
        or setupIndex < 1
        or setupIndex ~= math.floor(setupIndex) then
        return false,
            "Ungültige Setup-Zuordnung."
    end

    local runtime =
        RMS.FoodConsumeRuntime

    if not runtime or runtime.busy then
        return false,
            "Bufffood-Einnahme läuft bereits."
    end

    local storage = GetStorage()

    local characterId =
        GetCharacterKey()

    if not storage or not characterId then
        return false,
            "Charakterspeicher nicht verfügbar."
    end

    local deletedSetup = FindStoredSetup({
        raidName = raidName,
        pageId = pageId,
        setupIndex = setupIndex,
    })

    if not deletedSetup then
        return false,
            "Zu löschendes Setup nicht gefunden."
    end

    local target =
        RMS.FoodTargetRuntime

    local function MatchesPage(entry)
        return type(entry) == "table"
            and entry.raidName == raidName
            and entry.pageId == pageId
    end

    local function IsValidIndex(index)
        return type(index) == "number"
            and index >= 1
            and index == math.floor(index)
    end

    local removeCharacters = {}
    local shiftCharacters = {}

    -- Alle gespeicherten Charaktere pruefen.
    -- Andere Raids und Seiten nicht veraendern.

    for key, savedTarget in pairs(storage) do
        if MatchesPage(savedTarget)
            and savedTarget.schemaVersion
                == RMS.FoodTargetSettings.schemaVersion then

            if not IsValidIndex(savedTarget.setupIndex) then
                return false,
                    "Ungültiger gespeicherter Setup-Index."
            end

            if savedTarget.setupIndex == setupIndex then
                removeCharacters[
                    #removeCharacters + 1
                ] = key

            elseif savedTarget.setupIndex > setupIndex then
                local storedSetup =
                    FindStoredSetup(savedTarget)

                if not storedSetup
                    or not storedSetup.foodSaved
                    or not IsSameFood(
                        storedSetup.food,
                        savedTarget.food
                    ) then
                    return false,
                        "Bufffood-Ziel nicht eindeutig zugeordnet."
                end

                shiftCharacters[
                    #shiftCharacters + 1
                ] = key
            end
        end
    end

    -- Aktuelles Laufzeitziel vorab pruefen.

    local clearActiveTarget = false
    local shiftActiveTarget = false

    if target.selected and MatchesPage(target) then
        if target.characterId ~= characterId
            or not IsValidIndex(target.setupIndex) then
            return false,
                "Aktives Bufffood-Ziel nicht eindeutig."
        end

        if target.setupIndex == setupIndex then
            clearActiveTarget = true

        elseif target.setupIndex > setupIndex then
            local activeSetup =
                FindStoredSetup(target)

            if not activeSetup
                or not activeSetup.foodSaved
                or not IsSameFood(
                    activeSetup.food,
                    runtime.targetFood
                ) then
                return false,
                    "Aktives Bufffood-Ziel nicht eindeutig."
            end

            shiftActiveTarget = true
        end
    end

    -- Erst nach erfolgreicher Pruefung
    -- gespeicherte Ziele veraendern.

    if clearActiveTarget then
        if not ClearRuntimeTarget() then
            return false,
                "Aktives Bufffood-Ziel konnte nicht entfernt werden."
        end
    end

    -- Ziele des geloeschten Setups entfernen.

    for _, key in ipairs(removeCharacters) do
        storage[key] = nil
    end

    -- Nachfolgende Setup-Indizes korrigieren.

    for _, key in ipairs(shiftCharacters) do
        local savedTarget = storage[key]

        savedTarget.setupIndex =
            savedTarget.setupIndex - 1
    end

    -- Aktuelles Laufzeitziel korrigieren.
    -- Bufffood und Automatik bleiben erhalten.

    if shiftActiveTarget then
        target.setupIndex =
            target.setupIndex - 1
    end

    -- Bereits aktive Bufffood-Effekte
    -- werden nicht entfernt.

    return true
end

-- ========================================
-- BUFFFOOD UEBERWACHUNG
-- ========================================

function RMS.UpdateFoodConsumption()
    if not RMS.FoodTargetSettings.enabled then
        return
    end

    local target =
        RMS.FoodTargetRuntime

    if not target.selected then
        return
    end

    if target.characterId
        ~= GetCharacterKey() then
        return
    end

    local runtime =
        RMS.FoodConsumeRuntime

    if not runtime then
        return
    end

    if not runtime.busy then
        local setup =
            FindStoredSetup(target)

        if not setup
            or not setup.foodSaved
            or not IsSameFood(
                setup.food,
                runtime.targetFood
            ) then
            RMS.ClearAppliedFoodTarget()
            return
        end
    end

    return OriginalUpdateFoodConsumption()
end

-- ========================================
-- WIEDERHERSTELLUNG BEIM SPIELSTART
-- ========================================

local function RestoreWhenReady(attempt)
    if RMS.FoodTargetRuntime.restored then
        return
    end

    if not IsPageSystemReady() then
        if attempt < 20 then
            zo_callLater(
                function()
                    RestoreWhenReady(
                        attempt + 1
                    )
                end,
                500
            )
        else
            ShowChat(
                "Bufffood-Ziel nicht wiederhergestellt: "
                .. "Seitenverwaltung nicht bereit.",
                false
            )
        end

        return
    end

    local success, result, reason = pcall(
        RMS.RestoreAppliedFoodTarget
    )

    if not success then
        ShowChat(
            "Bufffood-Speicherfehler: "
            .. tostring(result),
            false
        )
        return
    end

    if result ~= true then
        ShowChat(
            "Bufffood-Ziel nicht wiederhergestellt: "
            .. tostring(reason),
            false
        )
        return
    end

    RMS.FoodTargetRuntime.restored = true
end

EVENT_MANAGER:RegisterForEvent("RMS_FoodTarget_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_FoodTarget_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(
        EVENT_NAMESPACE,
        EVENT_PLAYER_ACTIVATED,
        function()
            RestoreWhenReady(1)
        end
    )
end)

-- ========================================
-- DATEIENDE
-- ========================================