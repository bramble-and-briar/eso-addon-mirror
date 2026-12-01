-- PB's Costume Changer
-- Author: PinkBanther
--
-- Keeps a list of costumes the player registered (with a button on the Collections and Inventory screens,
-- Keybinds.lua), shows them as an extra page of the utility wheel (Wheel.lua) and wears the chosen one (Wear.lua).
--
-- ---------------------------------------------------------------------------------------
-- WHAT A REGISTERED COSTUME IS
-- ---------------------------------------------------------------------------------------
--
-- { kind = "collectible", id = 1234 }                      a costume of the Collections screen, or a single look (hair,
--                                                          markings, hat ...: A.LOOKS). It belongs to the account; its
--                                                          name, icon and kind are asked from the game.
-- { kind = "item", uid = "4611...", itemId = 55262,        an item that goes into the costume slot (EQUIP_SLOT_COSTUME:
--   name = "...", icon = "..." }                           tabards and disguises). `uid` is the item's own id, so the
--                                                          same tabard is found again wherever it lies in the bag; the
--                                                          kind of item is the fallback. Name and icon are kept
--                                                          because the item may be out of the bag.
--
-- A costume of either sort (not a single look) may carry `looks`, what else the character wore when the costume was registered (the "otherLooks" option):
--   looks = { ["<character id>"] = { HAIR = 2345, HAT = 0, ... } }     0: nothing of that kind was worn
-- It is kept per character, because hair and markings are a character's own: another character that chooses the same
-- entry of the account's list gets the costume only, until it stores its own looks with the panel's button.
--
-- The list is sparse (entry 3 may be empty) and stays in entry order. It is one for the account, or one per
-- character with the "perCharacter" option (a character's list starts as a copy of the account's). How many entries there
-- are is each character's own (sv.counts); sv.slotCount is what a character that never chose a number gets.

local A = PBS_COSTUME_CHANGER
local S = PBS_COSTUME_CHANGER_STRINGS

A.baseTitle = "PB’s Costume Changer"
A.chatName = "PB’s Costume Changer"
A.author = "PinkBanther"
A.version = "0.4.0"
A.PAGE_SIZE = 8 -- what the client builds for one wheel page (ACTION_BAR_UTILITY_BAR_SIZE)
A.MIN_SLOTS = 8
A.MAX_SLOTS = 24
A.TOGGLABLE_LIMIT = 10 -- the client has hotkeys for ten wheel entries only ("toggleable wheels")
A.MAX_LABEL_CHARS = 13 -- of a name beside an icon; the wheel's centre shows all of it
A.DEFAULT_ICON = "EsoUI/Art/Icons/icon_missing.dds"
A.defaults = {
	wheel = true, -- the extra page on the utility wheel
	wheelFirst = false, -- open the wheel on that page
	slotCount = 8, -- how many entries (MIN_SLOTS .. MAX_SLOTS) for a character without a number of its own
	takeOff = true, -- choosing the costume being worn takes it off
	otherLooks = false, -- a costume is registered together with the hair, markings, hat ... worn at that moment
	perCharacter = false, -- a list per character instead of one for the account
	slot = 1, -- the entry the settings panel is working on
}

-- The version comes from the manifest, the same way PB's other add-ons read it.
do
	local manager = GetAddOnManager and GetAddOnManager()
	if manager then
		for index = 1, manager:GetNumAddOns() do
			local name, title = manager:GetAddOnInfo(index)
			if name == A.name and title then
				local plain = title:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
				A.version = plain:match("(%d+[%d%.]*)%s*$") or A.version
				break
			end
		end
	end
end
A.title = A.baseTitle .. " " .. A.version

-- ---------------------------------------------------------------------------------------
-- Text
--
-- Names come from the game (Japanese UTF-8). Lua's character classes and lower/upper ask the C library, whose locale
-- on a console is not known, so nothing here uses them on a name: characters are counted by byte value.
-- ---------------------------------------------------------------------------------------

local ELLIPSIS = "\226\128\166" -- U+2026

-- The first `count` characters of a text, with an ellipsis when something was cut.
function A.ShortText(text, count)
	text = tostring(text or "")
	local chars, i, length = 0, 1, #text
	while i <= length do
		if chars == count then
			return text:sub(1, i - 1) .. ELLIPSIS
		end
		local b = text:byte(i)
		i = i + ((b >= 0xF0 and 4) or (b >= 0xE0 and 3) or (b >= 0xC0 and 2) or 1)
		chars = chars + 1
	end
	return text
end

-- ASCII-only lower case; every other byte is left exactly as it was.
function A.LowerAscii(text)
	return (tostring(text or ""):gsub("[A-Z]", function(c)
		return string.char(c:byte() + 32)
	end))
end

-- The words of a command line, split at ASCII blanks only.
function A.SplitWords(input)
	local words = {}
	for word in tostring(input or ""):gmatch("[^ \t\r\n]+") do
		words[#words + 1] = word
	end
	return words
end

local function Plain(formatId, text)
	if type(text) ~= "string" then
		return ""
	end
	if zo_strformat and formatId ~= nil then
		local ok, formatted = pcall(zo_strformat, formatId, text)
		if ok and type(formatted) == "string" then
			return formatted
		end
	end
	return text
end
A.Plain = Plain

-- ---------------------------------------------------------------------------------------
-- Saved variables
--
-- `pending` is written while the wheel page is up and cleared when it closes. If the game shows the UI error screen
-- and the player reloads, the file still says so. That is a hint, not proof (a normal logout writes the file too), so
-- a leftover mark is only a *strike*; the page is switched off after STRIKES_TO_DISABLE in a row, any clean use clears
-- the count, and the settings panel has a button that forgets it.
-- ---------------------------------------------------------------------------------------

local SCHEMA = 1
A.STRIKES_TO_DISABLE = 2

local function Clamp(value, low, high)
	value = tonumber(value) or low
	if value ~= value then
		value = low
	end
	return math.max(low, math.min(high, math.floor(value)))
end
A.Clamp = Clamp

-- The other appearance collectibles that are kept with a costume, by the end of the client's constant name. The order
-- is the order they are put on in; they are taken off in the reverse order (so a polymorph comes off first and goes on
-- last). The names are what is saved: the numbers behind them are the client's and may change.
A.LOOKS = { "SKIN", "HAIR", "FACIAL_HAIR_HORNS", "HEAD_MARKING", "BODY_MARKING", "FACIAL_ACCESSORY", "PIERCING_JEWELRY", "HAT", "PERSONALITY", "POLYMORPH" }

-- A well-formed set of looks, or nil.
local function CleanSet(set)
	local clean
	if type(set) == "table" then
		for _, name in ipairs(A.LOOKS) do
			local id = tonumber(set[name])
			if id and id >= 0 and id == math.floor(id) then
				clean = clean or {}
				clean[name] = id
			end
		end
	end
	return clean
end

-- Well-formed looks, or nil.
local function CleanLooks(looks)
	if type(looks) ~= "table" then
		return nil
	end
	local clean
	for character, set in pairs(looks) do
		local cleanSet = type(character) == "string" and CleanSet(set)
		if cleanSet then
			clean = clean or {}
			clean[character] = cleanSet
		end
	end
	return clean
end

-- The key of what belongs to the character being played.
local function Character()
	local id = type(GetCurrentCharacterId) == "function" and GetCurrentCharacterId()
	return type(id) == "string" and id ~= "" and id or "account"
end
A.Character = Character

-- A well-formed entry, or nil.
local function CleanEntry(entry)
	if type(entry) ~= "table" then
		return nil
	end
	if entry.kind == "collectible" then
		local id = tonumber(entry.id)
		if id and id > 0 and id == math.floor(id) then
			return { kind = "collectible", id = id, looks = CleanLooks(entry.looks) }
		end
	elseif entry.kind == "item" then
		local uid = type(entry.uid) == "string" and entry.uid ~= "" and entry.uid or nil
		local itemId = tonumber(entry.itemId)
		if itemId and itemId <= 0 then
			itemId = nil
		end
		if uid or itemId then
			return {
				kind = "item",
				uid = uid,
				itemId = itemId,
				name = type(entry.name) == "string" and entry.name or "",
				icon = type(entry.icon) == "string" and entry.icon or "",
				looks = CleanLooks(entry.looks),
			}
		end
	end
	return nil
end

local function CleanList(list)
	local clean = {}
	if type(list) == "table" then
		for i = 1, A.MAX_SLOTS do
			clean[i] = CleanEntry(list[i]) or nil
		end
	end
	return clean
end

function A:Sanitize()
	local sv = self.sv
	for key, default in pairs(self.defaults) do
		if type(sv[key]) ~= type(default) then
			sv[key] = default
		end
	end
	if type(sv.probe) ~= "table" then
		sv.probe = {}
	end
	if type(sv.strikes) ~= "table" then
		sv.strikes = {}
	end
	sv.slotCount = Clamp(sv.slotCount, self.MIN_SLOTS, self.MAX_SLOTS)
	local counts = type(sv.counts) == "table" and sv.counts or {}
	sv.counts = {}
	for id, count in pairs(counts) do
		if type(id) == "string" and type(count) == "number" then
			sv.counts[id] = Clamp(count, self.MIN_SLOTS, self.MAX_SLOTS)
		end
	end
	sv.slot = Clamp(sv.slot, 1, self:SlotCount())
	if sv.schema ~= SCHEMA then
		sv.probe, sv.strikes, sv.pending = {}, {}, nil
		sv.schema = SCHEMA
	end

	local pending = sv.pending
	sv.pending = nil
	self.leftOver = pending
	if type(pending) == "string" then
		local strikes = (tonumber(sv.strikes.wheel) or 0) + 1
		sv.strikes.wheel = strikes
		if strikes >= self.STRIKES_TO_DISABLE then
			sv.probe.wheel = "bad"
		end
	end

	local bases = type(sv.base) == "table" and sv.base or {}
	sv.base = {}
	for id, base in pairs(bases) do
		local looks = type(id) == "string" and type(base) == "table" and CleanSet(base.looks)
		if looks then
			sv.base[id] = { looks = looks, state = (base.state == "dressed" or base.state == "restoring") and base.state or nil }
		end
	end

	sv.list = CleanList(sv.list)
	if type(sv.characters) ~= "table" then
		sv.characters = {}
	end
	for id, list in pairs(sv.characters) do
		sv.characters[id] = CleanList(list)
	end
end

-- Forget what was learned about the wheel page (the panel's retry button, /pbcos retry).
function A:Retry()
	self.sv.probe, self.sv.strikes, self.sv.pending = {}, {}, nil
end

function A:Set(key, value)
	local default = self.defaults[key]
	if default == nil or type(value) ~= type(default) then
		return
	end
	if key == "slotCount" then
		value = Clamp(value, self.MIN_SLOTS, self.MAX_SLOTS)
		self.sv.counts[Character()] = value
		self.sv.slot = Clamp(self.sv.slot, 1, value)
		return
	elseif key == "slot" then
		value = Clamp(value, 1, self:SlotCount())
	end
	self.sv[key] = value
end

function A:SlotCount()
	local sv = self.sv
	return Clamp(sv and (sv.counts and sv.counts[Character()] or sv.slotCount), self.MIN_SLOTS, self.MAX_SLOTS)
end

-- How many entries the wheel page gets: no more than the client has hotkeys for while it shows hotkeys on the wheel
-- (ZO_GetRadialMenuActionNameForOrdinalIndex asserts the ordinal is at most 10). Second result: true when cut.
function A:WheelEntryCount()
	local count = self:SlotCount()
	if count > self.TOGGLABLE_LIMIT and type(ZO_AreTogglableWheelsEnabled) == "function" then
		local ok, on = pcall(ZO_AreTogglableWheelsEnabled)
		if ok and on == true then
			return self.TOGGLABLE_LIMIT, true
		end
	end
	return count, false
end

-- ---------------------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------------------

function A:List()
	local sv = self.sv
	if not sv.perCharacter then
		return sv.list
	end
	local id = type(GetCurrentCharacterId) == "function" and GetCurrentCharacterId()
	if type(id) ~= "string" or id == "" then
		return sv.list
	end
	local list = sv.characters[id]
	if not list then
		list = CleanList(sv.list)
		sv.characters[id] = list
	end
	return list
end

function A:Entry(index)
	return self:List()[index]
end

local function SameCostume(a, b)
	if a.kind ~= b.kind then
		return false
	end
	if a.kind == "collectible" then
		return a.id == b.id
	end
	if a.uid and b.uid then
		return a.uid == b.uid
	end
	return a.itemId ~= nil and a.itemId == b.itemId
end

-- Where a costume is registered among the entries in use.
function A:IndexOf(costume)
	local list = self:List()
	for i = 1, self:SlotCount() do
		if list[i] and SameCostume(list[i], costume) then
			return i
		end
	end
	return nil
end

function A:FreeIndex()
	local list = self:List()
	for i = 1, self:SlotCount() do
		if not list[i] then
			return i
		end
	end
	return nil
end

-- Put a costume into the first empty entry. Returns the entry number, or nil and why.
function A:Register(costume)
	costume = CleanEntry(costume)
	if not costume then
		return nil, S.notCostume
	end
	local at = self:IndexOf(costume)
	if at then
		return nil, string.format(S.alreadyOn, self:EntryName(costume), at)
	end
	local free = self:FreeIndex()
	if not free then
		return nil, string.format(S.full, self:SlotCount())
	end
	local list = self:List()
	-- the same costume left in an entry that is out of use (the count was lowered) moves here
	for i = self:SlotCount() + 1, self.MAX_SLOTS do
		if list[i] and SameCostume(list[i], costume) then
			costume.looks = list[i].looks -- with what other characters keep with it
			list[i] = nil
		end
	end
	list[free] = costume
	if self.sv.otherLooks and not self:LookKind(costume) then
		self:StoreLooks(costume)
	end
	return free
end

-- What is said after a costume was registered.
function A:AddedText(index)
	local entry = self:Entry(index)
	local looks = self:LooksOf(entry)
	if looks then
		return string.format(S.addedLooks, self:EntryName(entry), index, self:CountLooks(looks))
	end
	return string.format(S.added, self:EntryName(entry), index)
end

function A:Unregister(index)
	local list = self:List()
	local costume = list[index]
	list[index] = nil
	return costume
end

-- Exchange two entries (either may be empty).
function A:Swap(from, to)
	local count = self:SlotCount()
	if from < 1 or to < 1 or from > count or to > count or from == to then
		return false
	end
	local list = self:List()
	list[from], list[to] = list[to], list[from]
	return true
end

-- The button's and the panel's one action: register, or take off when it is registered already.
function A:ToggleCostume(costume)
	costume = costume and CleanEntry(costume)
	if not costume then
		self:Tell(S.notCostume)
		return false
	end
	local name = self:EntryName(costume)
	local at = self:IndexOf(costume)
	if at then
		self:Unregister(at)
		self:Tell(string.format(S.removed, name))
		return true
	end
	local index, why = self:Register(costume)
	self:Tell(index and self:AddedText(index) or why)
	return index ~= nil
end

-- ---------------------------------------------------------------------------------------
-- What the game says about an entry
-- ---------------------------------------------------------------------------------------

function A:EntryName(entry)
	if entry.kind == "collectible" then
		local ok, name = pcall(GetCollectibleName, entry.id)
		name = ok and Plain(SI_COLLECTIBLE_NAME_FORMATTER, name) or ""
		return name ~= "" and name or ("#" .. entry.id)
	end
	return entry.name ~= "" and entry.name or ("#" .. tostring(entry.itemId or entry.uid))
end

function A:EntryIcon(entry)
	local icon = entry.icon
	if entry.kind == "collectible" then
		local ok, value = pcall(GetCollectibleIcon, entry.id)
		icon = ok and value or nil
	end
	if type(icon) ~= "string" or icon == "" then
		return self.DEFAULT_ICON
	end
	return icon
end

-- The items of the costume slot's kind that the player has: { uid = {...}, itemId = {...} } with
-- { bag, slot } as values, the worn one first. The backpack is walked once for a whole page.
function A:CostumeItems()
	local found = { byUid = {}, byItemId = {} }
	local function note(bag, slot)
		local costume = self:ItemCostume(bag, slot)
		if costume then
			local place = { bag = bag, slot = slot }
			if costume.uid and not found.byUid[costume.uid] then
				found.byUid[costume.uid] = place
			end
			if costume.itemId and not found.byItemId[costume.itemId] then
				found.byItemId[costume.itemId] = place
			end
		end
	end
	note(BAG_WORN, EQUIP_SLOT_COSTUME)
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		note(BAG_BACKPACK, slot)
	end
	return found
end

-- The costume entry for an item, or nil when the item does not go into the costume slot.
function A:ItemCostume(bag, slot)
	if type(bag) ~= "number" or type(slot) ~= "number" or GetItemEquipType(bag, slot) ~= EQUIP_TYPE_COSTUME then
		return nil
	end
	local uid = GetItemUniqueId(bag, slot)
	uid = uid and Id64ToString(uid) or nil
	if uid == "0" or uid == "" then
		uid = nil
	end
	return CleanEntry({
		kind = "item",
		uid = uid,
		itemId = GetItemId(bag, slot),
		name = Plain(SI_TOOLTIP_ITEM_NAME, GetItemName(bag, slot)),
		icon = (GetItemInfo(bag, slot)),
	})
end

-- Where a registered item is: bag, slot -- or nil.
function A:FindItem(entry, items)
	items = items or self:CostumeItems()
	local place = (entry.uid and items.byUid[entry.uid]) or (entry.itemId and items.byItemId[entry.itemId])
	if place then
		return place.bag, place.slot
	end
	return nil
end

-- "worn", "changed" (the costume is worn, but not with the looks kept with it), "ready", "locked" (a collectible the account does not have), "unfit" (a look this character cannot use) or "missing" (an item that is not there).
function A:EntryState(entry, items)
	if entry.kind == "collectible" then
		if not IsCollectibleUnlocked(entry.id) then
			return "locked"
		end
		if not IsCollectibleActive(entry.id, GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
			return self:LookKind(entry) and not self:CanUseLook(entry.id) and "unfit" or "ready"
		end
	else
		local bag = self:FindItem(entry, items)
		if not bag then
			return "missing"
		elseif bag ~= BAG_WORN then
			return "ready"
		end
	end
	return self:LooksDiffer(entry) and "changed" or "worn"
end

-- Is there any item among the entries in use (so the bag has to be walked)?
function A:HasItemEntries()
	local list = self:List()
	for i = 1, self:SlotCount() do
		if list[i] and list[i].kind == "item" then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------------------------------
-- What can be registered
-- ---------------------------------------------------------------------------------------

-- Resolved once at start-up: a constant this client does not have drops that category.
function A:ResolveConstants()
	self.lookCategory = {} -- name -> the client's number
	for _, name in ipairs(self.LOOKS) do
		local value = _G["COLLECTIBLE_CATEGORY_TYPE_" .. name]
		if type(value) == "number" then
			self.lookCategory[name] = value
		end
	end
end

-- Which look an entry is when it is a single look ("HAIR"), or nil for a costume.
function A:LookKind(entry)
	if entry.kind == "collectible" then
		local category = GetCollectibleCategoryType(entry.id)
		for name, value in pairs(self.lookCategory) do
			if value == category then
				return name
			end
		end
	end
	return nil
end

-- The entry for a collectible (a costume or a single look), or nil when it is not one that can be registered.
function A:CollectibleCostume(id)
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	local entry = CleanEntry({ kind = "collectible", id = id })
	if not entry or not IsCollectibleUnlocked(id) then
		return nil
	end
	if GetCollectibleCategoryType(id) ~= COLLECTIBLE_CATEGORY_TYPE_COSTUME and not self:LookKind(entry) then
		return nil
	end
	return entry
end

-- ---------------------------------------------------------------------------------------
-- The looks kept with a costume
-- ---------------------------------------------------------------------------------------

-- What of a kind is worn now (0: nothing).
function A:ActiveLook(name)
	return GetActiveCollectibleByType(self.lookCategory[name], GAMEPLAY_ACTOR_CATEGORY_PLAYER) or 0
end

function A:CurrentLooks()
	local set = {}
	for name in pairs(self.lookCategory) do
		set[name] = self:ActiveLook(name)
	end
	return set
end

-- Keep what the character wears now with an entry of the list.
function A:StoreLooks(entry)
	local set = self:CurrentLooks()
	entry.looks = entry.looks or {}
	entry.looks[Character()] = set
	return set
end

-- The looks that go on with an entry: this character's, while the option is on. Else nil. A single look has none (up to 0.3.0
-- the panel could store some with it).
function A:LooksOf(entry)
	local looks = self.sv.otherLooks and entry.looks and entry.looks[Character()]
	return looks and not self:LookKind(entry) and looks or nil
end

-- How many things of a set are worn (the rest of it is "nothing of that kind").
function A:CountLooks(looks)
	local n = 0
	for _, id in pairs(looks) do
		n = n + (id > 0 and 1 or 0)
	end
	return n
end

-- What has to be done to wear a set, in order: { { name = "HAIR", id = 2345 }, ... } (id 0: take off).
function A:LookSteps(looks)
	local steps = {}
	local function add(name, off)
		local id = self.lookCategory[name] and looks[name]
		if id and (id == 0) == off then
			steps[#steps + 1] = { name = name, id = id }
		end
	end
	for i = #self.LOOKS, 1, -1 do
		add(self.LOOKS[i], true)
	end
	for _, name in ipairs(self.LOOKS) do
		add(name, false)
	end
	return steps
end

-- Is there a look that choosing the entry would change? Ones this character cannot use, and ones that were tried and
-- did not take, do not count: choosing the entry again has to take the costume off.
function A:LooksDiffer(entry)
	local looks = self:LooksOf(entry)
	if not looks then
		return false
	end
	for _, step in ipairs(self:LookSteps(looks)) do
		if self:ActiveLook(step.name) ~= step.id and not self:LookFailed(step) and (step.id == 0 or self:CanUseLook(step.id)) then
			return true
		end
	end
	return false
end

-- May this character use it, apart from what passes by itself (cooldowns, combat)?
function A:CanUseLook(id)
	return IsCollectibleUnlocked(id) and (type(IsCollectibleValidForPlayer) ~= "function" or IsCollectibleValidForPlayer(id) == true)
end

-- What the player is wearing now: the active costume and the costume slot's item, in that order.
function A:WornCostumes()
	local list = {}
	list[#list + 1] = self:CollectibleCostume(GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_COSTUME, GAMEPLAY_ACTOR_CATEGORY_PLAYER))
	list[#list + 1] = self:ItemCostume(BAG_WORN, EQUIP_SLOT_COSTUME)
	return list
end

-- Register everything worn now (the panel's button, /pbcos add).
function A:RegisterWorn()
	local list = self:WornCostumes()
	if #list == 0 then
		self:Tell(S.nothingWorn)
		return
	end
	for _, costume in ipairs(list) do
		local index, why = self:Register(costume)
		self:Tell(index and self:AddedText(index) or why)
	end
end

A.MARK("Core")
