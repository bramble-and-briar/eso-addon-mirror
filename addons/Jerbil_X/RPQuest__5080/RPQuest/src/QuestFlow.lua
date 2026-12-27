-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.QuestFlow = {}
local QuestFlow = Addon.QuestFlow

local FLOW_KIND_ORDER = { "discovery", "dialogue", "target" }
local VALID_FLOW_KIND = {
    discovery = true,
    dialogue = true,
    target = true,
}

local function GetCollectionCount(value)
    if type(value) == "number" then
        return math.max(0, math.floor(value))
    end
    if type(value) == "table" then
        return #value
    end
    return 0
end

local function NormalizeFlowIndex(value)
    local num = tonumber(value)
    if not num then
        return nil
    end
    local idx = math.floor(num)
    if idx < 1 then
        return nil
    end
    return idx
end

function QuestFlow:NormalizeMapId(value)
    local num = math.floor(tonumber(value) or 0)
    if num > 0 then
        return num
    end
    return nil
end

function QuestFlow:NormalizeMapCoord(value)
    local num = tonumber(value)
    if not num or num ~= num then
        return nil
    end
    if num < 0 then
        return 0
    end
    if num > 1 then
        return 1
    end
    return num
end

local function CloneFlowStep(step)
    if type(step) ~= "table" then
        return nil
    end
    local kind = step.kind
    local idx = NormalizeFlowIndex(step.index)
    if not VALID_FLOW_KIND[kind] or not idx then
        return nil
    end
    return { kind = kind, index = idx }
end

function QuestFlow:NormalizeFlow(flow, discoveries, dialogues, targets)
    local limits = {
        discovery = GetCollectionCount(discoveries),
        dialogue = GetCollectionCount(dialogues),
        target = GetCollectionCount(targets),
    }
    local out = {}
    local seen = {}
    if type(flow) == "table" then
        for _, rawStep in ipairs(flow) do
            local step = CloneFlowStep(rawStep)
            if step and step.index <= limits[step.kind] then
                local key = step.kind .. ":" .. tostring(step.index)
                if not seen[key] then
                    seen[key] = true
                    table.insert(out, step)
                end
            end
        end
    end
    for _, kind in ipairs(FLOW_KIND_ORDER) do
        for idx = 1, limits[kind] do
            local key = kind .. ":" .. tostring(idx)
            if not seen[key] then
                seen[key] = true
                table.insert(out, { kind = kind, index = idx })
            end
        end
    end
    return out
end

function QuestFlow:CloneFlowList(flow, discoveries, dialogues, targets)
    return self:NormalizeFlow(flow, discoveries, dialogues, targets)
end

function QuestFlow:RemoveFlowEntity(flow, kind, index)
    local out = {}
    if type(flow) ~= "table" then
        return out
    end
    for _, rawStep in ipairs(flow) do
        local step = CloneFlowStep(rawStep)
        if step and step.kind == kind then
            if step.index > index then
                step.index = step.index - 1
                table.insert(out, step)
            elseif step.index < index then
                table.insert(out, step)
            end
        elseif step then
            table.insert(out, step)
        end
    end
    return out
end

function QuestFlow:ClearFlowKind(flow, kind)
    local out = {}
    if type(flow) ~= "table" then
        return out
    end
    for _, rawStep in ipairs(flow) do
        local step = CloneFlowStep(rawStep)
        if step and step.kind ~= kind then
            table.insert(out, step)
        end
    end
    return out
end

function QuestFlow:SwapFlowEntityIndices(flow, kind, indexA, indexB)
    local out = {}
    if type(flow) ~= "table" then
        return out
    end
    for _, rawStep in ipairs(flow) do
        local step = CloneFlowStep(rawStep)
        if step then
            if step.kind == kind then
                if step.index == indexA then
                    step.index = indexB
                elseif step.index == indexB then
                    step.index = indexA
                end
            end
            table.insert(out, step)
        end
    end
    return out
end

function QuestFlow:NormalizeEsoResourceName(rawName)
    if type(rawName) ~= "string" or rawName == "" then
        return ""
    end
    local formatted = zo_strformat("<<C:1>>", rawName)
    if type(formatted) == "string" and formatted ~= "" then
        return formatted
    end
    return rawName
end

function QuestFlow:ResolveFlowStepLocation(draft, step)
    if not step then
        return nil
    end
    local entry
    if step.kind == "discovery" then
        entry = draft.discoveries and draft.discoveries[step.index]
    elseif step.kind == "dialogue" then
        entry = draft.dialogues and draft.dialogues[step.index]
    elseif step.kind == "target" then
        entry = draft.targets and draft.targets[step.index]
    end
    if type(entry) ~= "table" then
        return nil
    end
    local mapId = math.floor(tonumber(entry.mapId) or 0)
    local zoneId = math.floor(tonumber(entry.zoneId) or 0)
    if step.kind == "target" and zoneId <= 0 then
        zoneId = math.floor(tonumber(entry.mapZoneId) or 0)
    end
    if mapId <= 0 and zoneId <= 0 then
        return nil
    end
    if mapId <= 0 and zoneId > 0 then
        local resolvedMapId = math.floor(tonumber(GetMapIdByZoneId(zoneId)) or 0)
        if resolvedMapId > 0 then
            mapId = resolvedMapId
        end
    end
    local mapName = type(entry.mapName) == "string" and entry.mapName or ""
    if mapName == "" and mapId > 0 then
        local resolvedMapName = self:NormalizeEsoResourceName(GetMapNameById(mapId))
        if resolvedMapName ~= "" then
            mapName = resolvedMapName
        end
    end
    if mapName == "" and zoneId > 0 then
        local resolvedZoneName = self:NormalizeEsoResourceName(GetZoneNameById(zoneId))
        if resolvedZoneName ~= "" then
            mapName = resolvedZoneName
        end
    end
    return {
        mapId = mapId > 0 and mapId or 0,
        zoneId = zoneId > 0 and zoneId or 0,
        mapName = mapName,
    }
end

function QuestFlow:BackfillMapMetadata(container)
    if type(container) ~= "table" then
        return
    end
    local rootMapId = math.floor(tonumber(container.mapId) or 0)
    local rootZoneId = math.floor(tonumber(container.zoneId) or 0)
    local rootMapName = type(container.mapName) == "string" and container.mapName or ""
    if rootMapId <= 0 and rootZoneId <= 0 and rootMapName == "" then
        return
    end
    if type(container.targets) == "table" then
        for _, target in ipairs(container.targets) do
            if type(target) == "table" then
                local tMapId = math.floor(tonumber(target.mapId) or 0)
                local tMapZoneId = math.floor(tonumber(target.mapZoneId) or 0)
                if tMapId <= 0 and tMapZoneId <= 0 then
                    if rootMapId > 0 then
                        target.mapId = rootMapId
                    end
                    if rootZoneId > 0 then
                        target.mapZoneId = rootZoneId
                    end
                    if rootMapName ~= "" then
                        target.mapName = rootMapName
                    end
                elseif tMapId == rootMapId then
                    if (type(target.mapName) ~= "string" or target.mapName == "") and rootMapName ~= "" then
                        target.mapName = rootMapName
                    end
                    if tMapZoneId <= 0 and rootZoneId > 0 then
                        target.mapZoneId = rootZoneId
                    end
                end
            end
        end
    end
    if type(container.discoveries) == "table" then
        for _, discovery in ipairs(container.discoveries) do
            if type(discovery) == "table" then
                local dMapId = math.floor(tonumber(discovery.mapId) or 0)
                local dZoneId = math.floor(tonumber(discovery.zoneId) or 0)
                local sameMap = false
                if dMapId == rootMapId and (dMapId > 0 or (dZoneId > 0 and dZoneId == rootZoneId)) then
                    sameMap = true
                elseif dMapId <= 0 and dZoneId > 0 and rootZoneId > 0 and dZoneId == rootZoneId then
                    sameMap = true
                end
                if sameMap and (type(discovery.mapName) ~= "string" or discovery.mapName == "") then
                    if rootMapName ~= "" then
                        discovery.mapName = rootMapName
                    end
                    if dMapId <= 0 and rootMapId > 0 and dZoneId == rootZoneId then
                        discovery.mapId = rootMapId
                    end
                end
            end
        end
    end
end

function QuestFlow:RecalculateDraftMapLocation(draft)
    if type(draft) ~= "table" then
        return
    end
    local prevMapId = math.floor(tonumber(draft.mapId) or 0)
    local prevZoneId = math.floor(tonumber(draft.zoneId) or 0)
    local prevMapName = type(draft.mapName) == "string" and draft.mapName or ""

    local resolved = nil
    local resolvedIndex = nil
    for index, step in ipairs(draft.flow or {}) do
        resolved = self:ResolveFlowStepLocation(draft, step)
        if resolved then
            resolvedIndex = index
            break
        end
    end
    if resolved then
        if resolved.mapId == 0 or resolved.zoneId == 0 or resolved.mapName == "" then
            for index, step in ipairs(draft.flow or {}) do
                if index ~= resolvedIndex then
                    local other = self:ResolveFlowStepLocation(draft, step)
                    if other then
                        local sameMap = resolved.mapId > 0 and other.mapId == resolved.mapId
                        local sameZone = resolved.zoneId > 0 and other.zoneId == resolved.zoneId
                        if sameMap or sameZone then
                            if resolved.mapId == 0 and other.mapId > 0 then
                                resolved.mapId = other.mapId
                            end
                            if resolved.zoneId == 0 and other.zoneId > 0 then
                                resolved.zoneId = other.zoneId
                            end
                            if resolved.mapName == "" and other.mapName ~= "" then
                                resolved.mapName = other.mapName
                            end
                        end
                    end
                end
            end
        end
        if resolved.mapId == 0 or resolved.zoneId == 0 or resolved.mapName == "" then
            local sameAsPrevious = false
            if resolved.mapId > 0 and prevMapId > 0 and resolved.mapId == prevMapId then
                sameAsPrevious = true
            end
            if resolved.zoneId > 0 and prevZoneId > 0 and resolved.zoneId == prevZoneId then
                sameAsPrevious = true
            end
            if sameAsPrevious then
                if resolved.mapId == 0 and prevMapId > 0 then
                    resolved.mapId = prevMapId
                end
                if resolved.zoneId == 0 and prevZoneId > 0 then
                    resolved.zoneId = prevZoneId
                end
                if resolved.mapName == "" and prevMapName ~= "" then
                    resolved.mapName = prevMapName
                end
            end
        end
        draft.mapId = resolved.mapId
        draft.zoneId = resolved.zoneId
        draft.mapName = resolved.mapName
    else
        draft.mapId = 0
        draft.zoneId = 0
        draft.mapName = ""
    end
end

function QuestFlow:SyncDraftFlow(draft)
    draft.flow = self:NormalizeFlow(draft.flow, draft.discoveries, draft.dialogues, draft.targets)
    self:RecalculateDraftMapLocation(draft)
end

function QuestFlow:MoveDraftFlowStep(repo, flowIndex, delta, silent)
    local draft = Addon.QuestDraftStore:GetDraft(repo)
    local flow = draft.flow
    if type(flow) ~= "table" or type(flowIndex) ~= "number" or type(delta) ~= "number" then
        return nil, nil
    end
    local targetIndex = flowIndex + delta
    if flowIndex < 1 or flowIndex > #flow or targetIndex < 1 or targetIndex > #flow or targetIndex == flowIndex then
        return nil, nil
    end
    flow[flowIndex], flow[targetIndex] = flow[targetIndex], flow[flowIndex]
    self:SyncDraftFlow(draft)
    if not silent then
        repo:NotifyListeners("DRAFT_UPDATED", draft)
    end
    return draft, targetIndex
end
