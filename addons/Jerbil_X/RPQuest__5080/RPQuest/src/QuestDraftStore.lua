-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0002-modelo-de-dominio-captura-y-codec-de-comparticion.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0005-separacion-misiones-preparacion-y-juego.md
-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.QuestDraftStore = {}
local QuestDraftStore = Addon.QuestDraftStore
local QuestFlow = Addon.QuestFlow

function QuestDraftStore:NormalizeFlow(_repo, flow, discoveries, dialogues, targets)
    return QuestFlow:NormalizeFlow(flow, discoveries, dialogues, targets)
end

function QuestDraftStore:CloneFlowList(_repo, flow, discoveries, dialogues, targets)
    return QuestFlow:CloneFlowList(flow, discoveries, dialogues, targets)
end

function QuestDraftStore:MoveDraftFlowStep(repo, flowIndex, delta, silent)
    return QuestFlow:MoveDraftFlowStep(repo, flowIndex, delta, silent)
end

function QuestDraftStore:BackfillMapMetadata(container)
    return QuestFlow:BackfillMapMetadata(container)
end

function QuestDraftStore:RecalculateDraftMapLocation(draft)
    return QuestFlow:RecalculateDraftMapLocation(draft)
end

local function ResolvePoiFingerprint(poiIndex, masterPoiCompleted)
    local pIdx = math.floor(tonumber(poiIndex) or 0)
    if pIdx <= 0 then
        return nil, nil
    end
    return pIdx, (masterPoiCompleted == true)
end

function QuestDraftStore:NormalizeStealthMode(value, legacyBool)
    local modes = Addon.Constants and Addon.Constants.STEALTH_MODE
    local disabled = (modes and modes.DISABLED) or "disabled"
    local optional = (modes and modes.OPTIONAL) or "optional"
    local required = (modes and modes.REQUIRED) or "required"
    if value == disabled or value == optional or value == required then
        return value
    end
    if type(value) == "boolean" then
        return value and optional or disabled
    end
    if legacyBool == true then
        return optional
    end
    return disabled
end

function QuestDraftStore:GetQuestIconEntry(iconId)
    if type(iconId) ~= "string" or iconId == "" then
        return nil
    end
    local catalog = Addon.Constants and Addon.Constants.QUEST_ICONS
    if type(catalog) ~= "table" then
        return nil
    end
    for _, entry in ipairs(catalog) do
        if entry.id == iconId then
            return entry
        end
    end
    return nil
end

function QuestDraftStore:NormalizeQuestIcon(value)
    if type(value) ~= "string" or value == "" or value == "none" then
        return nil
    end
    local entry = self:GetQuestIconEntry(value)
    return entry and entry.id or nil
end

function QuestDraftStore:GetQuestIconTexture(iconId)
    local entry = self:GetQuestIconEntry(iconId)
    return entry and entry.texture or nil
end

function QuestDraftStore:GetParchmentMediumEntry(mediumId)
    if type(mediumId) ~= "string" or mediumId == "" then
        return nil
    end
    local catalog = Addon.Constants and Addon.Constants.PARCHMENT_MEDIUMS
    if type(catalog) ~= "table" then
        return nil
    end
    for _, entry in ipairs(catalog) do
        if entry.id == mediumId then
            return entry
        end
    end
    return nil
end

function QuestDraftStore:NormalizeParchmentMedium(value)
    local entry = self:GetParchmentMediumEntry(value)
    if entry then
        return entry.id
    end
    local catalog = Addon.Constants and Addon.Constants.PARCHMENT_MEDIUMS
    return (catalog and catalog[1] and catalog[1].id) or "scroll"
end

function QuestDraftStore:GetParchmentMediumWireId(mediumId)
    local entry = self:GetParchmentMediumEntry(mediumId)
    if entry and entry.wireId then
        return entry.wireId
    end
    local catalog = Addon.Constants and Addon.Constants.PARCHMENT_MEDIUMS
    return (catalog and catalog[1] and catalog[1].wireId) or 1
end

function QuestDraftStore:ResolveParchmentMediumByWireId(wireId)
    local num = tonumber(wireId)
    local catalog = Addon.Constants and Addon.Constants.PARCHMENT_MEDIUMS
    if num and type(catalog) == "table" then
        for _, entry in ipairs(catalog) do
            if entry.wireId == num then
                return entry.id
            end
        end
    end
    return self:NormalizeParchmentMedium(nil)
end

function QuestDraftStore:GetParchmentMediumConstant(mediumId)
    local entry = self:GetParchmentMediumEntry(mediumId)
    if entry and entry.medium ~= nil then
        return entry.medium
    end
    local catalog = Addon.Constants and Addon.Constants.PARCHMENT_MEDIUMS
    return (catalog and catalog[1] and catalog[1].medium) or BOOK_MEDIUM_SCROLL
end

function QuestDraftStore:CreateDefaultDraft()
    return {
        editingQuestId = nil,
        title = "",
        description = "",
        icon = nil,
        recipientAccount = "",
        recipientCharacterName = "",
        senderCharacterName = "",
        clue = "",
        completionMessage = "",
        targets = {},
        discoveries = {},
        dialogues = {},
        flow = {},
        sequentialDiscoveries = false,
        discoveryRadius = Addon.Constants.DISCOVERY_RADIUS.MEDIUM,
        discoveryMessage = "",
        lastCapturedDisplay = nil,
        mapId = 0,
        mapType = nil,
        zoneId = 0,
        mapName = "",
        targetX = nil,
        targetY = nil,
        areaCenterX = nil,
        areaCenterY = nil,
        areaRadius = Addon.Constants.AREA_RADIUS.MEDIUM,
        recommendHideMapAreas = true,
        allowCoop = false,
        parchmentEnabled = false,
        parchmentMedium = "scroll",
        stealthMode = Addon.Constants.STEALTH_MODE.DISABLED,
    }
end

function QuestDraftStore:EnsureDraft(draft)
    if not draft then
        return self:CreateDefaultDraft()
    end
    draft.targets = draft.targets or {}
    draft.discoveries = draft.discoveries or {}
    draft.dialogues = draft.dialogues or {}
    draft.sequentialDiscoveries = (draft.sequentialDiscoveries == true)
    draft.allowCoop = (draft.allowCoop == true)
    draft.parchmentEnabled = (draft.parchmentEnabled == true)
    draft.parchmentMedium = self:NormalizeParchmentMedium(draft.parchmentMedium)
    for _, d in ipairs(draft.discoveries) do
        if type(d) == "table" then
            d.required = (d.required == true)
        end
    end
    for _, dlg in ipairs(draft.dialogues) do
        if type(dlg) == "table" then
            dlg.required = (dlg.required == true)
            dlg.executed = false
            dlg.vampireAltEnabled = (dlg.vampireAltEnabled == true)
            dlg.vampireAltText = type(dlg.vampireAltText) == "string" and dlg.vampireAltText or ""
            dlg.vampireAltUnlocked = false
            if type(dlg.announcementMessage) ~= "string" then
                dlg.announcementMessage = nil
            end
        end
    end
    if draft.recommendHideMapAreas == nil then
        if draft.hideMapArea ~= nil then
            draft.recommendHideMapAreas = (draft.hideMapArea == true)
        else
            draft.recommendHideMapAreas = true
        end
    end
    draft.hideMapArea = nil
    draft.stealthMode = self:NormalizeStealthMode(draft.stealthMode, draft.requireUndetected)
    draft.requireUndetected = nil
    draft.icon = self:NormalizeQuestIcon(draft.icon)
    self:BackfillMapMetadata(draft)
    QuestFlow:SyncDraftFlow(draft)
    return draft
end

local function NormalizeExecutedMethod(method, vampireAltUnlocked)
    if method == "dialogue" or method == "feed" or method == "mesmerize" then
        return method
    end
    if vampireAltUnlocked then
        return "feed"
    end
    return nil
end

function QuestDraftStore:CloneDialoguesList(dialogues, fallbackClue, preserveExecuted)
    local out = {}
    if type(dialogues) ~= "table" then return out end
    local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
    local fallback = type(fallbackClue) == "string" and fallbackClue or ""
    for _, d in ipairs(dialogues) do
        if #out >= maxNpcs then break end
        if type(d) == "table" and type(d.npcName) == "string" and d.npcName ~= "" then
            local cleanName = Addon.QuestRepository:NormalizeName(d.npcName)
            if cleanName ~= "" then
                local dPoi, dPoiDone = ResolvePoiFingerprint(d.poiIndex, d.masterPoiCompleted)
                table.insert(out, {
                    npcName = cleanName,
                    zoneId = math.floor(tonumber(d.zoneId) or 0),
                    mapId = QuestFlow:NormalizeMapId(d.mapId),
                    mapName = (type(d.mapName) == "string" and d.mapName ~= "") and d.mapName or nil,
                    x = QuestFlow:NormalizeMapCoord(d.x),
                    y = QuestFlow:NormalizeMapCoord(d.y),
                    clue = type(d.clue) == "string" and d.clue or fallback,
                    response = type(d.response) == "string" and d.response or "",
                    announcementMessage = type(d.announcementMessage) == "string" and d.announcementMessage or nil,
                    required = (d.required == true),
                    executed = preserveExecuted and (d.executed == true) or false,
                    executedMethod = preserveExecuted and NormalizeExecutedMethod(d.executedMethod, d.executed == true and d.vampireAltUnlocked == true) or nil,
                    parchmentEnabled = (d.parchmentEnabled == true),
                    parchmentTitle = type(d.parchmentTitle) == "string" and d.parchmentTitle or "",
                    parchmentBody = type(d.parchmentBody) == "string" and d.parchmentBody or "",
                    parchmentMedium = self:NormalizeParchmentMedium(d.parchmentMedium),
                    parchmentUnlocked = preserveExecuted and (d.parchmentUnlocked == true) or false,
                    vampireAltEnabled = (d.vampireAltEnabled == true),
                    vampireAltText = type(d.vampireAltText) == "string" and d.vampireAltText or "",
                    vampireAltUnlocked = preserveExecuted and (d.vampireAltUnlocked == true) or false,
                    poiIndex = dPoi,
                    masterPoiCompleted = dPoiDone,
                })
            end
        end
    end
    return out
end

function QuestDraftStore:CloneDiscoveriesList(discoveries, preserveDiscovered)
    local out = {}
    if type(discoveries) ~= "table" then return out end
    local defaultRad = Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    for _, d in ipairs(discoveries) do
        if type(d) == "table" and d.worldX and d.worldZ then
            local dPoi, dPoiDone = ResolvePoiFingerprint(d.poiIndex, d.masterPoiCompleted)
            table.insert(out, {
                zoneId = math.floor(tonumber(d.zoneId) or 0),
                worldX = tonumber(d.worldX) or 0,
                worldY = tonumber(d.worldY) or 0,
                worldZ = tonumber(d.worldZ) or 0,
                mapId = math.floor(tonumber(d.mapId) or 0),
                mapName = type(d.mapName) == "string" and d.mapName or "",
                x = tonumber(d.x),
                y = tonumber(d.y),
                radius = math.max(100, math.floor(tonumber(d.radius) or defaultRad)),
                message = type(d.message) == "string" and d.message or "",
                required = (d.required == true),
                discovered = preserveDiscovered and (d.discovered == true) or false,
                parchmentEnabled = (d.parchmentEnabled == true),
                parchmentTitle = type(d.parchmentTitle) == "string" and d.parchmentTitle or "",
                parchmentBody = type(d.parchmentBody) == "string" and d.parchmentBody or "",
                parchmentMedium = self:NormalizeParchmentMedium(d.parchmentMedium),
                parchmentUnlocked = preserveDiscovered and (d.parchmentUnlocked == true) or false,
                poiIndex = dPoi,
                masterPoiCompleted = dPoiDone,
            })
        end
    end
    return out
end

function QuestDraftStore:CloneTargetsList(targets, existingTargetsByName)
    local out = {}
    if type(targets) ~= "table" then return out end
    local defaultRad = Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    for _, t in ipairs(targets) do
        if type(t) == "table" and type(t.name) == "string" and t.name ~= "" then
            local req = math.max(1, math.floor(tonumber(t.requiredCount) or 1))
            local cur = math.max(0, math.floor(tonumber(t.currentCount) or 0))
            if existingTargetsByName and existingTargetsByName[t.name:lower()] ~= nil then
                cur = math.min(req, existingTargetsByName[t.name:lower()])
            end
            local hasLoc = (t.worldX ~= nil and t.worldZ ~= nil)
            local tAreaRad = tonumber(t.areaRadius)
            local tMapId = QuestFlow:NormalizeMapId(t.mapId)
            local tMapZoneId = QuestFlow:NormalizeMapId(t.mapZoneId)
            local tMapName = type(t.mapName) == "string" and t.mapName ~= "" and t.mapName or nil
            local tPoi, tPoiDone = ResolvePoiFingerprint(t.poiIndex, t.masterPoiCompleted)
            table.insert(out, {
                name = t.name,
                currentCount = cur,
                requiredCount = req,
                targetX = t.targetX,
                targetY = t.targetY,
                mapId = tMapId,
                mapZoneId = tMapZoneId,
                zoneId = hasLoc and math.floor(tonumber(t.zoneId) or 0) or nil,
                mapName = tMapName,
                areaCenterX = tonumber(t.areaCenterX),
                areaCenterY = tonumber(t.areaCenterY),
                areaRadius = (tAreaRad and tAreaRad > 0) and tAreaRad or nil,
                worldX = hasLoc and tonumber(t.worldX) or nil,
                worldZ = hasLoc and tonumber(t.worldZ) or nil,
                radius = hasLoc and math.max(100, math.floor(tonumber(t.radius) or defaultRad)) or nil,
                locationRequired = hasLoc and (t.locationRequired == true) or false,
                optional = (t.optional == true),
                isPlayer = (t.isPlayer == true),
                customMessage = type(t.customMessage) == "string" and t.customMessage or "",
                customMessageInLocation = type(t.customMessageInLocation) == "string" and t.customMessageInLocation or "",
                poiIndex = tPoi,
                masterPoiCompleted = tPoiDone,
            })
        end
    end
    return out
end

function QuestDraftStore:GetDraft(repo)
    if not repo.savedVars then
        repo:Initialize()
    end
    repo.savedVars.draft = self:EnsureDraft(repo.savedVars.draft)
    return repo.savedVars.draft
end

function QuestDraftStore:ResetDraft(repo)
    if not repo.savedVars then
        repo:Initialize()
    end
    repo.savedVars.draft = self:CreateDefaultDraft()
    repo:NotifyListeners("DRAFT_UPDATED", repo.savedVars.draft)
    return repo.savedVars.draft
end

function QuestDraftStore:ClearDraftTargets(repo)
    local draft = self:GetDraft(repo)
    draft.targets = {}
    draft.flow = QuestFlow:ClearFlowKind(draft.flow, "target")
    draft.lastCapturedDisplay = nil
    draft.targetX = nil
    draft.targetY = nil
    draft.worldX = nil
    draft.worldY = nil
    draft.worldZ = nil
    draft.areaCenterX = nil
    draft.areaCenterY = nil
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

local function RecalculateDraftTargetCentroid(draft)
    local sumX, sumY, countCoords = 0, 0, 0
    for _, entry in ipairs(draft.targets or {}) do
        if entry.targetX and entry.targetY then
            sumX = sumX + entry.targetX
            sumY = sumY + entry.targetY
            countCoords = countCoords + 1
        end
    end
    if countCoords > 0 then
        draft.targetX = sumX / countCoords
        draft.targetY = sumY / countCoords
        local firstTarget = draft.targets[1]
        draft.areaCenterX = firstTarget and firstTarget.areaCenterX or draft.areaCenterX
        draft.areaCenterY = firstTarget and firstTarget.areaCenterY or draft.areaCenterY
    else
        draft.targetX = nil
        draft.targetY = nil
        draft.worldX = nil
        draft.worldY = nil
        draft.worldZ = nil
        draft.areaCenterX = nil
        draft.areaCenterY = nil
    end
end

function QuestDraftStore:RemoveDraftTarget(repo, index)
    local draft = self:GetDraft(repo)
    if not draft.targets or not draft.targets[index] then
        return nil
    end
    table.remove(draft.targets, index)
    draft.flow = QuestFlow:RemoveFlowEntity(draft.flow, "target", index)
    if #draft.targets == 0 then
        draft.lastCapturedDisplay = nil
        RecalculateDraftTargetCentroid(draft)
    else
        draft.lastCapturedDisplay = repo:FormatTargetEntry(draft.targets[#draft.targets])
        RecalculateDraftTargetCentroid(draft)
    end
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

function QuestDraftStore:AddDraftDiscoveryPoint(repo, data)
    if type(data) ~= "table" or not data.worldX or not data.worldZ then
        return nil
    end
    local draft = self:GetDraft(repo)
    draft.discoveries = draft.discoveries or {}
    local maxPoints = (Addon.Constants and Addon.Constants.DISCOVERY and Addon.Constants.DISCOVERY.MAX_POINTS) or 10
    if #draft.discoveries >= maxPoints then
        return nil, Addon.Locale:Get("ALERT_DISCOVERY_LIMIT", maxPoints)
    end
    local defaultRad = draft.discoveryRadius or Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    local pIdx = math.floor(tonumber(data.poiIndex) or 0)
    local pDone = nil
    if pIdx > 0 then
        pDone = (data.masterPoiCompleted == true)
    end
    local point = {
        zoneId = math.floor(tonumber(data.zoneId) or 0),
        worldX = tonumber(data.worldX) or 0,
        worldY = tonumber(data.worldY) or 0,
        worldZ = tonumber(data.worldZ) or 0,
        mapId = math.floor(tonumber(data.mapId) or 0),
        mapName = type(data.mapName) == "string" and data.mapName or "",
        x = tonumber(data.x),
        y = tonumber(data.y),
        radius = math.max(100, math.floor(tonumber(data.radius) or defaultRad)),
        message = type(data.message) == "string" and data.message or "",
        required = (data.required == true),
        discovered = false,
        parchmentEnabled = (data.parchmentEnabled == true),
        parchmentTitle = type(data.parchmentTitle) == "string" and data.parchmentTitle or "",
        parchmentBody = type(data.parchmentBody) == "string" and data.parchmentBody or "",
        parchmentMedium = self:NormalizeParchmentMedium(data.parchmentMedium),
        parchmentUnlocked = false,
        poiIndex = (pIdx > 0) and pIdx or nil,
        masterPoiCompleted = pDone,
    }
    table.insert(draft.discoveries, point)
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft, #draft.discoveries
end

function QuestDraftStore:ClearDraftDiscoveries(repo)
    local draft = self:GetDraft(repo)
    draft.discoveries = {}
    draft.flow = QuestFlow:ClearFlowKind(draft.flow, "discovery")
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

function QuestDraftStore:UpdateDraftDiscoveryPoint(repo, index, fields, silent)
    local draft = self:GetDraft(repo)
    local point = draft.discoveries and draft.discoveries[index]
    if not point or type(fields) ~= "table" then
        return nil
    end
    if fields.message ~= nil then
        point.message = tostring(fields.message)
    end
    if fields.radius ~= nil then
        local r = tonumber(fields.radius)
        if r and r >= 100 then
            point.radius = math.floor(r)
        end
    end
    if fields.required ~= nil then
        point.required = (fields.required == true)
    end
    if fields.parchmentEnabled ~= nil then
        point.parchmentEnabled = (fields.parchmentEnabled == true)
    end
    if fields.parchmentTitle ~= nil then
        point.parchmentTitle = tostring(fields.parchmentTitle)
    end
    if fields.parchmentBody ~= nil then
        point.parchmentBody = tostring(fields.parchmentBody)
    end
    if fields.parchmentMedium ~= nil then
        point.parchmentMedium = self:NormalizeParchmentMedium(fields.parchmentMedium)
    end
    if not silent then
        repo:NotifyListeners("DRAFT_UPDATED", draft)
    end
    return point
end

function QuestDraftStore:RemoveDraftDiscoveryPoint(repo, index)
    local draft = self:GetDraft(repo)
    if not draft.discoveries or not draft.discoveries[index] then
        return nil
    end
    table.remove(draft.discoveries, index)
    draft.flow = QuestFlow:RemoveFlowEntity(draft.flow, "discovery", index)
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

function QuestDraftStore:MoveDraftDiscoveryPoint(repo, index, delta, silent)
    local draft = self:GetDraft(repo)
    local discoveries = draft.discoveries
    if type(discoveries) ~= "table" or type(index) ~= "number" or type(delta) ~= "number" then
        return nil, nil
    end
    local targetIndex = index + delta
    if index < 1 or index > #discoveries or targetIndex < 1 or targetIndex > #discoveries or targetIndex == index then
        return nil, nil
    end
    discoveries[index], discoveries[targetIndex] = discoveries[targetIndex], discoveries[index]
    draft.flow = QuestFlow:SwapFlowEntityIndices(draft.flow, "discovery", index, targetIndex)
    QuestFlow:SyncDraftFlow(draft)
    if not silent then
        repo:NotifyListeners("DRAFT_UPDATED", draft)
    end
    return draft, targetIndex
end

function QuestDraftStore:AddDraftDialogue(repo, npcName, zoneId, responseText, clueText, required, poiIndex, masterPoiCompleted, announcementMessage, mapId, x, y, mapName)
    local draft = self:GetDraft(repo)
    draft.dialogues = draft.dialogues or {}
    local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
    if #draft.dialogues >= maxNpcs then
        return nil, Addon.Locale:Get("ALERT_DIALOGUE_LIMIT", maxNpcs)
    end

    local cleanName = repo:NormalizeName(npcName)
    if cleanName == "" then
        return nil, Addon.Locale:Get("ALERT_DIALOGUE_NO_LAST_NPC")
    end

    local z = math.floor(tonumber(zoneId) or 0)
    local lowerName = cleanName:lower()
    for _, existing in ipairs(draft.dialogues) do
        if repo:NormalizeName(existing.npcName):lower() == lowerName and ((existing.zoneId or 0) == z or z == 0 or (existing.zoneId or 0) == 0) then
            return nil, Addon.Locale:Get("ALERT_DIALOGUE_DUPLICATE")
        end
    end

    local pIdx, pDone = ResolvePoiFingerprint(poiIndex, masterPoiCompleted)
    table.insert(draft.dialogues, {
        npcName = cleanName,
        zoneId = z,
        mapId = QuestFlow:NormalizeMapId(mapId),
        mapName = (type(mapName) == "string" and mapName ~= "") and mapName or nil,
        x = QuestFlow:NormalizeMapCoord(x),
        y = QuestFlow:NormalizeMapCoord(y),
        clue = type(clueText) == "string" and clueText or "",
        response = type(responseText) == "string" and responseText or "",
        announcementMessage = type(announcementMessage) == "string" and announcementMessage or nil,
        required = (required == true),
        executed = false,
        executedMethod = nil,
        parchmentEnabled = false,
        parchmentTitle = "",
        parchmentBody = "",
        parchmentMedium = self:NormalizeParchmentMedium(nil),
        parchmentUnlocked = false,
        vampireAltEnabled = false,
        vampireAltText = "",
        vampireAltUnlocked = false,
        poiIndex = pIdx,
        masterPoiCompleted = pDone,
    })
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft, #draft.dialogues
end

function QuestDraftStore:AddDraftDialogueFromLastNpc(repo, responseText, clueText, required)
    local lastNpc = repo:GetLastInteractedNpc()
    if not lastNpc or not lastNpc.name or lastNpc.name == "" then
        return nil, Addon.Locale:Get("ALERT_DIALOGUE_NO_LAST_NPC")
    end
    return self:AddDraftDialogue(
        repo,
        lastNpc.name,
        lastNpc.zoneId,
        responseText,
        clueText,
        required,
        lastNpc.poiIndex,
        lastNpc.masterPoiCompleted,
        nil,
        lastNpc.mapId,
        lastNpc.x,
        lastNpc.y,
        lastNpc.mapName
    )
end

function QuestDraftStore:ResolveDialogueAnnouncementInput(npcName, rawText)
    if type(rawText) ~= "string" then
        return false
    end
    local defaultText = Addon.Locale:Get("CSA_DIALOGUE_PROGRESS", npcName or "")
    if rawText == defaultText then
        return false
    end
    return rawText
end

function QuestDraftStore:UpdateDraftDialogue(repo, index, fields, silent)
    local draft = self:GetDraft(repo)
    local entry = draft.dialogues and draft.dialogues[index]
    if not entry or type(fields) ~= "table" then
        return nil
    end
    if fields.clue ~= nil then
        entry.clue = tostring(fields.clue)
    end
    if fields.response ~= nil then
        entry.response = tostring(fields.response)
    end
    if fields.announcementMessage == false then
        entry.announcementMessage = nil
    elseif fields.announcementMessage ~= nil then
        entry.announcementMessage = tostring(fields.announcementMessage)
    end
    if fields.required ~= nil then
        entry.required = (fields.required == true)
    end
    if fields.parchmentEnabled ~= nil then
        entry.parchmentEnabled = (fields.parchmentEnabled == true)
    end
    if fields.parchmentTitle ~= nil then
        entry.parchmentTitle = tostring(fields.parchmentTitle)
    end
    if fields.parchmentBody ~= nil then
        entry.parchmentBody = tostring(fields.parchmentBody)
    end
    if fields.parchmentMedium ~= nil then
        entry.parchmentMedium = self:NormalizeParchmentMedium(fields.parchmentMedium)
    end
    if fields.vampireAltEnabled ~= nil then
        entry.vampireAltEnabled = (fields.vampireAltEnabled == true)
    end
    if fields.vampireAltText ~= nil then
        entry.vampireAltText = tostring(fields.vampireAltText)
    end
    if not silent then
        repo:NotifyListeners("DRAFT_UPDATED", draft)
    end
    return entry
end

function QuestDraftStore:RemoveDraftDialogue(repo, index)
    local draft = self:GetDraft(repo)
    if not draft.dialogues or not draft.dialogues[index] then
        return nil
    end
    table.remove(draft.dialogues, index)
    draft.flow = QuestFlow:RemoveFlowEntity(draft.flow, "dialogue", index)
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

function QuestDraftStore:ClearDraftDialogues(repo)
    local draft = self:GetDraft(repo)
    draft.dialogues = {}
    draft.flow = QuestFlow:ClearFlowKind(draft.flow, "dialogue")
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

function QuestDraftStore:LoadQuestIntoDraft(repo, questId)
    local quest = repo:GetQuestById(questId)
    if not quest then return nil end
    if not repo:IsPreparedQuest(quest) and quest.isTutorial ~= true then
        return nil, Addon.Locale:Get("ERR_CANNOT_EDIT_RECEIVED")
    end
    if quest.needsMigration then
        return nil, Addon.Locale:Get("ERR_QUEST_NEEDS_MIGRATION")
    end

    local clonedTargets = self:CloneTargetsList(quest.targets)
    local clonedDiscoveries = self:CloneDiscoveriesList(quest.discoveries, false)
    local clonedDialogues = self:CloneDialoguesList(quest.dialogues, quest.clue)
    local normalizedFlow = self:NormalizeFlow(nil, quest.flow, clonedDiscoveries, clonedDialogues, clonedTargets)
    local draft = {
        editingQuestId = quest.id,
        title = quest.title or "",
        description = quest.description or "",
        recipientAccount = quest.recipientAccount or "",
        recipientCharacterName = quest.recipientCharacterName or "",
        senderCharacterName = (type(quest.senderCharacterName) == "string" and quest.senderCharacterName ~= "")
            and repo:NormalizeCharacterName(quest.senderCharacterName)
            or repo:GetPlayerCharacterName(),
        clue = quest.clue or "",
        completionMessage = quest.completionMessage or "",
        targets = clonedTargets,
        discoveries = clonedDiscoveries,
        dialogues = clonedDialogues,
        flow = normalizedFlow,
        sequentialDiscoveries = (quest.sequentialDiscoveries == true),
        discoveryRadius = Addon.Constants.DISCOVERY_RADIUS.MEDIUM,
        discoveryMessage = "",
        lastCapturedDisplay = nil,
        mapId = quest.mapId or 0,
        zoneId = quest.zoneId or 0,
        mapName = quest.mapName or "",
        targetX = quest.targetX,
        targetY = quest.targetY,
        worldX = quest.worldX,
        worldY = quest.worldY,
        worldZ = quest.worldZ,
        areaCenterX = (quest.targets and quest.targets[1] and quest.targets[1].areaCenterX) or quest.areaCenterX,
        areaCenterY = (quest.targets and quest.targets[1] and quest.targets[1].areaCenterY) or quest.areaCenterY,
        areaRadius = (quest.targets and quest.targets[1] and quest.targets[1].areaRadius) or quest.areaRadius or Addon.Constants.AREA_RADIUS.MEDIUM,
        recommendHideMapAreas = (quest.recommendHideMapAreas ~= nil) and (quest.recommendHideMapAreas == true) or (quest.hideMapArea == true),
        allowCoop = (quest.allowCoop == true),
        parchmentEnabled = (quest.parchmentEnabled == true),
        parchmentMedium = self:NormalizeParchmentMedium(quest.parchmentMedium),
        stealthMode = self:NormalizeStealthMode(quest.stealthMode, quest.requireUndetected),
        icon = self:NormalizeQuestIcon(quest.icon),
    }
    self:BackfillMapMetadata(draft)
    QuestFlow:SyncDraftFlow(draft)
    repo.savedVars.draft = draft
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return draft
end

function QuestDraftStore:UpdateDraftFields(repo, fields, silent)
    local draft = self:GetDraft(repo)
    if type(fields) ~= "table" then return draft end

    if fields.title ~= nil then draft.title = tostring(fields.title) end
    if fields.description ~= nil then draft.description = tostring(fields.description) end
    if fields.icon ~= nil then draft.icon = self:NormalizeQuestIcon(fields.icon) end
    if fields.recipientAccount ~= nil then draft.recipientAccount = tostring(fields.recipientAccount) end
    if fields.recipientCharacterName ~= nil then draft.recipientCharacterName = tostring(fields.recipientCharacterName) end
    if fields.senderCharacterName ~= nil then
        draft.senderCharacterName = repo:NormalizeCharacterName(tostring(fields.senderCharacterName))
    end
    if fields.clue ~= nil then draft.clue = tostring(fields.clue) end
    if fields.completionMessage ~= nil then draft.completionMessage = tostring(fields.completionMessage) end
    if fields.recommendHideMapAreas ~= nil then
        draft.recommendHideMapAreas = (fields.recommendHideMapAreas == true)
    elseif fields.hideMapArea ~= nil then
        draft.recommendHideMapAreas = (fields.hideMapArea == true)
    end
    if fields.discoveryMessage ~= nil then draft.discoveryMessage = tostring(fields.discoveryMessage) end
    if fields.sequentialDiscoveries ~= nil then
        draft.sequentialDiscoveries = (fields.sequentialDiscoveries == true)
    end
    if fields.allowCoop ~= nil then
        draft.allowCoop = (fields.allowCoop == true)
    end
    if fields.parchmentEnabled ~= nil then
        draft.parchmentEnabled = (fields.parchmentEnabled == true)
    end
    if fields.parchmentMedium ~= nil then
        draft.parchmentMedium = self:NormalizeParchmentMedium(fields.parchmentMedium)
    end
    if fields.discoveryRadius ~= nil then
        local newDiscRadius = tonumber(fields.discoveryRadius)
        if newDiscRadius and newDiscRadius >= 100 then
            draft.discoveryRadius = math.floor(newDiscRadius)
        end
    end
    if fields.stealthMode ~= nil then
        draft.stealthMode = self:NormalizeStealthMode(fields.stealthMode)
    elseif fields.requireUndetected ~= nil then
        draft.stealthMode = self:NormalizeStealthMode(fields.requireUndetected)
    end
    if fields.areaRadius ~= nil then
        local newRadius = tonumber(fields.areaRadius) or draft.areaRadius
        if newRadius > 0 then
            draft.areaRadius = newRadius
            local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(newRadius, draft.mapType)
            for _, t in ipairs(draft.targets or {}) do
                t.areaRadius = newRadius
                if t.targetX and t.targetY then
                    t.areaCenterX, t.areaCenterY = repo:ComputeOffsetCenter(t.targetX, t.targetY, effectiveRadius)
                end
            end
            if draft.targetX and draft.targetY then
                draft.areaCenterX, draft.areaCenterY = repo:ComputeOffsetCenter(draft.targetX, draft.targetY, effectiveRadius)
            end
        end
    end
    if not silent then
        repo:NotifyListeners("DRAFT_UPDATED", draft)
    end
    return draft
end

function QuestDraftStore:SetDraftCapturedTarget(repo, captureData)
    if type(captureData) ~= "table" then return nil end
    local cleanName = repo:NormalizeName(captureData.targetName)
    if cleanName == "" then return nil end

    local draft = self:GetDraft(repo)
    draft.targets = draft.targets or {}
    local newMapId = QuestFlow:NormalizeMapId(captureData.mapId)
    local newZoneId = math.floor(tonumber(captureData.zoneId) or 0)
    local newMapName = type(captureData.mapName) == "string" and captureData.mapName or ""

    local tx = tonumber(captureData.targetX) or 0.5
    local ty = tonumber(captureData.targetY) or 0.5

    local matchedEntry = nil
    local cleanKey = cleanName:lower()
    for _, entry in ipairs(draft.targets) do
        if (entry.name or ""):lower() == cleanKey then
            matchedEntry = entry
            break
        end
    end

    local radius = (matchedEntry and matchedEntry.areaRadius) or draft.areaRadius or Addon.Constants.AREA_RADIUS.MEDIUM
    local effectiveTargetRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(radius, captureData.mapType or draft.mapType)
    local tAreaCenterX, tAreaCenterY = repo:ComputeOffsetCenter(tx, ty, effectiveTargetRadius)

    local pIdx, pDone = ResolvePoiFingerprint(captureData.poiIndex, captureData.masterPoiCompleted)
    if matchedEntry then
        matchedEntry.requiredCount = math.min(999, (tonumber(matchedEntry.requiredCount) or 1) + 1)
        matchedEntry.targetX = tx
        matchedEntry.targetY = ty
        matchedEntry.areaRadius = radius
        matchedEntry.areaCenterX = tAreaCenterX
        matchedEntry.areaCenterY = tAreaCenterY
        if newMapId then
            matchedEntry.mapId = newMapId
        end
        if newZoneId > 0 then
            matchedEntry.mapZoneId = newZoneId
        end
        if newMapName ~= "" then
            matchedEntry.mapName = newMapName
        end
        if captureData.isPlayer ~= nil then
            matchedEntry.isPlayer = (captureData.isPlayer == true)
        end
        if pIdx then
            matchedEntry.poiIndex = pIdx
            matchedEntry.masterPoiCompleted = pDone
        end
    else
        local maxTargets = (Addon.Constants and Addon.Constants.TARGET and Addon.Constants.TARGET.MAX_TARGETS) or 4
        if #draft.targets >= maxTargets then
            return nil, Addon.Locale:Get("ALERT_TARGET_LIMIT", maxTargets)
        end
        matchedEntry = {
            name = cleanName,
            currentCount = 0,
            requiredCount = 1,
            targetX = tx,
            targetY = ty,
            mapId = newMapId,
            mapZoneId = (newZoneId > 0) and newZoneId or nil,
            mapName = (newMapName ~= "") and newMapName or nil,
            areaCenterX = tAreaCenterX,
            areaCenterY = tAreaCenterY,
            areaRadius = radius,
            optional = false,
            isPlayer = (captureData.isPlayer == true),
            customMessage = "",
            customMessageInLocation = "",
            poiIndex = pIdx,
            masterPoiCompleted = pDone,
        }
        table.insert(draft.targets, matchedEntry)
    end

    draft.lastCapturedDisplay = repo:FormatTargetEntry(matchedEntry)
    draft.mapType = captureData.mapType or draft.mapType
    if captureData.worldX ~= nil and captureData.worldZ ~= nil then
        draft.worldX = tonumber(captureData.worldX)
        draft.worldY = tonumber(captureData.worldY) or 0
        draft.worldZ = tonumber(captureData.worldZ)
    end

    -- Calcular centroide de los objetivos capturados para situar el área de búsqueda
    local sumX, sumY, countCoords = 0, 0, 0
    for _, entry in ipairs(draft.targets) do
        if entry.targetX and entry.targetY then
            sumX = sumX + entry.targetX
            sumY = sumY + entry.targetY
            countCoords = countCoords + 1
        end
    end
    if countCoords > 0 then
        draft.targetX = sumX / countCoords
        draft.targetY = sumY / countCoords
    else
        draft.targetX = tx
        draft.targetY = ty
    end

    local questRadius = draft.areaRadius or Addon.Constants.AREA_RADIUS.MEDIUM
    draft.areaRadius = questRadius
    local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(questRadius, draft.mapType)
    draft.areaCenterX, draft.areaCenterY = repo:ComputeOffsetCenter(draft.targetX, draft.targetY, effectiveRadius)
    QuestFlow:SyncDraftFlow(draft)

    repo:NotifyListeners("DRAFT_TARGET_CAPTURED", draft)
    return draft
end

function QuestDraftStore:UpdateDraftTarget(repo, index, fields, silent)
    local draft = self:GetDraft(repo)
    local target = draft.targets and draft.targets[index]
    if not target or type(fields) ~= "table" then return nil end

    if fields.clearLocation then
        target.zoneId = nil
        target.worldX = nil
        target.worldZ = nil
        target.radius = nil
        target.locationRequired = false
    else
        if fields.zoneId ~= nil then target.zoneId = math.floor(tonumber(fields.zoneId) or 0) end
        if fields.worldX ~= nil then target.worldX = tonumber(fields.worldX) end
        if fields.worldZ ~= nil then target.worldZ = tonumber(fields.worldZ) end
        if fields.radius ~= nil then
            target.radius = math.max(100, math.floor(tonumber(fields.radius) or Addon.Constants.DISCOVERY_RADIUS.MEDIUM))
        end
        if fields.locationRequired ~= nil then
            target.locationRequired = (fields.locationRequired == true)
        end
    end

    if fields.optional ~= nil then
        target.optional = (fields.optional == true)
    end

    if fields.customMessage ~= nil then
        target.customMessage = tostring(fields.customMessage)
    end
    if fields.customMessageInLocation ~= nil then
        target.customMessageInLocation = tostring(fields.customMessageInLocation)
    end
    if fields.areaRadius ~= nil then
        local newAreaRad = tonumber(fields.areaRadius)
        if newAreaRad and newAreaRad > 0 then
            target.areaRadius = newAreaRad
            if target.targetX and target.targetY then
                local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(newAreaRad, draft.mapType)
                target.areaCenterX, target.areaCenterY = repo:ComputeOffsetCenter(target.targetX, target.targetY, effectiveRadius)
            end
        end
    end
    if fields.areaCenterX ~= nil then
        target.areaCenterX = tonumber(fields.areaCenterX)
    end
    if fields.areaCenterY ~= nil then
        target.areaCenterY = tonumber(fields.areaCenterY)
    end

    QuestFlow:SyncDraftFlow(draft)
    if not silent then
        repo:NotifyListeners("DRAFT_UPDATED", draft)
    end
    return target
end

function QuestDraftStore:CaptureDraftTargetLocation(repo, index, zoneId, worldX, worldZ, radius)
    if not worldX or not worldZ then return nil end
    local draft = self:GetDraft(repo)
    local target = draft.targets and draft.targets[index]
    if not target then return nil end

    target.zoneId = math.floor(tonumber(zoneId) or 0)
    target.worldX = tonumber(worldX)
    target.worldZ = tonumber(worldZ)
    target.radius = math.max(100, math.floor(tonumber(radius) or target.radius or Addon.Constants.DISCOVERY_RADIUS.MEDIUM))
    QuestFlow:SyncDraftFlow(draft)
    repo:NotifyListeners("DRAFT_UPDATED", draft)
    return target
end

function QuestDraftStore:ClearDraftTargetLocation(repo, index)
    return self:UpdateDraftTarget(repo, index, { clearLocation = true })
end

local function BuildNormalizedDraftFields(repo, draft, fallbackTitle)
    local cleanTitle = (draft.title or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if cleanTitle == "" then
        cleanTitle = fallbackTitle
    end

    local cleanSenderChar = repo:NormalizeCharacterName(draft.senderCharacterName)
    if cleanSenderChar == "" then
        cleanSenderChar = repo:GetPlayerCharacterName()
    end

    local rawDescription = tostring(draft.description or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    if rawDescription:match("^%s*$") then
        rawDescription = ""
    end

    local fields = {
        title = cleanTitle,
        description = rawDescription,
        clue = (draft.clue or ""):gsub("^%s+", ""):gsub("%s+$", ""),
        completionMessage = (draft.completionMessage or ""):gsub("^%s+", ""):gsub("%s+$", ""),
        recipientAccount = repo:NormalizeAccountName(draft.recipientAccount),
        recipientCharacterName = repo:NormalizeCharacterName(draft.recipientCharacterName),
        senderCharacterName = cleanSenderChar,
    }
    draft.description = fields.description
    draft.clue = fields.clue
    draft.completionMessage = fields.completionMessage
    draft.recipientAccount = fields.recipientAccount
    draft.recipientCharacterName = fields.recipientCharacterName
    draft.senderCharacterName = fields.senderCharacterName
    return fields
end

local function ApplyDraftFieldsToQuest(store, repo, existing, draft, fields)
    local prevProgress = {}
    for _, t in ipairs(existing.targets or {}) do
        prevProgress[t.name:lower()] = t.currentCount or 0
    end

    existing.title = fields.title
    existing.description = fields.description
    existing.recipientAccount = fields.recipientAccount
    existing.recipientCharacterName = (fields.recipientCharacterName ~= "") and fields.recipientCharacterName or nil
    existing.senderCharacterName = (fields.senderCharacterName ~= "")
        and fields.senderCharacterName
        or repo:GetPlayerCharacterName()
    if existing.sentTo and existing.sentTo:lower() ~= fields.recipientAccount:lower() then
        existing.sentTo = nil
        existing.sentAt = nil
        existing.lastResult = nil
        existing.deliveries = {}
        existing.lifecycle = Addon.Constants.QUEST_LIFECYCLE.DRAFT
        existing.resolution = nil
    end
    existing.clue = fields.clue
    existing.completionMessage = fields.completionMessage
    existing.targets = store:CloneTargetsList(draft.targets, prevProgress)
    existing.discoveries = store:CloneDiscoveriesList(draft.discoveries, false)
    existing.dialogues = store:CloneDialoguesList(draft.dialogues, fields.clue)
    existing.flow = store:NormalizeFlow(nil, draft.flow, existing.discoveries, existing.dialogues, existing.targets)
    existing.sequentialDiscoveries = (draft.sequentialDiscoveries == true)
    existing.mapId = draft.mapId or 0
    existing.zoneId = draft.zoneId or 0
    existing.mapName = draft.mapName or ""
    existing.targetX = draft.targetX
    existing.targetY = draft.targetY
    existing.worldX = draft.worldX
    existing.worldY = draft.worldY
    existing.worldZ = draft.worldZ
    existing.areaCenterX = nil
    existing.areaCenterY = nil
    existing.areaRadius = nil
    existing.hideMapArea = nil
    existing.recommendHideMapAreas = (draft.recommendHideMapAreas ~= false)
    existing.allowCoop = (draft.allowCoop == true)
    existing.parchmentEnabled = (draft.parchmentEnabled == true)
    existing.parchmentMedium = store:NormalizeParchmentMedium(draft.parchmentMedium)
    local stealthMode = store:NormalizeStealthMode(draft.stealthMode)
    existing.stealthMode = stealthMode
    existing.icon = store:NormalizeQuestIcon(draft.icon)
    existing.requireUndetected = nil
    if stealthMode == Addon.Constants.STEALTH_MODE.DISABLED then
        existing.wasDetected = false
    end
    existing.failed = false
    existing.completed = repo:AreAllObjectivesCompleted(existing)

    if repo._shareCodeCache then
        repo._shareCodeCache[existing.id] = nil
    end
    if repo._activeTargetCache and repo._activeTargetCache.questId == existing.id then
        repo:InvalidateActiveTargetCache()
    end
end

local function ApplyDraftToExistingQuest(store, repo, existing, draft, fields)
    ApplyDraftFieldsToQuest(store, repo, existing, draft, fields)
    store:ResetDraft(repo)
    repo:NotifyListeners("QUEST_UPDATED", existing)
    return existing
end

function QuestDraftStore:CreateNewPreparedDraft(repo)
    if not repo.savedVars then
        repo:Initialize()
    end
    local targetId = repo.savedVars.nextId
    repo.savedVars.nextId = targetId + 1

    local title = Addon.Locale:Get("DEFAULT_NEW_QUEST_TITLE")
    local newQuest = repo:BuildQuestRecord(
        targetId,
        title,
        "",
        {},
        { senderCharacterName = repo:GetPlayerCharacterName() },
        Addon.Constants.QUEST_ROLE.PREPARED
    )

    table.insert(repo.savedVars.quests, newQuest)
    if repo._questById then
        repo._questById[newQuest.id] = newQuest
    end

    self:LoadQuestIntoDraft(repo, newQuest.id)
    repo:NotifyListeners("QUEST_DRAFT_CREATED", newQuest)
    return newQuest
end

function QuestDraftStore:CommitDraftChanges(repo)
    local draft = self:GetDraft(repo)
    local existing = draft.editingQuestId and repo:GetQuestById(draft.editingQuestId) or nil
    if not existing or (not repo:IsPreparedQuest(existing) and existing.isTutorial ~= true) then
        return nil
    end

    draft.targets = draft.targets or {}
    draft.discoveries = draft.discoveries or {}
    QuestFlow:SyncDraftFlow(draft)
    if #draft.targets > 0 and draft.targetX and draft.targetY and (not draft.areaCenterX or not draft.areaCenterY) then
        local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(draft.areaRadius, draft.mapType)
        draft.areaCenterX, draft.areaCenterY = repo:ComputeOffsetCenter(draft.targetX, draft.targetY, effectiveRadius)
    end

    local fallbackTitle = Addon.Locale:Get("DEFAULT_NEW_QUEST_TITLE")
    local fields = BuildNormalizedDraftFields(repo, draft, fallbackTitle)
    ApplyDraftFieldsToQuest(self, repo, existing, draft, fields)
    return existing
end

local function CreateQuestFromDraft(store, repo, targetId, draft, fields)
    repo.savedVars.nextId = targetId + 1
    local clonedTargets = store:CloneTargetsList(draft.targets)
    local clonedDiscoveries = store:CloneDiscoveriesList(draft.discoveries, false)
    local clonedDialogues = store:CloneDialoguesList(draft.dialogues)

    local questData = {
        senderCharacterName = (fields.senderCharacterName ~= "")
            and fields.senderCharacterName
            or repo:GetPlayerCharacterName(),
        recipientAccount = fields.recipientAccount,
        recipientCharacterName = fields.recipientCharacterName,
        clue = fields.clue,
        completionMessage = draft.completionMessage,
        discoveries = clonedDiscoveries,
        dialogues = clonedDialogues,
        flow = store:NormalizeFlow(nil, draft.flow, clonedDiscoveries, clonedDialogues, clonedTargets),
        sequentialDiscoveries = (draft.sequentialDiscoveries == true),
        mapId = draft.mapId,
        zoneId = draft.zoneId,
        mapName = draft.mapName,
        targetX = draft.targetX,
        targetY = draft.targetY,
        worldX = draft.worldX,
        worldY = draft.worldY,
        worldZ = draft.worldZ,
        recommendHideMapAreas = (draft.recommendHideMapAreas ~= false),
        allowCoop = (draft.allowCoop == true),
        parchmentEnabled = (draft.parchmentEnabled == true),
        parchmentMedium = store:NormalizeParchmentMedium(draft.parchmentMedium),
        stealthMode = store:NormalizeStealthMode(draft.stealthMode),
        icon = store:NormalizeQuestIcon(draft.icon),
    }

    local newQuest = repo:BuildQuestRecord(
        targetId,
        fields.title,
        fields.description,
        clonedTargets,
        questData,
        Addon.Constants.QUEST_ROLE.PREPARED
    )

    table.insert(repo.savedVars.quests, newQuest)
    if repo._questById then
        repo._questById[newQuest.id] = newQuest
    end

    store:ResetDraft(repo)
    repo:NotifyListeners("QUEST_CREATED", newQuest)
    return newQuest
end

function QuestDraftStore:SaveDraft(repo, titleInput, descriptionInput, areaRadiusInput, completionMessageInput, stealthModeInput, recipientAccountInput, recipientCharacterNameInput)
    local draft = self:GetDraft(repo)

    if titleInput ~= nil then draft.title = tostring(titleInput) end
    if descriptionInput ~= nil then draft.description = tostring(descriptionInput) end
    if recipientAccountInput ~= nil then draft.recipientAccount = tostring(recipientAccountInput) end
    if recipientCharacterNameInput ~= nil then draft.recipientCharacterName = tostring(recipientCharacterNameInput) end
    if completionMessageInput ~= nil then draft.completionMessage = tostring(completionMessageInput) end
    if stealthModeInput ~= nil then draft.stealthMode = self:NormalizeStealthMode(stealthModeInput) end
    if areaRadiusInput ~= nil and tonumber(areaRadiusInput) and tonumber(areaRadiusInput) > 0 then
        local newRad = tonumber(areaRadiusInput)
        draft.areaRadius = newRad
        local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(newRad, draft.mapType)
        for _, t in ipairs(draft.targets or {}) do
            t.areaRadius = newRad
            if t.targetX and t.targetY then
                t.areaCenterX, t.areaCenterY = repo:ComputeOffsetCenter(t.targetX, t.targetY, effectiveRadius)
            end
        end
    end

    draft.targets = draft.targets or {}
    draft.discoveries = draft.discoveries or {}
    self:BackfillMapMetadata(draft)
    QuestFlow:SyncDraftFlow(draft)

    if repo:HasMissingDiscoveryMessage(draft) then
        return nil, Addon.Locale:Get("ERR_DISCOVERY_MISSING_MSG")
    end

    local defaultAreaRad = draft.areaRadius or Addon.Constants.AREA_RADIUS.MEDIUM
    for _, t in ipairs(draft.targets) do
        if not t.areaRadius or t.areaRadius <= 0 then
            t.areaRadius = defaultAreaRad
        end
        if t.targetX and t.targetY and (not t.areaCenterX or not t.areaCenterY) then
            local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(t.areaRadius, draft.mapType)
            t.areaCenterX, t.areaCenterY = repo:ComputeOffsetCenter(t.targetX, t.targetY, effectiveRadius)
        end
    end

    local hasTargets = #draft.targets > 0 and draft.targetX and draft.targetY

    if hasTargets and (not draft.areaCenterX or not draft.areaCenterY) then
        local effectiveRadius = Addon.WorldMapArea:GetEffectiveAreaRadius(draft.areaRadius, draft.mapType)
        draft.areaCenterX, draft.areaCenterY = repo:ComputeOffsetCenter(draft.targetX, draft.targetY, effectiveRadius)
    end

    local existing = draft.editingQuestId and repo:GetQuestById(draft.editingQuestId) or nil
    local targetId = existing and existing.id or repo.savedVars.nextId
    local fields = BuildNormalizedDraftFields(repo, draft, Addon.Locale:Get("DEFAULT_QUEST_TITLE", targetId))

    if existing then
        return ApplyDraftToExistingQuest(self, repo, existing, draft, fields)
    end

    return CreateQuestFromDraft(self, repo, targetId, draft, fields)
end
