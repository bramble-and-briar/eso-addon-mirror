-- Which sets can a daily quest reward?
--
-- Zone dailies pay out the overland sets of the zone their quest giver stands
-- in. Quests.lua knows the quests and givers, LibItemSets the sets of each zone.
-- Only the exceptions below are kept by hand.
local DST = DailySetTips
local LIS = LibItemSets

-- Zones without sets of their own that hand out another zone's sets.
local ZONE_ALIAS = {
	[1282] = 1286, -- Fargrave -> The Deadlands
	[1283] = 1286, -- The Shambles -> The Deadlands
	[981]  = 980,  -- The Brass Fortress -> The Clockwork City
}

-- Dailies whose box is not known to hold set pieces.
local NO_SETS = {
	-- Craglorn's Nedic Coffer
	[5764] = true, -- The Truer Fangs
	[5770] = true, -- Souls of the Betrayed
	-- Daggerfall's Reacquisition Board
	[7496] = true, [7497] = true, [7498] = true, [7499] = true,
}

-- Givers that do not pay out the sets of their zone.
local SPECIAL_SETS = {
	[67843] = { 245 }, -- Speaker Terenus: Sithis' Touch
}

-- Stands in Abah's Landing and in Daggerfall, with the same heists.
local HEIST_BOARD = 500001

-- The "zone" of guild dailies that are the same in every guild hall.
local ANYWHERE = 0
local NONE = {}

local questZone = {}    -- questId -> zoneId, or ANYWHERE
local questGiver = {}   -- questId -> giver id
local idsByName = {}    -- plain quest name -> questId, or a list when names repeat
local questsByGiver = {} -- plain giver name -> list of questIds
local zoneSets = {}     -- zoneId -> list of setIds

-- Compare names without caring about case, spaces, quotes or dashes.
function DST.Plain(name)
	name = zo_strlower(zo_strformat("<<1>>", name or ""))
	name = name:gsub("\226\128[\147\148\152\153\156\157]", ""):gsub("\194\160", "")
	return (name:gsub("[ %-'\",.:;!?()]", ""))
end

function DST.ZoneSets(zoneId)
	local list = zoneSets[zoneId]
	if list then return list end
	list = {}
	local ids = LIS.GetCollectibleItemSetIdsForSource(zoneId)
	for i = 1, #ids do
		local flags = LIS.GetItemSetInfo(ids[i]).flags
		if LIS.CheckFlag(flags, LIS.SOURCE_TYPE_OVERLAND)
			and not LIS.CheckFlag(flags, LIS.SPECIAL_MYTHIC)
			and not LIS.CheckFlag(flags, LIS.SPECIAL_MONSTER_SET)
			and not LIS.CheckFlag(flags, LIS.SPECIAL_ABILITY_WEAPON) then
			list[#list + 1] = ids[i]
		end
	end
	zoneSets[zoneId] = list
	return list
end

-- The zone whose sets are handed out here, or 0. Cities and islands count as
-- the zone they belong to.
function DST.RewardZone(zoneId)
	if not zoneId or zoneId == 0 then return 0 end
	zoneId = ZONE_ALIAS[zoneId] or zoneId
	if #DST.ZoneSets(zoneId) > 0 then return zoneId end
	local parent = GetParentZoneId(zoneId)
	parent = ZONE_ALIAS[parent] or parent
	if parent and parent ~= 0 and #DST.ZoneSets(parent) > 0 then return parent end
	return 0
end

local function AddName(name, questId)
	local old = idsByName[name]
	if not old then
		idsByName[name] = questId
	elseif type(old) == "table" then
		old[#old + 1] = questId
	else
		idsByName[name] = { old, questId }
	end
end

local function AddGiver(name, questId)
	if not name then return end
	name = DST.Plain(name)
	local list = questsByGiver[name]
	if not list then
		list = {}
		questsByGiver[name] = list
	end
	list[#list + 1] = questId
end

-- The giver's name in the game's language: from the givers folder, or learned.
local function LocalGiverName(giverId)
	return DST.localGiverNames[giverId] or DST.sv.giverNames[giverId]
end

function DST.BuildIndex()
	DST.localGiverNames = DST.localGiverNames or (GetCVar("language.2") == "en" and DST.giverNames) or {}
	for _, daily in ipairs(DST.DAILIES) do
		local giverId, zone = daily[1], daily[2]
		local giverName = LocalGiverName(giverId)
		for i = 3, #daily do
			local questId = daily[i]
			questZone[questId] = zone
			if giverId ~= 0 then questGiver[questId] = giverId end
			-- The game's own name, so this works in every language.
			AddName(DST.Plain(GetQuestName(questId)), questId)
			AddGiver(giverName, questId)
		end
	end
	DST.DAILIES = nil
end

-- The zone of a quest, 0 for guild dailies, nil when there is nothing to show.
function DST.QuestZone(questId) return questZone[questId] end

-- The motifs of a quest: style ids, negative when unsure.
function DST.MotifsOf(questId)
	return DST.QuestMotifs(questId, questGiver[questId], questZone[questId])
end

function DST.GiverName(questId)
	local giverId = questGiver[questId]
	if not giverId then return end
	local name = LocalGiverName(giverId) or DST.giverNames[giverId]
	return name and zo_strformat("<<1>>", name)
end

-- What one giver's quests are about: the kind of daily, or the quest itself when
-- there is only one to get.
function DST.QuestLabel(questIds)
	local first = questIds[1]
	local kind = DST.GiverKind(questGiver[first], questZone[first])
	if kind then return kind end
	local name = GetQuestName(first)
	for i = 2, #questIds do
		if GetQuestName(questIds[i]) ~= name then return end
	end
	return zo_strformat("<<1>>", name)
end

-- The sets a quest is expected to give, before looking at the real boxes.
function DST.ExpectedSets(questId)
	if NO_SETS[questId] or questZone[questId] == ANYWHERE then return NONE end
	return SPECIAL_SETS[questGiver[questId]] or DST.ZoneSets(questZone[questId])
end

-- Adds the quests with this name to `out`. A few names exist in two zones;
-- `zone` picks the right one when it is known.
function DST.AddQuestsByName(name, zone, out)
	local ids = idsByName[DST.Plain(name)]
	if not ids then return end
	if type(ids) ~= "table" then
		out[#out + 1] = ids
		return
	end
	local before = #out
	for i = 1, #ids do
		if questZone[ids[i]] == zone then out[#out + 1] = ids[i] end
	end
	if #out == before then
		for i = 1, #ids do out[#out + 1] = ids[i] end
	end
end

-- The zone of a quest whose name is unique, otherwise nil.
function DST.ZoneByQuestName(name)
	local id = idsByName[DST.Plain(name)]
	return type(id) == "number" and questZone[id] or nil
end

function DST.AddQuestsByGiver(name, zone, out)
	local ids = questsByGiver[name]
	if not ids then return end
	for i = 1, #ids do
		local questId = ids[i]
		if questZone[questId] == zone or questZone[questId] == ANYWHERE or questGiver[questId] == HEIST_BOARD then out[#out + 1] = questId end
	end
end

-- The givers folder does not have every name in every language. Remember
-- the name when one of them hands out a daily.
function DST.LearnGiver(questId, name)
	local giverId = questGiver[questId]
	if not giverId or not name or name == "" or LocalGiverName(giverId) then return end
	DST.sv.giverNames[giverId] = name
	for id, giver in pairs(questGiver) do
		if giver == giverId then AddGiver(name, id) end
	end
end

function DST.EachGiver(callback)
	for name, ids in pairs(questsByGiver) do callback(name, ids) end
end
