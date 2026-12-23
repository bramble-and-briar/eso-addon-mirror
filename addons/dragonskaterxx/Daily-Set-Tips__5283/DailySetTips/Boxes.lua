-- Learns from the reward boxes you really get: which box a quest gives, which
-- sets the game says are inside, and what came out of it.
local DST = DailySetTips
local boxOpen = {} -- loot ids already counted for the box that is open now

local function OnQuestCompleteDialog(_, journalIndex)
	local questId = GetJournalQuestId(journalIndex)
	if not DST.QuestZone(questId) then return end
	for i = 1, GetJournalQuestNumRewards(journalIndex) do
		local link = GetQuestRewardItemLink(i, LINK_STYLE_DEFAULT)
		if link and link ~= "" and GetItemLinkItemType(link) == ITEMTYPE_CONTAINER then
			local key = DST.Plain(GetItemLinkName(link))
			local box = DST.sv.boxes[key]
			if not box then
				box = { found = {}, armor = 0, weapons = 0, jewelry = 0 }
				DST.sv.boxes[key] = box
			end
			-- Some boxes tell which sets they hold. Trust that over the zone.
			local count = GetItemLinkNumContainerSetIds(link)
			if count > 0 then
				box.sets = {}
				for j = 1, count do
					local _, _, _, _, _, setId = GetItemLinkContainerSetInfo(link, j)
					box.sets[j] = setId
				end
			end
			DST.sv.questBox[questId] = key
		end
	end
end

local function OnLootUpdated()
	local name, targetType = GetLootTargetInfo()
	if targetType ~= INTERACT_TARGET_TYPE_ITEM then return end
	local box = DST.sv.boxes[DST.Plain(name)]
	if not box then return end
	for i = 1, GetNumLootItems() do
		local lootId = GetLootItemInfo(i)
		if not boxOpen[lootId] then
			boxOpen[lootId] = true
			local link = GetLootItemLink(lootId, LINK_STYLE_DEFAULT)
			if IsItemLinkSetCollectionPiece(link) then
				local _, _, _, _, _, setId = GetItemLinkSetInfo(link)
				box.found[setId] = true
				local equip = GetItemLinkEquipType(link)
				if equip == EQUIP_TYPE_RING or equip == EQUIP_TYPE_NECK then
					box.jewelry = box.jewelry + 1
				elseif GetItemLinkItemType(link) == ITEMTYPE_WEAPON or equip == EQUIP_TYPE_OFF_HAND then
					box.weapons = box.weapons + 1
				else
					box.armor = box.armor + 1
				end
			end
		end
	end
end

function DST.QuestBox(questId)
	return DST.sv.boxes[DST.sv.questBox[questId]]
end

function DST.StartBoxes()
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Box", EVENT_QUEST_COMPLETE_DIALOG, OnQuestCompleteDialog)
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Box", EVENT_LOOT_UPDATED, OnLootUpdated)
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Box", EVENT_LOOT_CLOSED, function() ZO_ClearTable(boxOpen) end)
end
