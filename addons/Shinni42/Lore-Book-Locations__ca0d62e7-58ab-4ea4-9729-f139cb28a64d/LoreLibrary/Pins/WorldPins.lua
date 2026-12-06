
local WorldPins = LoreLibrary.ProximityPinSet:Subclass()
LoreLibrary:RegisterModule("worldPins", WorldPins)

-- 3D pins for books within worldPinsDistance. Each needs its own render space, so no composite.
-- Beyond FAR_RANGE_FRACTION of the range, pins grow with distance to keep a constant screen size.

local WORLD_PIN_WIDTH = 1 -- meters
local WORLD_PIN_HEIGHT = 2 -- meters
local WORLD_PIN_BASE_SIZE = 0.25 * WORLD_PIN_HEIGHT + 0.5
local WORLD_PIN_USE_DEPTH = false -- false = beams are visible through walls
local FAR_RANGE_FRACTION = 0.25
local SPAWN_INTERVAL_MS = 3000

function WorldPins:Initialize()
	self.pool = ZO_ControlPool:New("LL_WorldPin", LL_WorldPins, "LL_WorldPin")
	LL_WorldPins:Create3DRenderSpace()
	self.markerAcquired = {} -- location index to true while shown
	self.markerLocations = {}
	self.markerEnabled = LoreLibrary.settings:IsPinTypeEnabled(LoreLibrary.MARKER)

	self.fragment = ZO_SimpleSceneFragment:New(LL_WorldPins)
	HUD_UI_SCENE:AddFragment(self.fragment)
	HUD_SCENE:AddFragment(self.fragment)
	LOOT_SCENE:AddFragment(self.fragment)

	self:InitializeBase({
		system = LoreLibrary.settings.WORLD,
		distanceSettingKey = "worldPinsDistance",
		spawnUpdateName = "LoreLibrary-WorldPinsSpawn",
		tickUpdateName = "LoreLibrary-WorldPinsUpdate",
		spawnIntervalMs = SPAWN_INTERVAL_MS,
		tickIntervalMs = 30,
	})

	EVENT_MANAGER:RegisterForEvent("LoreLibrary-WorldPins", EVENT_PLAYER_ACTIVATED, function()
		local worldX, worldZ, worldY = WorldPositionToGuiRender3DPosition(0, 0, 0)
		LL_WorldPins:Set3DRenderSpaceOrigin(worldX, worldZ, worldY)
		self:RefreshZoneCache()
	end)

	LoreLibrary.markerPin:RegisterCallback("LocationsChanged", function(locations)
		self:ResetMarker()
		self.markerLocations = locations
	end)
	LoreLibrary.settings:RegisterCallback("FilterChanged", function(pinTypeId, enabled)
		if pinTypeId ~= LoreLibrary.MARKER then return end
		self.markerEnabled = enabled
		if not enabled then
			self:ResetMarker()
		end
	end)

	self:UpdateEnabled()
end

function WorldPins:AcquireNode(pinTypeId, nodeId)
	local layout = LoreLibrary.mapPinLayout[pinTypeId]
	local control = self.pool:AcquireObject(nodeId)
	if not control:Has3DRenderSpace() then
		control:Create3DRenderSpace()
	end
	control:Set3DRenderSpaceUsesDepthBuffer(WORLD_PIN_USE_DEPTH)
	control:SetTexture(layout.texture)
	control:Set3DLocalDimensions(WORLD_PIN_BASE_SIZE, WORLD_PIN_BASE_SIZE)
	-- draw the marker above an ambient pin at the same position
	control:SetDrawLevel(layout.level)
	local tint = layout.tint or ZO_ColorDef:New(1, 1, 1, 1)
	control:SetColor(tint:UnpackRGBA())

	local worldX, worldY, worldZ = self.zoneCache.worldX[nodeId], self.zoneCache.worldY[nodeId], self.zoneCache.worldZ[nodeId] + 2
	control:Set3DRenderSpaceOrigin(worldX, worldZ, worldY)
end

function WorldPins:ReleaseNode(nodeId)
	self.pool:ReleaseObject(nodeId)
end

function WorldPins:ReleaseAllPins()
	self.pool:ReleaseAllObjects()
	ZO_ClearTable(self.acquired)
	ZO_ClearTable(self.markerAcquired)
end

-- releases all tracked book pins, so no stale indices remain
function WorldPins:ResetMarker()
	for locationIndex in pairs(self.markerAcquired) do
		self.pool:ReleaseObject("marker-" .. locationIndex)
	end
	ZO_ClearTable(self.markerAcquired)
end

-- orients and scales the acquired pins
function WorldPins:Tick()
	if self.fragment:IsHidden() then return end
	if not self.zoneCache then return end

	local playerX, playerY = LoreLibrary.GetPlayer3DPosition()
	local heading = GetPlayerCameraHeading()
	local farRange = self.range * FAR_RANGE_FRACTION
	local zoneCache = self.zoneCache

	for nodeId in pairs(self.acquired) do
		local control = self.pool:GetActiveObject(nodeId)
		control:Set3DRenderSpaceOrientation(0, heading, 0)

		local dx = playerX - zoneCache.worldX[nodeId]
		local dy = playerY - zoneCache.worldY[nodeId]
		local distance = math.sqrt(dx * dx + dy * dy)
		if distance > farRange then
			local size = WORLD_PIN_BASE_SIZE * (distance / farRange)
			control:Set3DLocalDimensions(size, size)
		else
			control:Set3DLocalDimensions(WORLD_PIN_BASE_SIZE, WORLD_PIN_BASE_SIZE)
		end
	end

	self:TickMarker(heading)
end

-- Tracked book pins for locations in the player's zone only.
-- Not limited by distance or the 3D pin mode.
function WorldPins:TickMarker(heading)
	if not self.markerEnabled or #self.markerLocations == 0 then return end

	local layout = LoreLibrary.mapPinLayout[LoreLibrary.MARKER]
	local playerZoneId = LoreLibrary.GetPlayerZoneId()

	for locationIndex, location in pairs(self.markerLocations) do
		local key = "marker-" .. locationIndex

		if location.zoneId == playerZoneId then
			local control
			if not self.markerAcquired[locationIndex] then
				control = self.pool:AcquireObject(key)
				if not control:Has3DRenderSpace() then
					control:Create3DRenderSpace()
				end
				control:Set3DRenderSpaceUsesDepthBuffer(WORLD_PIN_USE_DEPTH)
				control:SetTexture(layout.texture)
				control:SetDrawLevel(layout.level)
				local tint = layout.tint or ZO_ColorDef:New(1, 1, 1, 1)
				control:SetColor(tint:UnpackRGBA())
				control:Set3DRenderSpaceOrigin(location.worldX, location.worldZ + 2, location.worldY)
				self.markerAcquired[locationIndex] = true
			else
				control = self.pool:GetActiveObject(key)
			end
			control:Set3DRenderSpaceOrientation(0, heading, 0)
			control:Set3DLocalDimensions(WORLD_PIN_BASE_SIZE, WORLD_PIN_BASE_SIZE)
		elseif self.markerAcquired[locationIndex] then
			self.pool:ReleaseObject(key)
			self.markerAcquired[locationIndex] = nil
		end
	end
end
