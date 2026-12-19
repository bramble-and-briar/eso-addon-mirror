
-- LoreLibraryData[zoneId] is a string with 10 bytes per book.
-- 2 bytes each for worldX, worldY, worldZ in units of 0.2m, then 4 bytes bookId.

local Serialization = {}
LoreLibrary:RegisterModule("serialization", Serialization)

function Serialization:Initialize()
	-- nothing to initialize :)
end

function Serialization:LoadZoneToCache(zoneCache)
	local data = LoreLibraryData[zoneCache.zoneId]
	if not data then
		return 0
	end

	assert(#data % 10 == 0, "corrupt LoreLibraryData entry. length is not a multiple of 10")

	local numAddedNodes = 0
	local x1, x2, y1, y2, z1, z2, b1, b2, b3, b4
	local worldX, worldY, worldZ, bookId
	for dataIndex = 1, #data, 10 do
		x1, x2, y1, y2, z1, z2, b1, b2, b3, b4 = data:byte(dataIndex, dataIndex + 9)

		worldX = (x1 * 256 + x2) * 0.2
		worldY = (y1 * 256 + y2) * 0.2
		worldZ = (z1 * 256 + z2) * 0.2
		bookId = ((b1 * 256 + b2) * 256 + b3) * 256 + b4

		if zoneCache:AddBook(bookId, worldX, worldY, worldZ) then
			numAddedNodes = numAddedNodes + 1
		end
	end

	self:Debug("loaded %d books for zone id %d", numAddedNodes, zoneCache.zoneId)

	return numAddedNodes
end

function Serialization:FindBookLocations(searchedBookId)
    -- rather than scanning the string myself for the correct bytes, i'm using string.find
    -- because that's implemented on C-level and faster
	local bookId = searchedBookId
	local b4 = bookId % 256
	bookId = (bookId - b4) / 256
	local b3 = bookId % 256
	bookId = (bookId - b3) / 256
	local b2 = bookId % 256
	local b1 = (bookId - b2) / 256
	local pattern = string.char(b1, b2, b3, b4)

	local locations = {}
	for zoneId, data in pairs(LoreLibraryData) do
		local searchIndex = 1
		while true do
			local foundIndex = data:find(pattern, searchIndex, true)
			if not foundIndex then
				break
			end
			if (foundIndex - 1) % 10 == 6 then
				local dataIndex = foundIndex - 6
				local x1, x2, y1, y2, z1, z2 = data:byte(dataIndex, dataIndex + 5)
				table.insert(locations, {
					zoneId = zoneId,
					worldX = (x1 * 256 + x2) * 0.2,
					worldY = (y1 * 256 + y2) * 0.2,
					worldZ = (z1 * 256 + z2) * 0.2,
				})
				break
			end
			searchIndex = foundIndex + 1
		end
	end
	return locations
end
