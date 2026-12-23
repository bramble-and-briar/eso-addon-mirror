local DST = DailySetTips
local L = DST.L
local NAME = "DailySetTips"

local function Print(text) d("|cE8C872[Daily Set Tips]|r " .. text) end

-- "Zone: Giver (sets) + motifs", for the quests of one giver from ids[first] on.
local function CheckRow(ids, first, zone)
	local row = DST.GiverName(ids[first])
	if zone ~= 0 then row = zo_strformat(SI_ZONE_NAME, GetZoneNameById(zone)) .. ": " .. row end
	local sets, motifs, seen = {}, {}, {}
	for _, setId in ipairs(DST.ExpectedSets(ids[first])) do
		local info = LibItemSets.GetItemSetInfo(setId)
		sets[#sets + 1] = info and info.setName or tostring(setId)
	end
	for i = first, #ids do
		for _, styleId in ipairs(DST.QuestZone(ids[i]) == zone and DST.MotifsOf(ids[i]) or {}) do
			if not seen[styleId] then
				seen[styleId] = true
				motifs[#motifs + 1] = DST.MotifName(zo_abs(styleId)) .. (styleId < 0 and "?" or "")
			end
		end
	end
	if #sets > 0 then row = string.format("%s (%s)", row, table.concat(sets, ", ")) end
	if #motifs > 0 then row = string.format("%s + %s", row, table.concat(motifs, ", ")) end
	return row
end

local function Check()
	local rows = {}
	DST.EachGiver(function(_, ids)
		local seen = {}
		for i = 1, #ids do
			local zone = DST.QuestZone(ids[i])
			if not seen[zone] then
				seen[zone] = true
				rows[#rows + 1] = CheckRow(ids, i, zone)
			end
		end
	end)
	table.sort(rows)
	for i = 1, #rows do Print(rows[i]) end
end

local function OnCommand(text)
	text = zo_strlower(text or "")
	if text == "npc" then
		DST.sv.npc = not DST.sv.npc
		DST.UpdateGiver()
		Print(DST.sv.npc and L.npcOn or L.npcOff)
	elseif text == "check" then
		Check()
	else
		Print(L.help)
		if not DST.hasTracker then Print(L.noTracker) end
	end
end

local function OnPlayerActivated()
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
	DST.BuildIndex()
	DST.StartBoxes()
	DST.StartGiver()
	DST.hasTracker = DST.StartTracker()
	SLASH_COMMANDS["/dailysets"] = OnCommand
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
	if addon ~= NAME then return end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	DailySetTips_SV = DailySetTips_SV or {}
	DST.sv = DailySetTips_SV
	if DST.sv.npc == nil then DST.sv.npc = true end
	DST.sv.boxes = DST.sv.boxes or {}
	DST.sv.questBox = DST.sv.questBox or {}
	DST.sv.giverNames = DST.sv.giverNames or {}
	DST.sv.giverIds = nil -- used by versions before 1.0.0
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end)
