
-- Deserialized book nodes of one zone.
-- The nodes of each pin type form a contiguous block of nodeIds, in PINTYPES order.
-- AddBook appends to the end of a block and moves one node of each later block forward,
-- so the pin type of a node follows from comparing with the block ends.
local ZoneCache = ZO_Object:Subclass()
LoreLibrary.ZoneCache = ZoneCache

function ZoneCache:New(...)
	local obj = ZO_Object.New(self)
	obj:Initialize(...)
	return obj
end

function ZoneCache:Initialize(zoneId)
	self.time = GetFrameTimeSeconds()
	self.accessed = 0
	self.lastNodeId = 0
	self.zoneId = zoneId

	self.bookId = {}
	self.worldX = {}
	self.worldY = {}
	self.worldZ = {}

	-- pinTypeId to the last nodeId of its block
	self.pinTypeEnd = {}
	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		self.pinTypeEnd[pinTypeId] = 0
	end
end

function ZoneCache:RegisterAccess(accessor)
	self.accessed = self.accessed + 1
end

function ZoneCache:UnregisterAccess(accessor)
	self.accessed = self.accessed - 1
end

local GetNormalizedWorldPosition = GetNormalizedWorldPosition
function ZoneCache:GetLocal(nodeId)
	return GetNormalizedWorldPosition(self.zoneId, self.worldX[nodeId] * 100, self.worldZ[nodeId] * 100, self.worldY[nodeId] * 100)
end

function ZoneCache:Dispose()
	assert(self.accessed == 0, "attempted to dispose of zone cache, but something is still accessing it")
	ZO_ClearTable(self.bookId)
	ZO_ClearTable(self.worldX)
	ZO_ClearTable(self.worldY)
	ZO_ClearTable(self.worldZ)
	self.bookId = nil
	self.worldX = nil
	self.worldY = nil
	self.worldZ = nil
	self.pinTypeEnd = nil
end

-- Returns nil if the book is not displayed, otherwise the new nodeId
function ZoneCache:AddBook(bookId, worldX, worldY, worldZ)
	local pinTypeId = LoreLibrary.GetPinTypeForBookId(bookId)
	if not pinTypeId then
		return nil
	end

	local oldLastNodeId = self.lastNodeId
	self.lastNodeId = oldLastNodeId + 1

	local insertNodeId
	local carryBookId, carryWorldX, carryWorldY, carryWorldZ = bookId, worldX, worldY, worldZ
	local carrying = true

	local growing = false
	for _, otherPinTypeId in ipairs(LoreLibrary.PINTYPES) do
		growing = growing or (otherPinTypeId == pinTypeId)
		if growing then
			if carrying then
				local targetNodeId = self.pinTypeEnd[otherPinTypeId] + 1
				insertNodeId = insertNodeId or targetNodeId

				local occupied = targetNodeId <= oldLastNodeId
				local displacedBookId, displacedWorldX, displacedWorldY, displacedWorldZ
				if occupied then
					displacedBookId, displacedWorldX, displacedWorldY, displacedWorldZ =
						self.bookId[targetNodeId], self.worldX[targetNodeId], self.worldY[targetNodeId], self.worldZ[targetNodeId]
				end

				self.bookId[targetNodeId] = carryBookId
				self.worldX[targetNodeId] = carryWorldX
				self.worldY[targetNodeId] = carryWorldY
				self.worldZ[targetNodeId] = carryWorldZ
				self.pinTypeEnd[otherPinTypeId] = targetNodeId

				if occupied then
					carryBookId, carryWorldX, carryWorldY, carryWorldZ = displacedBookId, displacedWorldX, displacedWorldY, displacedWorldZ
				else
					carrying = false
				end
			else
				-- keep empty blocks in step with the earlier ones
				self.pinTypeEnd[otherPinTypeId] = self.lastNodeId
			end
		end
	end

	return insertNodeId
end

-- Inclusive nodeId range of pinTypeId, possibly with holes from removed nodes.
-- previousPinTypeId is the pin type before it in PINTYPES, or nil.
function ZoneCache:GetNodeIdRange(pinTypeId, previousPinTypeId)
	local firstNodeId = previousPinTypeId and (self.pinTypeEnd[previousPinTypeId] + 1) or 1
	return firstNodeId, self.pinTypeEnd[pinTypeId]
end

-- a book can occur more than once in a zone
function ZoneCache:GetNodeIdsForBookId(searchedBookId)
	local nodeIds = {}
	for nodeId, bookId in pairs(self.bookId) do
		if bookId == searchedBookId then
			table.insert(nodeIds, nodeId)
		end
	end
	return nodeIds
end

function ZoneCache:GetPinTypeIdForNodeId(searchedNodeId)
	for _, pinTypeId in ipairs(LoreLibrary.PINTYPES) do
		if searchedNodeId <= self.pinTypeEnd[pinTypeId] then
			return pinTypeId
		end
	end
	return nil
end

function ZoneCache:RemoveNodeId(nodeId)
	self.bookId[nodeId] = nil
	self.worldX[nodeId] = nil
	self.worldY[nodeId] = nil
	self.worldZ[nodeId] = nil
end
