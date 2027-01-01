-- ESO Build Companion Export
-- Shows the character as QR codes while the gamepad main menu is open, so a companion app can
-- read it with a camera. Console add-ons cannot write files, so the screen is the only way out.
-- It reads the player's own character only and sends nothing anywhere.
--
-- The export is text, one line per section, cut into pieces that are shown one after another:
--   C|name|race id|class id|level|champion points|skill points|attribute points|skyshards
--   V|version                   this add-on's version
--   F|five skills;ultimate      front bar, by name (a morph's own name), empty where unslotted
--   B|...                       back bar
--   S|name:rank;...             bought active skills and ultimates
--   P|name:rank;...             bought passives
--   L|line:rank;...             skill lines in use
--   G|slot|set|type|trait|quality|level|champion points|enchantment|item name   one per worn item
--   N|count                     how many I lines follow
--   I|kind|set|type|trait|quality|level|champion points|enchantment|item name   one per piece of
--                               gear in the backpack; kind is where it goes (head, ring, 1h, 2h, off...)
--   AN|count                    how many Armoury builds follow, each with the lines below
--   A|build|name|skill points spent|magicka|health|stamina|mundus|second mundus|curse|CP tree:points;...
--   AF|build|five skills;ultimate   the build's front bar, and AB its back bar
--   AD|build|F:ids;B:ids        only when both bars came back empty: what the game answered for
--                               slots 1 to 9 of each bar ("n" for nothing), to look into a misread
--   AG|build|slot=where;...     the build's gear: w<slot> is the worn item in that slot, b<n> the
--                               n-th I line, "!" an item that no longer exists, "?" one out of reach
--   AK|build|slot|set|...       a piece of the build listed nowhere else (in the bank, say), as on a G line
--   KR|name:unlocked;...        every companion in the collection, 1 where it is unlocked
--   KA|name|level|experience|rapport|slots   the companion that is out, with how many of its
--                               five ability slots its level has opened; then, for that companion:
--   KF|five abilities;ultimate  its bar, in priority order
--   KL|line:rank;...            its skill lines
--   KU|ability;...              the abilities it can slot now
--   KG|slot|...                 what it wears, as on a G line
--   KN|count                    how many KI lines follow
--   KI|kind|...                 companion gear in the backpack, as on an I line (it is left out
--                               of the I lines: a companion's gear is no use to the player)
--   CT|tree|points to spend|places on the Champion bar|slotted star;...   once Champion Points are
--                               open, one per tree, followed by its stars:
--   CS|name:flags:most points:points a stage:points that open its neighbours:points in it:links;...
--                               flags: r a star to start from, s one that can be slotted. Left empty:
--                               a stage of 1, neighbours opened by one stage, no points. Links are
--                               places in this same list, joined by dots, each link written once.
--   E|section                   a section the game would not give
-- The text is then packed (Pack.lua: compressed, and written in base 45) and cut into pieces:
-- each is "ESOB3:<sum of the text>:<piece>:<pieces>:<part of the packed text>".
-- Up to version 0.4.2 the pieces were the text itself, as "ESOB2|<sum>|<piece>|<pieces>|<part>".

local NAME = "EsoBuildCompanion"
local VERSION = "0.7.1" -- the same as in the .addon file (a test checks it)
local FORMAT = "ESOB3"
-- Packed text per code. With the piece's heading that fills a code of 81 modules a side, the
-- largest that still draws at the module size the first versions used.
local PIECE_CHARS = 636
local SIDE = 540 -- the most room a code takes, in UI units
local QUIET = 4 -- quiet zone, in modules
local CYCLE_MS = 400 -- how long each code stays up
local EC_MEDIUM = 2

local addon = { textures = {}, pieces = {}, drawn = {}, at = 0 }
EsoBuildCompanion = addon

-- A name without the game's grammar suffix ("^Mx") and without the export's own separators.
local function clean(s)
	s = tostring(s or ""):gsub("%^.*$", "")
	return (s:gsub("[|;:\n]", " "))
end

local function characterLine()
	return table.concat({
		"C",
		clean(GetRawUnitName("player")),
		GetUnitRaceId("player"),
		GetUnitClassId("player"),
		GetUnitLevel("player"),
		GetPlayerChampionPointsEarned(),
		GetAvailableSkillPoints(),
		GetAttributeUnspentPoints(),
		GetNumSkyShards(),
	}, "|")
end

local function slotName(slot, category)
	local id = GetSlotBoundId(slot, category)
	if not id or id == 0 then
		return ""
	end
	if GetSlotType and ACTION_TYPE_CRAFTED_ABILITY and GetCraftedAbilityDisplayName and GetSlotType(slot, category) == ACTION_TYPE_CRAFTED_ABILITY then
		return clean(GetCraftedAbilityDisplayName(id))
	end
	return clean(GetAbilityName(id))
end

-- Slots 3 to 7 are the five skills, 8 is the ultimate.
local function barLines()
	local lines = {}
	for _, bar in ipairs({ { "F", HOTBAR_CATEGORY_PRIMARY }, { "B", HOTBAR_CATEGORY_BACKUP } }) do
		local names = {}
		for slot = 3, 8 do
			names[#names + 1] = slotName(slot, bar[2])
		end
		lines[#lines + 1] = bar[1] .. "|" .. table.concat(names, ";")
	end
	return lines
end

local function skillLines()
	local actives, passives, lines = {}, {}, {}
	for skillType = 1, GetNumSkillTypes() do
		for line = 1, GetNumSkillLines(skillType) do
			local lineRank, _, _, discovered = GetSkillLineDynamicInfo(skillType, line)
			if discovered then
				local bought = false
				for i = 1, GetNumSkillAbilities(skillType, line) do
					local name, _, _, passive, _, purchased, _, rank = GetSkillAbilityInfo(skillType, line, i)
					if purchased then
						bought = true
						if passive then
							local current = GetSkillAbilityUpgradeInfo(skillType, line, i)
							passives[#passives + 1] = clean(name) .. ":" .. (current or 1)
						else
							-- The ability as it is now, so a morphed skill gives the morph's name.
							local id = GetSkillAbilityId(skillType, line, i, false)
							local current = id and id ~= 0 and GetAbilityName(id) or ""
							actives[#actives + 1] = clean(current ~= "" and current or name) .. ":" .. (rank or 1)
						end
					end
				end
				if bought or (lineRank or 1) > 1 then
					lines[#lines + 1] = clean(GetSkillLineNameById(GetSkillLineId(skillType, line))) .. ":" .. (lineRank or 1)
				end
			end
		end
	end
	return {
		"S|" .. table.concat(actives, ";"),
		"P|" .. table.concat(passives, ";"),
		"L|" .. table.concat(lines, ";"),
	}
end

-- Game constants by name, so a constant this version of the game lacks is skipped, not an error.
local GEAR_SLOTS = {
	{ "EQUIP_SLOT_HEAD", "head" },
	{ "EQUIP_SLOT_SHOULDERS", "shoulders" },
	{ "EQUIP_SLOT_CHEST", "chest" },
	{ "EQUIP_SLOT_HAND", "hands" },
	{ "EQUIP_SLOT_WAIST", "waist" },
	{ "EQUIP_SLOT_LEGS", "legs" },
	{ "EQUIP_SLOT_FEET", "feet" },
	{ "EQUIP_SLOT_MAIN_HAND", "front_main" },
	{ "EQUIP_SLOT_OFF_HAND", "front_off" },
	{ "EQUIP_SLOT_BACKUP_MAIN", "back_main" },
	{ "EQUIP_SLOT_BACKUP_OFF", "back_off" },
	{ "EQUIP_SLOT_NECK", "neck" },
	{ "EQUIP_SLOT_RING1", "ring1" },
	{ "EQUIP_SLOT_RING2", "ring2" },
}
local ARMOUR = { ARMORTYPE_LIGHT = "Light", ARMORTYPE_MEDIUM = "Medium", ARMORTYPE_HEAVY = "Heavy" }
local WEAPON = {
	WEAPONTYPE_AXE = "Axe",
	WEAPONTYPE_HAMMER = "Mace",
	WEAPONTYPE_SWORD = "Sword",
	WEAPONTYPE_DAGGER = "Dagger",
	WEAPONTYPE_TWO_HANDED_AXE = "Battle Axe",
	WEAPONTYPE_TWO_HANDED_HAMMER = "Maul",
	WEAPONTYPE_TWO_HANDED_SWORD = "Greatsword",
	WEAPONTYPE_BOW = "Bow",
	WEAPONTYPE_FIRE_STAFF = "Inferno Staff",
	WEAPONTYPE_LIGHTNING_STAFF = "Lightning Staff",
	WEAPONTYPE_FROST_STAFF = "Ice Staff",
	WEAPONTYPE_HEALING_STAFF = "Restoration Staff",
	WEAPONTYPE_SHIELD = "Shield",
}
local QUALITY = {
	ITEM_DISPLAY_QUALITY_NORMAL = "Normal",
	ITEM_DISPLAY_QUALITY_MAGIC = "Fine",
	ITEM_DISPLAY_QUALITY_ARCANE = "Superior",
	ITEM_DISPLAY_QUALITY_ARTIFACT = "Epic",
	ITEM_DISPLAY_QUALITY_LEGENDARY = "Legendary",
	ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE = "Mythic",
}

-- The word for a game value, looked up through the names of the game's constants.
local function word(words, value)
	for constant, text in pairs(words) do
		if _G[constant] ~= nil and _G[constant] == value then
			return text
		end
	end
	return ""
end

local function traitName(link)
	local trait = GetItemLinkTraitInfo(link)
	if not trait or trait == 0 then
		return ""
	end
	local ok, text = pcall(GetString, "SI_ITEMTRAITTYPE", trait)
	return ok and text and text ~= "" and clean(text) or tostring(trait)
end

-- One item as a line: `tag` G (worn) or I (in the backpack), `where` the slot or the kind of slot.
local function itemLine(tag, where, link)
	local hasSet, setName = GetItemLinkSetInfo(link, false)
	local kind = word(ARMOUR, GetItemLinkArmorType(link))
	if kind == "" then
		kind = word(WEAPON, GetItemLinkWeaponType(link))
	end
	local _, enchant = GetItemLinkEnchantInfo(link)
	return table.concat({
		tag,
		where,
		hasSet and clean(setName) or "",
		kind,
		traitName(link),
		word(QUALITY, GetItemLinkDisplayQuality(link)),
		GetItemLinkRequiredLevel(link) or 0,
		GetItemLinkRequiredChampionPoints(link) or 0,
		clean(enchant),
		hasSet and "" or clean(GetItemLinkName(link)),
	}, "|")
end

local function gearLines()
	local lines = {}
	for _, slot in ipairs(GEAR_SLOTS) do
		local index = _G[slot[1]]
		local link = index ~= nil and GetItemLink(BAG_WORN, index) or ""
		if link ~= "" then
			lines[#lines + 1] = itemLine("G", slot[2], link)
		end
	end
	return lines
end

-- Where a piece of gear can go. Anything else in the backpack is not gear and is left out.
local EQUIP_KIND = {
	EQUIP_TYPE_HEAD = "head",
	EQUIP_TYPE_SHOULDERS = "shoulders",
	EQUIP_TYPE_CHEST = "chest",
	EQUIP_TYPE_HAND = "hands",
	EQUIP_TYPE_WAIST = "waist",
	EQUIP_TYPE_LEGS = "legs",
	EQUIP_TYPE_FEET = "feet",
	EQUIP_TYPE_NECK = "neck",
	EQUIP_TYPE_RING = "ring",
	EQUIP_TYPE_ONE_HAND = "1h",
	EQUIP_TYPE_MAIN_HAND = "1h",
	EQUIP_TYPE_TWO_HAND = "2h",
	EQUIP_TYPE_OFF_HAND = "off",
}

-- Companion gear is its own kind of item, of no use to the player.
local function forCompanion(link)
	return GetItemLinkActorCategory ~= nil
		and GAMEPLAY_ACTOR_CATEGORY_COMPANION ~= nil
		and GetItemLinkActorCategory(link) == GAMEPLAY_ACTOR_CATEGORY_COMPANION
end

-- Gear in the backpack, without what is marked as junk: { slot, kind, link } in backpack order.
-- The player's own gear, or with `companion` the gear made for companions.
local function bagGear(companion)
	local found = {}
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		local link = GetItemLink(BAG_BACKPACK, slot)
		if link and link ~= "" and forCompanion(link) == (companion == true) then
			local kind = word(EQUIP_KIND, GetItemLinkEquipType(link))
			if kind ~= "" and not (IsItemJunk and IsItemJunk(BAG_BACKPACK, slot)) then
				found[#found + 1] = { slot = slot, kind = kind, link = link }
			end
		end
	end
	return found
end

local function bagLines()
	local lines = {}
	for _, piece in ipairs(bagGear()) do
		lines[#lines + 1] = itemLine("I", piece.kind, piece.link)
	end
	-- The count goes first, so an empty backpack is told apart from no backpack section at all.
	table.insert(lines, 1, "N|" .. #lines)
	return lines
end

local MUNDUS = {
	MUNDUS_STONE_APPRENTICE = "Apprentice",
	MUNDUS_STONE_ATRONACH = "Atronach",
	MUNDUS_STONE_LADY = "Lady",
	MUNDUS_STONE_LORD = "Lord",
	MUNDUS_STONE_LOVER = "Lover",
	MUNDUS_STONE_MAGE = "Mage",
	MUNDUS_STONE_RITUAL = "Ritual",
	MUNDUS_STONE_SERPENT = "Serpent",
	MUNDUS_STONE_SHADOW = "Shadow",
	MUNDUS_STONE_STEED = "Steed",
	MUNDUS_STONE_THIEF = "Thief",
	MUNDUS_STONE_TOWER = "Tower",
	MUNDUS_STONE_WARRIOR = "Warrior",
}
local CURSE = { CURSE_TYPE_VAMPIRE = "Vampire", CURSE_TYPE_WEREWOLF = "Werewolf" }

-- A skill on a saved build's bar, by the name it has in that build (a morph's own name).
-- The game has several ways to name it and not every one answers for every skill, so each is
-- tried in turn; a skill none of them names goes out as "#<id>" so the app can say so.
local function armourySlotName(build, slot, category)
	local id = GetArmoryBuildSlotBoundId(build, slot, category)
	if not id or id == 0 then
		return ""
	end
	local function named(fn, ...)
		local ok, text = pcall(fn, ...)
		return ok and type(text) == "string" and text ~= "" and clean(text) or nil
	end
	local name
	if GetEffectiveAbilityIdForAbilityOnHotbarForArmoryBuild then
		local ok, effective = pcall(GetEffectiveAbilityIdForAbilityOnHotbarForArmoryBuild, id, build, category)
		if ok and effective and effective ~= 0 then
			name = named(GetAbilityName, effective)
		end
	end
	name = name or named(GetAbilityName, id)
	if not name and SKILLS_DATA_MANAGER then
		name = named(function()
			return SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(id):GetName()
		end)
	end
	if not name and GetCraftedAbilityDisplayName then
		name = named(GetCraftedAbilityDisplayName, id) -- a scribed skill is bound by its own kind of id
	end
	return name or ("#" .. id)
end

-- The Armoury's saved builds. Gear that is worn or already listed from the backpack is pointed
-- at, not repeated, which keeps the number of codes down.
local function armouryLines()
	local count = GetNumUnlockedArmoryBuilds()
	local lines = { "AN|" .. count }
	local wornName, bagLine = {}, {}
	for _, slot in ipairs(GEAR_SLOTS) do
		if _G[slot[1]] ~= nil then
			wornName[_G[slot[1]]] = slot[2]
		end
	end
	for n, piece in ipairs(bagGear()) do
		bagLine[piece.slot] = n
	end
	for build = 1, count do
		local champion = {}
		for d = 1, GetNumChampionDisciplines and GetNumChampionDisciplines() or 0 do
			local id = GetChampionDisciplineId(d)
			local points = GetArmoryBuildChampionSpentPointsByDiscipline(build, id) or 0
			if points > 0 then
				champion[#champion + 1] = clean(GetChampionDisciplineName(id)) .. ":" .. points
			end
		end
		lines[#lines + 1] = table.concat({
			"A",
			build,
			clean(GetArmoryBuildName(build)),
			GetArmoryBuildSkillsTotalSpentPoints(build) or 0,
			GetArmoryBuildAttributeSpentPoints(build, ATTRIBUTE_MAGICKA) or 0,
			GetArmoryBuildAttributeSpentPoints(build, ATTRIBUTE_HEALTH) or 0,
			GetArmoryBuildAttributeSpentPoints(build, ATTRIBUTE_STAMINA) or 0,
			word(MUNDUS, GetArmoryBuildPrimaryMundusStone(build)),
			word(MUNDUS, GetArmoryBuildSecondaryMundusStone(build)),
			word(CURSE, GetArmoryBuildCurseType(build)),
			table.concat(champion, ";"),
		}, "|")
		local slotted = false
		for _, bar in ipairs({ { "AF", HOTBAR_CATEGORY_PRIMARY }, { "AB", HOTBAR_CATEGORY_BACKUP } }) do
			local names = {}
			for slot = 3, 8 do
				names[#names + 1] = armourySlotName(build, slot, bar[2])
			end
			lines[#lines + 1] = bar[1] .. "|" .. build .. "|" .. table.concat(names, ";")
			for _, name in ipairs(names) do
				slotted = slotted or name ~= ""
			end
		end
		if not slotted then
			local raw = {}
			for _, bar in ipairs({ { "F", HOTBAR_CATEGORY_PRIMARY }, { "B", HOTBAR_CATEGORY_BACKUP } }) do
				local ids = {}
				for slot = 1, 9 do
					local ok, id = pcall(GetArmoryBuildSlotBoundId, build, slot, bar[2])
					ids[#ids + 1] = not ok and "x" or id == nil and "n" or tostring(id)
				end
				raw[#raw + 1] = bar[1] .. ":" .. table.concat(ids, ",")
			end
			lines[#lines + 1] = "AD|" .. build .. "|" .. table.concat(raw, ";")
		end
		local where, elsewhere = {}, {}
		for _, slot in ipairs(GEAR_SLOTS) do
			local index = _G[slot[1]]
			local state, bag, bagSlot
			if index ~= nil then
				state, bag, bagSlot = GetArmoryBuildEquipSlotInfo(build, index)
			end
			if state == nil or state == ARMORY_BUILD_EQUIP_SLOT_STATE_EMPTY then
				-- nothing saved in this slot
			elseif state == ARMORY_BUILD_EQUIP_SLOT_STATE_MISSING then
				where[#where + 1] = slot[2] .. "=!"
			elseif bag == BAG_WORN and wornName[bagSlot] then
				where[#where + 1] = slot[2] .. "=w" .. wornName[bagSlot]
			elseif bag == BAG_BACKPACK and bagLine[bagSlot] then
				where[#where + 1] = slot[2] .. "=b" .. bagLine[bagSlot]
			else
				local link = GetItemLink(bag, bagSlot)
				if link and link ~= "" then
					elsewhere[#elsewhere + 1] = itemLine("AK|" .. build, slot[2], link)
				else
					where[#where + 1] = slot[2] .. "=?"
				end
			end
		end
		lines[#lines + 1] = "AG|" .. build .. "|" .. table.concat(where, ";")
		for _, line in ipairs(elsewhere) do
			lines[#lines + 1] = line
		end
	end
	return lines
end

-- Companions. The game tells which are unlocked, and everything about the one that is out:
-- level, rapport, bar, skill lines, the abilities it has reached and what it wears. For the
-- others it tells nothing more, so each has to be out for one scan.
local function companionLines()
	local roster = {}
	for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_COMPANION) do
		local id = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_COMPANION, i)
		roster[#roster + 1] = clean(GetCollectibleName(id)) .. ":" .. (IsCollectibleUnlocked(id) and 1 or 0)
	end
	local lines = { "KR|" .. table.concat(roster, ";") }
	if HasActiveCompanion() then
		local level, experience = GetActiveCompanionLevelInfo()
		lines[#lines + 1] = table.concat({
			"KA",
			clean(GetCompanionName(GetActiveCompanionDefId())),
			level or 0,
			experience or 0,
			GetActiveCompanionRapport() or 0,
			GetCompanionNumSlotsUnlockedForLevel(level or 1) or 0,
		}, "|")
		local bar = {}
		for slot = 3, 8 do
			bar[#bar + 1] = slotName(slot, HOTBAR_CATEGORY_COMPANION)
		end
		lines[#lines + 1] = "KF|" .. table.concat(bar, ";")
		local ranks, abilities = {}, {}
		for _, constant in ipairs({ "SKILL_TYPE_CLASS", "SKILL_TYPE_WEAPON", "SKILL_TYPE_ARMOR", "SKILL_TYPE_GUILD", "SKILL_TYPE_RACIAL" }) do
			local skillType = _G[constant]
			for i = 1, skillType ~= nil and GetNumCompanionSkillLines(skillType) or 0 do
				local line = GetCompanionSkillLineId(skillType, i)
				local rank, _, discovered = GetCompanionSkillLineDynamicInfo(line)
				if discovered then
					ranks[#ranks + 1] = clean(GetCompanionSkillLineNameById(line)) .. ":" .. (rank or 1)
					for a = 1, GetNumAbilitiesInCompanionSkillLine(line) do
						local ability = GetCompanionAbilityId(line, a)
						if IsCompanionAbilityUnlocked(ability) and not (IsAbilityPassive and IsAbilityPassive(ability)) then
							abilities[#abilities + 1] = clean(GetAbilityName(ability))
						end
					end
				end
			end
		end
		lines[#lines + 1] = "KL|" .. table.concat(ranks, ";")
		lines[#lines + 1] = "KU|" .. table.concat(abilities, ";")
		for _, slot in ipairs(GEAR_SLOTS) do
			local index = _G[slot[1]]
			-- A companion has one set of weapons: no back bar.
			local link = index ~= nil and not slot[2]:find("^back_") and GetItemLink(BAG_COMPANION_WORN, index) or ""
			if link ~= "" then
				lines[#lines + 1] = itemLine("KG", slot[2], link)
			end
		end
	end
	local spare = bagGear(true)
	lines[#lines + 1] = "KN|" .. #spare
	for _, piece in ipairs(spare) do
		lines[#lines + 1] = itemLine("KI", piece.kind, piece.link)
	end
	return lines
end

-- The star map itself, which only a game update changes: read once, as it takes many calls.
-- One list per tree of { id, name, flags, most points, stage, points that open the next, links }.
local function starMap()
	if addon.stars then
		return addon.stars
	end
	local map = {}
	for d = 1, GetNumChampionDisciplines() do
		local tree, place = {}, {}
		for i = 1, GetNumChampionDisciplineSkills(d) do
			place[GetChampionSkillId(d, i)] = i
		end
		for i = 1, GetNumChampionDisciplineSkills(d) do
			local id = GetChampionSkillId(d, i)
			local most = GetChampionSkillMaxPoints(id)
			local stage = 1
			if DoesChampionSkillHaveJumpPoints(id) then
				stage = most
				for _, points in ipairs({ GetChampionSkillJumpPoints(id) }) do
					if points > 0 and points < stage then
						stage = points
					end
				end
			end
			local opens = most
			for points = 1, most do
				if WouldChampionSkillNodeBeUnlocked(id, points) then
					opens = points
					break
				end
			end
			local links = {}
			for _, other in ipairs({ GetChampionSkillLinkIds(id) }) do
				local at = place[other]
				-- Both ends list a link; the first of the two has written it already.
				if at and not (at < i and tree[at].joins[i]) then
					links[#links + 1] = at
				end
			end
			local joins = {}
			for _, at in ipairs(links) do
				joins[at] = true
			end
			tree[i] = {
				id = id,
				joins = joins,
				head = table.concat({
					clean(GetChampionSkillName(id)),
					(IsChampionSkillRootNode(id) and "r" or "") .. (CanChampionSkillTypeBeSlotted(GetChampionSkillType(id)) and "s" or ""),
					most,
					stage > 1 and stage or "",
					opens ~= stage and opens or "",
				}, ":"),
				links = table.concat(links, "."),
			}
		end
		map[d] = tree
	end
	addon.stars = map
	return map
end

-- The Champion stars: the whole map, with the points in each. Nothing before Champion Points open.
local function championLines()
	if not (IsChampionSystemUnlocked and IsChampionSystemUnlocked()) then
		return {}
	end
	local lines = {}
	local first, last = GetAssignableChampionBarStartAndEndSlots()
	for d, tree in ipairs(starMap()) do
		local discipline = GetChampionDisciplineId(d)
		local places, slotted = 0, {}
		for slot = first, last do
			if GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION) == discipline then
				places = places + 1
				local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) or 0
				if id > 0 then
					slotted[#slotted + 1] = clean(GetChampionSkillName(id))
				end
			end
		end
		lines[#lines + 1] = table.concat({ "CT", clean(GetChampionDisciplineName(discipline)), GetNumUnspentChampionPoints(discipline), places, table.concat(slotted, ";") }, "|")
		local stars = {}
		for i, star in ipairs(tree) do
			local points = GetNumPointsSpentOnChampionSkill(star.id)
			stars[i] = star.head .. ":" .. (points > 0 and points or "") .. ":" .. star.links
		end
		lines[#lines + 1] = "CS|" .. table.concat(stars, ";")
	end
	return lines
end

-- The whole export. A section the game refuses is named on an E line and the rest still goes.
function addon.BuildText()
	local lines = { characterLine(), "V|" .. VERSION }
	for _, section in ipairs({ { "bars", barLines }, { "skills", skillLines }, { "gear", gearLines }, { "bag", bagLines }, { "armoury", armouryLines }, { "companions", companionLines }, { "champion points", championLines } }) do
		local ok, found = pcall(section[2])
		if ok then
			for _, line in ipairs(found) do
				lines[#lines + 1] = line
			end
		else
			lines[#lines + 1] = "E|" .. section[1]
		end
	end
	return table.concat(lines, "\n")
end

local function checksum(text)
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + text:byte(i)) % 4294967296
	end
	return h % 100000
end

-- The text packed and cut into pieces of at most PIECE_CHARS, each headed with the sum of the
-- text, its place and how many there are. Every character is one a QR code holds compactly.
function addon.Pieces(text)
	local packed = EsoBuildCompanionPack.Base45(EsoBuildCompanionPack.Deflate(text))
	local parts = {}
	for from = 1, math.max(#packed, 1), PIECE_CHARS do
		parts[#parts + 1] = packed:sub(from, from + PIECE_CHARS - 1)
	end
	local id = checksum(text)
	for i, part in ipairs(parts) do
		parts[i] = table.concat({ FORMAT, id, i, #parts, part }, ":")
	end
	return parts
end

-- The dark modules as horizontal runs: three bytes each, for the column and row from 0 and the length.
-- (A table for each took 130 KB a code, and the console gives add-ons little memory.)
-- Fewer, wider rectangles keep the number of controls small.
function addon.Runs(matrix)
	local size = #matrix
	local runs = {}
	for y = 1, size do
		local start
		for x = 1, size + 1 do
			local dark = x <= size and matrix[x][y] > 0
			if dark and not start then
				start = x
			elseif not dark and start then
				runs[#runs + 1] = string.char(start - 1, y - 1, x - start)
				start = nil
			end
		end
	end
	return table.concat(runs), size
end

function addon:Window()
	if self.window then
		return self.window
	end
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	local paper = WINDOW_MANAGER:CreateControl(NAME .. "Paper", window, CT_TEXTURE)
	paper:SetAnchorFill(window)
	paper:SetColor(0.92, 0.92, 0.92, 1) -- a little off white: full white blooms on a bright TV
	paper:SetDrawLevel(0)
	self.window = window
	return window
end

-- Draws piece `index`. Its rectangles are worked out once and kept while the codes are up.
function addon:Draw(index)
	local window = self:Window()
	local drawn = self.drawn[index]
	if not drawn then
		local ok, matrix = EsoBuildCompanionQR.qrcode(self.pieces[index], EC_MEDIUM)
		if not ok then
			return false
		end
		local runs, size = self.Runs(matrix)
		drawn = { runs = runs, size = size }
		self.drawn[index] = drawn
	end
	local runs = drawn.runs
	local module = math.max(3, math.floor(SIDE / (drawn.size + 2 * QUIET)))
	local side = (drawn.size + 2 * QUIET) * module
	window:ClearAnchors()
	window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -48, 48)
	window:SetDimensions(side, side)
	local count = #runs / 3
	for i = 1, count do
		local column, row, length = string.byte(runs, 3 * i - 2, 3 * i)
		local tex = self.textures[i]
		if not tex then
			tex = WINDOW_MANAGER:CreateControl(NAME .. "Module" .. i, window, CT_TEXTURE)
			tex:SetColor(0, 0, 0, 1)
			tex:SetDrawLevel(1)
			self.textures[i] = tex
		end
		tex:ClearAnchors()
		tex:SetAnchor(TOPLEFT, window, TOPLEFT, (column + QUIET) * module, (row + QUIET) * module)
		tex:SetDimensions(length * module, module)
		tex:SetHidden(false)
	end
	for i = count + 1, #self.textures do
		self.textures[i]:SetHidden(true)
	end
	return true
end

-- Moves on to the next piece, round and round while the menu is open.
function addon:Next()
	if #self.pieces == 0 then
		return
	end
	self.at = self.at % #self.pieces + 1
	if self:Draw(self.at) then
		self.window:SetHidden(false)
	end
end

function addon:Show()
	self.pieces = self.Pieces(self.BuildText())
	self.drawn = {}
	self.at = 0
	self:Next()
	EVENT_MANAGER:UnregisterForUpdate(NAME)
	if #self.pieces > 1 then
		EVENT_MANAGER:RegisterForUpdate(NAME, CYCLE_MS, function()
			addon:Next()
		end)
	end
end

function addon:Hide()
	EVENT_MANAGER:UnregisterForUpdate(NAME)
	self.pieces, self.drawn, self.at = {}, {}, 0
	if self.window then
		self.window:SetHidden(true)
	end
end

function addon:Toggle()
	if self.window and not self.window:IsHidden() then
		self:Hide()
	else
		self:Show()
	end
end

-- A fingerprint of an account name: lower case, without a leading "@" (djb2, 32 bits).
-- Owner.lua holds the owner's fingerprint, so the name itself is never in the package.
function addon.Fingerprint(displayName)
	local name = string.lower(displayName or ""):gsub("^@", "")
	local h = 5381
	for i = 1, #name do
		h = (h * 33 + name:byte(i)) % 4294967296
	end
	return h
end

-- True when the add-on is unlocked, or locked to the account that is playing.
function addon.IsOwner()
	local owner = EsoBuildCompanionOwner
	return owner == nil or addon.Fingerprint(GetDisplayName()) == owner
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	if not addon.IsOwner() then
		return -- someone else installed it: do nothing at all
	end
	-- The code is up while the main menu (Options button) is open.
	if MAIN_MENU_GAMEPAD_SCENE then
		MAIN_MENU_GAMEPAD_SCENE:RegisterCallback("StateChange", function(_, newState)
			if newState == SCENE_SHOWN then
				addon:Show()
			elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
				addon:Hide()
			end
		end)
	end
	-- Typed in chat, where chat commands are available.
	SLASH_COMMANDS["/esob"] = function()
		addon:Toggle()
	end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
