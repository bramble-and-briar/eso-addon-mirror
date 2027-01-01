-- PB's Quick Slot Extension
-- Author: PinkBanther
--
-- Lets the quickslot page of the utility wheel hold as many items as the player asks for (2 to 32).
--
-- ---------------------------------------------------------------------------------------
-- WHAT THE GAME ALLOWS, AND SO HOW THIS WORKS
-- ---------------------------------------------------------------------------------------
--
-- The engine has exactly eight quickslots (ACTION_BAR_UTILITY_BAR_SIZE). No add-on can make a ninth. So:
--
--   positions 1 to 7    are the game's own slots 1 to 7, untouched
--   positions 8 to N    are kept by this add-on ("records") and share the game's slot 8, the WORK SLOT:
--                       choosing one puts its item into slot 8 (SelectSlotItem) and makes slot 8 the current one
--
-- With N at 8 or less nothing is stored in front of the game: the page just shows fewer entries.
--
-- SelectSlotItem and SelectSlotSimpleAction are *protected*: add-on code reaches them through CallSecureProtected, and
-- only out of combat. So in combat positions 1 to 7 and the one record that is in slot 8 already can be chosen; a
-- choice of another record is remembered and carried out when combat ends. This is the game's rule and the add-on
-- does not try to get round it.
--
-- ---------------------------------------------------------------------------------------
-- WHAT IS STORED
-- ---------------------------------------------------------------------------------------
--
-- One account-wide file. `count` is for the account; the game's quickslots are per character, so records are too:
--   chars[characterId] = {
--     records = { [position] = { kind, key, bagKey, id, link, name, icon, q } },   positions 8 .. 32
--     loaded  = the position whose item is in slot 8, or nil
--     work    = the key of what was last seen in slot 8 ("" when empty): only a change of it is news
--   }
-- `key` is read from the quickslot, `bagKey` from the same item in the backpack: whether the game writes both links alike
-- is not known, so the two are never assumed to be equal (the game's own FindActionSlotMatchingItem pairs them).
-- `kind` is a word, not the client's ACTION_TYPE number, which may move with a game update.

PBS_QUICK_SLOT = {
	name = "PBsQuickSlotExtention",
	baseTitle = "PB’s Quick Slot Extension",
	chatName = "PB’s Quick Slot Extension",
	author = "PinkBanther",
	version = "0.1.0",
	slash = "/pbquickslot",
	shortSlash = "/pbqs",
	NATIVE = 8, -- how many quickslots the engine has
	WORK = 8, -- the one the records share
	MIN_COUNT = 2, -- a radial menu of one entry cannot be selected (zo_radialmenu.lua, FindSelectedEntry)
	MAX_COUNT = 32, -- beyond this neither the icons nor the stick's angle have room
	TOGGLABLE_LIMIT = 10, -- the client has hotkeys for ten wheel entries; with "toggleable wheels" on more is an error
	STRIKES_TO_DISABLE = 2,
	EMPTY_ICON = "EsoUI/Art/Quickslots/quickslot_emptySlot.dds",
	defaults = {
		count = 12, -- how many entries the quickslot page has
		position = 8, -- the position the settings panel works on
	},
}
local A, S = PBS_QUICK_SLOT, PBS_QUICK_SLOT_STRINGS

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

local function Clamp(value, low, high)
	value = tonumber(value) or low
	return math.max(low, math.min(high, math.floor(value)))
end
A.Clamp = Clamp

-- ---------------------------------------------------------------------------------------
-- Saved variables
--
-- `pending` names a guarded step and is written before it and cleared after it. Left over at the next start it is a
-- strike against that step (the game's error screen came up and the player reloaded); two in a row switch the step
-- off until "Try again" or a game update.
-- ---------------------------------------------------------------------------------------

function A:Sanitize()
	local sv = self.sv
	for key, default in pairs(self.defaults) do
		if type(sv[key]) ~= type(default) then
			sv[key] = default
		end
	end
	sv.count = Clamp(sv.count, self.MIN_COUNT, self.MAX_COUNT)
	sv.position = Clamp(sv.position, self.WORK, self.MAX_COUNT)
	for _, key in ipairs({ "chars", "probe", "strikes" }) do
		if type(sv[key]) ~= "table" then
			sv[key] = {}
		end
	end
	local api = GetAPIVersion and GetAPIVersion() or 0
	if sv.api ~= api then
		sv.api, sv.probe, sv.strikes = api, {}, {}
	end
	local pending = sv.pending
	sv.pending = nil
	if type(pending) == "string" then
		self.leftOver = pending
		sv.strikes[pending] = (tonumber(sv.strikes[pending]) or 0) + 1
		if sv.strikes[pending] >= self.STRIKES_TO_DISABLE then
			sv.probe[pending] = "bad"
		end
	end

	local id = tostring(GetCurrentCharacterId and GetCurrentCharacterId() or "0")
	local char = sv.chars[id]
	if type(char) ~= "table" then
		char = {}
		sv.chars[id] = char
	end
	if type(char.records) ~= "table" then
		char.records = {}
	end
	for position, rec in pairs(char.records) do
		local good = type(position) == "number" and position >= self.WORK and position <= self.MAX_COUNT and type(rec) == "table"
			and type(rec.key) == "string" and type(rec.kind) == "string" and type(rec.name) == "string" and type(rec.icon) == "string"
		if not good then
			char.records[position] = nil
		end
	end
	if type(char.loaded) ~= "number" or not char.records[char.loaded] then
		char.loaded = nil
	end
	self.char = char
end

function A:Retry()
	self.sv.probe, self.sv.strikes, self.sv.pending = {}, {}, nil
end

-- ---------------------------------------------------------------------------------------
-- How many
-- ---------------------------------------------------------------------------------------

function A:Count()
	return Clamp(self.sv.count, self.MIN_COUNT, self.MAX_COUNT)
end

-- A Vengeance campaign gives the character another set of bars: leave the game's page alone there, and do not take
-- what is in slot 8 for something the player registered.
function A:Paused()
	if type(IsCurrentCampaignVengeanceRuleset) == "function" then
		local ok, on = pcall(IsCurrentCampaignVengeanceRuleset)
		return ok and on == true
	end
	return false
end

-- Are there records in use, i.e. positions beyond the game's own?
function A:Extended()
	return self:Count() > self.NATIVE and not self:Paused()
end

-- How many entries a wheel shows now; second result: true when the toggleable wheels cut it.
function A:Shown()
	if self:Paused() then
		return self.NATIVE, false
	end
	local count = self:Count()
	if count > self.TOGGLABLE_LIMIT and type(ZO_AreTogglableWheelsEnabled) == "function" and ZO_AreTogglableWheelsEnabled() then
		return self.TOGGLABLE_LIMIT, true
	end
	return count, false
end

-- ---------------------------------------------------------------------------------------
-- Records
-- ---------------------------------------------------------------------------------------

-- The client's number for a kind, and back. A missing constant drops that kind.
local KINDS = { item = "ACTION_TYPE_ITEM", collectible = "ACTION_TYPE_COLLECTIBLE", quest = "ACTION_TYPE_QUEST_ITEM", emote = "ACTION_TYPE_EMOTE", quickchat = "ACTION_TYPE_QUICK_CHAT" }

function A.KindToType(kind)
	return KINDS[kind] and _G[KINDS[kind]] or nil
end

local function TypeToKind(actionType)
	for kind, const in pairs(KINDS) do
		if _G[const] == actionType then
			return kind
		end
	end
	return nil
end

-- What makes two items "the same" for a quickslot: item id, quality, level and the potion's effects (the last field of
-- the link). Bound, stolen and crafted flags do not count: another stack of the same potion has to match.
function A.ItemKey(link)
	local body = type(link) == "string" and link:match("|H%d:item:([%d:%-]+)")
	if not body then
		return nil
	end
	local fields = {}
	for field in body:gmatch("[^:]+") do
		fields[#fields + 1] = field
	end
	return string.format("i:%s:%s:%s:%s", fields[1], fields[2] or "0", fields[3] or "0", fields[#fields])
end

-- The key of the backpack item that the game itself says is the one in this quickslot; nil when none is carried.
local function BagKeyOfSlot(slot, id)
	for bagSlot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		if GetItemId(BAG_BACKPACK, bagSlot) == id and FindActionSlotMatchingItem(BAG_BACKPACK, bagSlot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) == slot then
			return A.ItemKey(GetItemLink(BAG_BACKPACK, bagSlot, LINK_STYLE_DEFAULT))
		end
	end
	return nil
end

-- Are two records the same thing?
function A.Same(a, b)
	return a.key == b.key or (a.bagKey ~= nil and a.bagKey == b.bagKey)
end

-- What one of the game's own quickslots holds, as a record; nil when it is empty.
function A:ReadSlot(slot)
	local cat = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
	local actionType = GetSlotType(slot, cat)
	if actionType == nil or actionType == ACTION_TYPE_NOTHING then
		return nil
	end
	local id = GetSlotBoundId(slot, cat)
	local kind = TypeToKind(actionType) or "other"
	local rec = { kind = kind, id = id, icon = GetSlotTexture(slot, cat) or "" }
	if kind == "item" or kind == "collectible" then
		rec.link = GetSlotItemLink(slot, cat)
		rec.q = GetSlotItemDisplayQuality(slot, cat)
	end
	rec.key = kind == "item" and A.ItemKey(rec.link) or (kind .. ":" .. tostring(id))
	if kind == "item" then
		rec.bagKey = BagKeyOfSlot(slot, GetItemLinkItemId(rec.link))
	end

	local name
	if kind == "emote" then
		local info = PLAYER_EMOTE_MANAGER and PLAYER_EMOTE_MANAGER:GetEmoteItemInfo(id)
		name = info and info.displayName
	elseif kind == "quickchat" then
		if QUICK_CHAT_MANAGER and QUICK_CHAT_MANAGER:HasQuickChat(id) then
			name = QUICK_CHAT_MANAGER:GetFormattedQuickChatName(id)
		end
	else
		name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetSlotName(slot, cat))
	end
	rec.name = name or ""
	return rec
end

function A:Record(position)
	return self.char.records[position]
end

-- Put a record at a position; the same thing is never in two positions.
function A:Put(position, rec)
	for other, existing in pairs(self.char.records) do
		if A.Same(existing, rec) then
			self.char.records[other] = nil
			if self.char.loaded == other then
				self.char.loaded = nil
			end
		end
	end
	self.char.records[position] = rec
	if self.char.loaded == position then
		self.char.loaded = nil -- what is in slot 8 is what was here before
	end
end

function A:FindRecord(like)
	for position, rec in pairs(self.char.records) do
		if A.Same(rec, like) then
			return position
		end
	end
	return nil
end

function A:FirstEmpty()
	for position = self.WORK, self:Count() do
		if not self.char.records[position] then
			return position
		end
	end
	return nil
end

-- Exchange two positions (the settings panel).
function A:Exchange(a, b)
	local records, loaded = self.char.records, self.char.loaded
	records[a], records[b] = records[b], records[a]
	if loaded == a then
		self.char.loaded = b
	elseif loaded == b then
		self.char.loaded = a
	end
	self:Changed()
end

-- The record whose item is in slot 8 right now.
function A:LoadedPosition()
	local position = self.char.loaded
	local rec = position and self.char.records[position]
	if rec and rec.key == self.char.work then
		return position
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- The backpack
-- ---------------------------------------------------------------------------------------

-- bag key -> { count, slot } for the items the records name. Kept for a moment: one layout of a wheel asks many times.
local CACHE_MS = 100

function A:BagItems()
	local now = GetGameTimeMilliseconds()
	local cache = self.bagCache
	if cache and now - cache.at < CACHE_MS then
		return cache.items
	end
	local wanted = {}
	for _, rec in pairs(self.char.records) do
		if rec.kind == "item" and rec.link then
			wanted[GetItemLinkItemId(rec.link)] = true
		end
	end
	local items = {}
	if next(wanted) ~= nil then
		for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
			if wanted[GetItemId(BAG_BACKPACK, slot)] then
				local key = A.ItemKey(GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT))
				if key then
					local item = items[key]
					if not item then
						item = { count = 0, slot = slot }
						items[key] = item
					end
					item.count = item.count + GetSlotStackSize(BAG_BACKPACK, slot)
				end
			end
		end
	end
	self.bagCache = { at = now, items = items }
	return items
end

function A:InBag(rec)
	return self:BagItems()[rec.bagKey or rec.key]
end

-- How many the player carries; nil for things that have no count.
function A:CountOf(rec)
	if rec.kind ~= "item" then
		return nil
	end
	local item = self:InBag(rec)
	return item and item.count or 0
end

-- Everything in the backpack that the game lets into a quickslot, one entry per kind of item, sorted by name.
function A:QuickslotItems()
	local list, seen = {}, {}
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		if GetItemId(BAG_BACKPACK, slot) ~= 0 and IsValidItemForSlot(BAG_BACKPACK, slot, self.WORK, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) then
			local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
			local key = A.ItemKey(link)
			if key and not seen[key] then
				seen[key] = true
				list[#list + 1] = {
					kind = "item", key = key, bagKey = key, link = link, id = GetItemId(BAG_BACKPACK, slot),
					name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(BAG_BACKPACK, slot)),
					icon = (GetItemInfo(BAG_BACKPACK, slot)) or "",
					q = GetItemDisplayQuality(BAG_BACKPACK, slot),
				}
			end
		end
	end
	table.sort(list, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.key < b.key
	end)
	return list
end

-- ---------------------------------------------------------------------------------------
-- Display
-- ---------------------------------------------------------------------------------------

-- A record's name the way the client's wheel takes it: { text, color } for a quality, else plain text.
function A.WheelName(rec)
	if rec.q then
		local r, g, b = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, rec.q)
		return { rec.name, { r = r, g = g, b = b } }
	end
	return rec.name
end

-- How big the entries' icons can be with `count` of them on a wheel of this radius, in the entry's own units (64 is
-- the client's size). An entry is drawn at scale 0.75 and its frame reaches 8 beyond the icon on every side. The
-- scale itself is left alone: the client's selection animation sets it.
function A.IconSize(count, radius)
	if count <= A.NATIVE then
		return 64
	end
	local room = 2 * math.pi * radius / count / 0.75 - 16
	return math.max(24, math.min(64, math.floor(room)))
end
