SpellRadius = SpellRadius or {}

local ADDON_NAME = "SpellRadius"
local ABILITY_ID = 35441
local DURATION_MS = 22000
local RADIUS_CENTIMETERS = 2800
local SPHERE_RADIUS_METERS = RADIUS_CENTIMETERS / 100
local HORIZONTAL_RING_SPACING_METERS = 3
local SPHERE_CAP_HEIGHT_METERS = 27.9
local POST_TEXTURE = "SpellRadius/textures/solid.dds"
local RING_TEXTURE = "SpellRadius/textures/circle.dds"
local BLUE = { 0.10, 0.45, 1.00 }
local ALPHA = 0.65

SpellRadius.markers = {}
SpellRadius.controlPool = {}
SpellRadius.lastTriggerMs = 0
SpellRadius.learningStep = 0
SpellRadius.learnSingle = false
SpellRadius.sequenceStep = 1
SpellRadius.sequenceToken = 0
SpellRadius.lib3DBlockedUntilMs = 0
SpellRadius.positionSample = nil
SpellRadius.positionStatusValid = false
SpellRadius.castRawX = nil
SpellRadius.castRawY = nil
SpellRadius.castRawZ = nil
SpellRadius.preparedPosition = nil
SpellRadius.lastActionPosition = nil
SpellRadius.forcedCastPosition = nil

function SpellRadius:SetPositionStatus(valid, reason)
    self.positionStatusValid = valid == true
    self.positionStatusReason = reason or
        (self.positionStatusValid and "READY" or "POSITION UNAVAILABLE")

end

function SpellRadius:UpdatePositionStatus()
    local now = GetGameTimeMilliseconds()
    if now < self.lib3DBlockedUntilMs then
        self.positionSample = nil
        self:SetPositionStatus(false, string.format(
            "WAIT %.1f s",
            (self.lib3DBlockedUntilMs - now) / 1000
        ))
        return
    end
    if not Lib3D then
        self.positionSample = nil
        self:SetPositionStatus(false, "LIB3D MISSING")
        return
    end
    if not LibGPS2 then
        self.positionSample = nil
        self:SetPositionStatus(false, "LIBGPS2 MISSING")
        return
    end
    if not Lib3D.IsValidZone or not Lib3D:IsValidZone() then
        self.positionSample = nil
        self:SetPositionStatus(false, "INVALID LIB3D ZONE")
        return
    end

    local measurement = Lib3D:GetCurrentZoneMeasurement()
    if not measurement or not measurement:IsValid()
        or not measurement.globalToWorldFactor then
        self.positionSample = nil
        self:SetPositionStatus(false, "INVALID ZONE MEASUREMENT")
        return
    end

    local localX, localY = GetMapPlayerPosition("player")
    local globalX, globalY = LibGPS2:LocalToGlobal(localX, localY)
    local _, rawX, _, rawZ = GetUnitRawWorldPosition("player")
    if not globalX or not globalY or not rawX
        or (rawX == 0 and rawZ == 0) then
        self.positionSample = nil
        self:SetPositionStatus(false, "MAP OR RAW POSITION MISSING")
        return
    end

    local previous = self.positionSample
    self.positionSample = {
        globalX = globalX,
        globalY = globalY,
        rawX = rawX,
        rawZ = rawZ,
    }
    if not previous then
        self:SetPositionStatus(false, "SAMPLING POSITION...")
        return
    end

    local factor = measurement.globalToWorldFactor
    local mapDeltaX = (globalX - previous.globalX) * factor
    local mapDeltaZ = (globalY - previous.globalY) * factor
    local rawDeltaX = (rawX - previous.rawX) / 100
    local rawDeltaZ = (rawZ - previous.rawZ) / 100
    local errorX = mapDeltaX - rawDeltaX
    local errorZ = mapDeltaZ - rawDeltaZ
    local synchronizationError = math.sqrt(errorX * errorX + errorZ * errorZ)

    local isReady = synchronizationError <= 1.5
    self:SetPositionStatus(isReady, string.format(
        "%s - ERROR %.2f m",
        isReady and "READY" or "DESYNC",
        synchronizationError
    ))
end

function SpellRadius:RefreshWorldRootOrigin()
    -- Never overwrite the cast anchor. ESO automatically maintains the world
    -- transform of this TopLevelControl when its floating origin changes.
    return true
end

function SpellRadius:TriggerCircle()
    local now = GetGameTimeMilliseconds()
    if now - self.lastTriggerMs < 200 then return end
    self.lastTriggerMs = now

    if self.sequenceStep == 2 then
        self:ClearMarkers()
        self.sequenceStep = 1
        self.sequenceToken = self.sequenceToken + 1
        return
    end

    self:ClearMarkers()
    self:CreateCircle()
    self.sequenceStep = 2
    self.sequenceToken = self.sequenceToken + 1

    local token = self.sequenceToken
    zo_callLater(function()
        if self.sequenceToken == token then
            self:ClearMarkers()
            self.sequenceStep = 1
            self.sequenceToken = self.sequenceToken + 1
        end
    end, DURATION_MS)
end

function SpellRadius:IsTrackedAbility(abilityId)
    if not abilityId or abilityId == 0 then return false end
    if abilityId == ABILITY_ID then return true end
    if self.saved.learnedAbilityId1 ~= 0
        and abilityId == self.saved.learnedAbilityId1 then
        return true
    end
    if self.saved.learnedAbilityId2 ~= 0
        and abilityId == self.saved.learnedAbilityId2 then
        return true
    end

    local usedName = GetAbilityName(abilityId)
    local trackedName = GetAbilityName(ABILITY_ID)
    return usedName ~= "" and trackedName ~= "" and usedName == trackedName
end

function SpellRadius:DeleteMarker(marker, generation)
    if generation and marker.spellRadiusGeneration ~= generation then return end

    local found = false
    for index = #self.markers, 1, -1 do
        if self.markers[index] == marker then
            table.remove(self.markers, index)
            found = true
            break
        end
    end

    if found and marker then
        marker:SetHidden(true)
        marker.spellRadiusActive = false
        table.insert(self.controlPool, marker)
    end
end

function SpellRadius:ClearMarkers()
    self.castRawX = nil
    self.castRawY = nil
    self.castRawZ = nil
    for index = #self.markers, 1, -1 do
        local marker = self.markers[index]
        self.markers[index] = nil
        if marker then
            marker:SetHidden(true)
            marker.spellRadiusActive = false
            table.insert(self.controlPool, marker)
        end
    end
end

function SpellRadius:AcquireControl()
    local marker = table.remove(self.controlPool)
    if not marker then
        marker = GetWindowManager():CreateControl(
            nil,
            self.worldRoot,
            CT_TEXTURE
        )
        marker:Create3DRenderSpace()
    end

    -- 3D properties are not inherited reliably from the top-level parent.
    -- Keep every ring in the world/background pass and explicitly opt each
    -- control into scene-depth testing, including controls reused from pool.
    marker:SetDrawTier(DT_LOW)
    marker:SetDrawLayer(DL_BACKGROUND)
    marker:SetDrawLevel(0)
    marker:Set3DRenderSpaceUsesDepthBuffer(true)
    marker.spellRadiusGeneration = (marker.spellRadiusGeneration or 0) + 1
    marker.spellRadiusActive = true
    marker:SetColor(BLUE[1], BLUE[2], BLUE[3], ALPHA)
    marker:SetHidden(false)
    table.insert(self.markers, marker)
    return marker
end

function SpellRadius:UpdateMarkerPositions()
    -- Deliberately empty. The complete wall transform is immutable.
end

function SpellRadius:UpdateFixedWorldAnchor()
    if not self.worldRoot then return end

    if not self.castRawX then
        -- Pre-warm the top-level world transform before the spell is used.
        -- The saved sample is at most one frame old when CreateCircle reads it.
        local _, rawX, rawY, rawZ = GetUnitRawWorldPosition("player")
        if not rawX or (rawX == 0 and rawY == 0 and rawZ == 0) then return end
        local renderX, renderY, renderZ =
            WorldPositionToGuiRender3DPosition(rawX, rawY, rawZ)
        if renderX then
            self.preparedPosition = {
                rawX = rawX,
                rawY = rawY,
                rawZ = rawZ,
                renderX = renderX,
                renderY = renderY,
                renderZ = renderZ,
                sampledAtMs = GetGameTimeMilliseconds(),
            }
            self.worldRoot:Set3DRenderSpaceOrigin(
                renderX,
                renderY,
                renderZ
            )
        end
        return
    end

    -- Reconvert the immutable cast point. This follows ESO's moving render
    -- origin, never the player's current position.
    local renderX, renderY, renderZ = WorldPositionToGuiRender3DPosition(
        self.castRawX,
        self.castRawY,
        self.castRawZ
    )
    if renderX then
        self.worldRoot:Set3DRenderSpaceOrigin(renderX, renderY, renderZ)
    end
end

function SpellRadius:AnchorMarkerOnce(marker, fixedYaw)
    local renderX, renderY, renderZ = WorldPositionToGuiRender3DPosition(
        marker.spellRadiusRawX,
        marker.spellRadiusRawY,
        marker.spellRadiusRawZ
    )
    if not renderX then return false end
    marker:Set3DRenderSpaceOrigin(renderX, renderY, renderZ)
    if marker.spellRadiusKind == "post" then
        marker.spellRadiusFixedYaw = fixedYaw or 0
        marker:Set3DRenderSpaceOrientation(0, marker.spellRadiusFixedYaw, 0)
    else
        marker:Set3DRenderSpaceOrientation(-math.pi / 2, 0, 0)
    end
    return true
end

function SpellRadius:ScheduleMarker(marker)
    local generation = marker.spellRadiusGeneration
    zo_callLater(function()
        self:DeleteMarker(marker, generation)
    end, DURATION_MS)
end

function SpellRadius:PromoteMarkersToGlobal(entries, castRawX, castRawY, castRawZ)
    if GetGameTimeMilliseconds() < self.lib3DBlockedUntilMs then
        return false
    end

    if not Lib3D
        or not LibGPS2
        or not Lib3D.IsValidZone
        or not Lib3D:IsValidZone() then
        return false
    end

    local measurement = Lib3D:GetCurrentZoneMeasurement()
    if not measurement or not measurement:IsValid() then return false end

    -- Map coordinates can lag while the player moves. Read them after the
    -- delay, then subtract the exact raw-world displacement made since cast.
    local localX, localY = GetMapPlayerPosition("player")
    local currentGlobalX, currentGlobalY = LibGPS2:LocalToGlobal(localX, localY)
    local _, currentRawX, _, currentRawZ = GetUnitRawWorldPosition("player")
    if not currentGlobalX or not currentGlobalY or not currentRawX then
        return false
    end

    local factor = measurement.globalToWorldFactor
    if not factor or factor == 0 then return false end
    local globalX = currentGlobalX
        - ((currentRawX - castRawX) / 100) / factor
    local globalY = currentGlobalY
        - ((currentRawZ - castRawZ) / 100) / factor

    local actualX, actualY, actualZ =
        WorldPositionToGuiRender3DPosition(castRawX, castRawY, castRawZ)
    local centerWorldX, centerWorldZ = Lib3D:GlobalToWorld(globalX, globalY)
    if not actualX or not centerWorldX or not centerWorldZ then return false end

    local candidateX, candidateY, candidateZ =
        WorldPositionToGuiRender3DPosition(
            centerWorldX * 100,
            castRawY,
            centerWorldZ * 100
        )
    if not candidateX then return false end

    local calibrationX = actualX - candidateX
    local calibrationY = actualY - candidateY
    local calibrationZ = actualZ - candidateZ
    local radiusGlobal = measurement:MetersToGlobalDistance(
        RADIUS_CENTIMETERS / 100
    )

    for index = 1, #entries do
        local entry = entries[index]
        local marker = entry.marker
        if marker.spellRadiusActive
            and marker.spellRadiusGeneration == entry.generation then
            if entry.angle then
                marker.spellRadiusGlobalX =
                    globalX + math.cos(entry.angle) * radiusGlobal
                marker.spellRadiusGlobalY =
                    globalY + math.sin(entry.angle) * radiusGlobal
            else
                marker.spellRadiusGlobalX = globalX
                marker.spellRadiusGlobalY = globalY
            end
            marker.spellRadiusCalibrationX = calibrationX
            marker.spellRadiusCalibrationY = calibrationY
            marker.spellRadiusCalibrationZ = calibrationZ
            marker.spellRadiusWasPromoted = true
        end
    end

    self:UpdateMarkerPositions()
    return true
end

function SpellRadius:CreateCircle()
    local now = GetGameTimeMilliseconds()
    local forced = self.forcedCastPosition
    local prepared = forced or self.preparedPosition
    self.forcedCastPosition = nil
    local rawX, rawY, rawZ
    local centerX, centerY, centerZ

    if prepared and (forced or now - prepared.sampledAtMs <= 100) then
        rawX, rawY, rawZ = prepared.rawX, prepared.rawY, prepared.rawZ
        centerX, centerY, centerZ =
            prepared.renderX, prepared.renderY, prepared.renderZ
    else
        local _
        _, rawX, rawY, rawZ = GetUnitRawWorldPosition("player")
    end
    if not rawX or (rawX == 0 and rawY == 0 and rawZ == 0) then
        return false, "The raw cast position is unavailable."
    end

    if not centerX then
        centerX, centerY, centerZ =
            WorldPositionToGuiRender3DPosition(rawX, rawY, rawZ)
    end
    if not centerX then
        return false, "The cast position cannot be converted to render space."
    end

    -- The TopLevelControl is the only absolute object. ESO automatically
    -- compensates it when the floating GUI origin changes. All textures below
    -- use meter offsets local to this captured center.
    self.castRawX = rawX
    self.castRawY = rawY
    self.castRawZ = rawZ
    self.worldRoot:Set3DRenderSpaceOrigin(centerX, centerY, centerZ)

    -- Do not sample map coordinates here: they lag while the player moves.
    local globalX, globalY
    local calibrationX, calibrationY, calibrationZ = 0, 0, 0
    local middleLocalHeight = 0.15

    -- Each horizontal ring is a cross-section of a 28 m sphere. Its radius
    -- shrinks with vertical distance from the center, unlike the old cylinder
    -- where every ring incorrectly kept the full 28 m radius.
    local function createSphereRing(height)
        local squaredRadius = SPHERE_RADIUS_METERS * SPHERE_RADIUS_METERS
            - height * height
        if squaredRadius <= 0 then return end
        local ringRadius = math.sqrt(squaredRadius)
        local marker = self:AcquireControl()
        marker.spellRadiusKind = "ring"
        marker.spellRadiusGlobalX = globalX
        marker.spellRadiusGlobalY = globalY
        marker.spellRadiusWorldHeight = middleLocalHeight + height
        marker.spellRadiusRawX = 0
        marker.spellRadiusRawY = middleLocalHeight + height
        marker.spellRadiusRawZ = 0
        marker.spellRadiusCalibrationX = calibrationX
        marker.spellRadiusCalibrationY = calibrationY
        marker.spellRadiusCalibrationZ = calibrationZ
        marker.spellRadiusWasPromoted = globalX ~= nil
        marker:SetTexture(RING_TEXTURE)
        marker:Set3DRenderSpaceUsesDepthBuffer(true)
        marker:Set3DLocalDimensions(ringRadius * 2, ringRadius * 2)
        marker:Set3DRenderSpaceOrigin(
            marker.spellRadiusRawX,
            marker.spellRadiusRawY,
            marker.spellRadiusRawZ
        )
        marker:Set3DRenderSpaceOrientation(-math.pi / 2, 0, 0)
        self:ScheduleMarker(marker)
    end

    -- Main cross-sections every 3 m, centered on the cast point.
    for height = -27, 27, HORIZONTAL_RING_SPACING_METERS do
        createSphereRing(height)
    end

    -- Small cap rings make the two poles visible without creating a forbidden
    -- zero-sized texture exactly at -28 m and +28 m.
    createSphereRing(-SPHERE_CAP_HEIGHT_METERS)
    createSphereRing(SPHERE_CAP_HEIGHT_METERS)

    return true
end

function SpellRadius:OnAbilityUsed(actionSlotIndex)
    local abilityId = GetSlotBoundId(actionSlotIndex, GetActiveHotbarCategory())
    if not abilityId or abilityId == 0 then
        abilityId = GetSlotBoundId(actionSlotIndex)
    end

    -- Capture the action-frame position even when the base effect ID is only
    -- reported later by EVENT_EFFECT_CHANGED.
    local _, actionRawX, actionRawY, actionRawZ =
        GetUnitRawWorldPosition("player")
    if actionRawX and not (
        actionRawX == 0 and actionRawY == 0 and actionRawZ == 0
    ) then
        local actionRenderX, actionRenderY, actionRenderZ =
            WorldPositionToGuiRender3DPosition(
                actionRawX,
                actionRawY,
                actionRawZ
            )
        if actionRenderX then
            self.lastActionPosition = {
                rawX = actionRawX,
                rawY = actionRawY,
                rawZ = actionRawZ,
                renderX = actionRenderX,
                renderY = actionRenderY,
                renderZ = actionRenderZ,
                sampledAtMs = GetGameTimeMilliseconds(),
                abilityId = abilityId,
            }
        end
    end

    if self.learningStep > 0 then
        if abilityId and abilityId ~= 0 then
            local step = self.learningStep
            self.saved["learnedAbilityId" .. step] = abilityId
            d(string.format(
                "SpellRadius learned step %d: %s (ID %d)",
                step,
                GetAbilityName(abilityId),
                abilityId
            ))

            if self.learnSingle then
                self.learningStep = 0
                self.learnSingle = false
                d(string.format("SpellRadius: stage %d is now saved.", step))
            elseif step == 1 then
                self.learningStep = 2
                d("SpellRadius: now use the second-stage action.")
            else
                self.learningStep = 0
                d("SpellRadius: both stages are now saved.")
            end

            self:TriggerCircle()
        else
            self.learningStep = 0
            self.learnSingle = false
            d("SpellRadius error: no ability ID was received. Use /srlearn and try again.")
        end
        return
    end

    if self:IsTrackedAbility(abilityId) then
        self.forcedCastPosition = self.lastActionPosition
        self:TriggerCircle()
    end
end

function SpellRadius:OnEffectChanged(changeType, unitTag, abilityId)
    -- Once the real action-slot ID has been learned, use that single source
    -- so one cast cannot toggle the wall twice through two different events.
    if self.saved.learnedAbilityId1 ~= 0
        or self.saved.learnedAbilityId2 ~= 0 then
        return
    end

    if changeType == EFFECT_RESULT_GAINED
        and unitTag == "player"
        and abilityId == ABILITY_ID then
        local actionPosition = self.lastActionPosition
        if actionPosition and GetGameTimeMilliseconds()
            - actionPosition.sampledAtMs <= 5000 then
            self.forcedCastPosition = actionPosition
        end
        self:TriggerCircle()
    end
end

function SpellRadius:Initialize()
    -- RdKGroupTool parents all beam textures to a dedicated top-level 3D
    -- control. ESO does not reliably render these controls directly on GuiRoot.
    self.worldRoot = GetWindowManager():CreateTopLevelWindow(
        ADDON_NAME .. "WorldRoot"
    )
    self.worldRoot:Create3DRenderSpace()
    self.worldRoot:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    self.worldRoot:Set3DRenderSpaceUsesDepthBuffer(true)
    self.worldRoot:SetDrawTier(DT_LOW)
    self.worldRoot:SetDrawLayer(DL_BACKGROUND)
    self.worldRoot:SetDrawLevel(0)
    self.worldRoot:SetHidden(false)

    self:SetPositionStatus(false)

    self.saved = ZO_SavedVars:NewAccountWide(
        "SpellRadiusSavedVariables",
        1,
        nil,
        {
            learnedAbilityId = 0,
            learnedAbilityId1 = 0,
            learnedAbilityId2 = 0,
        }
    )

    -- Preserve the ID learned with versions prior to 1.2.0 as stage one.
    if self.saved.learnedAbilityId1 == 0
        and self.saved.learnedAbilityId ~= 0 then
        self.saved.learnedAbilityId1 = self.saved.learnedAbilityId
    end

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME,
        EVENT_ACTION_SLOT_ABILITY_USED,
        function(_, actionSlotIndex)
            self:OnAbilityUsed(actionSlotIndex)
        end
    )

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME .. "ZoneReset",
        EVENT_PLAYER_DEACTIVATED,
        function()
            self:ClearMarkers()
            self.preparedPosition = nil
            self.lastActionPosition = nil
            self.forcedCastPosition = nil
            self.worldRoot:Set3DRenderSpaceOrigin(0, 0, 0)
            self.positionSample = nil
            self:SetPositionStatus(false)
            self.sequenceStep = 1
            self.sequenceToken = self.sequenceToken + 1
            self.lib3DBlockedUntilMs = GetGameTimeMilliseconds() + 5000
        end
    )

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME .. "WorldActivated",
        EVENT_PLAYER_ACTIVATED,
        function()
            self:ClearMarkers()
            self.preparedPosition = nil
            self.lastActionPosition = nil
            self.forcedCastPosition = nil
            self.worldRoot:Set3DRenderSpaceOrigin(0, 0, 0)
            self.positionSample = nil
            self:SetPositionStatus(false)
            self.sequenceStep = 1
            self.sequenceToken = self.sequenceToken + 1
            self.lib3DBlockedUntilMs = GetGameTimeMilliseconds() + 5000

        end
    )

    local function resetAfterLifeStateChange(blockLib3D)
        self:ClearMarkers()
        self.preparedPosition = nil
        self.lastActionPosition = nil
        self.forcedCastPosition = nil
        self.worldRoot:Set3DRenderSpaceOrigin(0, 0, 0)
        self.positionSample = nil
        self:SetPositionStatus(false)
        self.sequenceStep = 1
        self.sequenceToken = self.sequenceToken + 1
        if blockLib3D then
            self.lib3DBlockedUntilMs = GetGameTimeMilliseconds() + 5000
        end
    end

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME .. "PlayerDead",
        EVENT_PLAYER_DEAD,
        function()
            resetAfterLifeStateChange(false)
        end
    )

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME .. "PlayerAlive",
        EVENT_PLAYER_ALIVE,
        function()
            resetAfterLifeStateChange(true)
        end
    )

    -- With no active circle this loop pre-warms the parent from a position
    -- sampled every frame. With a circle it converts only the frozen cast point.
    EVENT_MANAGER:RegisterForUpdate(
        ADDON_NAME .. "FixedWorldAnchor",
        0,
        function()
            self:UpdateFixedWorldAnchor()
        end
    )

    EVENT_MANAGER:RegisterForUpdate(
        ADDON_NAME .. "PositionStatusUpdate",
        100,
        function()
            self:UpdatePositionStatus()
        end
    )

    EVENT_MANAGER:RegisterForEvent(
        ADDON_NAME .. "Effect",
        EVENT_EFFECT_CHANGED,
        function(_, changeType, _, _, unitTag, _, _, _, _, _, _, _, _, _, _, abilityId)
            self:OnEffectChanged(changeType, unitTag, abilityId)
        end
    )
    EVENT_MANAGER:AddFilterForEvent(
        ADDON_NAME .. "Effect",
        EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_ABILITY_ID,
        ABILITY_ID
    )
    EVENT_MANAGER:AddFilterForEvent(
        ADDON_NAME .. "Effect",
        EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_UNIT_TAG,
        "player"
    )

    SLASH_COMMANDS["/srtest"] = function()
        local success, errorMessage = self:CreateCircle()
        if success then
            d("SpellRadius: 28 m spherical boundary, drawn as horizontal cross-sections for 22 seconds.")
        else
            d("SpellRadius error: " .. tostring(errorMessage))
        end
    end

    SLASH_COMMANDS["/srpos"] = function()
        d("SpellRadius position: " .. tostring(self.positionStatusReason))
    end

    SLASH_COMMANDS["/srlearn"] = function()
        self:ClearMarkers()
        self.sequenceStep = 1
        self.sequenceToken = self.sequenceToken + 1
        self.learningStep = 1
        self.learnSingle = false
        d("SpellRadius: use the first-stage action now, then the second-stage action.")
    end

    SLASH_COMMANDS["/srlearn1"] = function()
        self.learningStep = 1
        self.learnSingle = true
        d("SpellRadius: use the first-stage action now.")
    end

    SLASH_COMMANDS["/srlearn2"] = function()
        self.learningStep = 2
        self.learnSingle = true
        d("SpellRadius: use the second-stage action now.")
    end
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    SpellRadius:Initialize()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
