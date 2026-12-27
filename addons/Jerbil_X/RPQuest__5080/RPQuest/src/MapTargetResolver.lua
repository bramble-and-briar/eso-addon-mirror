-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.MapTargetResolver = {}
local MapTargetResolver = Addon.MapTargetResolver

function MapTargetResolver:NormalizeEsoResourceName(rawName)
    if type(rawName) ~= "string" or rawName == "" then
        return ""
    end
    local formatted = zo_strformat("<<C:1>>", rawName)
    if type(formatted) == "string" and formatted ~= "" then
        return formatted
    end
    return rawName
end

function MapTargetResolver:IsEditModeQuest(quest)
    local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft()
    return draft ~= nil and quest == draft
end

function MapTargetResolver:IsActivelyTestingPreparedQuest(quest)
    if type(quest) ~= "table" or not Addon.QuestRepository then
        return false
    end
    if not Addon.QuestRepository:IsPreparedQuest(quest) then
        return false
    end
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    return activeQuest ~= nil and (activeQuest == quest or (quest.id ~= nil and activeQuest.id == quest.id))
end

function MapTargetResolver:IsCreatorDiscoveryQuest(quest)
    if self:IsEditModeQuest(quest) then
        return true
    end
    if Addon.QuestRepository ~= nil and Addon.QuestRepository:IsPreparedQuest(quest) then
        return not self:IsActivelyTestingPreparedQuest(quest)
    end
    return false
end

function MapTargetResolver:IsTargetPending(target)
    return type(target) == "table" and (target.currentCount or 0) < (target.requiredCount or 1)
end

function MapTargetResolver:ResolveItemMapId(quest, item)
    if type(item) == "table" then
        local itemMapId = tonumber(item.mapId) or 0
        if itemMapId <= 0 then
            local zoneId = tonumber(item.mapZoneId) or tonumber(item.zoneId) or 0
            if zoneId > 0 then
                itemMapId = tonumber(GetMapIdByZoneId(zoneId)) or 0
            end
        end
        if itemMapId > 0 then
            return itemMapId
        end
    end
    return tonumber(quest and quest.mapId) or 0
end

function MapTargetResolver:ResolveQuestSearchArea(quest)
    if type(quest) ~= "table" then
        return nil, nil, nil
    end
    if type(quest.targets) == "table" then
        for _, t in ipairs(quest.targets) do
            if self:IsTargetPending(t) and t.areaCenterX and t.areaCenterY and t.areaRadius and t.areaRadius > 0 then
                return t.areaCenterX, t.areaCenterY, t.areaRadius
            end
        end
    end
    if quest.areaCenterX and quest.areaCenterY and quest.areaRadius and quest.areaRadius > 0 then
        return quest.areaCenterX, quest.areaCenterY, quest.areaRadius
    end
    return nil, nil, nil
end

function MapTargetResolver:ShouldShowSearchAreas(quest)
    if self:IsEditModeQuest(quest) then
        return true
    end
    if quest.showSearchAreas ~= nil then
        return quest.showSearchAreas == true
    end
    return Addon.QuestRepository and Addon.QuestRepository:GetSetting("showSearchAreas") == true
end

function MapTargetResolver:ShouldShowLocationAreas(quest)
    if self:IsEditModeQuest(quest) then
        return true
    end
    if quest.showLocationAreas ~= nil then
        return quest.showLocationAreas == true
    end
    return Addon.QuestRepository and Addon.QuestRepository:GetSetting("showLocationAreas") == true
end

function MapTargetResolver:ShouldShowDiscoveryAreas(quest)
    if self:IsCreatorDiscoveryQuest(quest) then
        return true
    end
    if quest.showDiscoveryAreas ~= nil then
        return quest.showDiscoveryAreas == true
    end
    return Addon.QuestRepository and Addon.QuestRepository:GetSetting("showDiscoveryAreas") == true
end

function MapTargetResolver:GetQuestFlowSteps(quest)
    if type(quest.flow) == "table" and #quest.flow > 0 then
        return quest.flow
    end
    local steps = {}
    if type(quest.discoveries) == "table" then
        for i = 1, #quest.discoveries do
            table.insert(steps, { kind = "discovery", index = i })
        end
    end
    if type(quest.dialogues) == "table" then
        for i = 1, #quest.dialogues do
            table.insert(steps, { kind = "dialogue", index = i })
        end
    end
    if type(quest.targets) == "table" then
        for i = 1, #quest.targets do
            table.insert(steps, { kind = "target", index = i })
        end
    end
    return steps
end

function MapTargetResolver:GetFlowStepEntry(quest, step)
    if type(step) ~= "table" then
        return nil
    end
    local collection
    if step.kind == "discovery" then
        collection = quest.discoveries
    elseif step.kind == "dialogue" then
        collection = quest.dialogues
    elseif step.kind == "target" then
        collection = quest.targets
    end
    if type(collection) ~= "table" then
        return nil
    end
    local entry = collection[step.index]
    if type(entry) ~= "table" then
        return nil
    end
    return entry
end

function MapTargetResolver:GetFlowEntryZoneId(entry)
    local zoneId = tonumber(entry.mapZoneId) or 0
    if zoneId <= 0 then
        zoneId = tonumber(entry.zoneId) or 0
    end
    return zoneId
end

function MapTargetResolver:GetFlowEntryWorldZoneId(quest, entry)
    local zoneId = tonumber(entry.zoneId) or 0
    if zoneId <= 0 then
        zoneId = tonumber(entry.mapZoneId) or 0
    end
    if zoneId <= 0 then
        zoneId = tonumber(quest.zoneId) or 0
    end
    return zoneId
end

function MapTargetResolver:IsFlowStepPending(kind, entry)
    if type(entry) ~= "table" then
        return false
    end
    if kind == "discovery" then
        return entry.discovered ~= true
    elseif kind == "dialogue" then
        return entry.executed ~= true
    elseif kind == "target" then
        return (tonumber(entry.currentCount) or 0) < (tonumber(entry.requiredCount) or 1)
    end
    return false
end

function MapTargetResolver:IsFlowLayerVisible(quest, kind)
    if kind == "discovery" then
        return self:ShouldShowDiscoveryAreas(quest)
    elseif kind == "target" then
        return self:ShouldShowSearchAreas(quest) or self:ShouldShowLocationAreas(quest)
    end
    return true
end

function MapTargetResolver:GetFlowEntryWorldPosition(quest, entry)
    if type(entry) ~= "table" or entry.worldX == nil or entry.worldZ == nil then
        return nil
    end
    local zoneId = self:GetFlowEntryWorldZoneId(quest, entry)
    if zoneId <= 0 then
        return nil
    end
    return zoneId, tonumber(entry.worldX) or 0, tonumber(entry.worldY) or 0, tonumber(entry.worldZ) or 0
end

function MapTargetResolver:ResolveQuestRootWorldPosition(quest)
    local questZoneId = tonumber(quest.zoneId) or 0
    if questZoneId > 0 and quest.worldX ~= nil and quest.worldZ ~= nil then
        return questZoneId, tonumber(quest.worldX) or 0, tonumber(quest.worldY) or 0, tonumber(quest.worldZ) or 0
    end
    return nil
end

function MapTargetResolver:ResolveQuestWorldPosition(quest)
    if type(quest) ~= "table" then
        return nil
    end

    local isCreatorMode = self:IsCreatorDiscoveryQuest(quest)
    local steps = self:GetQuestFlowSteps(quest)
    local firstPendingStep = nil
    local firstPendingEntry = nil
    for _, step in ipairs(steps) do
        local entry = self:GetFlowStepEntry(quest, step)
        if entry and self:IsFlowStepPending(step.kind, entry) then
            firstPendingStep = step
            firstPendingEntry = entry
            break
        end
    end

    if not isCreatorMode and firstPendingStep then
        if not self:IsFlowLayerVisible(quest, firstPendingStep.kind) then
            return nil
        end
        local stepZoneId, stepWorldX, stepWorldY, stepWorldZ = self:GetFlowEntryWorldPosition(quest, firstPendingEntry)
        if stepZoneId then
            return stepZoneId, stepWorldX, stepWorldY, stepWorldZ
        end
        return self:ResolveQuestRootWorldPosition(quest)
    end

    for _, step in ipairs(steps) do
        local entry = self:GetFlowStepEntry(quest, step)
        if entry and self:IsFlowLayerVisible(quest, step.kind) then
            local stepZoneId, stepWorldX, stepWorldY, stepWorldZ = self:GetFlowEntryWorldPosition(quest, entry)
            if stepZoneId then
                return stepZoneId, stepWorldX, stepWorldY, stepWorldZ
            end
        end
    end

    return self:ResolveQuestRootWorldPosition(quest)
end

function MapTargetResolver:NormalizeResolutionOptions(targetIndexOrOptions)
    if type(targetIndexOrOptions) == "number" then
        return { targetIndex = targetIndexOrOptions }
    end
    if type(targetIndexOrOptions) == "table" then
        return targetIndexOrOptions
    end
    return {}
end

function MapTargetResolver:ResolveFlowEntryMapId(quest, entry)
    local mapId = tonumber(entry.mapId) or 0
    if mapId > 0 then
        return mapId
    end
    local zoneId = self:GetFlowEntryZoneId(entry)
    if zoneId > 0 then
        local resolvedMapId = tonumber(GetMapIdByZoneId(zoneId)) or 0
        if resolvedMapId > 0 then
            return resolvedMapId
        end
    else
        local hasOwnCoordinates = (entry.areaCenterX ~= nil and entry.areaCenterY ~= nil)
            or (entry.targetX ~= nil and entry.targetY ~= nil)
            or (entry.x ~= nil and entry.y ~= nil)
            or (entry.worldX ~= nil and entry.worldZ ~= nil)
        if hasOwnCoordinates then
            local questMapId = tonumber(quest.mapId) or 0
            if questMapId > 0 then
                return questMapId
            end
            local questZoneId = tonumber(quest.zoneId) or 0
            if questZoneId > 0 then
                local resolvedQuestMapId = tonumber(GetMapIdByZoneId(questZoneId)) or 0
                if resolvedQuestMapId > 0 then
                    return resolvedQuestMapId
                end
            end
        end
    end
    return 0
end

function MapTargetResolver:ResolveFlowEntryMapName(entry, mapId)
    if type(entry.mapName) == "string" and entry.mapName ~= "" then
        return entry.mapName
    end
    if mapId > 0 then
        local mapName = self:NormalizeEsoResourceName(GetMapNameById(mapId))
        if mapName ~= "" then
            return mapName
        end
    end
    local zoneId = self:GetFlowEntryZoneId(entry)
    if zoneId > 0 then
        local zoneName = self:NormalizeEsoResourceName(GetZoneNameById(zoneId))
        if zoneName ~= "" then
            return zoneName
        end
    end
    return ""
end

function MapTargetResolver:ResolveFlowEntryPan(quest, entry, mapId)
    if entry.areaCenterX and entry.areaCenterY then
        return tonumber(entry.areaCenterX), tonumber(entry.areaCenterY), false
    end
    if entry.x and entry.y and entry.x > 0 and entry.x < 1 and entry.y > 0 and entry.y < 1 then
        return tonumber(entry.x), tonumber(entry.y), false
    end
    local needsWorldProjection = false
    if entry.worldX ~= nil and entry.worldZ ~= nil then
        local zoneId = self:GetFlowEntryZoneId(entry)
        if zoneId <= 0 then
            zoneId = tonumber(quest.zoneId) or 0
        end
        if zoneId > 0 then
            local currentMapId = tonumber(GetCurrentMapId()) or 0
            if currentMapId == mapId then
                local px, py = GetNormalizedWorldPosition(zoneId, tonumber(entry.worldX), tonumber(entry.worldY) or 0, tonumber(entry.worldZ))
                if px and py and px > 0 and px < 1 and py > 0 and py < 1 then
                    return px, py, false
                end
            else
                needsWorldProjection = true
            end
        end
    end
    if entry.targetX and entry.targetY then
        return tonumber(entry.targetX), tonumber(entry.targetY), needsWorldProjection
    end
    return nil, nil, needsWorldProjection
end

function MapTargetResolver:BuildFlowResolution(quest, step, entry, pending, selected, mode)
    local mapId = self:ResolveFlowEntryMapId(quest, entry)
    if mapId <= 0 then
        return nil
    end
    local panX, panY, needsWorldProjection = self:ResolveFlowEntryPan(quest, entry, mapId)
    local allowPan = true
    local hiddenDiscovery = false
    if step.kind == "discovery" then
        local canShowCoordinates = (mode == "editor") or self:ShouldShowDiscoveryAreas(quest)
        if not canShowCoordinates then
            allowPan = false
            hiddenDiscovery = true
            panX = nil
            panY = nil
            needsWorldProjection = false
        end
    end
    local allowPing = selected and step.kind == "target" and allowPan and panX ~= nil and panY ~= nil
    return {
        kind = step.kind,
        index = step.index,
        entry = entry,
        mapId = mapId,
        mapName = self:ResolveFlowEntryMapName(entry, mapId),
        panX = panX,
        panY = panY,
        needsWorldProjection = needsWorldProjection,
        pending = pending,
        selected = selected,
        allowPan = allowPan,
        allowPing = allowPing,
        hiddenDiscovery = hiddenDiscovery,
    }
end

local function ResolveEditorMapTarget(resolver, quest, steps, options, mode)
    local flowIndex = tonumber(options.flowIndex)
    local targetIndex = tonumber(options.targetIndex)
    local discoveryIndex = tonumber(options.discoveryIndex)
    local dialogueIndex = tonumber(options.dialogueIndex)

    if flowIndex then
        local step = steps[flowIndex]
        local entry = resolver:GetFlowStepEntry(quest, step)
        if entry then
            local resolution = resolver:BuildFlowResolution(quest, step, entry, resolver:IsFlowStepPending(step.kind, entry), true, mode)
            if resolution then
                return resolution
            end
        end
    elseif targetIndex then
        local target = type(quest.targets) == "table" and quest.targets[targetIndex] or nil
        if type(target) == "table" then
            local step = { kind = "target", index = targetIndex }
            local resolution = resolver:BuildFlowResolution(quest, step, target, resolver:IsFlowStepPending("target", target), true, mode)
            if resolution then
                return resolution
            end
        end
    elseif discoveryIndex then
        local discovery = type(quest.discoveries) == "table" and quest.discoveries[discoveryIndex] or nil
        if type(discovery) == "table" then
            local step = { kind = "discovery", index = discoveryIndex }
            local resolution = resolver:BuildFlowResolution(quest, step, discovery, resolver:IsFlowStepPending("discovery", discovery), true, mode)
            if resolution then
                return resolution
            end
        end
    elseif dialogueIndex then
        local dialogue = type(quest.dialogues) == "table" and quest.dialogues[dialogueIndex] or nil
        if type(dialogue) == "table" then
            local step = { kind = "dialogue", index = dialogueIndex }
            local resolution = resolver:BuildFlowResolution(quest, step, dialogue, resolver:IsFlowStepPending("dialogue", dialogue), true, mode)
            if resolution then
                return resolution
            end
        end
    end

    for _, step in ipairs(steps) do
        local entry = resolver:GetFlowStepEntry(quest, step)
        if entry then
            local resolution = resolver:BuildFlowResolution(quest, step, entry, resolver:IsFlowStepPending(step.kind, entry), false, mode)
            if resolution then
                resolution.allowPing = (step.kind == "target" and resolution.allowPan)
                return resolution
            end
        end
    end
    return nil
end

local function ResolvePlayerMapTarget(resolver, quest, steps, options, mode)
    local flowIndex = tonumber(options.flowIndex)
    local targetIndex = tonumber(options.targetIndex)

    if targetIndex and not flowIndex then
        local target = type(quest.targets) == "table" and quest.targets[targetIndex] or nil
        if type(target) == "table" then
            local step = { kind = "target", index = targetIndex }
            local resolution = resolver:BuildFlowResolution(quest, step, target, resolver:IsFlowStepPending("target", target), true, mode)
            if resolution then
                return resolution
            end
        end
    end

    local firstPendingResolution = nil
    local firstAnyResolution = nil
    for _, step in ipairs(steps) do
        local entry = resolver:GetFlowStepEntry(quest, step)
        if entry then
            local pending = resolver:IsFlowStepPending(step.kind, entry)
            local resolution = resolver:BuildFlowResolution(quest, step, entry, pending, false, mode)
            if resolution then
                if pending then
                    firstPendingResolution = resolution
                    break
                end
                if not firstAnyResolution then
                    firstAnyResolution = resolution
                end
            end
        end
    end

    local chosen = firstPendingResolution or firstAnyResolution
    if chosen then
        chosen.allowPing = false
        return chosen
    end
    return nil
end

local function ResolveLegacyQuestMapFallback(resolver, quest)
    local mapId = tonumber(quest.mapId) or 0
    local areaCX, areaCY = resolver:ResolveQuestSearchArea(quest)
    local panX = areaCX or quest.targetX
    local panY = areaCY or quest.targetY

    if (mapId <= 0 or not panX or not panY) and type(quest.targets) == "table" then
        for _, t in ipairs(quest.targets) do
            if type(t) == "table" then
                if mapId <= 0 and (tonumber(t.mapId) or 0) > 0 then
                    mapId = tonumber(t.mapId)
                end
                if (not panX or not panY) and (t.areaCenterX and t.areaCenterY) then
                    panX, panY = t.areaCenterX, t.areaCenterY
                elseif (not panX or not panY) and t.targetX and t.targetY then
                    panX, panY = t.targetX, t.targetY
                end
            end
        end
    end

    if (mapId <= 0 or not panX or not panY) and type(quest.discoveries) == "table" then
        for _, d in ipairs(quest.discoveries) do
            if type(d) == "table" then
                if mapId <= 0 and (tonumber(d.mapId) or 0) > 0 then
                    mapId = tonumber(d.mapId)
                end
                if (not panX or not panY) and d.x and d.y then
                    panX, panY = d.x, d.y
                end
            end
        end
    end

    local mapName = type(quest.mapName) == "string" and quest.mapName or ""
    if mapName == "" and mapId > 0 then
        local resolvedMapName = resolver:NormalizeEsoResourceName(GetMapNameById(mapId))
        if resolvedMapName ~= "" then
            mapName = resolvedMapName
        end
    elseif mapName == "" and mapId <= 0 then
        local questZoneId = tonumber(quest.zoneId) or 0
        if questZoneId > 0 then
            local resolvedMapId = tonumber(GetMapIdByZoneId(questZoneId)) or 0
            if resolvedMapId > 0 then
                mapId = resolvedMapId
                local resolvedMapName = resolver:NormalizeEsoResourceName(GetMapNameById(mapId))
                if resolvedMapName ~= "" then
                    mapName = resolvedMapName
                end
            end
        end
    end
    if mapName == "" then
        local questZoneId = tonumber(quest.zoneId) or 0
        if questZoneId > 0 then
            local resolvedZoneName = resolver:NormalizeEsoResourceName(GetZoneNameById(questZoneId))
            if resolvedZoneName ~= "" then
                mapName = resolvedZoneName
            end
        end
    end

    return mapId, panX, panY, {
        kind = "quest",
        index = nil,
        entry = nil,
        mapId = mapId,
        mapName = mapName,
        panX = panX,
        panY = panY,
        needsWorldProjection = false,
        pending = false,
        selected = false,
        allowPan = true,
        allowPing = false,
        hiddenDiscovery = false,
    }
end

function MapTargetResolver:ResolveQuestMapTarget(quest, targetIndexOrOptions)
    if type(quest) ~= "table" then
        return 0, nil, nil, nil
    end
    local options = self:NormalizeResolutionOptions(targetIndexOrOptions)
    local mode = options.mode or "player"
    local steps = self:GetQuestFlowSteps(quest)

    local resolution
    if mode == "editor" then
        resolution = ResolveEditorMapTarget(self, quest, steps, options, mode)
    else
        resolution = ResolvePlayerMapTarget(self, quest, steps, options, mode)
    end
    if resolution then
        return resolution.mapId, resolution.panX, resolution.panY, resolution
    end

    return ResolveLegacyQuestMapFallback(self, quest)
end

function MapTargetResolver:ProjectWorldAreaToCurrentMap(quest, item)
    if type(item) ~= "table" or item.worldX == nil or item.worldZ == nil then
        return nil, nil, nil
    end

    local zoneId = tonumber(item.zoneId) or (quest and tonumber(quest.zoneId)) or 0
    if zoneId <= 0 then
        return nil, nil, nil
    end

    local worldX = tonumber(item.worldX)
    local worldY = tonumber(item.worldY) or 0
    local worldZ = tonumber(item.worldZ)
    if not worldX or not worldZ then
        return nil, nil, nil
    end

    local normX, normY = GetNormalizedWorldPosition(zoneId, worldX, worldY, worldZ)
    if not normX or not normY or normX <= 0 or normX >= 1 or normY <= 0 or normY >= 1 then
        return nil, nil, nil
    end

    local worldRadius = tonumber(item.radius) or Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    if worldRadius <= 0 then
        worldRadius = Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    end

    local edgeX, edgeY = GetNormalizedWorldPosition(zoneId, worldX + worldRadius, worldY, worldZ)
    local normRadius
    if edgeX and edgeY then
        local dx = edgeX - normX
        local dy = edgeY - normY
        normRadius = math.sqrt((dx * dx) + (dy * dy))
    end

    if not normRadius or normRadius <= 0 then
        normRadius = 0.015
    end

    return normX, normY, normRadius
end
