local IR = InventoryReforged

local ARMORY_BUILDS = 10
local rules = {
	{ id = "NEW", name = INVRFG_NEW, weight = 0, priority = 1,
		match = function(data) return data.brandNew end },

	{ id = "TRASH", name = INVRFG_TRASH, weight = 20,
		itemTypes = { ITEMTYPE_TRASH, ITEMTYPE_TREASURE, ITEMTYPE_ARMOR, ITEMTYPE_WEAPON },
		specializedTypes = { SPECIALIZED_ITEMTYPE_COLLECTIBLE_MONSTER_TROPHY, SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH } },
		
	{ id = "STOLEN", name = INVRFG_STOLEN, weight = 1, priority = 2,
		match = function(data) return data.stolen end },

	{ id = "CONTAINERS", name = INVRFG_CONTAINERS, weight = 30,
		itemTypes = { ITEMTYPE_CONTAINER, ITEMTYPE_CONTAINER_CURRENCY } },

	{ id = "SET", name = INVRFG_SETS, weight = 40, priority = 20,
		match = function(data)
			if data.itemType ~= ITEMTYPE_ARMOR and data.itemType ~= ITEMTYPE_WEAPON then return end
			local hasSet, setName, _, _, _, setId = GetItemLinkSetInfo(GetItemLink(data.bagId, data.slotIndex))
			if hasSet then return zo_strformat(GetString(INVRFG_SET), setName), setId end
		end },

	{ id = "COMPANION", name = INVRFG_COMPANION, weight = 45, priority = 30,
		match = function(data) return data.actorCategory == GAMEPLAY_ACTOR_CATEGORY_COMPANION end },

	{ id = "POISONS", name = INVRFG_POISONS, weight = 50,
		itemTypes = { ITEMTYPE_POISON } },

	{ id = "GLYPHSGEMS", name = INVRFG_GLYPHSGEMS, weight = 60,
		itemTypes = { ITEMTYPE_GLYPH_ARMOR, ITEMTYPE_GLYPH_JEWELRY, ITEMTYPE_GLYPH_WEAPON, ITEMTYPE_SOUL_GEM } },

	{ id = "FOOD", name = INVRFG_FOOD, weight = 70,
		itemTypes = { ITEMTYPE_FOOD, ITEMTYPE_DRINK } },

	{ id = "POTIONS", name = INVRFG_POTIONS, weight = 80,
		itemTypes = { ITEMTYPE_POTION } },

	{ id = "MAPSSURVEYS", name = INVRFG_MAPSSURVEYS, weight = 90,
		specializedTypes = { SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP, SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT, SPECIALIZED_ITEMTYPE_TROPHY_TRIBUTE_CLUE } },

	{ id = "RECIPESMOTIFS", name = INVRFG_RECIPESMOTIFS, weight = 100,
		itemTypes = { ITEMTYPE_RECIPE, ITEMTYPE_RACIAL_STYLE_MOTIF } },

	{ id = "STYLEPAGES", name = INVRFG_STYLEPAGES, weight = 110,
		specializedTypes = { SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE } },

	{ id = "STYLETRAIT", name = INVRFG_STYLETRAIT, weight = 120,
		itemTypes = { ITEMTYPE_STYLE_MATERIAL, ITEMTYPE_RAW_MATERIAL, ITEMTYPE_ARMOR_TRAIT, ITEMTYPE_WEAPON_TRAIT, ITEMTYPE_JEWELRY_TRAIT, ITEMTYPE_JEWELRY_RAW_TRAIT } },

	{ id = "HOUSING", name = INVRFG_HOUSING, weight = 130,
		itemTypes = { ITEMTYPE_FURNISHING } },

	{ id = "BLACKSMITHING", name = INVRFG_BLACKSMITHING, weight = 140,
		itemTypes = { ITEMTYPE_BLACKSMITHING_MATERIAL, ITEMTYPE_BLACKSMITHING_RAW_MATERIAL, ITEMTYPE_BLACKSMITHING_BOOSTER },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_BLACKSMITHING } },

	{ id = "CLOTHING", name = INVRFG_CLOTHING, weight = 150,
		itemTypes = { ITEMTYPE_CLOTHIER_MATERIAL, ITEMTYPE_CLOTHIER_RAW_MATERIAL, ITEMTYPE_CLOTHIER_BOOSTER },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_CLOTHIER } },

	{ id = "WOODWORKING", name = INVRFG_WOODWORKING, weight = 160,
		itemTypes = { ITEMTYPE_WOODWORKING_MATERIAL, ITEMTYPE_WOODWORKING_RAW_MATERIAL, ITEMTYPE_WOODWORKING_BOOSTER },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_WOODWORKING } },

	{ id = "JEWELRYCRAFTING", name = INVRFG_JEWELRYCRAFTING, weight = 170,
		itemTypes = { ITEMTYPE_JEWELRYCRAFTING_MATERIAL, ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL, ITEMTYPE_JEWELRYCRAFTING_BOOSTER, ITEMTYPE_JEWELRYCRAFTING_RAW_BOOSTER },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_JEWELRYCRAFTING } },

	{ id = "ALCHEMY", name = INVRFG_ALCHEMY, weight = 180,
		itemTypes = { ITEMTYPE_REAGENT, ITEMTYPE_POTION_BASE, ITEMTYPE_POISON_BASE },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_ALCHEMY } },

	{ id = "ENCHANTING", name = INVRFG_ENCHANTING, weight = 190,
		itemTypes = { ITEMTYPE_ENCHANTING_RUNE_ASPECT, ITEMTYPE_ENCHANTING_RUNE_ESSENCE, ITEMTYPE_ENCHANTING_RUNE_POTENCY },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_ENCHANTING } },

	{ id = "PROVISIONING", name = INVRFG_PROVISIONING, weight = 200,
		itemTypes = { ITEMTYPE_INGREDIENT },
		specializedTypes = { SPECIALIZED_ITEMTYPE_FURNISHING_MATERIAL_PROVISIONING } },

	{ id = "PVP", name = INVRFG_PVP, weight = 210,
		itemTypes = { ITEMTYPE_RECALL_STONE, ITEMTYPE_SIEGE, ITEMTYPE_AVA_REPAIR } },

	{ id = "WRITS", name = INVRFG_WRITS, weight = 220,
		itemTypes = { ITEMTYPE_MASTER_WRIT } },

	{ id = "ENVELOPES", name = INVRFG_ENVELOPES, weight = 230,
		itemTypes = { ITEMTYPE_CONTAINER_STACKABLE } },

	{ id = "FISHING", name = INVRFG_FISHING, weight = 240,
		itemTypes = { ITEMTYPE_FISH, ITEMTYPE_LURE } },

	{ id = "FRAGMENTS", name = INVRFG_FRAGMENTS, weight = 250,
		specializedTypes = { SPECIALIZED_ITEMTYPE_TROPHY_COLLECTIBLE_FRAGMENT, SPECIALIZED_ITEMTYPE_TROPHY_RECIPE_FRAGMENT, SPECIALIZED_ITEMTYPE_TROPHY_RUNEBOX_FRAGMENT } },

	{ id = "SCRIBING", name = INVRFG_SCRIBING, weight = 260,
		itemTypes = { ITEMTYPE_CRAFTED_ABILITY, ITEMTYPE_CRAFTED_ABILITY_SCRIPT } },

	{ id = "TOOLS", name = INVRFG_TOOLS, weight = 270,
		itemTypes = { ITEMTYPE_TOOL, ITEMTYPE_LOCKPICK, ITEMTYPE_CROWN_REPAIR, ITEMTYPE_GROUP_REPAIR, ITEMTYPE_SCRIBING_INK } },

	{ id = "SCROLLS", name = INVRFG_SCROLLS, weight = 280,
		itemTypes = { ITEMTYPE_CROWN_ITEM },
		specializedTypes = { SPECIALIZED_ITEMTYPE_TROPHY_SCROLL, SPECIALIZED_ITEMTYPE_CONSUMABLE_ABILITY } },
}
local rulesById = {}
local defaultOrder = {}
local matchOrder = {}
local customRules = {}
local itemTypeRules = {}
local specializedTypeRules = {}

IR.order = {}
IR.positions = {}
IR.buildNames = {}

function IR.HasValue(value, ...)
	for i = 1, select("#", ...) do
		if select(i, ...) == value then return true end
	end
	return false
end

function IR.UpdateBuildNames()
	for index = 1, ARMORY_BUILDS do
		local name = GetArmoryBuildName(index)
		IR.buildNames[index] = name == "" and zo_strformat(SI_ARMORY_BUILD_DEFAULT_NAME_FORMATTER, index) or name
	end
end

function IR.InitRules()
	for index = 1, ARMORY_BUILDS do
		table.insert(rules, {
			id = "ARMORY_" .. index, name = INVRFG_BUILD, weight = 10 + index, priority = 10, index = index,
			match = function(data)
				if not data.isInArmory then return end
				local buildName = IR.buildNames[index]
				if IR.HasValue(buildName, GetItemArmoryBuildList(data.bagId, data.slotIndex)) then
					return zo_strformat(GetString(INVRFG_BUILD), buildName)
				end
			end,
		})
	end
	for i, rule in ipairs(rules) do
		if not rule.match then
			rule.itemTypeSet, rule.specializedTypeSet = {}, {}
			if rule.itemTypes then
				for _, itemType in ipairs(rule.itemTypes) do rule.itemTypeSet[itemType] = true end
			end
			if rule.specializedTypes then
				for _, specializedType in ipairs(rule.specializedTypes) do rule.specializedTypeSet[specializedType] = true end
			end
		end
		rulesById[rule.id] = rule
		defaultOrder[i] = rule
	end
	table.sort(defaultOrder, function(a, b) return a.weight < b.weight end)
	IR.UpdateBuildNames()
end

function IR.UpdateOrder()
	ZO_ClearNumericallyIndexedTable(IR.order)
	ZO_ClearTable(IR.positions)
	for _, id in ipairs(IR.SV.customOrder) do
		local rule = rulesById[id]
		if rule and not IR.positions[id] then
			table.insert(IR.order, rule)
			IR.positions[id] = #IR.order
		end
	end
	for _, rule in ipairs(defaultOrder) do
		if not IR.positions[rule.id] then
			table.insert(IR.order, rule)
			IR.positions[rule.id] = #IR.order
		end
	end

	ZO_ClearNumericallyIndexedTable(matchOrder)
	for i, rule in ipairs(IR.order) do matchOrder[i] = rule end
	table.sort(matchOrder, function(a, b)
		local priorityA, priorityB = a.priority or math.huge, b.priority or math.huge
		if priorityA ~= priorityB then return priorityA < priorityB end
		return IR.positions[a.id] < IR.positions[b.id]
	end)

	ZO_ClearNumericallyIndexedTable(customRules)
	ZO_ClearTable(itemTypeRules)
	ZO_ClearTable(specializedTypeRules)
	for rank, rule in ipairs(matchOrder) do
		rule.rank = rank
		if not IR.SV.disabled[rule.id] then
			if rule.match then
				table.insert(customRules, rule)
			else
				for itemType in pairs(rule.itemTypeSet) do itemTypeRules[itemType] = itemTypeRules[itemType] or rule end
				for specializedType in pairs(rule.specializedTypeSet) do
					specializedTypeRules[specializedType] = specializedTypeRules[specializedType] or rule
				end
			end
		end
	end
end

function IR.Categorize(data)
	if data.IR_version == IR.cacheVersion and data.IR_new == data.brandNew then return end
	local winner, match, group = itemTypeRules[data.itemType], true, nil
	local specializedWinner = specializedTypeRules[data.specializedItemType]
	if specializedWinner and (not winner or specializedWinner.rank < winner.rank) then winner = specializedWinner end
	for i = 1, #customRules do
		local rule = customRules[i]
		if winner and rule.rank > winner.rank then break end
		local customMatch, customGroup = rule.match(data)
		if customMatch then
			winner, match, group = rule, customMatch, customGroup
			break
		end
	end
	if winner then
		data.IR_pos = IR.positions[winner.id]
		data.IR_key = group and winner.id .. "_" .. group or winner.id
		data.IR_title = match == true and GetString(winner.name) or match
	else
		data.IR_key, data.IR_pos, data.IR_title = "OTHER", #IR.order + 1, GetString(INVRFG_OTHER)
	end
	data.IR_version, data.IR_new = IR.cacheVersion, data.brandNew
end

function IR.MoveRule(id, delta)
	local from = IR.positions[id]
	local to = from + delta
	local ids = IR.SV.customOrder
	ZO_ClearNumericallyIndexedTable(ids)
	for i, rule in ipairs(IR.order) do ids[i] = rule.id end
	ids[from], ids[to] = ids[to], ids[from]
	local isDefault = true
	for i, rule in ipairs(defaultOrder) do
		if ids[i] ~= rule.id then
			isDefault = false
			break
		end
	end
	if isDefault then ZO_ClearNumericallyIndexedTable(ids) end
	IR.UpdateOrder()
	IR.Refresh(true)
end

function IR.SetRuleEnabled(id, enabled)
	IR.SV.disabled[id] = not enabled or nil
	IR.UpdateOrder()
	IR.Refresh(true)
end
