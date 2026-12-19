
local PinController = LoreLibrary.pinController

local MapPins = {}
LoreLibrary:RegisterModule("mapPins", MapPins)

-- Draws pins for the zone of the viewed map.
-- The viewed zone is sometimes wrong, so the player's zone is drawn as well if it differs.
-- Each uses its own cache slot in PinController.

local SLOT_VIEWED = "viewed"
local SLOT_PLAYER = "player"

-- no book pins on the world and cosmic maps
local MAP_TYPES_WITHOUT_BOOK_PINS = {
	[MAPTYPE_COSMIC] = true,
	[MAPTYPE_WORLD] = true,
}

function MapPins:Initialize()

	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		-- MARKER is drawn by MarkerPin.lua
		if pinTypeId ~= LoreLibrary.MARKER then
			PinController:RegisterPinType(pinTypeId, SLOT_VIEWED, LoreLibrary.mapPinLayout[pinTypeId])
			PinController:RegisterPinType(pinTypeId, SLOT_PLAYER, LoreLibrary.mapPinLayout[pinTypeId])
		end
	end

	-- player switched map (left/right click, zoom, initial map open)
	ZO_PreHook("ZO_WorldMap_UpdateMap", function() self:RedrawPins() end)

	LoreLibrary.data:RegisterCallback("BookRemoved", function(zoneId, nodeId, pinTypeId) self:RemovePin(zoneId, nodeId, pinTypeId) end)
	LoreLibrary.settings:RegisterCallback("FilterChanged", function() self:RedrawPins() end)
end

-- drops the pin of a removed node
function MapPins:RemovePin(zoneId, nodeId, pinTypeId)
	if self.viewedZoneId == zoneId then
		PinController:RemovePinForNodeId(pinTypeId, SLOT_VIEWED, nodeId)
	end
	if self.playerZoneCache and self.playerZoneId == zoneId then
		PinController:RemovePinForNodeId(pinTypeId, SLOT_PLAYER, nodeId)
	end
end

function MapPins:RedrawPins()
	self:Debug("Refresh of pins requested.")
	PinController:RemoveAllPins()

	if MAP_TYPES_WITHOUT_BOOK_PINS[GetMapType()] then
		self:SetZoneCaches(nil, nil)
	else
		self:SetZoneCaches(LoreLibrary.GetViewedZoneId(), LoreLibrary.GetPlayerZoneId())
	end

	PinController:RemoveAllPins() -- again, since creating the caches may have added pins
	self:DrawNodes()
end

-- Either zone may be nil. The player's zone is only used if it differs from the viewed one.
function MapPins:SetZoneCaches(viewedZoneId, playerZoneId)
	local viewedZoneCache = viewedZoneId and LoreLibrary.data:GetZoneCache(viewedZoneId) or nil
	local playerZoneCache = (playerZoneId ~= viewedZoneId) and LoreLibrary.data:GetZoneCache(playerZoneId) or nil

	if self.viewedZoneCache then
		self.viewedZoneCache:UnregisterAccess(self)
	end
	if self.playerZoneCache then
		self.playerZoneCache:UnregisterAccess(self)
	end

	self.viewedZoneId = viewedZoneId
	self.playerZoneId = playerZoneId
	self.viewedZoneCache = viewedZoneCache
	self.playerZoneCache = playerZoneCache

	if viewedZoneCache then
		viewedZoneCache:RegisterAccess(self)
	end
	if playerZoneCache then
		playerZoneCache:RegisterAccess(self)
	end

	PinController:SetZoneCache(SLOT_VIEWED, viewedZoneCache)
	PinController:SetZoneCache(SLOT_PLAYER, playerZoneCache)
end

function MapPins:DrawNodes()
	if self.viewedZoneCache then
		self:DrawNodesForSlot(SLOT_VIEWED, self.viewedZoneCache)
	end
	if self.playerZoneCache then
		self:DrawNodesForSlot(SLOT_PLAYER, self.playerZoneCache)
	end
end

function MapPins:DrawNodesForSlot(cacheSlot, zoneCache)
	local previousPinTypeId
	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		if LoreLibrary.settings:IsPinTypeEnabled(pinTypeId) then
			local firstNodeId, lastNodeId = zoneCache:GetNodeIdRange(pinTypeId, previousPinTypeId)
			for nodeId = firstNodeId, lastNodeId do
				if zoneCache.bookId[nodeId] then
					PinController:CreatePinForNodeId(pinTypeId, cacheSlot, nodeId)
				end
			end
		end
		previousPinTypeId = pinTypeId
	end
end
