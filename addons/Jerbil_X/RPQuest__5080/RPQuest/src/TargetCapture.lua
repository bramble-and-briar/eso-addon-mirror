-- Ref: docs/adr/0002-modelo-de-dominio-captura-y-codec-de-comparticion.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
-- Ref: docs/adr/0017-objetivos-duelo-jugadores-y-event-duel-finished.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.TargetCapture = {}
local TargetCapture = Addon.TargetCapture

function TargetCapture:GetPlayerMapContext(forceSync, includeMapName)
    local mapSceneShowing = SCENE_MANAGER:IsShowing("worldMap")
    if forceSync or not mapSceneShowing then
        if not DoesCurrentMapMatchMapForPlayerLocation() then
            SetMapToPlayerLocation()
        end
    end

    local mapId = GetCurrentMapId() or 0
    local mapType = GetMapType()
    local zoneIndex = GetUnitZoneIndex("player") or GetCurrentMapZoneIndex() or 0
    local zoneId = (zoneIndex and zoneIndex > 0 and GetZoneId(zoneIndex)) or 0
    local mapName = (includeMapName ~= false and GetMapName()) or ""
    local normX, normY = 0.5, 0.5
    local x, y = GetMapPlayerPosition("player")
    if x and y then
        normX = x
        normY = y
    end
    local worldZoneId, worldX, worldY, worldZ = GetUnitWorldPosition("player")
    if zoneId == 0 and worldZoneId and worldZoneId > 0 then
        zoneId = worldZoneId
    end

    return {
        mapId = mapId,
        mapType = mapType,
        zoneId = zoneId,
        mapName = mapName,
        x = normX,
        y = normY,
        worldX = (worldZoneId and worldZoneId > 0 and worldX) or nil,
        worldY = (worldZoneId and worldZoneId > 0 and (worldY or 0)) or nil,
        worldZ = (worldZoneId and worldZoneId > 0 and worldZ) or nil,
    }
end

function TargetCapture:ValidateReticleTarget()
    if not DoesUnitExist("reticleover") then
        return false, Addon.Locale:Get("ALERT_NO_RETICLE_TARGET")
    end

    local isPlayer = IsUnitPlayer("reticleover")
    if isPlayer and AreUnitsEqual("reticleover", "player") then
        return false, Addon.Locale:Get("ALERT_INVALID_TARGET_PLAYER")
    end

    if IsUnitDead("reticleover") then
        return false, Addon.Locale:Get("ALERT_INVALID_TARGET_DEAD")
    end

    if not isPlayer then
        local reaction = GetUnitReaction("reticleover")
        if reaction == UNIT_REACTION_PLAYER_ALLY
            or reaction == UNIT_REACTION_COMPANION
            or reaction == UNIT_REACTION_NPC_ALLY then
            return false, Addon.Locale:Get("ALERT_INVALID_TARGET_FRIENDLY")
        end
        if not IsUnitAttackable("reticleover") and reaction ~= UNIT_REACTION_HOSTILE then
            return false, Addon.Locale:Get("ALERT_INVALID_TARGET_FRIENDLY")
        end
    end

    local rawName = GetUnitName("reticleover") or ""
    local cleanName = Addon.QuestRepository:NormalizeName(rawName)
    if cleanName == "" then
        return false, Addon.Locale:Get("ALERT_NO_RETICLE_TARGET")
    end

    return true, cleanName, isPlayer
end

function TargetCapture:CaptureFromReticle()
    local isValid, nameOrErr, isPlayer = self:ValidateReticleTarget()
    if not isValid then
        Addon.Announcements:ShowAlert(nameOrErr, true)
        return nil, nameOrErr
    end

    local ctx = self:GetPlayerMapContext(true)
    local poiIndex, masterPoiCompleted = Addon.WorldProfile:FindNearestZonePOI(ctx.zoneId, ctx.x, ctx.y)
    local draft, err = Addon.QuestRepository:SetDraftCapturedTarget({
        targetName = nameOrErr,
        isPlayer = (isPlayer == true),
        mapId = ctx.mapId,
        mapType = ctx.mapType,
        zoneId = ctx.zoneId,
        mapName = ctx.mapName,
        targetX = ctx.x,
        targetY = ctx.y,
        worldX = ctx.worldX,
        worldY = ctx.worldY,
        worldZ = ctx.worldZ,
        poiIndex = poiIndex,
        masterPoiCompleted = masterPoiCompleted,
    })

    if draft then
        local locText = (draft.mapName ~= "" and draft.mapName) or Addon.Locale:Get("LABEL_UNKNOWN_LOCATION")
        local displayTarget = draft.lastCapturedDisplay or (draft.targets and draft.targets[1] and draft.targets[1].name) or ""
        local msg = Addon.Locale:Get("ALERT_TARGET_CAPTURED", displayTarget, locText)
        Addon.Announcements:ShowAlert(msg, false)
        self:NotifyCaptureValidationWarning(draft)
    elseif type(err) == "string" then
        Addon.Announcements:ShowAlert(err, true)
    end

    return draft, err
end

function TargetCapture:NotifyCaptureValidationWarning(draft)
    if not draft or not Addon.WorldProfile or not Addon.WorldProfile.ValidateQuestForMaster then
        return
    end
    local res = Addon.WorldProfile:ValidateQuestForMaster(draft, draft.recipientAccount, draft.recipientCharacterName)
    if not res then return end
    if res.status == "red" and res.reason == "missing_dlc" then
        Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_CAPTURE_WARN_MISSING_DLC", res.accountName or ""), true)
    elseif res.status == "yellow" and res.reason == "phasing_mismatch" then
        Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_CAPTURE_WARN_PHASING", res.characterName or res.accountName or ""), true)
    end
end

function TargetCapture:CaptureDiscoveryPoint(customMessage, customRadius)
    local zoneId, worldX, worldY, worldZ = GetUnitWorldPosition("player")
    if not zoneId or zoneId == 0 or not worldX or not worldZ then
        local err = Addon.Locale:Get("ALERT_DISCOVERY_INVALID_POS")
        Addon.Announcements:ShowAlert(err, true)
        return nil, err
    end

    local ctx = self:GetPlayerMapContext(true)
    local poiIndex, masterPoiCompleted = Addon.WorldProfile:FindNearestZonePOI(zoneId, ctx.x, ctx.y)
    local draft = Addon.QuestRepository:GetDraft()
    local rawMsg = customMessage
    if type(rawMsg) ~= "string" or rawMsg == "" then
        rawMsg = draft.discoveryMessage or ""
    end
    local cleanMsg = rawMsg:gsub("^%s+", ""):gsub("%s+$", "")

    local radius = tonumber(customRadius) or draft.discoveryRadius or Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    local updatedDraft, countOrErr = Addon.QuestRepository:AddDraftDiscoveryPoint({
        zoneId = zoneId,
        worldX = worldX,
        worldY = worldY or 0,
        worldZ = worldZ,
        mapId = ctx.mapId,
        mapName = ctx.mapName,
        x = ctx.x,
        y = ctx.y,
        radius = radius,
        message = cleanMsg,
        poiIndex = poiIndex,
        masterPoiCompleted = masterPoiCompleted,
    })

    if updatedDraft then
        local locText = (ctx.mapName ~= "" and ctx.mapName) or Addon.Locale:Get("LABEL_UNKNOWN_LOCATION")
        local radiusMeters = math.floor(radius / 100)
        local alertMsg = Addon.Locale:Get("ALERT_DISCOVERY_CAPTURED", countOrErr or 1, locText, radiusMeters)
        Addon.Announcements:ShowAlert(alertMsg, false)
        self:NotifyCaptureValidationWarning(updatedDraft)
    elseif type(countOrErr) == "string" then
        Addon.Announcements:ShowAlert(countOrErr, true)
    end

    return updatedDraft, countOrErr
end
