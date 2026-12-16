local getCurrentMapId = GetCurrentMapId
local getMapType = GetMapType
local getMapMeterCoefficient = MapRadarWorldScale.GetMeterCoefficient -- WorldScaleCalibrator.lua loads first

-- Localize global objects for better performance (UpdatePin runs per pin on every draw tick)
local MR = MapRadar -- MapRadar.lua loads first, so this is the final table
local callbackManager = CALLBACK_MANAGER
local zoStrformat = zo_strformat
local sqrt, min, max, abs, floor = math.sqrt, math.min, math.max, math.abs, math.floor
local atan2, asin, sin, cos, pi = math.atan2, math.asin, math.sin, math.cos, math.pi
local tableSort = table.sort
local CENTER = CENTER

MapRadarPinBase = {}

-- Meter coefficient of the current map, refreshed once per batch of pin updates instead of per pin
local meterCoefficient, isMeterCalibrated = 0.005, false
local meterMapId = nil

-- Range skip: an out of range pin cannot come into range before the player has travelled the gap,
-- so it is not checked again until then. travel is the player's total path in meters; a new
-- rangeEpoch drops every skip when the map, its scale or the range setting change.
local travel = 0
local lastPlayerX, lastPlayerY = nil, nil
local rangeEpoch = 0
local rangeMaxDistance = nil

-- Pins to redraw while the player stands still (edge stacking easing, duplicate changes).
-- Weak keys, so disposed pins drop out on their own.
local dirtyPins = setmetatable({}, {__mode = "k"})

-- The pin callbacks (OnMapRadar_NewPin, _RemovePin, _UpdatePin) only fire while something counts them (the analyzer):
-- UpdatePin runs per pin on every draw tick, and a fired callback costs even with no listener
local isPinCallbacksEnabled = false
function MapRadarPinBase.SetPinCallbacksEnabled(enabled)
    isPinCallbacksEnabled = enabled
end

-- ========================================================================================
-- helper methods

local function getMeterCoefficient(mapId)

    -- Zone data, then calibrated value, then temporary approximation (see WorldScaleCalibrator)
    local coefficient, isCalibrated = getMapMeterCoefficient(mapId)
    if coefficient ~= nil then
        return coefficient, isCalibrated
    end

    local mapType = getMapType()
    if mapType == MAPTYPE_SUBZONE then
        -- Default sub-zone coefficient
        return 0.00145, false
    end

    if mapType == MAPTYPE_ZONE then
        -- Default main zone coefficient
        return 0.0003, false
    end

    -- Default for any other smaller map (very imprecise as they usually are between 0.001 and 0.009)
    return 0.005, false
end

-- Call once before each batch of UpdatePin calls (draw tick, newly created pins)
function MapRadarPinBase.RefreshMeterCoefficient()
    local mapId = getCurrentMapId()
    local coefficient, isCalibrated = getMeterCoefficient(mapId)

    -- Pin distances change with the map or its scale, so stored range skips no longer hold
    if mapId ~= meterMapId or coefficient ~= meterCoefficient then
        meterMapId = mapId
        rangeEpoch = rangeEpoch + 1
        lastPlayerX = nil
    end

    meterCoefficient, isMeterCalibrated = coefficient, isCalibrated
end

-- Call once per draw tick, after RefreshMeterCoefficient
function MapRadarPinBase.TrackTravel(playerX, playerY)
    -- Range changed (slider, mode switch): check every pin again
    local maxDistance = MR.modeSettings.maxDistance
    if maxDistance ~= rangeMaxDistance then
        rangeMaxDistance = maxDistance
        rangeEpoch = rangeEpoch + 1
    end

    if lastPlayerX ~= nil then
        local dx, dy = playerX - lastPlayerX, playerY - lastPlayerY
        travel = travel + sqrt(dx * dx + dy * dy) / meterCoefficient
    end
    lastPlayerX, lastPlayerY = playerX, playerY
end

-- ========================================================================================
-- Edge stacking: pins clamped to the radar edge push each other outward instead of overlapping

local EDGE_STACK_MAX_ROWS = 3 -- how many of its own diameters a pin can be pushed off the edge
local EDGE_STACK_MAX_PASSES = 6 -- collision passes per pin (a push can land on the next placed pin)
local EDGE_STACK_EASE = 0.3 -- part of the remaining offset applied per draw tick
local TWO_PI = 2 * pi

-- Reused between passes to avoid table allocations
local edgePins = {}
local edgeBuckets = {} -- bearing bucket -> pins already placed in it
local edgeBucketSizes = {}

local hasEdgeOffsets = false
local isLayoutChanged = true -- set when pins are redrawn; the layout cannot change otherwise

local function compareEdgePins(a, b)
    return a.edgeOrder < b.edgeOrder
end

local function collectEdgePins(pins, count)
    for _, radarPin in pairs(pins) do
        if radarPin.isOnEdge then
            count = count + 1
            edgePins[count] = radarPin

            -- Quest and group pins claim the edge first, the rest follow from the closest
            local distance = radarPin.distance
            radarPin.edgeOrder = radarPin.showAlways and distance - 1e9 or distance
        elseif radarPin.edgeTarget ~= 0 then
            radarPin.edgeTarget = 0
        end
    end
    return count
end

local function resetEdgeTargets(pins)
    for _, radarPin in pairs(pins) do
        if radarPin.edgeTarget ~= 0 then
            radarPin.edgeTarget = 0
            dirtyPins[radarPin] = true
        end
    end
end

-- Recomputes edge stacking offsets (edgeTarget) from the pin state of the last draw tick.
-- Overlaps depend only on bearing differences and distance order, not on camera heading,
-- so this runs on a slow loop and the draw loop just eases each pin towards its target.
function MapRadarPinBase.StackEdgePins()
    if not MR.modeSettings.stackEdgePins then
        if hasEdgeOffsets then
            resetEdgeTargets(MR.activePins)
            resetEdgeTargets(MR.customPinLayer)
            hasEdgeOffsets = false
        end
        return
    end

    -- Nothing redrawn since the last pass (e.g. standing still), so the layout is the same
    if not isLayoutChanged then
        return
    end
    isLayoutChanged = false

    local count = collectEdgePins(MR.activePins, 0)
    count = collectEdgePins(MR.customPinLayer, count)

    hasEdgeOffsets = false
    if count == 0 then
        return
    end

    local radius = MR.maxRadarDistance
    tableSort(edgePins, compareEdgePins)

    -- Bucket by bearing so each pin is only checked against placed pins with a similar bearing.
    -- Bucket width covers the widest overlap angle (largest pin on the edge; further out it only narrows).
    local maxSize = 0
    for i = 1, count do
        maxSize = max(maxSize, edgePins[i].scaledSize)
    end

    local bucketCount = 1
    if radius > maxSize then
        bucketCount = floor(TWO_PI / (2 * asin(maxSize / (2 * radius))))
        if bucketCount < 3 then
            bucketCount = 1 -- neighbour buckets would wrap onto each other
        end
    end
    local neighbourSpan = bucketCount > 1 and 1 or 0

    for b = 1, bucketCount do
        edgeBuckets[b] = edgeBuckets[b] or {}
        edgeBucketSizes[b] = 0
    end

    for i = 1, count do
        local radarPin = edgePins[i]
        local bearing = radarPin.bearing
        local ux, uy = sin(bearing), cos(bearing)
        local size = radarPin.scaledSize
        local maxOffset = EDGE_STACK_MAX_ROWS * size
        local bucket = floor((bearing + pi) / TWO_PI * bucketCount) % bucketCount + 1

        -- Slide along the bearing past every placed pin it overlaps, to the point where both just touch
        local r = radius
        local passes = 0
        local isMoved = true
        while isMoved and passes < EDGE_STACK_MAX_PASSES and r - radius < maxOffset do
            isMoved = false
            passes = passes + 1

            for offset = -neighbourSpan, neighbourSpan do
                local b = (bucket - 1 + offset) % bucketCount + 1
                local placed = edgeBuckets[b]

                for j = 1, edgeBucketSizes[b] do
                    local other = placed[j]
                    local ox, oy = other.edgeX, other.edgeY
                    local touchDistance = (size + other.scaledSize) * 0.5
                    local touchSquared = touchDistance * touchDistance
                    local ddx, ddy = r * ux - ox, r * uy - oy

                    if ddx * ddx + ddy * ddy + 0.01 < touchSquared then
                        local along = ux * ox + uy * oy
                        local acrossSquared = ox * ox + oy * oy - along * along
                        r = along + sqrt(max(0, touchSquared - acrossSquared))
                        isMoved = true
                    end
                end
            end
        end

        -- Pins that do not fit stay overlapping on the outermost row
        local target = r - radius
        if target > maxOffset then
            target = maxOffset
        end

        r = radius + target
        radarPin.edgeX = r * ux
        radarPin.edgeY = r * uy

        local bucketSize = edgeBucketSizes[bucket] + 1
        edgeBucketSizes[bucket] = bucketSize
        edgeBuckets[bucket][bucketSize] = radarPin

        if abs(target - radarPin.edgeTarget) > 0.5 then
            dirtyPins[radarPin] = true
        end
        if target ~= 0 then
            hasEdgeOffsets = true
        end
        radarPin.edgeTarget = target
    end

    -- Drop references so disposed pins are not kept alive until the next pass
    for i = 1, count do
        edgePins[i] = nil
    end
    for b = 1, bucketCount do
        local placed = edgeBuckets[b]
        for j = 1, edgeBucketSizes[b] do
            placed[j] = nil
        end
        edgeBucketSizes[b] = 0
    end
end

-- Draw tick for a large pin list (HarvestMap): pins waiting out a range skip are passed over
-- without a method call, which is most of their cost
function MapRadarPinBase.UpdatePins(pins, playerX, playerY, heading)
    for _, radarPin in pairs(pins) do
        if radarPin.skipEpoch ~= rangeEpoch or travel >= radarPin.skipUntilTravel then
            radarPin:UpdatePin(playerX, playerY, heading, true)
        end
    end
end

-- Draw tick while the player stands still: redraw only pins easing to a new edge offset or whose
-- duplicate state changed, until they settle
function MapRadarPinBase.UpdateDirtyPins(playerX, playerY, heading)
    for radarPin in pairs(dirtyPins) do
        if radarPin.texture == nil then
            dirtyPins[radarPin] = nil -- disposed, or out of range without controls
        else
            radarPin:UpdatePin(playerX, playerY, heading, true)
            if not radarPin.isOnEdge or abs(radarPin.edgeTarget - radarPin.edgeOffset) < 0.05 then
                dirtyPins[radarPin] = nil
            end
        end
    end
end

-- ========================================================================================
-- Duplicates: pins with the same looking icon closer than DUPLICATE_DISTANCE (e.g. one POI added by
-- several addons, or several quest conditions on one spot) are drawn once

local DUPLICATE_DISTANCE = 10 -- meters

-- Icons that look the same but come from different files: lowercase path part -> replacement
local ICON_ALIASES = {
    {"repeatablequest_", "quest_"} -- repeatableQuest_icon_door looks like quest_icon_door
}

-- Reused between passes to avoid table allocations
local iconKeys = {} -- texture path -> key shared by icons that look the same
local iconPins = {} -- icon key -> pins in range with it
local iconPinCounts = {}

local function getIconKey(texturePath)
    local key = iconKeys[texturePath]
    if key == nil then
        key = texturePath:lower()
        for _, alias in ipairs(ICON_ALIASES) do
            key = key:gsub(alias[1], alias[2])
        end
        iconKeys[texturePath] = key
    end
    return key
end

-- Which of two duplicates stays drawn: quest pointer, then always shown pins, then lower key (stable)
local function isPreferredDuplicate(a, b)
    local aPriority = (a.pointer and 2 or 0) + (a.showAlways and 1 or 0)
    local bPriority = (b.pointer and 2 or 0) + (b.showAlways and 1 or 0)
    if aPriority ~= bPriority then
        return aPriority > bPriority
    end

    local aKey, bKey = a.key, b.key
    if type(aKey) == type(bKey) then
        return aKey < bKey
    end
    return tostring(aKey) < tostring(bKey)
end

-- Marks isDuplicate on pins in range. Call after RefreshMeterCoefficient (pin positions are map coords).
function MapRadarPinBase.MarkDuplicates(pins)
    local maxDistance = MR.modeSettings.maxDistance

    -- Group pins in range by icon; out of range ones are hidden anyway
    for _, radarPin in pairs(pins) do
        if radarPin.showAlways or radarPin.distance <= maxDistance then
            local icon = getIconKey(radarPin.texturePath)
            local group = iconPins[icon]
            if group == nil then
                group = {}
                iconPins[icon] = group
            end
            local count = (iconPinCounts[icon] or 0) + 1
            iconPinCounts[icon] = count
            group[count] = radarPin

            radarPin.wasDuplicate = radarPin.isDuplicate
            radarPin.isDuplicate = false
        else
            radarPin.isDuplicate = false
        end
    end

    local thresholdSquared = DUPLICATE_DISTANCE * meterCoefficient
    thresholdSquared = thresholdSquared * thresholdSquared

    for icon, group in pairs(iconPins) do
        local count = iconPinCounts[icon]

        for i = 1, count - 1 do
            local a = group[i]
            if not a.isDuplicate then
                for j = i + 1, count do
                    local b = group[j]
                    if not b.isDuplicate then
                        local dx, dy = a.x - b.x, a.y - b.y
                        if dx * dx + dy * dy < thresholdSquared then
                            if isPreferredDuplicate(a, b) then
                                b.isDuplicate = true
                            else
                                a.isDuplicate = true
                                break
                            end
                        end
                    end
                end
            end
        end

        -- Show or hide changed pins even while the player stands still, and drop references
        -- so disposed pins are not kept alive until the next pass
        for i = 1, count do
            local radarPin = group[i]
            if radarPin.isDuplicate ~= radarPin.wasDuplicate then
                dirtyPins[radarPin] = true
            end
            group[i] = nil
        end
        iconPinCounts[icon] = 0
    end
end

-- ========================================================================================
-- MapRadarPinBase handling methods

-- The quest pointer shows while its pin does and pointers are switched on; only touched when that changes
local function setPointerHidden(radarPin, hidden)
    if radarPin.isPointerHidden ~= hidden then
        radarPin.isPointerHidden = hidden
        radarPin.pointer:SetHidden(hidden)
    end
end

function MapRadarPinBase:SetHidden(flag)
    -- Called on every draw tick, so only touch the controls when the state changes
    if self.isHidden == flag or self.texture == nil then
        return
    end
    self.isHidden = flag

    self.texture:SetHidden(flag)
    if self.label ~= nil then
        self.label:SetHidden(flag)
    end
    if self.pointer ~= nil then
        setPointerHidden(self, flag or not MR.modeSettings.showPointers)
    end
end

-- Returns isVisible, isOutOfRange
function MapRadarPinBase:SetVisibility(isCalibrated)
    -- modeSettings is replaced on mode switch, so read it per call
    local modeSettings = MR.modeSettings
    local distance = self.distance

    -- Most pin types they should be visible only in certain range
    if not self.showAlways and distance > modeSettings.maxDistance then
        -- d(zo_strformat("Pin is not visible: <<1>>  <<2>> > <<3>>", self.key, self.distance, MapRadar.modeSettings.maxDistance))
        if self.hasLazyControls then
            self:ReleaseControls()
        else
            self:SetHidden(true)
        end
        return false, true
    end

    -- Another pin with the same icon is drawn on this spot (see MarkDuplicates)
    if self.isDuplicate then
        self:SetHidden(true)
        return false, false
    end

    if self.texture == nil then
        self:AcquireControls()
    end
    self:SetHidden(false)

    local minAlpha = modeSettings.minAlpha / 100
    local maxAlpha = modeSettings.maxAlpha / 100
    local zoomRange = modeSettings.zoomRange

    local alpha = maxAlpha
    if distance > zoomRange then
        alpha = max(minAlpha, maxAlpha - (distance - zoomRange) / zoomRange)
    end

    -- Most pins keep the same alpha, so only touch the controls when it visibly changes
    local drawnAlpha = self.alpha
    if drawnAlpha == nil or abs(alpha - drawnAlpha) >= 0.004 or isCalibrated ~= self.isCalibrated then
        self.alpha = alpha
        self.isCalibrated = isCalibrated

        self.texture:SetAlpha(alpha)

        if self.pointer ~= nil then
            self.pointer:SetAlpha(alpha)
        end

        if self.label ~= nil then
            self.label:SetColor(1, 1, isCalibrated and 1 or 0, alpha)
        end
    end
    return true, false
end

function MapRadarPinBase:SetPinDimensions(pinSize)
    -- MapRadar.pinSize changes on switching between modes, so need to reassign it while other different approach is found.
    -- Maybe this is not needed at all if every mode apply own scaling?
    self.size = pinSize or MR.pinSize
    local modeSettings = MR.modeSettings
    local minScale = modeSettings.minScale / 100
    local maxScale = modeSettings.maxScale / 100

    local distanceScale = max(minScale, maxScale - self.distance / modeSettings.zoomRange / 2)

    local scaledSize = self.size * distanceScale
    self.scaledSize = scaledSize

    -- Skip size changes below a tenth of a UI unit (most pins are at min scale anyway)
    if abs(scaledSize - self.drawnSize) >= 0.1 then
        self.drawnSize = scaledSize
        self.texture:SetDimensions(scaledSize, scaledSize)
    end
end

function MapRadarPinBase:ApplyTexture()
    local texture = "EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination.dds" -- unknown pin

    -- Just in case check
    if self.animationTimeline then
        self.animationTimeline:Stop()
    end

    self.texture:SetTexture(texture)
    self.texturePath = texture
end

function MapRadarPinBase:ApplyTint()
    self.texture:SetColor(1, 1, 1, 1)
end

function MapRadarPinBase:UpdatePin(playerX, playerY, heading, hasPlayerMoved)

    if not hasPlayerMoved then
        return -- If nothing changed then skip update.
    end

    -- Out of range: nothing to do until the player could have travelled into range
    if self.skipEpoch == rangeEpoch and travel < self.skipUntilTravel then
        return
    end

    local dx = self.x - playerX
    local dy = self.y - playerY

    self.distance = sqrt(dx * dx + dy * dy) / meterCoefficient

    -- Set visibility (hidden or transparency) and if not visible then stop processing further
    local isVisible, isOutOfRange = self:SetVisibility(isMeterCalibrated)
    if not isVisible then
        if self.isOnEdge then
            self.isOnEdge = false
            isLayoutChanged = true
        end
        if isOutOfRange then
            self.skipEpoch = rangeEpoch
            self.skipUntilTravel = travel + self.distance - MR.modeSettings.maxDistance
        end
        return
    end

    -- Zoom range (meters from the center to the radar edge) converts meters to UI units
    local maxRadarDistance = MR.maxRadarDistance
    local radarDistance = self.distance * maxRadarDistance / MR.modeSettings.zoomRange

    -- Beyond the radar edge pins are clamped to it and eased towards their edge stacking offset. Only pins on the edge,
    -- or moving on or off it, change the stacking layout (a group member walking near the player doesn't)
    local isOnEdge = radarDistance > maxRadarDistance
    if isOnEdge or self.isOnEdge then
        isLayoutChanged = true
    end
    self.isOnEdge = isOnEdge
    if isOnEdge then
        local edgeOffset = self.edgeOffset + (self.edgeTarget - self.edgeOffset) * EDGE_STACK_EASE
        self.edgeOffset = edgeOffset
        radarDistance = maxRadarDistance + edgeOffset
    else
        self.edgeOffset = 0
    end

    -- Bearing on the map; edge stacking compares bearings, so it stays valid while the camera turns
    local bearing = atan2(-dx, -dy)
    self.bearing = bearing

    -- recalculate coordinates to apply rotation
    local angle = bearing - heading
    dx = radarDistance * -sin(angle)
    dy = radarDistance * -cos(angle)

    -- Resize pin
    self:SetPinDimensions()

    -- Reposition pin, skipping moves below half a UI unit (walking moves pins ~0.2 per draw tick). New controls get
    -- their one anchor; after that only its offsets change, one API call instead of ClearAnchors and SetAnchor
    local anchorX = self.anchorX
    if anchorX == nil or abs(dx - anchorX) >= 0.5 or abs(dy - self.anchorY) >= 0.5 then
        local texture = self.texture
        if anchorX == nil then
            texture:ClearAnchors()
            texture:SetAnchor(CENTER, MR.playerPinTexture, CENTER, dx, dy)
        else
            texture:SetAnchorOffsets(dx, dy)
        end
        self.anchorX, self.anchorY = dx, dy
    end

    -- Pointer points only for quests (not affected by range), up to 64 UI units long
    local pointer = self.pointer
    if pointer ~= nil then
        local showPointers = MR.modeSettings.showPointers
        setPointerHidden(self, not showPointers)

        if showPointers then
            pointer:SetTextureRotation(angle, 0.5, 1)
            local length = min(radarDistance, 64)
            if abs(length - self.pointerLength) >= 0.5 then
                self.pointerLength = length
                pointer:SetDimensions(8, length)
            end
        end
    end

    self:UpdateLabel()

    if isPinCallbacksEnabled then
        callbackManager:FireCallbacks("OnMapRadar_UpdatePin", self)
    end
end

-- Show distance near pin (only while the pin is visible); subclasses override for extra label data
function MapRadarPinBase:UpdateLabel()
    self:SetLabelText(MR.modeSettings.showDistance and self:GetDistanceText() or "")
end

-- Distance in whole meters, formatted only when that value changes
function MapRadarPinBase:GetDistanceText()
    local meters = floor(self.distance + 0.5)
    if meters ~= self.labelMeters then
        self.labelMeters = meters
        self.distanceText = zoStrformat("<<1>>", meters)
    end
    return self.distanceText
end

function MapRadarPinBase:SetLabelText(text)
    if text ~= self.labelText and self.label ~= nil then
        self.labelText = text
        self.label:SetText(text)
    end
end

-- ========================================================================================
-- Controls: pins created with lazy controls (thousands of HarvestMap nodes) only hold them while in range

function MapRadarPinBase:AcquireControls()
    local texture, textureKey = MR.pinPool:AcquireObject()
    self.texture = texture
    self.textureKey = textureKey

    local label, labelKey = MR.pinLabelPool:AcquireObject()
    label:ClearAnchors()
    label:SetAnchor(BOTTOMLEFT, texture, BOTTOMRIGHT)
    self.label = label
    self.labelKey = labelKey

    -- New controls: forget the state cached for the previous ones
    self.isHidden = nil
    self.alpha = nil
    self.isCalibrated = nil
    self.drawnSize = 0
    self.anchorX = nil
    self.labelText = nil

    self:ApplyTexture()
    self:ApplyTint()
end

function MapRadarPinBase:ReleaseControls()
    local texture = self.texture
    if texture == nil then
        return
    end

    texture:ClearAnchors()
    MR.pinPool:ReleaseObject(self.textureKey)
    self.texture = nil
    self.textureKey = nil

    local label = self.label
    if label ~= nil then
        label:SetText("")
        label:ClearAnchors()
        MR.pinLabelPool:ReleaseObject(self.labelKey)
        self.label = nil
        self.labelKey = nil
    end
end

-- ========================================================================================
-- ctor
function MapRadarPinBase:New(key, x, y, showPointer, hasLazyControls)
    local radarPin = {}
    setmetatable(radarPin, self)
    self.__index = self

    radarPin.key = key

    radarPin.x = x
    radarPin.y = y

    radarPin.isOnEdge = false
    radarPin.edgeOffset = 0
    radarPin.edgeTarget = 0
    radarPin.isDuplicate = false

    -- Lazy pins acquire their controls when first shown and release them when out of range
    radarPin.hasLazyControls = hasLazyControls
    if not hasLazyControls then
        radarPin:AcquireControls()
    end

    if showPointer then
        local pointerTexture, pointerKey = MR.pointerPool:AcquireObject()
        pointerTexture:SetTexture("MapRadar/textures/pointer.dds")
        pointerTexture:SetAnchor(BOTTOM, MR.playerPinTexture, CENTER)
        pointerTexture:SetAlpha(0.5)
        pointerTexture:SetDimensions(8, 64)
        pointerTexture:SetHidden(true)
        radarPin.pointer = pointerTexture
        radarPin.pointerKey = pointerKey
        radarPin.isPointerHidden = true
        radarPin.pointerLength = 64
    end

    if isPinCallbacksEnabled then
        callbackManager:FireCallbacks("OnMapRadar_NewPin", radarPin)
    end

    return radarPin
end

-- ========================================================================================
-- deconstruct
function MapRadarPinBase:Dispose()

    if isPinCallbacksEnabled then
        callbackManager:FireCallbacks("OnMapRadar_RemovePin", self)
    end

    -- Pins it pushed off the edge can move back in
    if self.isOnEdge then
        self.isOnEdge = false
        isLayoutChanged = true
    end

    if self.animationTimeline then
        self.animationTimeline:Stop()
        self.animationTimeline = nil
        self.animation = nil
    end

    self:ReleaseControls()

    if self.pointer ~= nil then
        self.pointer:ClearAnchors()
        MR.pointerPool:ReleaseObject(self.pointerKey)
        self.pointerKey = nil
        self.pointer = nil
    end

    self.pin = nil
    self.distance = nil
    self.size = nil
    self.scaledSize = nil
end
