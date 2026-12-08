-- Recording where items are.
--
-- The saved variables (account-wide, one file for every character) hold, per server:
--
--   worlds[GetWorldName()] = {
--     chars  = { [characterId] = { name, bags = { worn = PLACE, backpack = PLACE } } },
--     shared = { bank = PLACE, craftbag = PLACE, house = { [bagId] = PLACE + name } },
--   }
--   PLACE = { items = { [itemLink] = count }, kinds = <number of links>, updated = <GetTimeStamp()> }
--
-- An item is kept by its link: two stacks of the same item have the same link and are added up; two pieces of gear
-- with different traits have different links. A search reads the names from the links (Search.lua), so nothing is
-- stored twice and the names are always in the language the game is in now.
--
-- When places are read: at every loading screen (after A.ACTIVATED_MS), and A.SETTLE_MS after the last change the
-- game reports for a bag (EVENT_INVENTORY_SINGLE_SLOT_UPDATE / _FULL_UPDATE), and when a bank is opened. Reading a
-- bag again costs two engine calls a slot, once per burst of changes.
--
-- A place shared by the account is only overwritten by an EMPTY reading when that store is open in front of the
-- player: a bank or a coffer the client has not filled yet reads as empty, and must not wipe what was recorded.

local A, S = PBS_ITEMSEARCH, PBS_ITEMSEARCH_STRINGS
local em = EVENT_MANAGER

A.dirty = {}
A.dataVersion = 0 -- grows whenever a record changes; a search made before is stale
A.reads = {} -- what the last reading of each place found, for /pbis status
A.events = { slot = 0, full = 0, openBank = 0, flushes = 0 }

-- ---------------------------------------------------------------------------------------
-- The records
-- ---------------------------------------------------------------------------------------

local function Table(parent, key)
	local value = parent[key]
	if type(value) ~= "table" then
		value = {}
		parent[key] = value
	end
	return value
end

function A:WorldName()
	local world = A.Call(GetWorldName)
	if type(world) ~= "string" or world == "" then
		return "?"
	end
	return world
end

-- This server's records, made whole if anything is missing.
function A:World()
	local worlds = Table(self.sv, "worlds")
	local world = Table(worlds, self:WorldName())
	Table(world, "chars")
	local shared = Table(world, "shared")
	Table(shared, "house")
	return world
end

function A:CharacterId()
	local id = A.Call(GetCurrentCharacterId)
	if id == nil then
		return nil
	end
	id = tostring(id)
	if id == "" or id == "0" then
		return nil
	end
	return id
end

function A:CharacterName()
	return A.ShowName(A.Call(GetUnitName, "player"), SI_UNIT_NAME)
end

-- The record of the character logged in (created on first use).
function A:CurrentRecord()
	local id = self:CharacterId()
	if not id then
		return nil
	end
	local chars = self:World().chars
	local record = Table(chars, id)
	local name = self:CharacterName()
	if name ~= "" then
		record.name = name
	end
	Table(record, "bags")
	return record, id
end

-- ---------------------------------------------------------------------------------------
-- Reading a bag
-- ---------------------------------------------------------------------------------------

-- Adds one slot to items; returns 1 if it held something.
local function AddSlot(bagId, slot, items, linkStyle)
	local count = GetSlotStackSize(bagId, slot)
	count = tonumber(count) or 0
	if count <= 0 then
		return 0
	end
	local link = GetItemLink(bagId, slot, linkStyle)
	if type(link) ~= "string" or link == "" then
		return 0
	end
	items[link] = (items[link] or 0) + count
	return 1
end

-- Every slot of a bag into items. Returns the slots that held something, and the bag's size (nil for the craft bag,
-- which has no size: its slots are walked with GetNextVirtualBagSlotId).
function A:ReadBag(bagId, items)
	local style = LINK_STYLE_DEFAULT or 0
	local filled = 0
	if bagId == BAG_VIRTUAL then
		if type(GetNextVirtualBagSlotId) ~= "function" then
			return 0, nil
		end
		local slot, steps = GetNextVirtualBagSlotId(nil), 0
		while slot and steps < 100000 do
			filled = filled + AddSlot(bagId, slot, items, style)
			slot = GetNextVirtualBagSlotId(slot)
			steps = steps + 1
		end
		return filled, nil
	end
	local size = A.Number(GetBagSize, bagId) or 0
	for slot = 0, size - 1 do
		filled = filled + AddSlot(bagId, slot, items, style)
	end
	return filled, size
end

local function Kinds(items)
	local kinds = 0
	for _ in pairs(items) do
		kinds = kinds + 1
	end
	return kinds
end

-- Puts a reading into a record. An empty reading does not wipe a record that had items unless the store is open in
-- front of the player (see the top of this file). Returns what happened, for /pbis status.
local function Commit(record, items, openNow)
	local kinds = Kinds(items)
	if kinds == 0 and (tonumber(record.kinds) or 0) > 0 and not openNow then
		return "kept", kinds
	end
	record.items = items
	record.kinds = kinds
	record.updated = A.Number(GetTimeStamp) or 0
	return "saved", kinds
end

local function Note(key, size, slots, kinds, result)
	A.reads[key] = { size = size, slots = slots, kinds = kinds, result = result }
end

-- ---------------------------------------------------------------------------------------
-- The places
-- ---------------------------------------------------------------------------------------

-- The character logged in: what it wears and what it carries. Always readable, so always overwritten.
function A:ReadCharacter()
	local record = self:CurrentRecord()
	if not record then
		Note("character", nil, 0, 0, "no character id")
		return
	end
	for _, place in ipairs({ { "worn", BAG_WORN }, { "backpack", BAG_BACKPACK } }) do
		local key, bagId = place[1], place[2]
		local items = {}
		local slots, size = self:ReadBag(bagId, items)
		local entry = Table(record.bags, key)
		entry.items = items
		entry.kinds = Kinds(items)
		entry.updated = A.Number(GetTimeStamp) or 0
		Note(key, size, slots, entry.kinds, "saved")
	end
end

-- The bank: the bank proper and, with ESO Plus, its second half (a bag of its own), recorded as one place.
function A:ReadBank()
	local size = A.Number(GetBagSize, BAG_BANK) or 0
	if size <= 0 then
		Note("bank", size, 0, 0, "not readable now (size 0)")
		return
	end
	local items = {}
	local slots = self:ReadBag(BAG_BANK, items)
	local plusSize = 0
	if BAG_SUBSCRIBER_BANK then
		local plusSlots
		plusSlots, plusSize = self:ReadBag(BAG_SUBSCRIBER_BANK, items)
		slots = slots + plusSlots
	end
	local openNow = self.openBag == BAG_BANK or (BAG_SUBSCRIBER_BANK ~= nil and self.openBag == BAG_SUBSCRIBER_BANK)
	local result, kinds = Commit(Table(self:World().shared, "bank"), items, openNow)
	Note("bank", size + (plusSize or 0), slots, kinds, result)
end

-- The craft bag needs ESO Plus. Without it the game does not let its contents out, and the record stays as it was.
function A:ReadCraftBag()
	if A.Call(HasCraftBagAccess) ~= true then
		Note("craftbag", nil, 0, 0, "no craft bag access (ESO Plus)")
		return
	end
	local items = {}
	local slots = self:ReadBag(BAG_VIRTUAL, items)
	local result, kinds = Commit(Table(self:World().shared, "craftbag"), items, false)
	Note("craftbag", nil, slots, kinds, result)
end

-- In a house the player owns (where the client loads the storage coffers), or not.
function A:InOwnHouse()
	local houseId = A.Number(GetCurrentZoneHouseId) or 0
	return houseId ~= 0 and A.Call(IsOwnerOfCurrentHouse) == true
end

-- The house's storage: the ten coffer bags and the furnishing vault.
function A:HouseBags()
	local bags = {}
	if BAG_HOUSE_BANK_ONE and BAG_HOUSE_BANK_TEN then
		for bagId = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do
			bags[#bags + 1] = bagId
		end
	end
	if BAG_FURNITURE_VAULT then
		bags[#bags + 1] = BAG_FURNITURE_VAULT
	end
	return bags
end

function A:IsHouseBag(bagId)
	if BAG_FURNITURE_VAULT and bagId == BAG_FURNITURE_VAULT then
		return true
	end
	return BAG_HOUSE_BANK_ONE ~= nil and BAG_HOUSE_BANK_TEN ~= nil and type(bagId) == "number" and bagId >= BAG_HOUSE_BANK_ONE
		and bagId <= BAG_HOUSE_BANK_TEN
end

-- The name of a storage coffer: the nickname the player gave it, else the collectible's own name, in the language
-- the game is in now. "" when the game does not say.
function A:CofferName(collectibleId)
	local id = tonumber(collectibleId) or 0
	local name
	if id ~= 0 then
		name = A.Call(GetCollectibleNickname, id)
		if type(name) ~= "string" or name == "" then
			name = A.Call(GetCollectibleName, id)
		end
	end
	return A.ShowName(name)
end

-- What a place in a house is shown as. Composed when shown, not when recorded, so that it follows the language
-- the game is in (the record keeps the collectible id, and the name it had, for when the game does not answer).
function A:HouseLabel(bagId, record)
	if BAG_FURNITURE_VAULT and bagId == BAG_FURNITURE_VAULT then
		return S.placeVault
	end
	local name = self:CofferName(record and record.collectibleId)
	if name == "" then
		name = record and type(record.coffer) == "string" and record.coffer or ""
	end
	if name == "" then
		return S.placeHouseBank
	end
	return S.placeHouseBank .. S.placeJoin .. name
end

function A:ReadHouseBag(bagId)
	local key = "house" .. tostring(bagId)
	local openNow = self.openBag == bagId
	if not (openNow or self:InOwnHouse()) then
		Note(key, nil, 0, 0, "not in an owned house")
		return
	end
	local size = A.Number(GetBagSize, bagId) or 0
	if size <= 0 then
		Note(key, size, 0, 0, "no such storage (size 0)")
		return
	end
	local items = {}
	local slots = self:ReadBag(bagId, items)
	local record = Table(self:World().shared.house, bagId)
	local result, kinds = Commit(record, items, openNow)
	if not (BAG_FURNITURE_VAULT and bagId == BAG_FURNITURE_VAULT) then
		local collectibleId = A.Number(GetCollectibleForBag, bagId) or 0
		if collectibleId ~= 0 then
			record.collectibleId = collectibleId
			local name = self:CofferName(collectibleId)
			if name ~= "" then
				record.coffer = name
			end
		end
	end
	Note(key, size, slots, kinds, result)
end

function A:ReadHouse()
	if not (self:InOwnHouse() or self.openBag ~= nil) then
		Note("house", nil, 0, 0, "not in an owned house")
		return
	end
	for _, bagId in ipairs(self:HouseBags()) do
		self:ReadHouseBag(bagId)
	end
end

-- Characters that were deleted (or are not on this account any more) are forgotten, and renamed ones take their new
-- name. Only when the game's list of characters holds the one logged in: an empty or unrelated list changes nothing.
function A:TidyCharacters()
	local count = A.Number(GetNumCharacters) or 0
	if count <= 0 or type(GetCharacterInfo) ~= "function" then
		return 0
	end
	local names = {}
	for i = 1, count do
		local ok, name, _, _, _, _, _, id = pcall(GetCharacterInfo, i)
		if ok and id ~= nil then
			names[tostring(id)] = A.ShowName(name, SI_UNIT_NAME)
		end
	end
	local current = self:CharacterId()
	if not current or not names[current] then
		return 0
	end
	local chars = self:World().chars
	local removed = 0
	for id, record in pairs(chars) do
		if names[id] == nil then
			chars[id] = nil
			removed = removed + 1
		elseif type(record) == "table" and names[id] ~= "" then
			record.name = names[id]
		end
	end
	return removed
end

-- ---------------------------------------------------------------------------------------
-- When to read
-- ---------------------------------------------------------------------------------------

local FLUSH_NAME = A.name .. "Flush"

-- Made once, at load: the same function is handed to the game every time.
local flushCallback = A.Guard(function()
	em:UnregisterForUpdate(FLUSH_NAME)
	A:Flush()
end)

function A:ScheduleFlush(ms)
	em:UnregisterForUpdate(FLUSH_NAME)
	em:RegisterForUpdate(FLUSH_NAME, ms, flushCallback)
end

function A:MarkDirty(key, ms)
	self.dirty[key] = true
	self:ScheduleFlush(ms or self.SETTLE_MS)
end

function A:MarkAll(ms)
	self.dirty.char, self.dirty.bank, self.dirty.craftbag, self.dirty.house = true, true, true, true
	self:ScheduleFlush(ms or self.SETTLE_MS)
end

-- Which record a bag belongs to.
function A:DirtyKey(bagId)
	if bagId == BAG_BACKPACK or bagId == BAG_WORN then
		return "char"
	elseif bagId == BAG_BANK or (BAG_SUBSCRIBER_BANK ~= nil and bagId == BAG_SUBSCRIBER_BANK) then
		return "bank"
	elseif bagId == BAG_VIRTUAL then
		return "craftbag"
	elseif self:IsHouseBag(bagId) then
		return bagId
	end
	return nil
end

-- Reads every place marked as changed, each on its own: one that fails does not stop the others.
function A:Flush()
	if not self.sv then
		return
	end
	local dirty = self.dirty
	self.dirty = {}
	self.events.flushes = self.events.flushes + 1
	local function step(name, fn, ...)
		local ok, err = pcall(fn, self, ...)
		if not ok then
			self.errors = self.errors + 1
			self.lastError = name .. ": " .. tostring(err)
		end
	end
	if dirty.char then
		step("character", self.ReadCharacter)
	end
	if dirty.bank then
		step("bank", self.ReadBank)
	end
	if dirty.craftbag then
		step("craft bag", self.ReadCraftBag)
	end
	if dirty.house then
		step("house", self.ReadHouse)
	end
	for key in pairs(dirty) do
		if type(key) == "number" and not dirty.house then
			step("house storage", self.ReadHouseBag, key)
		end
	end
	self.dataVersion = self.dataVersion + 1
	if self.OnDataChanged then
		step("redraw", self.OnDataChanged)
	end
end

function A:InitStore()
	local guard = A.Guard
	em:RegisterForEvent(A.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, guard(function(_, bagId)
		A.events.slot = A.events.slot + 1
		local key = A:DirtyKey(bagId)
		if key ~= nil then
			A:MarkDirty(key)
		end
	end))
	em:RegisterForEvent(A.name, EVENT_INVENTORY_FULL_UPDATE, guard(function()
		A.events.full = A.events.full + 1
		A:MarkAll()
	end))
	-- The bank a banker, a coffer or the vault opened: readable now, and an empty one is really empty.
	em:RegisterForEvent(A.name, EVENT_OPEN_BANK, guard(function(_, bankBag)
		A.events.openBank = A.events.openBank + 1
		A.openBag = bankBag
		local key = A:DirtyKey(bankBag)
		if key ~= nil then
			A:MarkDirty(key, 300)
		end
	end))
	-- Whatever changed while it was open is read before the store is closed for this add-on.
	em:RegisterForEvent(A.name, EVENT_CLOSE_BANK, guard(function()
		if next(A.dirty) ~= nil then
			em:UnregisterForUpdate(FLUSH_NAME)
			A:Flush()
		end
		A.openBag = nil
	end))
	-- A loading screen or the logout is coming: what is waiting is read now, so it is in the saved file.
	em:RegisterForEvent(A.name, EVENT_PLAYER_DEACTIVATED, guard(function()
		if next(A.dirty) ~= nil then
			em:UnregisterForUpdate(FLUSH_NAME)
			A:Flush()
		end
		A.openBag = nil
	end))
end

PBS_ITEMSEARCH_MARK("Store")
