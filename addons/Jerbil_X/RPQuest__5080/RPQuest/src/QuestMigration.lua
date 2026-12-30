-- Ref: docs/adr/0012-savedvars-account-wide-y-migracion-por-personaje.md
-- Ref: docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0024-pergaminos-desbloqueables-en-puntos-de-descubrimiento.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md
-- Ref: docs/adr/0027-savedvars-account-wide-aisladas-por-megaservidor.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.QuestMigration = {}
local QuestMigration = Addon.QuestMigration

-- Registry of sequential schema migrators keyed by source schemaVersion (vN -> vN+1).
-- A migrator may return `false, reason` to flag a breaking PREPARED quest with `needsMigration = true`.
QuestMigration.SCHEMA_MIGRATORS = QuestMigration.SCHEMA_MIGRATORS or {}

QuestMigration.SCHEMA_MIGRATORS[1] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    local modes = Addon.Constants and Addon.Constants.STEALTH_MODE
    local disabled = (modes and modes.DISABLED) or "disabled"
    local optional = (modes and modes.OPTIONAL) or "optional"
    local required = (modes and modes.REQUIRED) or "required"

    local mode = quest.stealthMode
    if mode ~= disabled and mode ~= optional and mode ~= required then
        quest.stealthMode = (quest.requireUndetected == true) and optional or disabled
    end
    quest.requireUndetected = nil
    return true
end

QuestMigration.SCHEMA_MIGRATORS[2] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    if quest.recommendHideMapAreas == nil then
        quest.recommendHideMapAreas = (quest.hideMapArea == true)
    end
    quest.hideMapArea = nil

    local defaultRad = (Addon.Constants and Addon.Constants.AREA_RADIUS and Addon.Constants.AREA_RADIUS.MEDIUM) or 0.039
    local qCenterX = quest.areaCenterX
    local qCenterY = quest.areaCenterY
    local qRadius = tonumber(quest.areaRadius)
    if not qRadius or qRadius <= 0 then
        qRadius = defaultRad
    end

    if type(quest.targets) == "table" then
        for _, target in ipairs(quest.targets) do
            if type(target) == "table" then
                if target.areaCenterX == nil and qCenterX ~= nil then
                    target.areaCenterX = qCenterX
                end
                if target.areaCenterY == nil and qCenterY ~= nil then
                    target.areaCenterY = qCenterY
                end
                if target.areaRadius == nil or (tonumber(target.areaRadius) or 0) <= 0 then
                    target.areaRadius = qRadius
                end
                if type(target.customMessage) ~= "string" then
                    target.customMessage = ""
                end
                if type(target.customMessageInLocation) ~= "string" then
                    target.customMessageInLocation = ""
                end
            end
        end
    end

    quest.areaCenterX = nil
    quest.areaCenterY = nil
    quest.areaRadius = nil
    return true
end

local VALID_LIFECYCLE = {
    draft = true,
    sent = true,
    received = true,
}

local VALID_RESOLUTION = {
    accepted = true,
    rejected = true,
    completed = true,
    failed = true,
}

local function HasSentIndicators(quest)
    return (type(quest.sentTo) == "string" and quest.sentTo ~= "")
        or type(quest.lastResult) == "table"
        or (type(quest.deliveries) == "table" and #quest.deliveries > 0)
end

QuestMigration.SCHEMA_MIGRATORS[3] = function(quest)
    if type(quest) ~= "table" then
        return true
    end

    local lifecycle = quest.lifecycle
    if VALID_LIFECYCLE[lifecycle] then
        if lifecycle == "draft" and HasSentIndicators(quest) then
            lifecycle = "sent"
        end
    elseif quest.role == "prepared" then
        lifecycle = HasSentIndicators(quest) and "sent" or "draft"
    else
        lifecycle = "received"
    end
    quest.lifecycle = lifecycle

    if lifecycle == "draft" or lifecycle == "sent" then
        quest.role = "prepared"
    else
        quest.role = "received"
    end

    if lifecycle == "draft" then
        quest.resolution = nil
    elseif lifecycle == "sent" then
        if not VALID_RESOLUTION[quest.resolution] then
            if type(quest.lastResult) == "table" then
                local lrStatus = quest.lastResult.status
                quest.resolution = VALID_RESOLUTION[lrStatus] and lrStatus or "completed"
            elseif type(quest.deliveries) == "table" and #quest.deliveries > 0 then
                local lastDelivery = quest.deliveries[#quest.deliveries]
                if type(lastDelivery) == "table" then
                    local dStatus = VALID_RESOLUTION[lastDelivery.status] and lastDelivery.status or "completed"
                    quest.resolution = dStatus
                    if quest.lastResult == nil then
                        quest.lastResult = lastDelivery
                    end
                else
                    quest.resolution = nil
                end
            else
                quest.resolution = nil
            end
        end
    else
        if quest.status == "offered" then
            quest.resolution = nil
        elseif quest.failed == true then
            quest.resolution = "failed"
        elseif quest.completed == true then
            quest.resolution = "completed"
        elseif not VALID_RESOLUTION[quest.resolution] then
            quest.resolution = "accepted"
        end
        quest.failureReported = (quest.failureReported == true)
    end

    return true
end

QuestMigration.SCHEMA_MIGRATORS[4] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    if type(quest.targets) == "table" then
        for _, target in ipairs(quest.targets) do
            if type(target) == "table" then
                if type(target.customMessage) ~= "string" then
                    target.customMessage = ""
                end
                if type(target.customMessageInLocation) ~= "string" then
                    target.customMessageInLocation = ""
                end
                local legacyOut = target.customMessageOutsideLocation
                if target.customMessage == "" and type(legacyOut) == "string" and legacyOut ~= "" then
                    target.customMessage = legacyOut
                end
                target.customMessageOutsideLocation = nil
            end
        end
    end
    return true
end

QuestMigration.SCHEMA_MIGRATORS[5] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    quest.sequentialDiscoveries = (quest.sequentialDiscoveries == true)
    if type(quest.discoveries) == "table" then
        for _, discovery in ipairs(quest.discoveries) do
            if type(discovery) == "table" then
                discovery.required = (discovery.required == true)
            end
        end
    end
    if type(quest.dialogues) == "table" then
        for _, dialogue in ipairs(quest.dialogues) do
            if type(dialogue) == "table" then
                dialogue.required = (dialogue.required == true)
                dialogue.executed = (dialogue.executed == true)
            end
        end
    end
    return true
end

QuestMigration.SCHEMA_MIGRATORS[6] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    quest.allowCoop = (quest.allowCoop == true)
    quest.isCoopCopy = (quest.isCoopCopy == true)
    return true
end

QuestMigration.SCHEMA_MIGRATORS[7] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    quest.parchmentEnabled = (quest.parchmentEnabled == true)
    local store = Addon.QuestDraftStore
    if store and store.NormalizeParchmentMedium then
        quest.parchmentMedium = store:NormalizeParchmentMedium(quest.parchmentMedium)
    elseif type(quest.parchmentMedium) ~= "string" or quest.parchmentMedium == "" then
        quest.parchmentMedium = "scroll"
    end
    return true
end

QuestMigration.SCHEMA_MIGRATORS[8] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    local store = Addon.QuestDraftStore
    if type(quest.dialogues) == "table" then
        for _, dialogue in ipairs(quest.dialogues) do
            if type(dialogue) == "table" then
                dialogue.parchmentEnabled = (dialogue.parchmentEnabled == true)
                dialogue.parchmentTitle = type(dialogue.parchmentTitle) == "string" and dialogue.parchmentTitle or ""
                dialogue.parchmentBody = type(dialogue.parchmentBody) == "string" and dialogue.parchmentBody or ""
                if store and store.NormalizeParchmentMedium then
                    dialogue.parchmentMedium = store:NormalizeParchmentMedium(dialogue.parchmentMedium)
                elseif type(dialogue.parchmentMedium) ~= "string" or dialogue.parchmentMedium == "" then
                    dialogue.parchmentMedium = "scroll"
                end
                dialogue.parchmentUnlocked = (dialogue.parchmentUnlocked == true)
            end
        end
    end
    return true
end

QuestMigration.SCHEMA_MIGRATORS[9] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    if type(quest.dialogues) == "table" then
        for _, dialogue in ipairs(quest.dialogues) do
            if type(dialogue) == "table" then
                dialogue.vampireAltEnabled = (dialogue.vampireAltEnabled == true)
                dialogue.vampireAltText = type(dialogue.vampireAltText) == "string" and dialogue.vampireAltText or ""
                dialogue.vampireAltUnlocked = (dialogue.vampireAltUnlocked == true)
            end
        end
    end
    return true
end

QuestMigration.SCHEMA_MIGRATORS[10] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    local store = Addon.QuestDraftStore
    if type(quest.discoveries) == "table" then
        for _, point in ipairs(quest.discoveries) do
            if type(point) == "table" then
                point.parchmentEnabled = (point.parchmentEnabled == true)
                point.parchmentTitle = type(point.parchmentTitle) == "string" and point.parchmentTitle or ""
                point.parchmentBody = type(point.parchmentBody) == "string" and point.parchmentBody or ""
                if store and store.NormalizeParchmentMedium then
                    point.parchmentMedium = store:NormalizeParchmentMedium(point.parchmentMedium)
                elseif type(point.parchmentMedium) ~= "string" or point.parchmentMedium == "" then
                    point.parchmentMedium = "scroll"
                end
                point.parchmentUnlocked = (point.parchmentUnlocked == true)
            end
        end
    end
    return true
end

QuestMigration.SCHEMA_MIGRATORS[11] = function(quest)
    if type(quest) ~= "table" then
        return true
    end
    Addon.QuestDraftStore:BackfillMapMetadata(quest)
    quest.flow = Addon.QuestDraftStore:NormalizeFlow(nil, quest.flow, quest.discoveries, quest.dialogues, quest.targets)
    return true
end

function QuestMigration:GetCurrentSchemaVersion()
    local schema = Addon.Constants and Addon.Constants.QUEST_SCHEMA
    return (schema and tonumber(schema.CURRENT_VERSION)) or 1
end

function QuestMigration:NeedsMigration(quest)
    return type(quest) == "table" and quest.needsMigration == true
end

function QuestMigration:MigrateQuestRecord(quest, options)
    if type(quest) ~= "table" then
        return quest, false
    end

    local targetVersion = (options and tonumber(options.targetVersion)) or self:GetCurrentSchemaVersion()
    local migrators = (options and type(options.migrators) == "table" and options.migrators) or self.SCHEMA_MIGRATORS

    local version = math.floor(tonumber(quest.schemaVersion) or 1)
    if version < 1 then
        version = 1
    end

    if quest.needsMigration == true and version >= targetVersion then
        quest.schemaVersion = version
        return quest, false, quest.migrationReason
    end

    local didMigrate = (quest.schemaVersion ~= version)
    while version < targetVersion do
        local migrator = migrators[version]
        if type(migrator) == "function" then
            local ok, reason = migrator(quest, options)
            if ok == false then
                quest.schemaVersion = version
                quest.needsMigration = true
                quest.migrationReason = (type(reason) == "string" and reason ~= "") and reason or nil
                return quest, false, quest.migrationReason
            end
        end
        version = version + 1
        quest.schemaVersion = version
        didMigrate = true
    end

    if type(quest.dialogues) == "table" then
        for _, dialogue in ipairs(quest.dialogues) do
            if type(dialogue) == "table" and dialogue.executed == true and dialogue.executedMethod == nil and dialogue.vampireAltUnlocked == true then
                dialogue.executedMethod = "feed"
            end
        end
    end

    quest.schemaVersion = version
    quest.needsMigration = nil
    quest.migrationReason = nil
    return quest, didMigrate
end

function QuestMigration:MigrateQuestList(quests, options)
    if type(quests) ~= "table" then
        return 0
    end
    local migratedCount = 0
    for _, quest in ipairs(quests) do
        if type(quest) == "table" then
            local _, didMigrate = self:MigrateQuestRecord(quest, options)
            if didMigrate then
                migratedCount = migratedCount + 1
            end
        end
    end
    return migratedCount
end

local function DeepCopyValue(val, seen)
    if type(val) ~= "table" then
        return val
    end
    seen = seen or {}
    if seen[val] then
        return seen[val]
    end
    local copy = {}
    seen[val] = copy
    for k, v in pairs(val) do
        copy[DeepCopyValue(k, seen)] = DeepCopyValue(v, seen)
    end
    return copy
end

local function IsDraftEmpty(draft)
    if type(draft) ~= "table" then
        return true
    end
    local hasText = (type(draft.title) == "string" and draft.title ~= "")
        or (type(draft.description) == "string" and draft.description ~= "")
        or (type(draft.clue) == "string" and draft.clue ~= "")
        or (type(draft.completionMessage) == "string" and draft.completionMessage ~= "")
    if hasText then
        return false
    end
    local hasLists = (type(draft.targets) == "table" and #draft.targets > 0)
        or (type(draft.discoveries) == "table" and #draft.discoveries > 0)
        or (type(draft.dialogues) == "table" and #draft.dialogues > 0)
    return not hasLists
end

local function IsCharacterBucket(charData)
    if type(charData) ~= "table" then
        return false
    end
    return type(charData.quests) == "table"
        or type(charData.ingestedMailIds) == "table"
        or type(charData.draft) == "table"
        or type(charData.settings) == "table"
end

-- Raw fields defined directly on the ZO_SavedVars proxy table bypass __newindex if assigned.
local SAVED_VARS_RESERVED_KEYS = {
    version = true,
    default = true,
    GetInterfaceForCharacter = true,
    ResetToDefaults = true,
}

-- Pre-#541 builds stored account-wide data under the shared "Default" profile; copy it once into the active
-- megaserver profile and leave the original untouched as a backup.
function QuestMigration:MigrateLegacyDefaultProfile(rawRoot, displayName, worldName, savedVars, svVersion)
    if type(displayName) ~= "string" or displayName == "" then
        error(string.format("RPQuest: MigrateLegacyDefaultProfile requires a non-empty displayName string, got %q", tostring(displayName)))
    end
    if type(worldName) ~= "string" or worldName == "" or worldName == "Default" then
        error(string.format("RPQuest: MigrateLegacyDefaultProfile requires a megaserver profile name, got %q", tostring(worldName)))
    end
    if type(savedVars) ~= "table" or type(svVersion) ~= "number" then
        error(string.format("RPQuest: MigrateLegacyDefaultProfile requires savedVars table and numeric svVersion, got %s / %s", type(savedVars), type(svVersion)))
    end
    if savedVars.migratedLegacyDefaultProfile then
        return false
    end

    local legacy = type(rawRoot) == "table"
        and type(rawRoot["Default"]) == "table"
        and type(rawRoot["Default"][displayName]) == "table"
        and rawRoot["Default"][displayName]["$AccountWide"]
    -- Mirrors ZO_SavedVars: data with a missing or older version would have been wiped on load.
    if type(legacy) ~= "table" or type(legacy.version) ~= "number" or legacy.version < svVersion then
        savedVars.migratedLegacyDefaultProfile = true
        return false
    end

    for key, value in pairs(legacy) do
        if not SAVED_VARS_RESERVED_KEYS[key] then
            savedVars[key] = DeepCopyValue(value)
        end
    end
    savedVars.migratedLegacyDefaultProfile = true
    return true
end

function QuestMigration:MigrateCharacterSavedVars(rawRoot, displayName, savedVars, currentCharId)
    if type(rawRoot) ~= "table" or type(displayName) ~= "string" or displayName == "" or type(savedVars) ~= "table" then
        return 0
    end
    local defaultProfile = rawRoot["Default"]
    if type(defaultProfile) ~= "table" then
        return 0
    end
    local accountRoot = defaultProfile[displayName]
    if type(accountRoot) ~= "table" then
        return 0
    end

    savedVars.nextId = tonumber(savedVars.nextId) or 1
    savedVars.quests = type(savedVars.quests) == "table" and savedVars.quests or {}
    savedVars.ingestedMailIds = type(savedVars.ingestedMailIds) == "table" and savedVars.ingestedMailIds or {}
    savedVars.migratedCharacterIds = type(savedVars.migratedCharacterIds) == "table" and savedVars.migratedCharacterIds or {}

    local usedIds = {}
    local maxId = 0
    for _, q in ipairs(savedVars.quests) do
        if type(q) == "table" and type(q.id) == "number" then
            usedIds[q.id] = true
            if q.id > maxId then
                maxId = q.id
            end
        end
    end
    if savedVars.nextId <= maxId then
        savedVars.nextId = maxId + 1
    end

    local charKeys = {}
    for charKey, charData in pairs(accountRoot) do
        if charKey ~= "$AccountWide" and not savedVars.migratedCharacterIds[charKey] and IsCharacterBucket(charData) then
            table.insert(charKeys, charKey)
        end
    end
    table.sort(charKeys, function(a, b)
        if currentCharId and a == currentCharId and b ~= currentCharId then
            return true
        end
        if currentCharId and b == currentCharId and a ~= currentCharId then
            return false
        end
        return tostring(a) < tostring(b)
    end)

    local migratedCount = 0
    for _, charKey in ipairs(charKeys) do
        local charData = accountRoot[charKey]
        local idMap = {}

        if type(charData.quests) == "table" then
            for _, srcQuest in ipairs(charData.quests) do
                if type(srcQuest) == "table" then
                    local cloned = DeepCopyValue(srcQuest)
                    local oldId = tonumber(cloned.id)
                    local newId = oldId
                    if not newId or newId < 1 or usedIds[newId] then
                        newId = savedVars.nextId
                        savedVars.nextId = newId + 1
                    elseif newId >= savedVars.nextId then
                        savedVars.nextId = newId + 1
                    end
                    cloned.id = newId
                    usedIds[newId] = true
                    if oldId then
                        idMap[oldId] = newId
                    end
                    table.insert(savedVars.quests, cloned)
                    migratedCount = migratedCount + 1
                end
            end
        end

        if type(charData.ingestedMailIds) == "table" then
            for mailKey, flag in pairs(charData.ingestedMailIds) do
                if flag then
                    savedVars.ingestedMailIds[mailKey] = true
                end
            end
        end

        if savedVars.activeQuestId == nil and charData.activeQuestId ~= nil then
            local activeNum = tonumber(charData.activeQuestId)
            savedVars.activeQuestId = (activeNum and idMap[activeNum]) or charData.activeQuestId
        end

        if not savedVars._migratedSettings and type(charData.settings) == "table" then
            savedVars.settings = type(savedVars.settings) == "table" and savedVars.settings or {}
            for k, v in pairs(charData.settings) do
                if v ~= nil then
                    savedVars.settings[k] = v
                end
            end
            savedVars._migratedSettings = true
        end

        if IsDraftEmpty(savedVars.draft) and type(charData.draft) == "table" and not IsDraftEmpty(charData.draft) then
            local clonedDraft = DeepCopyValue(charData.draft)
            local editId = tonumber(clonedDraft.editingQuestId)
            if editId and idMap[editId] then
                clonedDraft.editingQuestId = idMap[editId]
            end
            savedVars.draft = clonedDraft
        end

        savedVars.migratedCharacterIds[charKey] = true
    end

    return migratedCount
end
