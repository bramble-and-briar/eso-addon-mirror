-- CompanionCheck: what is the companion with you missing out on?
--
-- Three things: companion gear in your bag that is better than what they wear, an ability slot that
-- is open but empty, and a quest of theirs you have not done. It says so once, in chat, out of
-- combat and with no menu open, and a card on screen shows how all three stand: when the companion
-- first arrives, even if all is well, and when there is something new. It only tells: it equips
-- nothing, fills no slot and starts no quest.
--
-- The game tells add-ons about the companion who is out and no other.

CompanionCheck = CompanionCheck or {}
local C = CompanionCheck
local NAME = "CompanionCheck"

C.SETTLE_MS = 3000 -- how long things must be quiet before it looks; the game fills the bar in late
C.TRIES = 5 -- how often it waits again for the companion's abilities
C.MOST_NAMES = 3 -- how many it names in a note; /cc look names them all
C.CARD_MS = 8000 -- how long the card stays on screen
C.TOP = 140 -- and how far down it is
C.COLOURS = { fine = { 0.35, 0.85, 0.4 }, news = { 1, 0.6, 0.15 }, unknown = { 0.5, 0.5, 0.5 } }
C.DEFAULTS = { gear = true, slots = true, quests = true, show = true }

local HELP = "CompanionCheck: /cc look (everything about the companion with you), "
	.. "/cc tank, /cc damage or /cc healer (say what they are), /cc auto (work it out from gear and abilities), /cc show (the card on screen, on or off)."

-- Their quests in order, the one that brings them in first. From the UESP wiki.
C.CHAINS = {
	{ 6626, 6662, 6664 }, -- Bastian Hallix
	{ 6648, 6666, 6667 }, -- Mirri Elendis
	{ 6771, 6785, 6786, 6787 }, -- Ember
	{ 6760, 6789, 6790, 6791 }, -- Isobel Veloise
	{ 7017, 7018, 7019, 7020 }, -- Sharp-as-Night
	{ 7021, 7022, 7023, 7024 }, -- Azandar al-Cybiades
	{ 7186, 7187, 7188, 7189 }, -- Tanlorin
}
-- The wiki does not have the number of Zerith-var's first quest, so the name finds the rest.
C.ZERITH = { 7207, 7216, 7221 }

-- How much a trait does for a role: 2 is what the role wants, 1 is of some use to anybody.
C.FIT = {
	tank = { QUICKENED = 2, BOLSTERED = 2, VIGOROUS = 2, PROLIFIC = 1, AUGMENTED = 1 },
	damage = { QUICKENED = 2, AGGRESSIVE = 2, FOCUSED = 2, SHATTERING = 2, PROLIFIC = 1, AUGMENTED = 1 },
	healer = { QUICKENED = 2, SOOTHING = 2, FOCUSED = 2, PROLIFIC = 1, AUGMENTED = 1 },
}
local ROLE_TEXT = { tank = "a tank", damage = "damage", healer = "a healer" }

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

-- A name without the grammar marks the game keeps at the end of it.
local function plain(name)
	return (string.gsub(name or "", "%^.*$", ""))
end

local function listed(names, most)
	local shown = {}
	for i = 1, math.min(#names, most or #names) do
		shown[i] = names[i]
	end
	local text = table.concat(shown, ", ")
	if #names > #shown then
		text = text .. " and " .. (#names - #shown) .. " more"
	end
	return text
end

-- ---- what is kept ----

-- The switches and the roles you gave are for the whole account, as companions' gear is. What was
-- said about a quest that may be waiting is for each character, as rapport is.
function C.Sane(saved)
	saved = type(saved) == "table" and saved or {}
	local out = { roles = {}, maybe = {} }
	for key, default in pairs(C.DEFAULTS) do
		out[key] = default
		if type(saved[key]) == "boolean" then
			out[key] = saved[key]
		end
	end
	for id, role in pairs(type(saved.roles) == "table" and saved.roles or {}) do
		if type(id) == "number" and C.FIT[role] then
			out.roles[id] = role
		end
	end
	for character, said in pairs(type(saved.maybe) == "table" and saved.maybe or {}) do
		if type(said) == "table" then
			out.maybe[character] = said
		end
	end
	return out
end

-- ---- what they wear ----

local ARMOUR_SLOTS = {
	{ "HEAD", "head" },
	{ "SHOULDERS", "shoulders" },
	{ "CHEST", "chest" },
	{ "HAND", "hands" },
	{ "WAIST", "waist" },
	{ "LEGS", "legs" },
	{ "FEET", "feet" },
}
local OTHER_SLOTS = {
	{ "NECK", "neck" },
	{ "RING1", "ring" },
	{ "RING2", "ring" },
	{ "MAIN_HAND", "main hand" },
	{ "OFF_HAND", "off hand" },
}

-- Weapons that share a skill line, so that one can take another's place and the abilities still work.
local FAMILY = {
	AXE = "blade",
	HAMMER = "blade",
	SWORD = "blade",
	DAGGER = "blade",
	TWO_HANDED_AXE = "two-handed",
	TWO_HANDED_HAMMER = "two-handed",
	TWO_HANDED_SWORD = "two-handed",
	BOW = "bow",
	FIRE_STAFF = "destruction",
	FROST_STAFF = "destruction",
	LIGHTNING_STAFF = "destruction",
	HEALING_STAFF = "restoration",
	SHIELD = "shield",
}

-- The game's numbers for traits and weapons, turned round: number to our word.
local traitKey, weaponFamily = {}, {}
for _, words in pairs(C.FIT) do
	for word in pairs(words) do
		for _, group in ipairs({ "ARMOR", "JEWELRY", "WEAPON" }) do
			local number = _G["ITEM_TRAIT_TYPE_" .. group .. "_" .. word]
			if number then
				traitKey[number] = word
			end
		end
	end
end
for word, family in pairs(FAMILY) do
	local number = _G["WEAPONTYPE_" .. word]
	if number then
		weaponFamily[number] = family
	end
end

local function itemAt(bag, slot)
	local link = GetItemLink(bag, slot, LINK_STYLE_BRACKETS)
	if not link or link == "" then
		return nil
	end
	local weapon = GetItemWeaponType(bag, slot)
	return {
		slot = slot,
		link = link,
		equip = GetItemEquipType(bag, slot),
		weight = GetItemArmorType(bag, slot),
		weapon = weapon,
		family = weaponFamily[weapon],
		quality = GetItemFunctionalQuality(bag, slot) or 0,
		trait = GetItemTrait(bag, slot) or 0,
	}
end

-- What the companion wears, by the game's name for the slot.
local function readWorn()
	local worn = {}
	for _, list in ipairs({ ARMOUR_SLOTS, OTHER_SLOTS }) do
		for _, place in ipairs(list) do
			worn[place[1]] = itemAt(BAG_COMPANION_WORN, _G["EQUIP_SLOT_" .. place[1]])
		end
	end
	return worn
end

local function isForCompanion(slot)
	return GetItemActorCategory(BAG_BACKPACK, slot) == GAMEPLAY_ACTOR_CATEGORY_COMPANION
end

local function readBag()
	local items = {}
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		if isForCompanion(slot) and not (IsItemJunk and IsItemJunk(BAG_BACKPACK, slot)) then
			items[#items + 1] = itemAt(BAG_BACKPACK, slot)
		end
	end
	return items
end

-- The weight worn most, and whether that is more than half of the armour.
local function mainWeight(worn)
	local count, pieces, most = {}, 0, nil
	for _, place in ipairs(ARMOUR_SLOTS) do
		local item = worn[place[1]]
		if item then
			pieces = pieces + 1
			count[item.weight] = (count[item.weight] or 0) + 1
			if not most or count[item.weight] > count[most] then
				most = item.weight
			end
		end
	end
	return most, most ~= nil and count[most] * 2 > pieces
end

-- ---- the role ----

-- What the gear says, or nil when it does not say.
local function roleOfGear(worn)
	local weight, clear = mainWeight(worn)
	local main, off = worn.MAIN_HAND, worn.OFF_HAND
	if not clear or not main then
		return nil
	end
	local heavy = weight == ARMORTYPE_HEAVY
	if off and off.family == "shield" then
		return heavy and "tank" or nil
	elseif heavy then
		return nil
	end
	return main.family == "restoration" and "healer" or "damage"
end

-- What the abilities on the bar say, by the roles the game itself gives them: one role must be
-- ahead of the others by two.
local function roleOfAbilities()
	if not GetAbilityRoles then
		return nil
	end
	local votes = { tank = 0, healer = 0, damage = 0 }
	for slot = 3, 8 do
		local ability = GetSlotBoundId(slot, HOTBAR_CATEGORY_COMPANION) or 0
		if ability ~= 0 then
			local tank, healer, damage = GetAbilityRoles(ability)
			votes.tank = votes.tank + (tank and 1 or 0)
			votes.healer = votes.healer + (healer and 1 or 0)
			votes.damage = votes.damage + (damage and 1 or 0)
		end
	end
	for role, n in pairs(votes) do
		local ahead = true
		for other, m in pairs(votes) do
			if other ~= role and n < m + 2 then
				ahead = false
			end
		end
		if ahead then
			return role
		end
	end
end

-- The role, and whether you chose it. nil when gear and abilities do not agree on one.
local function roleOf(id, worn)
	if C.saved.roles[id] then
		return C.saved.roles[id], true
	end
	local gear, abilities = roleOfGear(worn), roleOfAbilities()
	if not gear or not abilities or gear == abilities then
		return gear or abilities, false
	end
	-- Most abilities do damage, so a tank or healer with many of those is still one.
	if abilities == "damage" then
		return gear, false
	end
	return nil, false
end

-- ---- better gear ----

local function fit(role, trait)
	return C.FIT[role][traitKey[trait]] or 0
end

-- Is this item better than that one, which is worn? 2: yes, whatever the role. 1: for this role it
-- is worth a look. nil: no.
local function compare(item, old, role)
	if not old then
		return 2
	end
	if item.weight ~= old.weight or item.family ~= old.family or item.quality < old.quality then
		return nil
	end
	local higher = item.quality > old.quality
	if item.trait == old.trait or old.trait == ITEM_TRAIT_TYPE_NONE then
		if higher then
			return item.weapon == old.weapon and 2 or 1
		end
		if item.trait == old.trait then
			return nil
		end
	end
	if not role then
		return nil
	end
	local new, was = fit(role, item.trait), fit(role, old.trait)
	if new > was or (new == was and higher) then
		return 1
	end
end

-- The slots an item could go in, by the game's names, with what is worn now in mind.
local function slotsFor(item, worn, role)
	local main, off = worn.MAIN_HAND, worn.OFF_HAND
	if item.equip == EQUIP_TYPE_RING then
		return { "RING1", "RING2" }
	elseif item.equip == EQUIP_TYPE_NECK then
		return { "NECK" }
	elseif item.equip == EQUIP_TYPE_TWO_HAND then
		return (main or not off) and { "MAIN_HAND" } or {}
	elseif item.equip == EQUIP_TYPE_OFF_HAND then
		return main and main.family == "blade" and (off or role ~= "damage") and { "OFF_HAND" } or {}
	elseif item.equip == EQUIP_TYPE_ONE_HAND or item.equip == EQUIP_TYPE_MAIN_HAND then
		local slots = { "MAIN_HAND" }
		if item.equip == EQUIP_TYPE_ONE_HAND and main and main.family == "blade" and (off or role ~= "tank") then
			slots[2] = "OFF_HAND"
		end
		return slots
	end
	for _, place in ipairs(ARMOUR_SLOTS) do
		if item.equip == _G["EQUIP_TYPE_" .. place[1]] then
			return { place[1] }
		end
	end
	return {}
end

local PLACE_NAME = {}
for _, list in ipairs({ ARMOUR_SLOTS, OTHER_SLOTS }) do
	for _, place in ipairs(list) do
		PLACE_NAME[place[1]] = place[2]
	end
end

-- Which of two pairings is the better advice?
local function ahead(a, b)
	for i = 1, #a.order do
		if a.order[i] ~= b.order[i] then
			return a.order[i] > b.order[i]
		end
	end
	return a.place < b.place
end

-- Every worthwhile change, the best for each place and each item used once:
-- { { item, old, place, sure }, ... }, and how many items would need the role to be known.
local function betterGear(worn, role)
	local pairings, unsure = {}, 0
	local weight = mainWeight(worn)
	for _, item in ipairs(readBag()) do
		local maybe = false
		for _, place in ipairs(slotsFor(item, worn, role)) do
			local old = worn[place]
			local rank = compare(item, old, role)
			if rank then
				pairings[#pairings + 1] = {
					item = item,
					old = old,
					place = place,
					sure = rank == 2,
					order = {
						rank,
						item.weight == weight and 1 or 0,
						role and fit(role, item.trait) or 0,
						item.quality,
						old and -(role and fit(role, old.trait) or 0) or 1,
						old and -old.quality or 1,
						-item.slot,
					},
				}
			elseif not role and item.quality > old.quality then
				for any in pairs(C.FIT) do
					maybe = maybe or compare(item, old, any) ~= nil
				end
			end
		end
		unsure = unsure + (maybe and 1 or 0)
	end
	table.sort(pairings, ahead)
	local found, taken = {}, {}
	for _, pairing in ipairs(pairings) do
		if not taken[pairing.place] and not taken[pairing.item.slot] then
			taken[pairing.place], taken[pairing.item.slot] = true, true
			found[#found + 1] = pairing
		end
	end
	return found, unsure
end

local function traitName(trait)
	local name = plain(GetString("SI_ITEMTRAITTYPE", trait))
	return trait == ITEM_TRAIT_TYPE_NONE and "no trait" or name ~= "" and name or "another trait"
end

-- ---- the bar ----

-- What is empty and what could go there: { slots, ultimate, forSlots = { name }, forUltimate = { name } }.
-- nil while the game has not got the companion's abilities yet.
local function readBar()
	if not AreCompanionSkillsInitialized() then
		return nil
	end
	local bar = { slots = 0, ultimate = false, forSlots = {}, forUltimate = {} }
	local used = {}
	for slot = 3, 8 do
		local ability = GetSlotBoundId(slot, HOTBAR_CATEGORY_COMPANION) or 0
		if ability ~= 0 then
			used[ability] = true
			bar.first = bar.first or ability
		elseif not IsActionSlotLocked(slot, HOTBAR_CATEGORY_COMPANION) then
			if slot == 8 then
				bar.ultimate = true
			else
				bar.slots = bar.slots + 1
			end
		end
	end
	for _, word in ipairs({ "CLASS", "WEAPON", "ARMOR", "GUILD", "RACIAL" }) do
		local kind = _G["SKILL_TYPE_" .. word]
		for i = 1, kind and GetNumCompanionSkillLines(kind) or 0 do
			local line = GetCompanionSkillLineId(kind, i)
			for a = 1, GetNumAbilitiesInCompanionSkillLine(line) do
				local id = GetCompanionAbilityId(line, a)
				if
					IsCompanionAbilityUnlocked(id)
					and not IsAbilityPassive(id)
					and not used[id]
					-- Not with this weapon, or this armour.
					and (CanAbilityBeUsedFromHotbar == nil or CanAbilityBeUsedFromHotbar(id, HOTBAR_CATEGORY_COMPANION))
				then
					local list = IsAbilityUltimate(id) and bar.forUltimate or bar.forSlots
					list[#list + 1] = plain(GetAbilityName(id))
					list.first = list.first or id
				end
			end
		end
	end
	return bar
end

local function slotsText(n)
	return n == 1 and "an empty ability slot" or n .. " empty ability slots"
end

-- ---- quests ----

local function chainOf(id, name)
	local first = GetCompanionIntroQuestId and GetCompanionIntroQuestId(id)
	for _, chain in ipairs(C.CHAINS) do
		if chain[1] == first then
			return chain
		end
	end
	if first and string.find(name, "Zerith", 1, true) then
		return { first, C.ZERITH[1], C.ZERITH[2], C.ZERITH[3] }
	end
end

-- The quests of every companion it knows, to tell a newer companion's from theirs.
local known = {}
for _, chain in ipairs(C.CHAINS) do
	for _, quest in ipairs(chain) do
		known[quest] = true
	end
end
for _, quest in ipairs(C.ZERITH) do
	known[quest] = true
end

-- { journal = { { name, done } }, next = id of one that may be waiting }
local function readQuests(id, name)
	local chain = chainOf(id, name)
	local mine, found = {}, { journal = {} }
	for _, quest in ipairs(chain or {}) do
		mine[quest] = true
	end
	local held = {}
	for i = 1, MAX_JOURNAL_QUESTS do
		if IsValidQuestIndex(i) then
			local quest = GetJournalQuestId(i)
			held[quest] = true
			if mine[quest] or (not chain and not known[quest] and GetJournalQuestType(i) == QUEST_TYPE_COMPANION) then
				found.journal[#found.journal + 1] = plain(GetJournalQuestName(i)) .. (GetJournalQuestIsComplete(i) and " (ready to hand in)" or "")
			end
		end
	end
	for place, quest in ipairs(chain or {}) do
		if not HasCompletedQuest(quest) then
			-- The first one is how they join you, so it is not theirs to give.
			if place > 1 and not held[quest] then
				found.next = quest
			end
			break
		end
	end
	return found
end

-- ---- putting it together ----

-- Everything about the companion who is out, or nil when there is none.
function C.Read()
	if not HasActiveCompanion() then
		return nil
	end
	local id = GetActiveCompanionDefId()
	local report = { id = id, name = plain(GetCompanionName(id)), worn = {}, gear = {}, unsure = 0, quests = { journal = {} }, failed = {} }
	-- Each by itself, so that one the game will not answer does not take the others with it.
	local function try(part, act)
		local ok, err = pcall(act)
		if not ok then
			report.failed[part] = (string.gsub(tostring(err), "^.*lua:%d+: ", ""))
		end
	end
	try("gear", function()
		report.worn = readWorn()
		report.role, report.chosen = roleOf(id, report.worn)
		report.gear, report.unsure = betterGear(report.worn, report.role)
	end)
	try("slots", function()
		report.bar = readBar()
	end)
	try("quests", function()
		report.quests = readQuests(id, report.name)
	end)
	return report
end

-- Has this been said about this companion since you logged in? Marks it as said.
local function isNew(id, what)
	local key = id .. "|" .. what
	if C.told[key] then
		return false
	end
	C.told[key] = true
	return true
end

local function gearNote(report)
	local sure, look = {}, {}
	for _, p in ipairs(report.gear) do
		if isNew(report.id, p.place .. p.item.link) then
			local where = PLACE_NAME[p.place]
			if not p.old then
				where = where .. ", nothing there now"
			elseif not p.sure and p.item.trait ~= p.old.trait then
				where = where .. ", " .. traitName(p.item.trait) .. " instead of " .. traitName(p.old.trait)
			end
			local list = p.sure and sure or look
			list[#list + 1] = p.item.link .. " (" .. where .. ")"
		end
	end
	local parts = {}
	if #sure > 0 then
		parts[1] = "Better gear for " .. report.name .. " in your bag: " .. listed(sure, C.MOST_NAMES) .. "."
	end
	if #look > 0 then
		parts[#parts + 1] = "Worth a look" .. (#parts == 0 and " for " .. report.name or "") .. ": " .. listed(look, C.MOST_NAMES) .. "."
	end
	if report.unsure > 0 and isNew(report.id, "role" .. report.unsure) then
		parts[#parts + 1] = report.unsure .. (report.unsure == 1 and " piece" or " pieces") .. " in your bag may suit " .. report.name
			.. ", but that depends on the role, which I cannot tell: /cc tank, /cc damage or /cc healer."
	end
	return #parts > 0 and table.concat(parts, " ") or nil
end

local function barNote(report)
	local bar = report.bar
	if not bar then
		return nil
	end
	local slots = math.min(bar.slots, #bar.forSlots)
	local ultimate = bar.ultimate and #bar.forUltimate > 0
	if (slots == 0 and not ultimate) or not isNew(report.id, "bar" .. slots .. tostring(ultimate)) then
		return nil
	end
	local names, parts = {}, {}
	if slots > 0 then
		parts[1] = slotsText(slots)
		for _, name in ipairs(bar.forSlots) do
			names[#names + 1] = name
		end
	end
	if ultimate then
		parts[#parts + 1] = "no ultimate"
		for _, name in ipairs(bar.forUltimate) do
			names[#names + 1] = name
		end
	end
	return report.name .. " has " .. table.concat(parts, " and ") .. ". Unlocked and not used: " .. listed(names, C.MOST_NAMES) .. "."
end

local function maybeText(report)
	return report.name .. " may have a quest for you: " .. plain(GetQuestName(report.quests.next)) .. ". If not, it needs more rapport."
end

local function questNote(report)
	local new = {}
	for _, name in ipairs(report.quests.journal) do
		if isNew(report.id, "quest" .. name) then
			new[#new + 1] = name
		end
	end
	if #new > 0 then
		return (#new == 1 and "A quest for " .. report.name .. " is" or "Quests for " .. report.name .. " are")
			.. " waiting in your journal: " .. listed(new, C.MOST_NAMES) .. "."
	end
	-- Whether they will give the next one depends on rapport, and the game does not say how much it
	-- takes. So it is said once, and again only when rapport has reached another level.
	if report.quests.next then
		local character = GetCurrentCharacterId and GetCurrentCharacterId() or "all"
		local said = C.saved.maybe[character] or {}
		local mark = report.quests.next .. ":" .. tostring(GetActiveCompanionRapportLevel())
		if said[report.id] ~= mark then
			said[report.id] = mark
			C.saved.maybe[character] = said
			return maybeText(report)
		end
	end
end

-- ---- the card on screen ----

local PARTS = { { "gear", "Gear" }, { "slots", "Abilities" }, { "quests", "Quests" } }

local function build()
	if not (WINDOW_MANAGER and GuiRoot) then
		return
	end
	local card = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Card")
	card:SetDrawTier(DT_HIGH)
	card:SetDrawLayer(DL_OVERLAY)
	card:SetMouseEnabled(false)
	card:SetDimensions(780, 210)
	card:SetAnchor(TOP, GuiRoot, TOP, 0, C.TOP)
	card:SetHidden(true)
	local function make(name, kind, level)
		local control = WINDOW_MANAGER:CreateControl(NAME .. name, card, kind)
		control:SetDrawLevel(level)
		return control
	end
	local function letters(name, font)
		local label = make(name, CT_LABEL, 3)
		label:SetFont(font)
		label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		return label
	end
	local back = make("Back", CT_TEXTURE, 0)
	back:SetAnchorFill(card)
	back:SetColor(0, 0, 0, 0.75)
	C.title = letters("Name", "ZoFontGamepadBold34")
	C.title:SetAnchor(TOP, card, TOP, 0, 10)
	C.tiles = {}
	for i, part in ipairs(PARTS) do
		local key, across = part[1], (i - 2) * 255
		local tile = { frame = make("Frame" .. key, CT_TEXTURE, 1), icon = make("Icon" .. key, CT_TEXTURE, 2) }
		tile.frame:SetDimensions(76, 76)
		tile.frame:SetAnchor(TOP, card, TOP, across, 60)
		tile.icon:SetDimensions(68, 68)
		tile.icon:SetAnchor(CENTER, tile.frame, CENTER, 0, 0)
		local heading = letters("Heading" .. key, "ZoFontGamepadBold22")
		heading:SetText(part[2])
		heading:SetAnchor(TOP, tile.frame, BOTTOM, 0, 4)
		tile.text = letters("Text" .. key, "ZoFontGamepadBold22")
		tile.text:SetAnchor(TOP, tile.frame, BOTTOM, 0, 32)
		C.tiles[key] = tile
	end
	C.card = card
end

local function hideCard()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Card")
	if C.card then
		C.card:SetHidden(true)
	end
end

local function count(n, one, many)
	return n .. " " .. (n == 1 and one or many)
end

local function abilityIcon(id)
	return id and GetAbilityIcon and GetAbilityIcon(id) or nil
end

-- For each part: how it stands, in what colour, and with whose picture.
local function gearTile(report)
	local best, worn = report.gear[1], report.worn.MAIN_HAND or report.worn.CHEST
	local item = best and best.item or worn
	local icon = item and GetItemLinkIcon and GetItemLinkIcon(item.link) or nil
	if best then
		local sure = 0
		for _, p in ipairs(report.gear) do
			sure = sure + (p.sure and 1 or 0)
		end
		return sure > 0 and count(sure, "better piece", "better pieces") or #report.gear .. " worth a look", "news", icon
	elseif report.unsure > 0 then
		return "Choose a role", "news", icon
	end
	return "Nothing better", "fine", icon
end

local function slotsTile(report)
	local bar = report.bar
	if not bar then
		return "Not known yet", "unknown"
	end
	local slots = math.min(bar.slots, #bar.forSlots)
	local ultimate = bar.ultimate and #bar.forUltimate > 0
	if slots > 0 then
		return count(slots + (ultimate and 1 or 0), "empty slot", "empty slots"), "news", abilityIcon(bar.forSlots.first)
	elseif ultimate then
		return "No ultimate", "news", abilityIcon(bar.forUltimate.first)
	end
	return (bar.slots > 0 or bar.ultimate) and "Nothing to add" or "Bar full", "fine", abilityIcon(bar.first)
end

local function questsTile(report)
	local face = GetCompanionCollectibleId and GetCollectibleIcon and GetCollectibleIcon(GetCompanionCollectibleId(report.id)) or nil
	if #report.quests.journal > 0 then
		return "Quest in journal", "news", face
	elseif report.quests.next then
		return "May have a quest", "news", face
	end
	return "No quest", "fine", face
end

local TILES = { gear = gearTile, slots = slotsTile, quests = questsTile }

function C:ShowCard(report)
	if not (self.card and self.saved.show) then
		return
	end
	self.title:SetText(report.name)
	for key, read in pairs(TILES) do
		local text, how, icon = read(report)
		if report.failed[key] then
			text, how = "Could not check", "unknown"
		elseif not self.saved[key] then
			text, how = "Off", "unknown"
		end
		local tile, colour = self.tiles[key], self.COLOURS[how]
		tile.text:SetText(text)
		tile.text:SetColor(colour[1], colour[2], colour[3], 1)
		tile.frame:SetColor(colour[1], colour[2], colour[3], 1)
		if icon then
			tile.icon:SetTexture(icon)
		end
		tile.icon:SetHidden(not icon)
	end
	self.card:SetHidden(false)
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Card")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Card", self.CARD_MS, hideCard)
end

-- Says what is new, in a line for each of the three at most. True if there was anything.
function C:Tell(report)
	local lines = {}
	lines[#lines + 1] = self.saved.gear and gearNote(report) or nil
	lines[#lines + 1] = self.saved.slots and barNote(report) or nil
	lines[#lines + 1] = self.saved.quests and questNote(report) or nil
	for i, line in ipairs(lines) do
		say((i == 1 and "CompanionCheck: " or "") .. line)
	end
	return #lines > 0
end

-- Everything it sees, in lines for chat, whatever is switched off. It changes nothing.
function C.Report(report)
	if not report then
		return { "CompanionCheck: No companion is with you. The game only tells add-ons about one who is out." }
	end
	local role = report.role and ROLE_TEXT[report.role] .. (report.chosen and " (your choice)" or " (from gear and abilities)")
		or "I cannot tell the role from gear and abilities. /cc tank, /cc damage or /cc healer says it"
	local lines = { "CompanionCheck: " .. report.name .. ", level " .. (GetActiveCompanionLevelInfo()) .. ". Role: " .. role .. "." }
	for _, p in ipairs(report.gear) do
		local why
		if not p.old then
			why = "nothing there now"
		elseif p.item.trait == p.old.trait then
			why = "same trait, higher quality"
		else
			why = traitName(p.item.trait) .. " instead of " .. traitName(p.old.trait) .. (p.item.quality > p.old.quality and ", higher quality" or "")
		end
		lines[#lines + 1] = (p.sure and "Better, " or "Worth a look, ") .. PLACE_NAME[p.place] .. ": " .. p.item.link
			.. (p.old and " instead of " .. p.old.link or "") .. " (" .. why .. ")."
	end
	if report.failed.gear then
		lines[#lines + 1] = "Could not check the gear: " .. report.failed.gear .. "."
	elseif report.unsure > 0 then
		lines[#lines + 1] = "Depends on the role: " .. report.unsure .. " more in your bag."
	elseif #report.gear == 0 then
		lines[#lines + 1] = "Nothing in your bag is better than what they wear."
	end
	local bar = report.bar
	if report.failed.slots then
		lines[#lines + 1] = "Could not check the abilities: " .. report.failed.slots .. "."
	elseif not bar then
		lines[#lines + 1] = "The game has not got their abilities yet. Try again in a moment."
	elseif bar.slots == 0 and not bar.ultimate then
		lines[#lines + 1] = "No empty slots on their bar."
	else
		for _, gap in ipairs({
			{ bar.slots > 0, bar.slots .. " empty ability slot" .. (bar.slots == 1 and "" or "s"), bar.forSlots },
			{ bar.ultimate, "No ultimate", bar.forUltimate },
		}) do
			if gap[1] then
				lines[#lines + 1] = gap[2] .. (#gap[3] > 0 and ". Unlocked and not used: " .. listed(gap[3]) or ", and nothing unlocked that fits") .. "."
			end
		end
	end
	if report.failed.quests then
		lines[#lines + 1] = "Could not check the quests: " .. report.failed.quests .. "."
	elseif #report.quests.journal > 0 then
		lines[#lines + 1] = "In your journal: " .. listed(report.quests.journal) .. "."
	elseif report.quests.next then
		lines[#lines + 1] = maybeText(report)
	else
		lines[#lines + 1] = "No quest waiting."
	end
	lines[#lines + 1] = "Rapport: " .. plain(GetActiveCompanionRapportLevelDescription(GetActiveCompanionRapportLevel())) .. "."
	return lines
end

-- ---- when ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

-- Only out of a fight and with no menu open.
function C:Allowed()
	if IsUnitInCombat and IsUnitInCombat("player") then
		return false
	end
	return not (HUD_SCENE or HUD_UI_SCENE) or showing(HUD_SCENE) or showing(HUD_UI_SCENE)
end

-- Something changed: look once things have been quiet for a moment.
function C:Wake()
	self.tries = 0
	self:Wait()
end

function C:Wait()
	EVENT_MANAGER:UnregisterForUpdate(NAME)
	EVENT_MANAGER:RegisterForUpdate(NAME, self.SETTLE_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME)
		C:Check()
	end)
end

function C:Check()
	if not HasActiveCompanion() then
		return
	end
	if not self:Allowed() then
		self.pending = true
		return
	end
	if not AreCompanionSkillsInitialized() and self.tries < self.TRIES then
		self.tries = self.tries + 1
		self:Wait()
		return
	end
	self.rapport = GetActiveCompanionRapportLevel()
	local report = self.Read()
	local news = self:Tell(report)
	if news or not self.carded[report.id] then
		self.carded[report.id] = true
		self:ShowCard(report)
	end
end

-- The moment became right again (the fight ended, the menu closed).
function C:Resume()
	if self.pending then
		self.pending = false
		self:Wake()
	end
end

-- Says what the companion who is out is, or with nil leaves it to the add-on. False if nobody is.
function C:SetRole(role)
	if not HasActiveCompanion() then
		return false
	end
	self.saved.roles[GetActiveCompanionDefId()] = role
	self:Wake()
	return true
end

-- The card on or off; switched on, it shows at once.
function C:SetShow(on)
	self.saved.show = on
	if on then
		self.carded = {}
		self:Wake()
	else
		hideCard()
	end
end

-- ---- chat ----

function C.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	if word == "look" then
		local report = C.Read()
		for _, line in ipairs(C.Report(report)) do
			say(line)
		end
		if report then
			C:ShowCard(report)
		end
	elseif word == "show" then
		C:SetShow(not C.saved.show)
		say("CompanionCheck: the card on screen is " .. (C.saved.show and "on." or "off."))
	elseif word == "auto" or C.FIT[word] then
		if not C:SetRole(word ~= "auto" and word or nil) then
			say("CompanionCheck: No companion is with you. Bring out the one you mean first.")
			return
		end
		local name = plain(GetCompanionName(GetActiveCompanionDefId()))
		say("CompanionCheck: " .. (word == "auto" and "the role of " .. name .. " is worked out from gear and abilities again."
			or name .. " is now " .. ROLE_TEXT[word] .. ", until you say otherwise."))
	else
		say(HELP)
	end
end

-- ---- the settings menu, when the settings library is installed ----

local function addSettings()
	local lib = LibHarvensAddonSettings
	local panel = lib and lib:AddAddon(NAME)
	if not panel then
		return
	end
	local function tick(label, tooltip, key)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = C.DEFAULTS[key],
			getFunction = function()
				return C.saved[key]
			end,
			setFunction = function(value)
				if key == "show" then
					C:SetShow(value and true or false)
					return
				end
				C.saved[key] = value and true or false
				C:Wake()
			end,
		}
	end
	local roles = { { name = "Work it out" }, { name = "Tank", data = "tank" }, { name = "Damage", data = "damage" }, { name = "Healer", data = "healer" } }
	panel:AddSettings({
		tick("Better gear", "Companion gear in your bag that beats what the companion with you is wearing.", "gear"),
		tick("Empty ability slots", "Slots on the companion's bar that are open and empty, when there is something unlocked to put in them.", "slots"),
		tick("Quests", "A quest of the companion's in your journal, or one they may have for you.", "quests"),
		tick("Card on screen", "Shows how the three stand, for a few seconds: green when all is well, orange when there is something to do. It comes when a companion first arrives and when there is something new.", "show"),
		{
			type = lib.ST_DROPDOWN,
			label = "Role of the companion with you",
			tooltip = "Decides which traits are worth a look. It is worked out from gear and abilities; choose it yourself if that is wrong. Each companion has their own.",
			items = roles,
			default = roles[1].name,
			getFunction = function()
				local role = HasActiveCompanion() and C.saved.roles[GetActiveCompanionDefId()]
				for _, choice in ipairs(roles) do
					if choice.data == role then
						return choice.name
					end
				end
				return roles[1].name
			end,
			setFunction = function(_, name)
				for _, choice in ipairs(roles) do
					if choice.name == name then
						C:SetRole(choice.data)
					end
				end
			end,
		},
	})
end

-- ---- start ----

local function watchScene(scene)
	if scene then
		scene:RegisterCallback("StateChange", function(_, newState)
			if newState == SCENE_SHOWN then
				C:Resume()
			end
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	CompanionCheckSaved = C.Sane(CompanionCheckSaved)
	C.saved, C.told, C.tries, C.pending = CompanionCheckSaved, {}, 0, false
	C.carded = {}
	build()

	local function wake()
		C:Wake()
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, wake)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMPANION_ACTIVATED, wake)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMPANION_SKILLS_FULL_UPDATE, wake)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, slot)
		if bag == BAG_BACKPACK and isForCompanion(slot) and HasActiveCompanion() then
			wake()
		end
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOTBAR_SLOT_UPDATED, function(_, _, bar, justUnlocked)
		if bar == HOTBAR_CATEGORY_COMPANION and justUnlocked then
			wake()
		end
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMPANION_RAPPORT_UPDATE, function()
		if GetActiveCompanionRapportLevel() ~= C.rapport then
			wake()
		end
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		if inCombat then
			hideCard()
		else
			C:Resume()
		end
	end)
	watchScene(HUD_SCENE)
	watchScene(HUD_UI_SCENE)

	SLASH_COMMANDS["/companioncheck"] = C.Command
	SLASH_COMMANDS["/cc"] = C.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
