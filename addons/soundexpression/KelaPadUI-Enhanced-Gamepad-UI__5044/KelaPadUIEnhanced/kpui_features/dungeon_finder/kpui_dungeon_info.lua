-- Dungeon collection and achievement data for the dungeon finder.
--
-- KelaPadUI.DungeonInfo.Get(zoneId) answers, for one dungeon zone:
--   monster       the monster set (head and shoulders pieces, with their collection state)
--   stylePages    the head ("mask") and shoulder style collectibles named after that monster set
--   sets          the other armor sets that drop there, with unlocked / total pieces
--   achievements  the main completion achievements and every other achievement of the dungeon
--
-- Sources (all read-only):
--   LibSets            which sets drop in a zone, their set type, and the dungeon's achievement ids
--   the game           item set collections, collectibles, outfit slot categories, achievements
-- Style pages have no table anywhere: the head and shoulder outfit style collectibles are
-- found by the monster set's name inside the outfit slot's own collectible category.
-- Collection state is read each time (it changes while playing); ids and names are cached.

local KelaPadUI = KelaPadUI

local DungeonInfo = {}
KelaPadUI.DungeonInfo = DungeonInfo

-- The five achievements every dungeon row shows first; everything else goes below them.
local MAIN_ACHIEVEMENTS = { "normal", "veteran", "hardMode", "speedRun", "noDeath" }

-- Lower case, without apostrophes: "Ilambris' Mask" and "Swarm Mother's Mask" are compared
-- with the set names "Ilambris" and "Swarm Mother".
local function NormalizeName(name)
	if type(name) ~= "string" then
		return ""
	end
	name = zo_strlower(name)
	name = string.gsub(name, "'", "")
	name = string.gsub(name, "\226\128\153", "") -- the typographic apostrophe, in UTF-8
	return name
end

-- A collectible sits in its category or in a sub-category of it.
local function IsInCategory(collectibleData, categoryId)
	local category = collectibleData:GetCategoryData()
	local depth = 0
	while category and depth < 5 do
		if category:GetId() == categoryId then
			return true
		end
		category = category:GetParentData()
		depth = depth + 1
	end
	return false
end

-- Every outfit style collectible that fits the head slot, and every one for the shoulder slot,
-- built once. The game builds the same lists for the restyle screen.
local styleIndex
local function GetStyleIndex()
	if styleIndex then
		return styleIndex
	end
	styleIndex = { head = {}, shoulders = {} }
	if not ZO_COLLECTIBLE_DATA_MANAGER or not GetOutfitSlotDataCollectibleCategoryId then
		return styleIndex
	end
	local categoryIds =
	{
		head = GetOutfitSlotDataCollectibleCategoryId(OUTFIT_SLOT_HEAD),
		shoulders = GetOutfitSlotDataCollectibleCategoryId(OUTFIT_SLOT_SHOULDERS),
	}
	local filters = { function(data) return data:IsCategoryType(COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE) end }
	for _, data in ZO_COLLECTIBLE_DATA_MANAGER:CollectibleIterator(filters) do
		for slot, categoryId in pairs(categoryIds) do
			if IsInCategory(data, categoryId) then
				local name = data:GetName()
				table.insert(styleIndex[slot], { id = data:GetId(), name = name, normalized = NormalizeName(name) })
			end
		end
	end
	return styleIndex
end

-- The style whose name holds the set's name. A name that starts with it wins over one that
-- only contains it; among equals the shorter name wins ("Ilambris' Mask" over a longer one).
local function FindStyle(slot, setName)
	local needle = NormalizeName(setName)
	-- "The Troll King" is named "Troll King Mask".
	if string.sub(needle, 1, 4) == "the " then
		needle = string.sub(needle, 5)
	end
	if needle == "" then
		return nil
	end
	local best, bestRank
	for _, entry in ipairs(GetStyleIndex()[slot]) do
		local position = string.find(entry.normalized, needle, 1, true)
		if position then
			local rank = (position == 1) and 0 or 1
			if not best or rank < bestRank or (rank == bestRank and #entry.normalized < #best.normalized) then
				best, bestRank = entry, rank
			end
		end
	end
	return best
end

local function GetCollection(setId)
	if not ITEM_SET_COLLECTIONS_DATA_MANAGER then
		return nil
	end
	return ITEM_SET_COLLECTIONS_DATA_MANAGER:GetItemSetCollectionData(setId)
end

-- The set ids that drop in a zone, split into the monster set and the other dungeon sets.
local function FindZoneSets(zoneId)
	local monsterId
	local armorIds = {}
	local ids = LibSets and LibSets.GetSetIdsByDropZone and LibSets.GetSetIdsByDropZone(zoneId)
	if type(ids) ~= "table" then
		return monsterId, armorIds
	end
	local sorted = {}
	for setId in pairs(ids) do
		sorted[#sorted + 1] = setId
	end
	table.sort(sorted)
	for _, setId in ipairs(sorted) do
		local setType = LibSets.GetSetType(setId)
		if GetCollection(setId) then
			if setType == LIBSETS_SETTYPE_MONSTER then
				monsterId = monsterId or setId
			elseif setType == LIBSETS_SETTYPE_DUNGEON then
				armorIds[#armorIds + 1] = setId
			end
		end
	end
	return monsterId, armorIds
end

-- The achievement ids of a dungeon: the main ones in MAIN_ACHIEVEMENTS order, then every other
-- achievement in the same achievement category (Trifecta, the motif, and the smaller ones).
local function FindAchievementIds(zoneId)
	-- LibSets.GetDungeonZoneData returns nothing for any zone in LibSets 9040 (its helper
	-- passes the wrong argument to select), so the full table is read instead.
	local allZones = LibSets and LibSets.GetAllDungeonZoneIdData and LibSets.GetAllDungeonZoneIdData()
	local data = type(allZones) == "table" and allZones[zoneId] or nil
	if type(data) ~= "table" then
		return {}, {}
	end
	local completion = type(data.achievementId) == "table" and data.achievementId or {}
	local byKey =
	{
		normal = completion[false],
		veteran = completion[true],
		hardMode = data.hardMode,
		speedRun = data.speedRun,
		noDeath = data.noDeath,
	}
	local main, isMain = {}, {}
	for _, key in ipairs(MAIN_ACHIEVEMENTS) do
		local id = byKey[key]
		if type(id) == "number" and id > 0 then
			main[#main + 1] = { key = key, id = id }
			isMain[id] = true
		end
	end

	local extra, seen = {}, {}
	local function AddExtra(id)
		if type(id) == "number" and id > 0 and not isMain[id] and not seen[id] then
			seen[id] = true
			extra[#extra + 1] = id
		end
	end
	-- The achievements of the dungeon's own category, in the game's order.
	local anchorId = byKey.normal or byKey.veteran
	if anchorId then
		local topIndex, categoryIndex = GetCategoryInfoFromAchievementId(anchorId)
		if topIndex and categoryIndex then
			local _, numAchievements = GetAchievementSubCategoryInfo(topIndex, categoryIndex)
			for index = 1, numAchievements or 0 do
				AddExtra(GetAchievementId(topIndex, categoryIndex, index))
			end
		end
	end
	-- LibSets knows two that may sit in another category.
	AddExtra(data.trifecta)
	AddExtra(data.motif)
	return main, extra
end

local staticCache = {}

local function BuildStatic(zoneId)
	local monsterId, armorIds = FindZoneSets(zoneId)
	local entry = { monsterId = monsterId, armorIds = armorIds }
	entry.mainAchievements, entry.extraAchievements = FindAchievementIds(zoneId)
	if monsterId then
		local collection = GetCollection(monsterId)
		local setName = collection and collection:GetFormattedName() or ""
		entry.mask = FindStyle("head", setName)
		entry.shoulderStyle = FindStyle("shoulders", setName)
	end
	return entry
end

local function GetStatic(zoneId)
	local entry = staticCache[zoneId]
	if not entry then
		entry = BuildStatic(zoneId)
		staticCache[zoneId] = entry
	end
	return entry
end

local function StyleState(style)
	if not style then
		return nil
	end
	return { id = style.id, name = style.name, unlocked = IsCollectibleUnlocked(style.id) }
end

local function MonsterState(setId)
	local collection = GetCollection(setId)
	if not collection then
		return nil
	end
	local state =
	{
		setId = setId,
		name = collection:GetFormattedName(),
		unlocked = collection:GetNumUnlockedPieces(),
		total = collection:GetNumPieces(),
	}
	-- The head and shoulder pieces as the collection lists them: heads first, light to heavy.
	local pieces = {}
	for _, piece in collection:PieceIterator() do
		local link = piece:GetItemLink()
		local equipType = GetItemLinkEquipType(link)
		if equipType == EQUIP_TYPE_HEAD or equipType == EQUIP_TYPE_SHOULDERS then
			pieces[#pieces + 1] =
			{
				icon = piece:GetIcon(),
				unlocked = piece:IsUnlocked(),
				equipType = equipType,
				armorType = GetItemLinkArmorType(link),
			}
		end
	end
	table.sort(pieces, function(a, b)
		if a.equipType ~= b.equipType then
			return a.equipType == EQUIP_TYPE_HEAD
		end
		return a.armorType < b.armorType
	end)
	state.pieces = pieces
	return state
end

local function AchievementState(id, key)
	local name, _, _, icon = GetAchievementInfo(id)
	return { key = key, id = id, name = name, icon = icon, done = IsAchievementComplete(id) }
end

-- The monster set name of every finder dungeon, so a layout can leave room for the longest.
local monsterSetNames
function DungeonInfo.GetMonsterSetNames()
	if monsterSetNames then
		return monsterSetNames
	end
	monsterSetNames = {}
	local zones = LibSets and LibSets.GetAllDungeonZoneIdData and LibSets.GetAllDungeonZoneIdData()
	if type(zones) ~= "table" then
		return monsterSetNames
	end
	local seen = {}
	for zoneId, data in pairs(zones) do
		if type(data) == "table" and not data.isTrial then
			local monsterId = FindZoneSets(zoneId)
			local collection = monsterId and GetCollection(monsterId)
			local name = collection and collection:GetFormattedName()
			if name and not seen[name] then
				seen[name] = true
				monsterSetNames[#monsterSetNames + 1] = name
			end
		end
	end
	return monsterSetNames
end

-- The names of head or shoulder styles that hold a word (for the diagnostics dump).
function DungeonInfo.SearchStyles(slot, fragment)
	local needle = NormalizeName(fragment)
	local names = {}
	if needle == "" then
		return names
	end
	for _, entry in ipairs(GetStyleIndex()[slot] or {}) do
		if string.find(entry.normalized, needle, 1, true) then
			names[#names + 1] = entry.name
		end
	end
	return names
end

-- How many head and shoulder styles the lookup searches (for the diagnostics dump).
function DungeonInfo.CountStyles()
	local index = GetStyleIndex()
	return #index.head, #index.shoulders
end

-- The dungeon's information with the player's current progress, or nil without a zone.
function DungeonInfo.Get(zoneId)
	if type(zoneId) ~= "number" then
		return nil
	end
	local static = GetStatic(zoneId)
	local info = { zoneId = zoneId, sets = {}, achievements = { main = {}, extra = {} } }

	if static.monsterId then
		info.monster = MonsterState(static.monsterId)
		info.stylePages = { mask = StyleState(static.mask), shoulders = StyleState(static.shoulderStyle) }
	end
	for _, setId in ipairs(static.armorIds) do
		local collection = GetCollection(setId)
		if collection then
			info.sets[#info.sets + 1] =
			{
				setId = setId,
				name = collection:GetFormattedName(),
				unlocked = collection:GetNumUnlockedPieces(),
				total = collection:GetNumPieces(),
			}
		end
	end
	table.sort(info.sets, function(a, b) return a.name < b.name end)

	for _, item in ipairs(static.mainAchievements) do
		info.achievements.main[#info.achievements.main + 1] = AchievementState(item.id, item.key)
	end
	for _, id in ipairs(static.extraAchievements) do
		info.achievements.extra[#info.achievements.extra + 1] = AchievementState(id)
	end
	return info
end
