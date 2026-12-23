-- Turns a list of quests into the text both tooltips show.
local DST = DailySetTips
local L = DST.L
local LIS = LibItemSets

local GREEN, RED = "|c00FF00", "|cFF0000"
local GREY, ORANGE, WHITE = "|c9A9A8A", "|cFF9933", "|cFFFFFF"

local CATEGORIES = {
	GAMEPAD_ITEM_CATEGORY_LIGHT_ARMOR,
	GAMEPAD_ITEM_CATEGORY_MEDIUM_ARMOR,
	GAMEPAD_ITEM_CATEGORY_HEAVY_ARMOR,
	GAMEPAD_ITEM_CATEGORY_JEWELRY,
	GAMEPAD_ITEM_CATEGORY_WEAPONS,
}
local ARMOR = {
	[EQUIPMENT_FILTER_TYPE_LIGHT] = GAMEPAD_ITEM_CATEGORY_LIGHT_ARMOR,
	[EQUIPMENT_FILTER_TYPE_MEDIUM] = GAMEPAD_ITEM_CATEGORY_MEDIUM_ARMOR,
	[EQUIPMENT_FILTER_TYPE_HEAVY] = GAMEPAD_ITEM_CATEGORY_HEAVY_ARMOR,
}
local JEWELRY = {
	[EQUIPMENT_FILTER_TYPE_NECK] = GAMEPAD_ITEM_CATEGORY_JEWELRY,
	[EQUIPMENT_FILTER_TYPE_RING] = GAMEPAD_ITEM_CATEGORY_JEWELRY,
}

local function PieceName(pieceId, slot, isArmor)
	if not isArmor then return zo_strformat("<<1>>", LIS.GetItemSetCollectionSlotName(slot)) end
	local link = GetItemSetCollectionPieceItemLink(pieceId, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE)
	return zo_strformat("<<1>>", GetString("SI_EQUIPTYPE", GetItemLinkEquipType(link)))
end

-- Every piece of the set: green when collected, red when not.
local function AddSet(lines, setId)
	local info = LIS.GetItemSetInfo(setId)
	local total = GetNumItemSetCollectionPieces(setId)
	if not info or total == 0 then return end
	local names, have = {}, 0
	for i = 1, total do
		local pieceId, slot = GetItemSetCollectionPieceInfo(setId, i)
		local kind = GetEquipmentFilterTypeForItemSetCollectionSlot(slot)
		local category = ARMOR[kind] or JEWELRY[kind] or GAMEPAD_ITEM_CATEGORY_WEAPONS
		local unlocked = IsItemSetCollectionSlotUnlocked(setId, slot)
		if unlocked then have = have + 1 end
		local list = names[category] or {}
		names[category] = list
		list[#list + 1] = (unlocked and GREEN or RED) .. PieceName(pieceId, slot, ARMOR[kind]) .. "|r"
	end
	lines[#lines + 1] = string.format("%s%s|r  %s%d/%d|r", WHITE, info.setName, have == total and GREEN or ORANGE, have, total)
	for _, category in ipairs(CATEGORIES) do
		if names[category] then
			lines[#lines + 1] = zo_strupper(GetString("SI_GAMEPADITEMCATEGORY", category))
			lines[#lines + 1] = table.concat(names[category], ", ")
		end
	end
end

-- The 14 chapters of a motif: green when this character knows them, red when not.
local function AddMotif(lines, styleId, possible)
	local names, known = {}, 0
	DST.EachChapter(styleId, function(name, isKnown)
		if isKnown then known = known + 1 end
		names[#names + 1] = (isKnown and GREEN or RED) .. name .. "|r"
	end)
	lines[#lines + 1] = string.format("%s%s|r  %s%d/%d|r", WHITE, DST.MotifName(styleId), known == #names and GREEN or ORANGE, known, #names)
	if possible then lines[#lines] = string.format("%s  %s(%s)|r", lines[#lines], GREY, L.possible) end
	lines[#lines + 1] = table.concat(names, ", ")
end

local function AddUnique(list, value)
	if not value then return end
	for i = 1, #list do
		if list[i] == value then return end
	end
	list[#list + 1] = value
end

-- Returns the source line ("From Ardanir, The Reach") and the body, or nothing
-- when none of the quests reward sets or motifs.
function DST.Describe(questIds)
	if #questIds == 0 then return end
	local sets, givers, zones, boxes = {}, {}, {}, {}
	local motifs, sure = {}, {}
	for i = 1, #questIds do
		local questId = questIds[i]
		AddUnique(givers, DST.GiverName(questId))
		local zone = DST.QuestZone(questId)
		if zone ~= 0 then AddUnique(zones, zo_strformat(SI_ZONE_NAME, GetZoneNameById(zone))) end
		local styles = DST.MotifsOf(questId)
		for j = 1, #styles do
			local styleId = zo_abs(styles[j])
			AddUnique(motifs, styleId)
			if styles[j] > 0 then sure[styleId] = true end
		end
		local box = DST.QuestBox(questId)
		local expected = box and box.sets or DST.ExpectedSets(questId)
		for j = 1, #expected do AddUnique(sets, expected[j]) end
		if box then
			AddUnique(boxes, box)
			for setId in pairs(box.found) do AddUnique(sets, setId) end
		end
	end
	if #sets == 0 and #motifs == 0 then return end

	local lines = {}
	for i = 1, #sets do
		if #lines > 0 then lines[#lines + 1] = "" end
		AddSet(lines, sets[i])
	end
	for i = 1, #motifs do
		if #lines > 0 then lines[#lines + 1] = "" end
		AddMotif(lines, motifs[i], not sure[motifs[i]])
	end

	local armor, weapons, jewelry = 0, 0, 0
	for i = 1, #boxes do
		armor, weapons, jewelry = armor + boxes[i].armor, weapons + boxes[i].weapons, jewelry + boxes[i].jewelry
	end
	if armor + weapons + jewelry > 0 then
		lines[#lines + 1] = ""
		lines[#lines + 1] = string.format("%s%s: %d %s, %d %s, %d %s|r", GREY, L.boxHistory,
			armor, L.armor, weapons, L.weapons, jewelry, L.jewelry)
	end

	local source = table.concat(givers, ", ")
	if source ~= "" then source = L.givenBy .. " " .. source end
	if #zones > 0 then source = source .. (source ~= "" and ", " or "") .. table.concat(zones, ", ") end
	return source, table.concat(lines, "\n")
end

-- The normal font, or a smaller one when the text would be taller than the screen.
local ruler
function DST.FontFor(text, width)
	if not ruler then
		ruler = WINDOW_MANAGER:CreateControl("DailySetTipsRuler", GuiRoot, CT_LABEL)
		ruler:SetHidden(true)
	end
	ruler:SetWidth(width)
	ruler:SetFont("ZoFontGame")
	ruler:SetText(text)
	return ruler:GetTextHeight() + 120 > GuiRoot:GetHeight() and "ZoFontGameSmall" or "ZoFontGame"
end
