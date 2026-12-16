-- AutoGlyph: puts the best glyph in your bag on what you are wearing.
--
-- Each character chooses a goal for each kind of item: armour, jewellery, the front bar's weapon
-- and the back bar's. When a glyph of that kind turns up in your bag and it is stronger than the one on a piece
-- you are wearing, it is applied, and you are told. Nothing happens until a goal is chosen.
--
-- It works one glyph at a time, out of combat and with no menu open, and checks that each one
-- landed before starting the next. A glyph you have locked, or one a crafting writ is asking for,
-- is never used.

AutoGlyph = AutoGlyph or {}
local A = AutoGlyph
local NAME = "AutoGlyph"

A.SETTLE_MS = 1500 -- how long the bag must be quiet before it looks
A.WAIT_MS = 3000 -- how long it gives the game to apply a glyph
A.MAX_FAILURES = 2 -- tries that did nothing before it stops for now
A.NONE = "none"
A.LEAVE = "Leave alone"
A.DEFAULTS = { auto = true, replace = false }

-- The kinds of item that have a goal, in the order they are shown.
A.GROUPS = {
	{ key = "armour", label = "Armour", list = "armour", words = { "armour", "armor" } },
	{ key = "jewellery", label = "Jewellery", list = "jewellery", words = { "jewellery", "jewelry", "jewels" } },
	{ key = "front", label = "Front bar weapon", short = "Front bar", list = "weapon", words = { "front" } },
	{ key = "back", label = "Back bar weapon", short = "Back bar", list = "weapon", words = { "back" } },
}

-- The goals for each. `category` is the end of the game's own name for that kind of enchantment
-- (ENCHANTMENT_SEARCH_CATEGORY_...); a goal whose name this game does not have is not offered.
A.GOALS = {
	armour = {
		{ key = "magicka", name = "Max Magicka", category = "MAGICKA" },
		{ key = "health", name = "Max Health", category = "HEALTH" },
		{ key = "stamina", name = "Max Stamina", category = "STAMINA" },
		{ key = "prismatic", name = "Magicka, Health and Stamina", category = "PRISMATIC_DEFENSE" },
	},
	jewellery = {
		{ key = "magrec", name = "Magicka Recovery", category = "MAGICKA_REGEN" },
		{ key = "stamrec", name = "Stamina Recovery", category = "STAMINA_REGEN" },
		{ key = "healthrec", name = "Health Recovery", category = "HEALTH_REGEN" },
		{ key = "allrec", name = "Magicka, Health and Stamina Recovery", category = "PRISMATIC_REGEN" },
		{ key = "magical", name = "Weapon and Spell Damage (Magical Harm)", category = "INCREASE_SPELL_DAMAGE" },
		{ key = "physical", name = "Weapon and Spell Damage (Physical Harm)", category = "INCREASE_PHYSICAL_DAMAGE" },
		{ key = "magcost", name = "Lower Magicka costs", category = "REDUCE_SPELL_COST" },
		{ key = "stamcost", name = "Lower Stamina costs", category = "REDUCE_FEAT_COST" },
		{ key = "block", name = "Lower block cost (Shielding)", category = "REDUCE_BLOCK_AND_BASH" },
		{ key = "bash", name = "Bash damage (Bashing)", category = "INCREASE_BASH_DAMAGE" },
		{ key = "potions", name = "Stronger potions", category = "INCREASE_POTION_EFFECTIVENESS" },
		{ key = "cooldown", name = "Shorter potion cooldown", category = "REDUCE_POTION_COOLDOWN" },
		{ key = "physres", name = "Less physical damage taken", category = "DECREASE_PHYSICAL_DAMAGE" },
		{ key = "spellres", name = "Less spell damage taken", category = "DECREASE_SPELL_DAMAGE" },
		{ key = "flameres", name = "Flame Resistance", category = "FIRE_RESISTANT" },
		{ key = "frostres", name = "Frost Resistance", category = "FROST_RESISTANT" },
		{ key = "shockres", name = "Shock Resistance", category = "SHOCK_RESISTANT" },
		{ key = "poisonres", name = "Poison Resistance", category = "POISON_RESISTANT" },
		{ key = "diseaseres", name = "Disease Resistance", category = "DISEASE_RESISTANT" },
	},
	weapon = {
		{ key = "flame", name = "Flame damage", category = "FIERY_WEAPON" },
		{ key = "frost", name = "Frost damage", category = "FROZEN_WEAPON" },
		{ key = "shock", name = "Shock damage", category = "CHARGED_WEAPON" },
		{ key = "poison", name = "Poison damage", category = "POISONED_WEAPON" },
		{ key = "disease", name = "Disease damage (Foulness)", category = "BEFOULED_WEAPON" },
		{ key = "oblivion", name = "Oblivion damage (Decrease Health)", category = "DAMAGE_HEALTH" },
		{ key = "damage", name = "Weapon and Spell Damage", category = "BERSERKER" },
		{ key = "absorbhealth", name = "Absorb Health", category = "ABSORB_HEALTH" },
		{ key = "absorbmagicka", name = "Absorb Magicka", category = "ABSORB_MAGICKA" },
		{ key = "absorbstamina", name = "Absorb Stamina", category = "ABSORB_STAMINA" },
		{ key = "hardening", name = "Damage shield (Hardening)", category = "DAMAGE_SHIELD" },
		{ key = "crushing", name = "Lower the enemy's armour (Crushing)", category = "REDUCE_ARMOR" },
		{ key = "weakening", name = "Lower the enemy's damage (Weakening)", category = "REDUCE_POWER" },
		{ key = "onslaught", name = "Prismatic Onslaught", category = "PRISMATIC_ONSLAUGHT" },
	},
}

-- What you can wear that takes a glyph, biggest pieces first: when a glyph would help two pieces
-- equally, the earlier one gets it. An off hand holding a shield counts as armour.
A.SLOTS = {
	{ id = "EQUIP_SLOT_CHEST", name = "chest", group = "armour" },
	{ id = "EQUIP_SLOT_HEAD", name = "head", group = "armour" },
	{ id = "EQUIP_SLOT_LEGS", name = "legs", group = "armour" },
	{ id = "EQUIP_SLOT_SHOULDERS", name = "shoulders", group = "armour" },
	{ id = "EQUIP_SLOT_FEET", name = "feet", group = "armour" },
	{ id = "EQUIP_SLOT_HAND", name = "hands", group = "armour" },
	{ id = "EQUIP_SLOT_WAIST", name = "belt", group = "armour" },
	{ id = "EQUIP_SLOT_NECK", name = "necklace", group = "jewellery" },
	{ id = "EQUIP_SLOT_RING1", name = "first ring", group = "jewellery" },
	{ id = "EQUIP_SLOT_RING2", name = "second ring", group = "jewellery" },
	{ id = "EQUIP_SLOT_MAIN_HAND", name = "front bar weapon", group = "front" },
	{ id = "EQUIP_SLOT_OFF_HAND", name = "front bar off hand", group = "front", shield = "front bar shield" },
	{ id = "EQUIP_SLOT_BACKUP_MAIN", name = "back bar weapon", group = "back" },
	{ id = "EQUIP_SLOT_BACKUP_OFF", name = "back bar off hand", group = "back", shield = "back bar shield" },
}

local HELP = "AutoGlyph: /ag armour magicka, /ag jewellery magrec, /ag front flame, /ag back damage "
	.. "(a kind of item alone lists its goals; none leaves it alone), /ag check (what it would do), /ag look (what it reads on each piece), "
	.. "/ag now (do it now), /ag auto (automatic on or off), /ag replace (may it replace a glyph of another kind)."

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

-- ---- goals ----

local function groupOf(key)
	for _, group in ipairs(A.GROUPS) do
		if group.key == key then
			return group
		end
	end
end

-- The goals this game knows for a kind of item, each with the game's number for it.
function A.Offered(groupKey)
	local group = groupOf(groupKey)
	local offered = {}
	for _, goal in ipairs(group and A.GOALS[group.list] or {}) do
		local category = _G["ENCHANTMENT_SEARCH_CATEGORY_" .. goal.category]
		if category ~= nil then
			offered[#offered + 1] = { key = goal.key, name = goal.name, category = category }
		end
	end
	return offered
end

-- The goal chosen for a kind of item, or nil when it is left alone.
function A.Goal(groupKey)
	local chosen = A.saved and A.saved.goals[groupKey]
	for _, goal in ipairs(A.Offered(groupKey)) do
		if goal.key == chosen then
			return goal
		end
	end
end

local function hasGoals()
	for _, group in ipairs(A.GROUPS) do
		if A.Goal(group.key) then
			return true
		end
	end
	return false
end

-- A name for a kind of enchantment, for saying what a piece has now.
local function kindName(category)
	if category == nil then
		return "another kind"
	end
	for _, list in pairs(A.GOALS) do
		for _, goal in ipairs(list) do
			if _G["ENCHANTMENT_SEARCH_CATEGORY_" .. goal.category] == category then
				return goal.name
			end
		end
	end
	return "another kind"
end

function A.Sane(saved)
	local out = { auto = A.DEFAULTS.auto, replace = A.DEFAULTS.replace, goals = {} }
	if type(saved) == "table" then
		if type(saved.auto) == "boolean" then
			out.auto = saved.auto
		end
		if type(saved.replace) == "boolean" then
			out.replace = saved.replace
		end
	end
	local goals = type(saved) == "table" and type(saved.goals) == "table" and saved.goals or {}
	for _, group in ipairs(A.GROUPS) do
		out.goals[group.key] = A.NONE
		for _, goal in ipairs(A.Offered(group.key)) do
			if goal.key == goals[group.key] then
				out.goals[group.key] = goal.key
			end
		end
	end
	return out
end

-- What the game kept, with this character's own goals and switches made whole. Each character
-- has its own, since a healer and a tank want different glyphs; a new one starts with nothing
-- chosen. Returns the table for the game to keep and this character's part of it.
function A.Load(kept)
	local characters = type(kept) == "table" and type(kept.characters) == "table" and kept.characters or {}
	local id = GetCurrentCharacterId and GetCurrentCharacterId() or nil
	if type(id) ~= "string" or id == "" then
		id = "all"
	end
	characters[id] = A.Sane(characters[id])
	return { characters = characters }, characters[id]
end

-- ---- reading the game ----

-- The first number in the game's wording of an enchantment ("Adds 868 Maximum Magicka."), which
-- is how strong it is. The game colours its numbers, and a colour code is made of digits too.
function A.Number(text)
	if type(text) ~= "string" then
		return nil
	end
	local plain = string.gsub(string.gsub(text, "|c%x%x%x%x%x%x", ""), "|r", "")
	local found = string.match(plain, "%d[%d,]*%.?%d*")
	if not found then
		return nil
	end
	return tonumber((string.gsub(found, ",", "")))
end

-- What an item's link says about its enchantment: whether it has one, of what kind, how strong.
function A.Enchant(link)
	if type(link) ~= "string" or link == "" then
		return { has = false }
	end
	local id = 0
	if GetItemLinkFinalEnchantId then
		id = GetItemLinkFinalEnchantId(link) or 0
	else
		id = GetItemLinkAppliedEnchantId and GetItemLinkAppliedEnchantId(link) or 0
		if id == 0 and GetItemLinkDefaultEnchantId then
			id = GetItemLinkDefaultEnchantId(link) or 0
		end
	end
	local _, _, description = GetItemLinkEnchantInfo(link)
	local kind = id ~= 0 and GetEnchantSearchCategoryType(id) or nil
	if kind == ENCHANTMENT_SEARCH_CATEGORY_NONE or kind == ENCHANTMENT_SEARCH_CATEGORY_INVALID then
		kind = nil
	end
	return {
		has = id ~= 0 or (description ~= nil and description ~= ""),
		kind = kind,
		value = A.Number(description),
	}
end

local function isGlyph(itemType)
	return itemType ~= nil
		and (itemType == ITEMTYPE_GLYPH_ARMOR or itemType == ITEMTYPE_GLYPH_JEWELRY or itemType == ITEMTYPE_GLYPH_WEAPON)
end

-- Is a crafting writ asking for this very item? Then it is not ours to use.
local function wantedByWrit(slot)
	if not (DoesItemFulfillJournalQuestCondition and GetJournalQuestType and QUEST_TYPE_CRAFTING) then
		return false
	end
	for quest = 1, MAX_JOURNAL_QUESTS or 25 do
		if (not IsValidQuestIndex or IsValidQuestIndex(quest)) and GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then
			for step = 1, GetJournalQuestNumSteps(quest) do
				for condition = 1, GetJournalQuestNumConditions(quest, step) do
					if DoesItemFulfillJournalQuestCondition(BAG_BACKPACK, slot, quest, step, condition) then
						return true
					end
				end
			end
		end
	end
	return false
end

-- The glyphs in the bag that may be used, and how many stacks of glyphs there are in all.
local function glyphs()
	local list, all = {}, 0
	for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
		if isGlyph(GetItemType(BAG_BACKPACK, slot)) then
			all = all + 1
			local locked = IsItemPlayerLocked ~= nil and IsItemPlayerLocked(BAG_BACKPACK, slot)
			if not locked and not wantedByWrit(slot) then
				list[#list + 1] = {
					slot = slot,
					count = GetSlotStackSize and GetSlotStackSize(BAG_BACKPACK, slot) or 1,
					link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_BRACKETS),
				}
			end
		end
	end
	return list, all
end

-- The worn pieces that have a goal, with what is on each now.
local function pieces()
	local list = {}
	for order, def in ipairs(A.SLOTS) do
		local slot = _G[def.id]
		local link = slot ~= nil and GetItemLink(BAG_WORN, slot, LINK_STYLE_BRACKETS) or ""
		if link ~= "" and (IsItemEnchantable == nil or IsItemEnchantable(BAG_WORN, slot)) then
			local group, name = def.group, def.name
			if def.shield and GetItemType(BAG_WORN, slot) == ITEMTYPE_ARMOR then
				group, name = "armour", def.shield
			end
			local goal = A.Goal(group)
			if goal then
				list[#list + 1] = { slot = slot, order = order, name = name, goal = goal, now = A.Enchant(link) }
			end
		end
	end
	return list
end

-- What a glyph would be on a piece: its strength there, or nil when it does not fit, is not the
-- goal's kind, or cannot be read.
local function onPiece(piece, glyph)
	if not CanItemTakeEnchantment(BAG_WORN, piece.slot, BAG_BACKPACK, glyph.slot) then
		return nil
	end
	local after = A.Enchant(GetEnchantedItemResultingItemLink(BAG_WORN, piece.slot, BAG_BACKPACK, glyph.slot, LINK_STYLE_BRACKETS))
	if after.kind ~= piece.goal.category then
		return nil
	end
	return after.value
end

-- ---- deciding ----

-- Everything it would do, in order, and what it cannot put right.
--   actions: { slot, name, glyphSlot, glyph (link), goal, value, was, kindWas, key }
--   offGoal: pieces with another kind of glyph, where a glyph in the bag would fit but replacing
--            is not allowed
--   lacking: pieces with no glyph or another kind, and nothing in the bag for them
-- `refused` holds the pairs the game would not apply this session; they are not tried again.
function A.Plan(refused)
	refused = refused or {}
	local list, bag = pieces(), glyphs()
	local values = {}
	for p, piece in ipairs(list) do
		values[p] = {}
		for g, glyph in ipairs(bag) do
			values[p][g] = onPiece(piece, glyph)
		end
	end

	local plan = { actions = {}, offGoal = {}, lacking = {} }
	local allowReplace = A.saved.replace
	while true do
		local best
		for p, piece in ipairs(list) do
			local now = piece.now
			local same = now.kind == piece.goal.category
			local mayTouch = same or not now.has or allowReplace
			-- A glyph of the goal's kind whose strength cannot be read is never judged.
			if mayTouch and not (same and now.value == nil) then
				local base = same and now.value or 0
				for g, glyph in ipairs(bag) do
					local value = values[p][g]
					local key = piece.slot .. ":" .. glyph.link
					if value and glyph.count > 0 and value > base and not refused[key] then
						local gain = value - base
						if not best or gain > best.gain or (gain == best.gain and piece.order < best.piece.order) then
							best = { piece = piece, glyph = glyph, gain = gain, value = value, key = key }
						end
					end
				end
			end
		end
		if not best then
			break
		end
		local piece, now = best.piece, best.piece.now
		plan.actions[#plan.actions + 1] = {
			slot = piece.slot,
			name = piece.name,
			glyphSlot = best.glyph.slot,
			glyph = best.glyph.link,
			goal = piece.goal,
			value = best.value,
			was = now.kind == piece.goal.category and now.value or nil,
			kindWas = now.kind,
			had = now.has,
			key = best.key,
		}
		best.glyph.count = best.glyph.count - 1
		piece.now = { has = true, kind = piece.goal.category, value = best.value }
	end

	for p, piece in ipairs(list) do
		local now = piece.now
		if now.kind ~= piece.goal.category then
			local fixable = false
			for g, glyph in ipairs(bag) do
				if values[p][g] and glyph.count > 0 then
					fixable = true
				end
			end
			if fixable and now.has and not allowReplace then
				plan.offGoal[#plan.offGoal + 1] = piece
			else
				plan.lacking[#plan.lacking + 1] = piece
			end
		end
	end
	return plan
end

local function status()
	local parts = { "AutoGlyph is " .. (A.saved.auto and "automatic" or "not automatic") .. "." }
	for _, group in ipairs(A.GROUPS) do
		local goal = A.Goal(group.key)
		parts[#parts + 1] = (group.short or group.label) .. ": " .. (goal and goal.name or "leave alone") .. "."
	end
	return table.concat(parts, " ")
end

local function describe(piece)
	local now = piece.now
	return piece.name .. " (" .. (now.has and kindName(now.kind) or "no glyph") .. ")"
end

-- What it would do and what it cannot, in lines for chat. It changes nothing.
function A.Report()
	local lines = { status() }
	if not hasGoals() then
		lines[#lines + 1] = "No goal is chosen, so nothing will be changed. Choose one in the settings, or in chat: "
			.. "/ag armour magicka. /ag armour alone lists the goals."
		return lines
	end
	if A.private then
		lines[#lines + 1] = "The game does not let add-ons apply glyphs here, so this is a list for you to do by hand."
	end
	local plan = A.Plan()
	for _, action in ipairs(plan.actions) do
		local was = action.was and (", now " .. action.was)
			or (action.had and (", replacing " .. kindName(action.kindWas)) or ", none now")
		lines[#lines + 1] = "Would put " .. action.glyph .. " on your " .. action.name .. ": "
			.. action.goal.name .. " " .. action.value .. was .. "."
	end
	if #plan.offGoal > 0 then
		local names = {}
		for _, piece in ipairs(plan.offGoal) do
			names[#names + 1] = describe(piece)
		end
		lines[#lines + 1] = "A glyph in your bag would fit, but these have another kind and are kept: "
			.. table.concat(names, ", ") .. ". /ag replace lets them be replaced."
	end
	if #plan.lacking > 0 then
		local names = {}
		for _, piece in ipairs(plan.lacking) do
			names[#names + 1] = describe(piece)
		end
		lines[#lines + 1] = "Off the goal, with nothing in your bag for them: " .. table.concat(names, ", ") .. "."
	end
	if #lines == 1 then
		lines[#lines + 1] = "Nothing to do: what you are wearing is as good as your bag allows."
	end
	return lines
end

-- What it reads on each piece that has a goal, for when something looks wrong. It changes nothing.
function A.Look()
	local lines = {}
	for _, piece in ipairs(pieces()) do
		local now = piece.now
		local what = "no glyph"
		if now.has then
			what = kindName(now.kind) .. (now.value and now.kind and (" " .. now.value) or "")
		end
		lines[#lines + 1] = piece.name .. ": " .. what
	end
	if #lines == 0 then
		lines[1] = "Nothing you are wearing has a goal."
	end
	local usable, all = glyphs()
	lines[#lines + 1] = "Glyphs it may use: " .. #usable .. " of " .. all
		.. " in your bag (locked ones and ones for a writ are kept)."
	return lines
end

-- ---- doing ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

-- Only out of a fight, alive, and with no menu open.
function A:Allowed()
	if IsUnitInCombat and IsUnitInCombat("player") then
		return false
	end
	if IsUnitDead and IsUnitDead("player") then
		return false
	end
	if (HUD_SCENE or HUD_UI_SCENE) and not (showing(HUD_SCENE) or showing(HUD_UI_SCENE)) then
		return false
	end
	return true
end

-- Something changed: look again once things have been quiet for a moment.
function A:Wake()
	if not (self.saved.auto or self.forced) or not hasGoals() then
		return
	end
	if not self:Allowed() then
		self.pending = true
		return
	end
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Check", self.SETTLE_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Check")
		A:Step()
	end)
end

-- The moment became right again (the fight ended, the menu closed).
function A:Resume()
	if self.pending then
		self.pending = false
		self:Wake()
	end
end

-- Applies the next glyph, if there is one and this is the moment for it.
function A:Step()
	if self.waiting then
		return
	end
	if not (self.saved.auto or self.forced) then
		return
	end
	if not self:Allowed() then
		self.pending = true
		return
	end
	if self.private then
		if not self.toldPrivate then
			self.toldPrivate = true
			say("AutoGlyph: the game does not let add-ons apply glyphs here. /ag check lists what would help.")
		end
		self.forced = false
		return
	end
	if self.stopped then
		return
	end
	local action = A.Plan(self.refused).actions[1]
	if not action then
		self.forced = false
		return
	end
	self.waiting = action
	if IsProtectedFunction and IsProtectedFunction("EnchantItem") and CallSecureProtected then
		CallSecureProtected("EnchantItem", BAG_WORN, action.slot, BAG_BACKPACK, action.glyphSlot)
	else
		EnchantItem(BAG_WORN, action.slot, BAG_BACKPACK, action.glyphSlot)
	end
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Wait", self.WAIT_MS, function()
		A:Landed(true)
	end)
end

-- Did the glyph it applied land? Called when what you wear changes, and once more when time is up.
function A:Landed(timeUp)
	local action = self.waiting
	if not action then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Wait")
		return
	end
	local now = A.Enchant(GetItemLink(BAG_WORN, action.slot, LINK_STYLE_BRACKETS))
	local landed = now.kind == action.goal.category and now.value ~= nil and (action.was == nil or now.value > action.was)
	if not landed and not timeUp then
		return
	end
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Wait")
	self.waiting = nil
	if landed then
		self.failures = 0
		local was = action.was and (", was " .. action.was)
			or (action.had and (", replacing " .. kindName(action.kindWas)) or "")
		local text = "AutoGlyph: " .. action.glyph .. " is now on your " .. action.name .. " ("
			.. action.goal.name .. " " .. now.value .. was .. ")."
		say(text)
		if ZO_Alert and UI_ALERT_CATEGORY_ALERT then
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
		end
	else
		self.refused[action.key] = true
		self.failures = self.failures + 1
		say("AutoGlyph could not put " .. action.glyph .. " on your " .. action.name .. ".")
		if self.failures >= self.MAX_FAILURES then
			self.stopped = true
			self.forced = false
			say("AutoGlyph has stopped trying for now: the game may not let add-ons apply glyphs here. "
				.. "/ag check still lists what would help, and /ag now tries again.")
			return
		end
	end
	self:Wake()
end

-- Do it now, whether or not it is automatic, and forget what failed before.
function A:Now()
	self.stopped, self.failures, self.refused, self.toldPrivate = false, 0, {}, false
	if not hasGoals() then
		say("AutoGlyph: no goal is chosen yet. /ag armour magicka sets one; /ag armour alone lists them.")
		return
	end
	self.forced = true
	if self:Allowed() then
		self:Step()
	else
		self.pending = true
		say("AutoGlyph will do it as soon as you are out of the fight and the menus.")
	end
end

-- ---- chat ----

local function listGoals(group)
	local keys = { A.NONE }
	for _, goal in ipairs(A.Offered(group.key)) do
		keys[#keys + 1] = goal.key
	end
	local goal = A.Goal(group.key)
	say(group.label .. " goals: " .. table.concat(keys, ", ") .. ". Now: " .. (goal and goal.name or "leave alone") .. ".")
end

function A:SetGoal(groupKey, key)
	self.saved.goals[groupKey] = key
	self.stopped, self.failures = false, 0
	self:Wake()
end

function A.Command(text)
	local word, rest = string.match(string.lower(text or ""), "^%s*(%a+)%s*(%a*)")
	local saved = A.saved
	for _, group in ipairs(A.GROUPS) do
		for _, w in ipairs(group.words) do
			if word == w then
				if rest == A.NONE or rest == "off" then
					A:SetGoal(group.key, A.NONE)
					say("AutoGlyph: " .. string.lower(group.label) .. " is left alone.")
					return
				end
				for _, goal in ipairs(A.Offered(group.key)) do
					if goal.key == rest then
						A:SetGoal(group.key, goal.key)
						say("AutoGlyph: " .. string.lower(group.label) .. " goal is " .. goal.name .. ".")
						return
					end
				end
				listGoals(group)
				return
			end
		end
	end
	if word == "check" then
		for _, line in ipairs(A.Report()) do
			say(line)
		end
	elseif word == "look" then
		for _, line in ipairs(A.Look()) do
			say(line)
		end
	elseif word == "now" then
		A:Now()
	elseif word == "auto" then
		saved.auto = not saved.auto
		say(saved.auto and "AutoGlyph: glyphs are applied automatically." or "AutoGlyph: nothing is applied until you say /ag now.")
		A:Wake()
	elseif word == "replace" then
		saved.replace = not saved.replace
		say(saved.replace and "AutoGlyph: a glyph of another kind may be replaced by one that meets your goal."
			or "AutoGlyph: a glyph of another kind is kept.")
		A:Wake()
	else
		say(HELP)
		say(status())
	end
end

-- ---- the settings menu, when the settings library is installed ----

local function addSettings()
	local lib = LibHarvensAddonSettings
	if not lib then
		return
	end
	local panel = lib:AddAddon(NAME)
	if not panel then
		return
	end
	local function goalList(group, tooltip)
		local items = { { name = A.LEAVE, data = A.NONE } }
		for _, goal in ipairs(A.Offered(group.key)) do
			items[#items + 1] = { name = goal.name, data = goal.key }
		end
		return {
			type = lib.ST_DROPDOWN,
			label = group.label,
			tooltip = tooltip,
			items = items,
			default = A.LEAVE,
			getFunction = function()
				local goal = A.Goal(group.key)
				return goal and goal.name or A.LEAVE
			end,
			setFunction = function(_, name, item)
				local key = item and item.data
				if not key then
					for _, candidate in ipairs(items) do
						if candidate.name == name then
							key = candidate.data
						end
					end
				end
				A:SetGoal(group.key, key or A.NONE)
			end,
		}
	end
	local function tick(label, tooltip, key)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = A.DEFAULTS[key],
			getFunction = function()
				return A.saved[key]
			end,
			setFunction = function(value)
				A.saved[key] = value and true or false
				A:Wake()
			end,
		}
	end
	panel:AddSettings({
		tick(
			"Apply glyphs automatically",
			"When a better glyph for a goal is in your bag, it is applied once you are out of combat and the menus. Off: only when you press Apply now.",
			"auto"
		),
		goalList(A.GROUPS[1], "What this character wants from the glyphs on its armour. A shield counts as armour. Each character has its own goals."),
		goalList(A.GROUPS[2], "What you want from the glyphs on your necklace and rings."),
		goalList(A.GROUPS[3], "What you want from the glyph on your front bar's weapons."),
		goalList(A.GROUPS[4], "What you want from the glyph on your back bar's weapons."),
		tick(
			"Replace other kinds",
			"Off: a piece that has a glyph of another kind keeps it. On: it is replaced by one that meets your goal. The old glyph is lost either way.",
			"replace"
		),
		{
			type = lib.ST_BUTTON,
			label = "Apply now",
			buttonText = "Apply now",
			tooltip = "Applies what it can as soon as you close the menus, and tries again anything that failed.",
			clickHandler = function()
				A:Now()
			end,
		},
	})
end

-- ---- start ----

local function watchScene(scene)
	if scene then
		scene:RegisterCallback("StateChange", function(_, newState)
			if newState == SCENE_SHOWN then
				A:Resume()
			end
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	AutoGlyphSaved, A.saved = A.Load(AutoGlyphSaved)
	A.refused, A.failures, A.stopped, A.forced, A.pending, A.waiting = {}, 0, false, false, false, nil
	A.private = IsPrivateFunction ~= nil and IsPrivateFunction("EnchantItem") or false
	A.toldPrivate = false

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, _, _, _, reason)
		if bag ~= BAG_BACKPACK and bag ~= BAG_WORN then
			return
		end
		if reason ~= nil and INVENTORY_UPDATE_REASON_DEFAULT ~= nil and reason ~= INVENTORY_UPDATE_REASON_DEFAULT then
			return
		end
		if A.waiting then
			if bag == BAG_WORN then
				A:Landed(false)
			end
			return
		end
		A:Wake()
	end)
	if EVENT_MANAGER.AddFilterForEvent and REGISTER_FILTER_INVENTORY_UPDATE_REASON and INVENTORY_UPDATE_REASON_DEFAULT then
		EVENT_MANAGER:AddFilterForEvent(
			NAME,
			EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
			REGISTER_FILTER_INVENTORY_UPDATE_REASON,
			INVENTORY_UPDATE_REASON_DEFAULT
		)
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		A:Wake()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		if not inCombat then
			A:Resume()
		end
	end)
	if EVENT_PLAYER_ALIVE then
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, function()
			A:Resume()
		end)
	end
	watchScene(HUD_SCENE)
	watchScene(HUD_UI_SCENE)

	SLASH_COMMANDS["/autoglyph"] = A.Command
	SLASH_COMMANDS["/ag"] = A.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
