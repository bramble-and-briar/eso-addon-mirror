-- Searching the records.
--
-- A search is a list of words (A.QueryWords: split at blanks, each folded by A.Fold); an item matches when its name,
-- folded the same way, holds every word. Items are grouped by the name the game shows and by quality, so the same
-- potion in five places is one result with five places and their counts.
--
-- Places come in a fixed order: the character logged in first, then the others by name (equipped, then the
-- inventory, of each), then the bank, the craft bag and the house storage.

local A, S = PBS_ITEMSEARCH, PBS_ITEMSEARCH_STRINGS

A.nameCache = {} -- itemLink -> { name, fold, quality, icon }; names do not change while the game runs

function A:NameInfo(link)
	local info = self.nameCache[link]
	if info then
		return info
	end
	local name = A.ShowName(A.Call(GetItemLinkName, link), SI_TOOLTIP_ITEM_NAME)
	local quality = A.Number(GetItemLinkDisplayQuality, link) or A.Number(GetItemLinkQuality, link) or 1
	local icon = A.Call(GetItemLinkIcon, link)
	info = { name = name, fold = A.Fold(name), quality = quality, icon = type(icon) == "string" and icon or nil }
	self.nameCache[link] = info
	return info
end

local function Matches(fold, words)
	for _, word in ipairs(words) do
		if not fold:find(word, 1, true) then
			return false
		end
	end
	return true
end

local function ValidItems(place)
	return type(place) == "table" and type(place.items) == "table"
end

-- The characters of this server, the one logged in first, the others by name.
function A:CharactersInOrder()
	local chars = self:World().chars
	local current = self:CharacterId()
	local list = {}
	for id, record in pairs(chars) do
		if type(record) == "table" then
			list[#list + 1] = { id = id, record = record, name = tostring(record.name or id), current = id == current }
		end
	end
	table.sort(list, function(a, b)
		if a.current ~= b.current then
			return a.current
		end
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return list
end

-- The recorded house storage, the coffers in their own order and the furnishing vault after them.
function A:HouseBagsInOrder()
	local house = self:World().shared.house
	local bags = {}
	for bagId, place in pairs(house) do
		if type(bagId) == "number" and ValidItems(place) then
			bags[#bags + 1] = bagId
		end
	end
	table.sort(bags, function(a, b)
		local va, vb = BAG_FURNITURE_VAULT ~= nil and a == BAG_FURNITURE_VAULT, BAG_FURNITURE_VAULT ~= nil and b == BAG_FURNITURE_VAULT
		if va ~= vb then
			return vb
		end
		return a < b
	end)
	return bags
end

-- Every recorded place, in the order results list them.
function A:PlacesInOrder()
	local world = self:World()
	local places = {}
	for _, char in ipairs(self:CharactersInOrder()) do
		local bags = type(char.record.bags) == "table" and char.record.bags or {}
		for _, key in ipairs({ "worn", "backpack" }) do
			local place = bags[key]
			if ValidItems(place) then
				places[#places + 1] = {
					label = char.name .. S.placeJoin .. (key == "worn" and S.placeWorn or S.placeBackpack),
					items = place.items,
				}
			end
		end
	end
	local shared = world.shared
	if ValidItems(shared.bank) then
		places[#places + 1] = { label = S.placeBank, items = shared.bank.items }
	end
	if ValidItems(shared.craftbag) then
		places[#places + 1] = { label = S.placeCraftBag, items = shared.craftbag.items }
	end
	for _, bagId in ipairs(self:HouseBagsInOrder()) do
		local place = shared.house[bagId]
		places[#places + 1] = { label = self:HouseLabel(bagId, place), items = place.items }
	end
	return places
end

-- The result of a search: { query, words, groups = { { name, quality, icon, total, places = { { label, count } } } } }
function A:Search(query)
	query = tostring(query or "")
	local cache = self.searchCache
	if cache and cache.query == query and cache.version == self.dataVersion and cache.world == self:WorldName() then
		return cache.result
	end
	local words = A.QueryWords(query)
	local result = { query = query, words = words, groups = {} }
	if #words > 0 then
		local groups, byKey = result.groups, {}
		for order, place in ipairs(self:PlacesInOrder()) do
			for link, count in pairs(place.items) do
				count = tonumber(count)
				if type(link) == "string" and count and count > 0 then
					local info = self:NameInfo(link)
					if Matches(info.fold, words) then
						local key = info.name .. "\0" .. tostring(info.quality)
						local group = byKey[key]
						if not group then
							group = { name = info.name, quality = info.quality, icon = info.icon, total = 0, places = {}, byOrder = {} }
							byKey[key] = group
							groups[#groups + 1] = group
						end
						group.total = group.total + count
						local entry = group.byOrder[order]
						if not entry then
							entry = { label = place.label, count = 0, order = order }
							group.byOrder[order] = entry
							group.places[#group.places + 1] = entry
						end
						entry.count = entry.count + count
					end
				end
			end
		end
		for _, group in ipairs(groups) do
			group.byOrder = nil
			table.sort(group.places, function(a, b)
				return a.order < b.order
			end)
		end
		table.sort(groups, function(a, b)
			if a.name ~= b.name then
				return a.name < b.name
			end
			return a.quality < b.quality
		end)
	end
	self.searchCache = { query = query, version = self.dataVersion, world = self:WorldName(), result = result }
	return result
end

-- What is recorded, for the window when nothing is searched and for /pbis status:
-- { { label, kinds, updated, current } ... } characters first, then the shared places.
function A:RecordedSummary()
	local rows = {}
	for _, char in ipairs(self:CharactersInOrder()) do
		local bags = type(char.record.bags) == "table" and char.record.bags or {}
		local kinds, updated = 0, 0
		for _, key in ipairs({ "worn", "backpack" }) do
			local place = bags[key]
			if type(place) == "table" then
				kinds = kinds + (tonumber(place.kinds) or 0)
				updated = math.max(updated, tonumber(place.updated) or 0)
			end
		end
		rows[#rows + 1] = { label = char.name, kinds = kinds, updated = updated, current = char.current, char = true }
	end
	local shared = self:World().shared
	local function add(label, place)
		rows[#rows + 1] = {
			label = label,
			kinds = type(place) == "table" and tonumber(place.kinds) or 0,
			updated = type(place) == "table" and tonumber(place.updated) or 0,
		}
	end
	add(S.placeBank, shared.bank)
	add(S.placeCraftBag, shared.craftbag)
	for _, bagId in ipairs(self:HouseBagsInOrder()) do
		local house = shared.house[bagId]
		add(self:HouseLabel(bagId, house), house)
	end
	return rows
end

-- ---------------------------------------------------------------------------------------
-- A search printed to the chat (/pbis <words>)
-- ---------------------------------------------------------------------------------------

function A:ChatLines(query)
	local result = self:Search(query)
	local lines = {}
	local shown = self.CleanText(query)
	if #result.groups == 0 then
		lines[1] = string.format(S.chatNothing, shown, #self:CharactersInOrder())
		return lines
	end
	lines[1] = string.format(S.chatQuery, shown, #result.groups)
	for i = 1, math.min(#result.groups, self.CHAT_ITEMS) do
		local group = result.groups[i]
		local parts = {}
		for k = 1, math.min(#group.places, self.CHAT_PLACES) do
			local place = group.places[k]
			parts[#parts + 1] = place.label .. " " .. string.format(S.countFormat, place.count)
		end
		if #group.places > self.CHAT_PLACES then
			parts[#parts + 1] = string.format(S.windowMorePlaces, #group.places - self.CHAT_PLACES)
		end
		lines[#lines + 1] = string.format(S.chatItem, self:QualityText(group.name, group.quality), string.format(S.countFormat, group.total),
			table.concat(parts, S.chatPlaceSep))
	end
	if #result.groups > self.CHAT_ITEMS then
		lines[#lines + 1] = string.format(S.chatMore, #result.groups - self.CHAT_ITEMS)
	end
	return lines
end

-- The colour the game gives an item of this quality: as r, g, b (0..1), and as |c markup for the chat.
function A:QualityColor(quality)
	if INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS and type(GetInterfaceColor) == "function" then
		local ok, r, g, b = pcall(GetInterfaceColor, INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality)
		if ok and tonumber(r) and tonumber(g) and tonumber(b) then
			return r, g, b
		end
	end
	return 1, 1, 1
end

function A:QualityText(text, quality)
	local r, g, b = self:QualityColor(quality)
	local function hex(v)
		return string.format("%02X", math.max(0, math.min(255, math.floor(v * 255 + 0.5))))
	end
	return "|c" .. hex(r) .. hex(g) .. hex(b) .. text .. "|r"
end

PBS_ITEMSEARCH_MARK("Search")
