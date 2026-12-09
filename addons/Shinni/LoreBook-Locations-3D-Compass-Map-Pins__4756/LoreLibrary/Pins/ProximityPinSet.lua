
local ProximityPinSet = ZO_Object:Subclass()
LoreLibrary.ProximityPinSet = ProximityPinSet

-- Shared base of WorldPins and CompassPins. Shows a pin for every book within range of the player.
-- Subclasses implement AcquireNode(pinTypeId, nodeId), ReleaseNode(nodeId, pinTypeId), Tick()
-- and optionally a cheaper ReleaseAllPins().

-- config has system, distanceSettingKey, spawnUpdateName, tickUpdateName, spawnIntervalMs, tickIntervalMs
function ProximityPinSet:InitializeBase(config)
	self.config = config
	self.acquired = {} -- nodeId to pinTypeId of shown nodes
	self.range = LoreLibrary.settings:Get(config.distanceSettingKey)

	LoreLibrary.data:RegisterCallback("BookRemoved", function(zoneId, nodeId, pinTypeId) 
		self:RemovePin(zoneId, nodeId, pinTypeId) 
	end)
	LoreLibrary.settings:RegisterCallback("FilterChanged", function()
		self:UpdateEnabled()
	end)
	LoreLibrary.settings:RegisterCallback("PinModeChanged", function(system)
		if system == config.system then
			self:UpdateEnabled()
		end
	end)
	LoreLibrary.settings:RegisterCallback("SettingChanged", function(key, value)
		if key == config.distanceSettingKey then
			self.range = value
			self:RefreshPins()
		end
	end)
end

-- runs the updates only while some pin type is shown, then refreshes the pins
function ProximityPinSet:UpdateEnabled()
	local config = self.config
	local shown = false
	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		shown = shown or LoreLibrary.settings:IsPinTypeShown(config.system, pinTypeId)
	end

	if shown and not self.running then
		self.running = true
		EVENT_MANAGER:RegisterForUpdate(config.spawnUpdateName, config.spawnIntervalMs, function() self:RefreshPins() end)
		EVENT_MANAGER:RegisterForUpdate(config.tickUpdateName, config.tickIntervalMs, function() self:Tick() end)
	elseif not shown and self.running then
		self.running = false
		EVENT_MANAGER:UnregisterForUpdate(config.spawnUpdateName)
		EVENT_MANAGER:UnregisterForUpdate(config.tickUpdateName)
		self:ReleaseAllPins()
	end

	if self.running then
		self:RefreshPins()
	end
end

-- drops the pin of a removed node
function ProximityPinSet:RemovePin(zoneId, nodeId, pinTypeId)
	if not self.zoneCache or self.zoneCache.zoneId ~= zoneId then return end
	if self.acquired[nodeId] then
		self:ReleaseNode(nodeId, pinTypeId)
		self.acquired[nodeId] = nil
	end
end

function ProximityPinSet:RefreshZoneCache()
	self:ReleaseAllPins()

	if self.zoneCache then
		self.zoneCache:UnregisterAccess(self)
	end
	local zoneId = LoreLibrary.GetPlayerZoneId()
	self.zoneCache = LoreLibrary.data:GetZoneCache(zoneId)
	self.zoneCache:RegisterAccess(self)

	if self.running then
		self:RefreshPins()
	end
end

-- subclasses may override with a cheaper bulk release
function ProximityPinSet:ReleaseAllPins()
	for nodeId, pinTypeId in pairs(self.acquired) do
		self:ReleaseNode(nodeId, pinTypeId)
	end
	ZO_ClearTable(self.acquired)
end

-- acquires and releases nodes by distance to the player
function ProximityPinSet:RefreshPins()
	if not self.zoneCache then return end

	local playerX, playerY = LoreLibrary.GetPlayer3DPosition()
	local range2 = self.range * self.range
	local zoneCache = self.zoneCache

	local previousPinTypeId
	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		local enabled = LoreLibrary.settings:IsPinTypeShown(self.config.system, pinTypeId)
		local firstNodeId, lastNodeId = zoneCache:GetNodeIdRange(pinTypeId, previousPinTypeId)
		previousPinTypeId = pinTypeId
		for nodeId = firstNodeId, lastNodeId do
			if zoneCache.bookId[nodeId] then
				local acquired = self.acquired[nodeId]
				local withinRange = false
				if enabled then
					local dx = playerX - zoneCache.worldX[nodeId]
					local dy = playerY - zoneCache.worldY[nodeId]
					withinRange = (dx * dx + dy * dy) < range2
				end

				if withinRange and not acquired then
					self:AcquireNode(pinTypeId, nodeId)
					self.acquired[nodeId] = pinTypeId
				elseif not withinRange and acquired then
					self:ReleaseNode(nodeId, acquired)
					self.acquired[nodeId] = nil
				end
			end
		end
	end
end
