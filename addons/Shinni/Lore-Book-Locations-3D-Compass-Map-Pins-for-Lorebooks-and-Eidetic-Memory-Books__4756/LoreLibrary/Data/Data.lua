
local Serialization = LoreLibrary.serialization

local Data = {}
zo_mixin(Data, ZO_CallbackObject)
LoreLibrary:RegisterModule("data", Data)

function Data:Initialize()
	self.zoneCaches = {}

	EVENT_MANAGER:RegisterForEvent("LoreLibrary-Data", EVENT_LORE_BOOK_LEARNED, function(eventCode, categoryIndex, collectionIndex, bookIndex)
		local _, _, _, bookId = GetLoreBookInfo(categoryIndex, collectionIndex, bookIndex)
		if bookId then
			self:RemoveBook(bookId)
		end
	end)

	EVENT_MANAGER:RegisterForEvent("LoreLibrary-Data", EVENT_PLAYER_ACTIVATED, function()
		self:PruneUnaccessedCaches()
	end)
end

function Data:PruneUnaccessedCaches()
	for zoneId, zoneCache in pairs(self.zoneCaches) do
		if zoneCache.accessed == 0 then
			zoneCache:Dispose()
			self.zoneCaches[zoneId] = nil
		end
	end
end

function Data:RemoveBook(bookId)
	for zoneId, zoneCache in pairs(self.zoneCaches) do
		local nodeIds = zoneCache:GetNodeIdsForBookId(bookId)
		for _, nodeId in pairs(nodeIds) do
			local pinTypeId = zoneCache:GetPinTypeIdForNodeId(nodeId)
			self:FireCallbacks("BookRemoved", zoneId, nodeId, pinTypeId, bookId)
		end
		for _, nodeId in pairs(nodeIds) do
			zoneCache:RemoveNodeId(nodeId)
		end
	end
end

function Data:CreateNewCache(zoneId)
	local zoneCache = LoreLibrary.ZoneCache:New(zoneId)
	self.zoneCaches[zoneId] = zoneCache
	self:Info("new zone cache for zone id %d", zoneId)

	Serialization:LoadZoneToCache(zoneCache)

	return zoneCache
end

function Data:GetZoneCache(zoneId)
	local zoneCache = self.zoneCaches[zoneId]
	if not zoneCache then
		zoneCache = self:CreateNewCache(zoneId)
	end
	return zoneCache
end

-- Returns {zoneId, worldX, worldY, worldZ, mapId, zoneName, inSubZone} per zone containing bookId.
-- Zones without a map use the parent zone's map and get inSubZone set.
-- Sorted by zone name, sub zones last.
function Data:GetBookLocations(bookId)
	local locations = Serialization:FindBookLocations(bookId)

	for _, location in pairs(locations) do
		location.mapId = GetMapIdByZoneId(location.zoneId)
		location.zoneName = GetZoneNameById(location.zoneId)
		if location.mapId == 0 then
			location.mapId = GetMapIdByZoneId(GetParentZoneId(location.zoneId))
			location.inSubZone = true
		end
	end

	table.sort(locations, function(a, b)
		if a.inSubZone == b.inSubZone then
			return a.zoneName < b.zoneName
		end
		return not a.inSubZone
	end)

	return locations
end
