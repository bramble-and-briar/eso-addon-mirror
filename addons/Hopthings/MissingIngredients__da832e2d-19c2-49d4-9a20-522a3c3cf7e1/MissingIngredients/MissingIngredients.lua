-- MissingIngredients: a short list of what your quests want that you do not have.
--
-- When a quest step asks you to craft or acquire something (a daily writ, mostly), the list
-- shows the ingredients you are short of. Pick one up, or find it in your craft bag or bank,
-- and it comes off; with nothing missing there is no window at all.
--
--   * Food and drink: each ingredient of the recipe, with how many you have of how many it
--     needs. A recipe you do not know is named instead, so you can go and find it.
--   * Glyphs: the three runes.
--   * Equipment: the material. The quest names it only by a tier number; which item that is,
--     and how much a piece takes, the game says only at the crafting station, so both are
--     learned there and remembered, and until then it is not listed. Each piece also takes a style
--     stone. A daily writ takes any style you know, so a stone is listed only when you hold too
--     few that you can use, and by name ("Manganese"). Which styles you know is learned at the
--     station too; until then it is "Any style stone", and only with too few of every kind.
--   * Master writs for equipment: as well, the stone of the style it names, the trait's gem,
--     and "Style: Daedric" when you were seen at the station not to know that style.
--   * Anything else (something to acquire, a potion to make): the item, with the quest's count.
--
-- Change it from Settings > Add-ons (needs LibHarvensAddonSettings) or in chat:
--   /mi left 40   /mi right   /mi up 10   /mi down   /mi size 27   /mi width 360
--   /mi bank   /mi combat   /mi look   /mi reset

local NAME = "MissingIngredients"

local M = {
	DEFAULTS = {
		x = 40, -- of its top left corner, from the top left of the screen, in UI units
		y = 260,
		size = 22, -- text size: 18, 22 or 27
		width = 300,
		bank = true, -- what is in the bank counts as had
		combat = true, -- hide it in a fight
	},
	SIZES = { 18, 22, 27 },
	FONTS = { [18] = "ZoFontGamepad18", [22] = "ZoFontGamepad22", [27] = "ZoFontGamepad27" },
	BOLD_FONTS = { [18] = "ZoFontGamepadBold18", [22] = "ZoFontGamepadBold22", [27] = "ZoFontGamepadBold27" },
	SIZE_NAMES = { [18] = "Small", [22] = "Medium", [27] = "Large" },
	MIN_WIDTH = 200,
	MAX_WIDTH = 500,
	MAX_ROWS = 8,
	LOOK_STONES = 6, -- style stones named for each piece by /mi look
	MAX_CRAFT_BAG = 5000, -- kinds of thing looked at in the craft bag, so a walk of it must end
	PAD = 8, -- around the text
	STRIPE = 3, -- the coloured edge on the left
	ROW_GAP = 6, -- a row is this much taller than its text
	STEP = 20, -- how far "/mi left" moves it without a number
	SCAN_MS = 500, -- how long after a change it looks again
	PREVIEW_MS = 4000,
	HEADING = "Missing Ingredients",
	COLOURS = {
		back = { 0, 0, 0, 0.5 },
		stripe = { 1, 0.55, 0.15, 1 },
		heading = { 0.75, 0.75, 0.75, 1 },
		item = { 1, 1, 1, 1 },
		recipe = { 1, 0.55, 0.15, 1 },
		more = { 0.75, 0.75, 0.75, 1 },
	},
	-- Shown for a few seconds when it is moved while nothing is missing.
	SAMPLE = {
		{ text = "Poultry  1/2", kind = "item" },
		{ text = "Iron Ingot", kind = "item" },
		{ text = "Recipe: Baked Apples", kind = "recipe" },
	},
	lines = {},
}
MissingIngredients = M

local function round(n)
	return math.floor(n + 0.5)
end

local function clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

-- ---- settings kept between sessions ----

local function nearestSize(n)
	local best = M.SIZES[1]
	for _, size in ipairs(M.SIZES) do
		if math.abs(size - n) < math.abs(best - n) then
			best = size
		end
	end
	return best
end

function M.Limit(saved)
	saved.size = nearestSize(saved.size)
	saved.width = clamp(round(saved.width), M.MIN_WIDTH, M.MAX_WIDTH)
	return saved
end

-- What was saved, made safe to use: anything missing or broken becomes the usual value.
function M.Sane(saved)
	local out = {}
	saved = type(saved) == "table" and saved or {}
	for key, usual in pairs(M.DEFAULTS) do
		-- Not "a and b or c": a switch saved as off must stay off.
		if type(saved[key]) == type(usual) then
			out[key] = saved[key]
		else
			out[key] = usual
		end
	end
	-- How much material each writ item takes, learned at the crafting station.
	out.amounts = {}
	if type(saved.amounts) == "table" then
		for key, amount in pairs(saved.amounts) do
			if type(key) == "string" and type(amount) == "number" and amount > 0 then
				out.amounts[key] = amount
			end
		end
	end
	-- Which item each material tier is, as "craft:tier", learned at the crafting station.
	out.materials = {}
	if type(saved.materials) == "table" then
		for key, itemId in pairs(saved.materials) do
			if type(key) == "string" and type(itemId) == "number" and itemId > 0 then
				out.materials[key] = itemId
			end
		end
	end
	-- Which gem gives each trait, learned when the game will say.
	out.traits = {}
	if type(saved.traits) == "table" then
		for trait, itemId in pairs(saved.traits) do
			if type(trait) == "number" and type(itemId) == "number" and itemId > 0 then
				out.traits[trait] = itemId
			end
		end
	end
	-- The style stones a character can use, as "character:craft" or "character:craft:piece".
	out.known = {}
	if type(saved.known) == "table" then
		for key, ids in pairs(saved.known) do
			if type(key) == "string" and type(ids) == "table" then
				local good = {}
				for _, id in ipairs(ids) do
					if type(id) == "number" and id > 0 then
						good[#good + 1] = id
					end
				end
				out.known[key] = #good > 0 and good or nil
			end
		end
	end
	-- Styles a character was seen not to know, as "character:style:piece".
	out.unknown = {}
	if type(saved.unknown) == "table" then
		for key, value in pairs(saved.unknown) do
			if type(key) == "string" and value == true then
				out.unknown[key] = true
			end
		end
	end
	return M.Limit(out)
end

-- ---- reading the game ----

-- A link the game will take for an item known only by its number.
function M.Link(itemId)
	return "|H1:item:" .. itemId .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
end

-- Words that stay small in the middle of an English name: "Essence of Health".
local SMALL = {}
for word in string.gmatch("a an and at by for from in of on or the to with", "%a+") do
	SMALL[word] = true
end

-- A name as it should read: "blessed thistle^n" is "Blessed Thistle". The game's own pattern
-- takes off the grammar marks after the "^". In English every word is then given a capital
-- but the little ones, whatever the game's pattern did; other languages have their own rules
-- and are left as the game wrote them. "" when there is no name.
function M.Proper(name)
	if name == nil or name == "" then
		return ""
	end
	if zo_strformat then
		name = zo_strformat(SI_TOOLTIP_ITEM_NAME or "<<C:1>>", name)
	else
		name = string.gsub(name, "%^.*$", "")
	end
	local language = GetCVar and GetCVar("language.2") or "en"
	if language == "en" then
		local first = true
		name = string.gsub(name, "%S+", function(word)
			local keep = SMALL[word] and not first
			first = false
			return keep and word or (string.gsub(word, "^%l", string.upper))
		end)
	end
	return name
end

-- An item's name, or nil if the game has no name for it: a number is no use to anyone, so
-- such a thing is not listed.
function M.Name(link)
	local name = M.Proper(GetItemLinkName and GetItemLinkName(link) or "")
	return name ~= "" and name or nil
end

-- For /mi look: the name, or a plain statement that there is none.
local function named(itemId)
	return M.Name(M.Link(itemId)) or "(no name)"
end

-- How many of everything you have, by item number: backpack and craft bag, and the bank unless
-- that is switched off. Counted slot by slot, so nothing rests on how a link is spelt.
function M.Stock()
	local counts = {}
	local function add(bag, slot)
		local id = GetItemId(bag, slot)
		if id and id ~= 0 then
			counts[id] = (counts[id] or 0) + (GetSlotStackSize(bag, slot) or 0)
		end
	end
	local function walk(bag)
		if bag then
			for slot = 0, (GetBagSize(bag) or 0) - 1 do
				add(bag, slot)
			end
		end
	end
	if not (GetBagSize and GetItemId and GetSlotStackSize) then
		return counts
	end
	walk(BAG_BACKPACK)
	if M.saved.bank then
		walk(BAG_BANK)
		walk(BAG_SUBSCRIBER_BANK)
	end
	-- The craft bag has no fixed slots: the game hands them out one after another.
	if BAG_VIRTUAL and GetNextVirtualBagSlotId then
		local slot, seen = GetNextVirtualBagSlotId(nil), 0
		while slot and seen < M.MAX_CRAFT_BAG do
			add(BAG_VIRTUAL, slot)
			slot, seen = GetNextVirtualBagSlotId(slot), seen + 1
		end
	end
	return counts
end

local function isSmithing(craft)
	return craft ~= nil
		and (
			craft == CRAFTING_TYPE_BLACKSMITHING
			or craft == CRAFTING_TYPE_CLOTHIER
			or craft == CRAFTING_TYPE_WOODWORKING
			or craft == CRAFTING_TYPE_JEWELRYCRAFTING
		)
end

-- Jewellery is made without a style; everything else smithed takes a style stone.
local function usesStyle(craft)
	if DoesSmithingTypeIgnoreStyleItems then
		return not DoesSmithingTypeIgnoreStyleItems(craft)
	end
	return craft ~= CRAFTING_TYPE_JEWELRYCRAFTING
end

-- How much of its material a writ's piece takes, the piece's pattern at this station, and
-- which item the material is. A writ names its material only by a tier number, which is not an
-- item; which item that is, and how much a piece takes, the game says only at the crafting
-- station (its patterns are numbered for the station you stand at). So both are read there and
-- remembered: nil when never seen. The pattern is nil away from the station.
function M.Amount(step)
	local tier = tostring(step.craft) .. ":" .. step.materialId
	local key, pattern, material
	if step.master then
		key = "t" .. tostring(step.templateId) .. ":" .. step.materialId
		if GetSmithingPatternInfoForItemSet and step.templateId then
			pattern, material = GetSmithingPatternInfoForItemSet(step.templateId, step.setId or 0, step.materialId, step.trait or 0)
		end
	else
		key = step.itemId .. ":" .. step.materialId
		if GetSmithingPatternInfoForItemId then
			pattern, material = GetSmithingPatternInfoForItemId(step.itemId, step.materialId, step.craft)
		end
	end
	if pattern and material and GetSmithingPatternMaterialItemInfo then
		local _, _, amount = GetSmithingPatternMaterialItemInfo(pattern, material)
		if type(amount) == "number" and amount > 0 then
			M.saved.amounts[key] = amount
		end
	end
	if pattern and material and GetSmithingPatternMaterialItemLink then
		local link = GetSmithingPatternMaterialItemLink(pattern, material, LINK_STYLE_DEFAULT)
		local id = link and link ~= "" and GetItemLinkItemId(link) or 0
		if id ~= 0 then
			M.saved.materials[tier] = id
		end
	end
	return M.saved.amounts[key], pattern, M.saved.materials[tier]
end

-- The gem that gives a trait, by item number: asked of the game when it will say, and
-- remembered for when it will not.
function M.TraitItem(trait)
	if GetSmithingTraitItemLink then
		-- The game lists its trait gems in the order of the traits, one on from the trait's number.
		local link = GetSmithingTraitItemLink(trait + 1, LINK_STYLE_DEFAULT)
		local id = link and link ~= "" and GetItemLinkItemId(link) or 0
		if id ~= 0 then
			M.saved.traits[trait] = id
		end
	end
	return M.saved.traits[trait]
end

-- The stone a style is made with, as a link and an item number; nil if the game will not say.
function M.StyleItem(style)
	if not (GetItemStyleMaterialLink and style and style > 0) then
		return nil
	end
	local link = GetItemStyleMaterialLink(style, LINK_STYLE_DEFAULT)
	local id = link and link ~= "" and GetItemLinkItemId(link) or 0
	if id ~= 0 then
		return link, id
	end
end

function M.StyleName(style)
	local name = M.Proper(GetItemStyleName and GetItemStyleName(style) or "")
	return name ~= "" and name or ("style " .. tostring(style))
end

-- Every style stone, as { style, id } in the game's own order, and apart from them the stone
-- that stands for any style; nil if the game will not say which items those are.
function M.StyleItems()
	if not M.styleItems then
		if not (GetNumValidItemStyles and GetValidItemStyleId) then
			return nil
		end
		local any = GetUniversalStyleId and GetUniversalStyleId() or 0
		local _, anyId = M.StyleItem(any)
		local items = {}
		for i = 1, GetNumValidItemStyles() do
			local style = GetValidItemStyleId(i)
			local _, id = M.StyleItem(style)
			if id and id ~= anyId then
				items[#items + 1] = { style = style, id = id }
			end
		end
		if #items == 0 and not anyId then
			return nil
		end
		M.styleItems, M.anyStone = items, anyId
	end
	return M.styleItems, M.anyStone
end

-- Whose knowledge of styles this is: what is saved is shared by every character.
function M.Character()
	return tostring(GetCurrentCharacterId and GetCurrentCharacterId() or "all")
end

-- The stones of the styles this character knows for a daily writ's piece, as item numbers; nil
-- when that has not been seen. The game says only at the station, so it is learned there: for
-- the piece itself, and, for pieces not seen yet, the styles known for all that station makes.
function M.Usable(step, pattern)
	local craft = M.Character() .. ":" .. tostring(step.craft)
	local piece = craft .. ":" .. step.itemId
	local items = M.StyleItems()
	if pattern and items and IsSmithingStyleKnown then
		local function learn(key, knows)
			local ids, seen = {}, {}
			for _, item in ipairs(items) do
				if not seen[item.id] and knows(item.style) then
					seen[item.id] = true
					ids[#ids + 1] = item.id
				end
			end
			M.saved.known[key] = #ids > 0 and ids or nil
		end
		learn(piece, function(style)
			return IsSmithingStyleKnown(style, pattern)
		end)
		if GetNumSmithingPatterns then
			local patterns = GetNumSmithingPatterns()
			learn(craft, function(style)
				for i = 1, patterns do
					if not IsSmithingStyleKnown(style, i) then
						return false
					end
				end
				return true
			end)
		end
	end
	return M.saved.known[piece] or M.saved.known[craft]
end

-- The stone to go and get when none you can use is left: your own people's style if you know
-- it (its stone is sold by any crafting merchant), or else the first style you know.
function M.StoneToGet(usable)
	local race = GetUnitRaceId and GetUnitRaceId("player") or 0
	if race >= 1 and race <= 9 then -- the first nine styles are the first nine races' own
		local _, own = M.StyleItem(race)
		for _, id in ipairs(usable) do
			if id == own then
				return id
			end
		end
	end
	return usable[1]
end

-- Shares the stones out among the pieces, one each, so that as many as can be are made: a
-- stone already given to one piece goes to another if the first can take a different one.
--   pieces: for each, the list of stones it can take. free: how many there are of each.
--   Returns which pieces got one (by place in the list) and how many of each stone went.
function M.Share(pieces, free)
	local holders, got, used = {}, {}, {}
	local function give(piece, tried)
		for _, id in ipairs(pieces[piece]) do
			if not tried[id] then
				tried[id] = true
				local held = holders[id] or {}
				holders[id] = held
				if #held < (free[id] or 0) then
					held[#held + 1] = piece
					return true
				end
				for i = 1, #held do
					if give(held[i], tried) then
						held[i] = piece
						return true
					end
				end
			end
		end
		return false
	end
	for piece = 1, #pieces do
		got[piece] = give(piece, {})
	end
	for id, held in pairs(holders) do
		used[id] = #held
	end
	return got, used
end

-- The three runes that make a glyph, or nil if you cannot read one of them yet.
function M.Runes(step)
	if step.craft ~= nil and step.craft == CRAFTING_TYPE_ENCHANTING and GetRunesForItemIdIfKnown then
		local potency, essence, aspect = GetRunesForItemIdIfKnown(step.itemId, step.materialId, step.quality)
		if potency and essence and aspect then
			return { potency, essence, aspect }
		end
	end
end

-- Every quest step that names an item, as the game reports it.
--   { quest, text, current, max, conditionType, itemId, materialId, craft, quality }
-- and for a master writ also: master = true, templateId, setId, trait, style.
function M.Steps()
	local steps = {}
	if not (GetQuestConditionItemInfo and GetJournalQuestConditionInfo and IsValidQuestIndex) then
		return steps
	end
	for quest = 1, MAX_JOURNAL_QUESTS or 25 do
		if IsValidQuestIndex(quest) then
			for step = 1, GetJournalQuestNumSteps(quest) do
				for condition = 1, GetJournalQuestNumConditions(quest, step) do
					local text, current, max, isFail, isComplete, _, isVisible, conditionType =
						GetJournalQuestConditionInfo(quest, step, condition)
					local itemId, materialId, craft, quality, templateId, setId, trait, style
					local master = false
					-- A master writ says what it wants through a function of its own.
					if
						conditionType ~= nil
						and conditionType == QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM
						and GetQuestConditionMasterWritInfo
					then
						itemId, materialId, craft, quality, templateId, setId, trait, style =
							GetQuestConditionMasterWritInfo(quest, step, condition)
						master = true
					else
						itemId, materialId, craft, quality = GetQuestConditionItemInfo(quest, step, condition)
					end
					itemId, materialId = itemId or 0, materialId or 0
					if not isFail and not isComplete and isVisible ~= false and (itemId ~= 0 or materialId ~= 0) then
						steps[#steps + 1] = {
							quest = GetJournalQuestName and GetJournalQuestName(quest) or "",
							text = text or "",
							current = current or 0,
							max = (max or 0) > 0 and max or 1,
							conditionType = conditionType,
							itemId = itemId,
							materialId = materialId,
							craft = craft,
							quality = quality,
							master = master,
							templateId = templateId,
							setId = setId,
							trait = trait,
							style = style,
						}
					end
				end
			end
		end
	end
	return steps
end

-- What the steps want, added up. `stock` is M.Stock().
--   needs: in the order first wanted: { id, link, need, floor, rough }
--     need: how many in all. floor: how many the quest itself says you have. rough: the true
--     amount is not known for some of it, so `need` is only "at least".
--   notes: what you have yet to learn, in order: "Recipe: Baked Apples", "Style: Daedric".
--   loose: { have, need } of "any style stone", for a daily writ's pieces at a station where the
--     styles you know have not been seen yet; nil when there are enough.
-- A daily writ's steps are of the "gather" kind as often as the "craft" kind, so it is the
-- craft a step names that decides how it is read (as the game's own crafting helper does).
function M.Needs(stock)
	local needs, byId, notes, noted = {}, {}, {}, {}
	local seen, unseen = {}, 0 -- a daily writ's pieces: the stones each can take; how many not known
	local function add(itemId, link, amount, floor, rough)
		local need = byId[itemId]
		if not need then
			need = { id = itemId, link = link, need = 0, floor = 0, rough = false }
			byId[itemId] = need
			needs[#needs + 1] = need
		end
		need.need = need.need + amount
		need.floor = math.max(need.floor, floor or 0)
		need.rough = need.rough or rough or false
	end
	local function note(text)
		if not noted[text] then
			noted[text] = true
			notes[#notes + 1] = text
		end
	end
	local function recipe(name)
		name = M.Proper(name)
		if name ~= "" then
			note("Recipe: " .. name)
		end
	end

	for _, step in ipairs(M.Steps()) do
		local runes = M.Runes(step)
		if step.craft ~= nil and step.craft == CRAFTING_TYPE_PROVISIONING and step.itemId ~= 0 then
			-- Food and drink: the recipe's ingredients, unless the dish is already made.
			if (stock[step.itemId] or 0) < step.max - step.current then
				local list, index
				if GetRecipeInfoFromItemId then
					local _
					_, list, index = GetRecipeInfoFromItemId(step.itemId)
				end
				if list and index then
					local known, name, numIngredients = GetRecipeInfo(list, index)
					if known then
						for i = 1, numIngredients do
							local link = GetRecipeIngredientItemLink(list, index, i, LINK_STYLE_DEFAULT)
							local amount = GetRecipeIngredientRequiredQuantity(list, index, i)
							add(GetItemLinkItemId(link), link, amount or 1)
						end
					else
						recipe(name)
					end
				else
					recipe(M.Name(M.Link(step.itemId)))
				end
			end
		elseif isSmithing(step.craft) and step.materialId ~= 0 then
			-- Equipment: the material and how much of it, once they have been seen at the station.
			local amount, pattern, item = M.Amount(step)
			if item then
				add(item, M.Link(item), amount or 1, 0, amount == nil)
			end
			if step.master then
				-- A master writ names its style, so it is that style's stone, and the style
				-- has to be known: which the game will only say at the station.
				local link, stone = M.StyleItem(step.style)
				if stone and usesStyle(step.craft) then
					add(stone, link, 1)
					local key = M.Character() .. ":" .. step.style .. ":" .. tostring(step.templateId)
					if pattern and IsSmithingStyleKnown then
						M.saved.unknown[key] = (not IsSmithingStyleKnown(step.style, pattern)) or nil
					end
					if M.saved.unknown[key] then
						note("Style: " .. M.StyleName(step.style))
					end
				end
				if step.trait and step.trait ~= (ITEM_TRAIT_TYPE_NONE or 0) then
					local gem = M.TraitItem(step.trait)
					if gem then
						add(gem, M.Link(gem), 1)
					end
				end
			elseif usesStyle(step.craft) then
				-- A daily writ's piece can be in any style you know, but takes a stone all the same.
				local usable = M.Usable(step, pattern)
				for _ = 1, math.max(1, step.max - step.current) do
					if usable then
						seen[#seen + 1] = usable
					else
						unseen = unseen + 1
					end
				end
			end
		elseif runes then
			-- A glyph: one of each rune.
			for _, rune in ipairs(runes) do
				add(rune, M.Link(rune), 1)
			end
		elseif step.itemId ~= 0 then
			-- Anything else is wanted as itself: something to acquire, a potion to make (which
			-- reagents is your choice), a glyph whose runes you cannot read yet.
			add(step.itemId, M.Link(step.itemId), step.max, step.current)
		end
	end

	local loose
	local items, anyStone = M.StyleItems()
	if items and #seen + unseen > 0 then
		local every, free, pieces = {}, {}, {}
		for i, item in ipairs(items) do
			every[i] = item.id
		end
		every[#every + 1] = anyStone
		for _, id in ipairs(every) do
			-- Less those a master writ has asked for by name.
			free[id] = math.max(0, (stock[id] or 0) - (byId[id] and byId[id].need or 0))
		end
		for i, usable in ipairs(seen) do
			local list = {}
			for k, id in ipairs(usable) do
				list[k] = id
			end
			list[#list + 1] = anyStone
			pieces[i] = list
		end
		for _ = 1, unseen do
			pieces[#pieces + 1] = every
		end
		local got, used = M.Share(pieces, free)
		local counted, looseHave = {}, 0
		for i = 1, #pieces do
			if i > #seen then
				looseHave = looseHave + (got[i] and 1 or 0)
			elseif not got[i] then
				local id = M.StoneToGet(seen[i])
				-- Those of it already going into other pieces are part of how many it takes.
				add(id, M.Link(id), 1 + (counted[id] and 0 or used[id] or 0))
				counted[id] = true
			end
		end
		if looseHave < unseen then
			loose = { have = looseHave, need = unseen }
		end
	end
	return needs, notes, loose
end

-- The rows to show: only what is missing. { text, kind }
function M.Lines()
	-- Most of the time no quest wants anything, and then the bags need not be walked.
	if #M.Steps() == 0 then
		return {}
	end
	local stock = M.Stock()
	local needs, notes, loose = M.Needs(stock)
	local lines = {}
	for _, need in ipairs(needs) do
		local have = math.max(stock[need.id] or 0, need.floor)
		local name = M.Name(need.link)
		if have < need.need and name then
			lines[#lines + 1] = {
				text = need.rough and name or (name .. "  " .. have .. "/" .. need.need),
				kind = "item",
			}
		end
	end
	if loose then
		lines[#lines + 1] = { text = "Any style stone  " .. loose.have .. "/" .. loose.need, kind = "item" }
	end
	for _, text in ipairs(notes) do
		lines[#lines + 1] = { text = text, kind = "recipe" }
	end
	return lines
end

-- What the game reports for each step, for when the list looks wrong. It changes nothing.
function M.Look()
	local out = {}
	for _, step in ipairs(M.Steps()) do
		local line = step.quest .. ": " .. step.text .. " (" .. step.current .. "/" .. step.max .. ", kind "
			.. tostring(step.conditionType) .. ", craft " .. tostring(step.craft) .. ")"
		if step.itemId ~= 0 then
			line = line .. " item " .. step.itemId .. " " .. named(step.itemId)
		end
		if step.materialId ~= 0 then
			line = line .. ", material tier " .. step.materialId
			if isSmithing(step.craft) then
				local amount, pattern, item = M.Amount(step)
				if item then
					line = line .. ": " .. item .. " " .. named(item)
						.. ", amount " .. (amount and tostring(amount) or "not yet seen for this piece")
				else
					line = line .. ", not yet seen at its station"
				end
				if not step.master and usesStyle(step.craft) then
					local usable = M.Usable(step, pattern)
					if usable then
						local names = {}
						for i = 1, math.min(#usable, M.LOOK_STONES) do
							names[i] = named(usable[i])
						end
						line = line .. ", usable style stones: " .. table.concat(names, ", ")
						if #usable > M.LOOK_STONES then
							line = line .. " and " .. (#usable - M.LOOK_STONES) .. " more"
						end
					else
						line = line .. ", styles not yet seen at its station"
					end
				end
			end
		end
		if step.master then
			line = line .. ", master writ: style " .. tostring(step.style) .. " " .. M.StyleName(step.style or 0)
				.. ", trait " .. tostring(step.trait) .. ", piece " .. tostring(step.templateId) .. ", set " .. tostring(step.setId)
		end
		if step.craft ~= nil and step.craft == CRAFTING_TYPE_ENCHANTING then
			local runes = M.Runes(step)
			if runes then
				local names = {}
				for i, rune in ipairs(runes) do
					names[i] = named(rune)
				end
				line = line .. ", runes: " .. table.concat(names, ", ")
			else
				line = line .. ", runes not known"
			end
		end
		out[#out + 1] = line
	end
	if #out == 0 then
		out[1] = "No quest step names an item just now."
	end
	return out
end

-- ---- drawing ----

-- Where the window goes: the saved place, pulled back so all of it stays on the screen.
function M.Place(saved, height, screenWidth, screenHeight)
	return clamp(saved.x, 0, math.max(0, screenWidth - saved.width)), clamp(saved.y, 0, math.max(0, screenHeight - height))
end

local function paint(control, colour)
	control:SetColor(colour[1], colour[2], colour[3], colour[4])
end

local function label(name)
	local l = M.labels[name]
	if not l then
		l = WINDOW_MANAGER:CreateControl(NAME .. name, M.window, CT_LABEL)
		l:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
		l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		if l.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
			l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
		end
		if l.SetMaxLineCount then
			l:SetMaxLineCount(1)
		end
		M.labels[name] = l
	end
	return l
end

local function texture(name)
	local t = M.labels[name]
	if not t then
		t = WINDOW_MANAGER:CreateControl(NAME .. name, M.window, CT_TEXTURE)
		M.labels[name] = t
	end
	return t
end

-- Draws the heading and the given rows, and sizes the window to them.
function M:Draw(lines)
	local saved = self.saved
	local rows = {}
	if #lines > M.MAX_ROWS then
		for i = 1, M.MAX_ROWS - 1 do
			rows[i] = lines[i]
		end
		rows[M.MAX_ROWS] = { text = "+" .. (#lines - (M.MAX_ROWS - 1)) .. " more", kind = "more" }
	else
		rows = lines
	end

	local rowHeight = saved.size + M.ROW_GAP
	local height = M.PAD * 2 + (#rows + 1) * rowHeight
	local x, y = M.Place(saved, height, GuiRoot:GetWidth(), GuiRoot:GetHeight())
	saved.x, saved.y = x, y
	self.window:ClearAnchors()
	self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
	self.window:SetDimensions(saved.width, height)

	local back = texture("Back")
	back:SetDrawLevel(0)
	back:ClearAnchors()
	back:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
	back:SetDimensions(saved.width, height)
	paint(back, M.COLOURS.back)
	local stripe = texture("Stripe")
	stripe:SetDrawLevel(1)
	stripe:ClearAnchors()
	stripe:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
	stripe:SetDimensions(M.STRIPE, height)
	paint(stripe, M.COLOURS.stripe)

	local font = M.FONTS[saved.size]
	local left = M.STRIPE + M.PAD
	local function place(l, row, text, colour, face)
		l:SetDrawLevel(2)
		l:SetFont(face or font)
		l:ClearAnchors()
		l:SetAnchor(TOPLEFT, self.window, TOPLEFT, left, M.PAD + row * rowHeight)
		l:SetDimensions(saved.width - left - M.PAD, rowHeight)
		l:SetText(text)
		paint(l, colour)
		l:SetHidden(false)
	end
	place(label("Heading"), 0, M.HEADING, M.COLOURS.heading, M.BOLD_FONTS[saved.size])
	for i, row in ipairs(rows) do
		place(label("Row" .. i), i, row.text, M.COLOURS[row.kind] or M.COLOURS.item)
	end
	for i = #rows + 1, M.MAX_ROWS do
		if M.labels["Row" .. i] then
			M.labels["Row" .. i]:SetHidden(true)
		end
	end
end

-- Shown with the HUD when something is missing, and not in a fight unless that is switched
-- off; and for a few seconds after a setting changes, so it can be placed from a menu.
function M:Refresh()
	if not self.window then
		return
	end
	local wanted = self.hud and #self.lines > 0 and not (self.saved.combat and self.inCombat)
	self.window:SetHidden(not (wanted or self.previewing))
end

-- Looks at the quests and the bags again and redraws.
function M:Update()
	if not self.window then
		return
	end
	self.lines = M.Lines()
	if #self.lines == 0 and self.previewing then
		self:Draw(M.SAMPLE)
	else
		self:Draw(self.lines)
	end
	self:Refresh()
end

-- Something changed: look again in a moment. Many changes at once make one look.
function M:Wake()
	if self.scanPending then
		return
	end
	self.scanPending = true
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Scan", M.SCAN_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scan")
		M.scanPending = false
		M:Update()
	end)
end

function M:Preview()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", M.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		M.previewing = false
		M:Update()
	end)
end

-- After any change to the settings: redraw it and show it for a moment.
function M:Changed()
	M.Limit(self.saved)
	self:Preview()
	self:Update()
end

function M:Reset()
	for key, usual in pairs(M.DEFAULTS) do
		self.saved[key] = usual
	end
	self:Changed()
end

-- ---- chat ----

local HELP = "MissingIngredients: /mi left, right, up or down (add a number for how far); /mi size 18, 22 or 27; "
	.. "/mi width 200-500; /mi bank (count what is in the bank, or not); /mi combat (hide in a fight, or not); "
	.. "/mi look (what the game reports for each quest step); /mi reset"

local MOVES = {
	left = { -1, 0 },
	l = { -1, 0 },
	right = { 1, 0 },
	r = { 1, 0 },
	up = { 0, -1 },
	u = { 0, -1 },
	down = { 0, 1 },
	d = { 0, 1 },
}

function M.Command(text)
	local word, number = string.match(string.lower(text or ""), "^%s*(%a+)%s*(%-?%d*)")
	local amount = tonumber(number)
	local saved = M.saved
	if MOVES[word] then
		local step = amount or M.STEP
		saved.x = saved.x + MOVES[word][1] * step
		saved.y = saved.y + MOVES[word][2] * step
		M:Changed()
	elseif (word == "size" or word == "s") and amount then
		saved.size = amount
		M:Changed()
	elseif (word == "width" or word == "w") and amount then
		saved.width = amount
		M:Changed()
	elseif word == "bank" then
		saved.bank = not saved.bank
		M:Changed()
		say(saved.bank and "MissingIngredients: what is in the bank counts as had."
			or "MissingIngredients: only your backpack and craft bag count.")
	elseif word == "combat" then
		saved.combat = not saved.combat
		M:Changed()
		say(saved.combat and "MissingIngredients: hidden in a fight." or "MissingIngredients: shown in a fight too.")
	elseif word == "look" then
		for _, line in ipairs(M.Look()) do
			say(line)
		end
	elseif word == "reset" then
		M:Reset()
	else
		say(HELP)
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
	local function slider(label, tooltip, key, low, high, step)
		return {
			type = lib.ST_SLIDER,
			label = label,
			tooltip = tooltip,
			min = low,
			max = high,
			step = step,
			format = "%d",
			unit = "",
			default = M.DEFAULTS[key],
			getFunction = function()
				return M.saved[key]
			end,
			setFunction = function(value)
				M.saved[key] = value
				M:Changed()
			end,
		}
	end
	local function switch(label, tooltip, key)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = M.DEFAULTS[key],
			getFunction = function()
				return M.saved[key]
			end,
			setFunction = function(value)
				M.saved[key] = value and true or false
				M:Changed()
			end,
		}
	end
	local sizes = {}
	for _, size in ipairs(M.SIZES) do
		sizes[#sizes + 1] = { name = M.SIZE_NAMES[size], data = size }
	end
	local wide = math.floor((GuiRoot:GetWidth() - M.MIN_WIDTH) / 10) * 10
	local high = math.floor((GuiRoot:GetHeight() - 60) / 10) * 10
	panel:AddSettings({
		slider("Left and right", "How far from the left edge of the screen. The list shows for a few seconds as you move it.", "x", 0, wide, 10),
		slider("Up and down", "How far from the top of the screen.", "y", 0, high, 10),
		slider("Width", "How wide the list is. A name too long for it is cut short.", "width", M.MIN_WIDTH, M.MAX_WIDTH, 20),
		{
			type = lib.ST_DROPDOWN,
			label = "Text size",
			tooltip = "How big the writing is.",
			items = sizes,
			default = M.SIZE_NAMES[M.DEFAULTS.size],
			getFunction = function()
				return M.SIZE_NAMES[M.saved.size]
			end,
			setFunction = function(_, name, item)
				local size = item and item.data
				if not size then
					for _, candidate in ipairs(sizes) do
						if candidate.name == name then
							size = candidate.data
						end
					end
				end
				M.saved.size = size or M.DEFAULTS.size
				M:Changed()
			end,
		},
		switch("Count what is in the bank", "On: an ingredient in your bank is not listed as missing. Your backpack and craft bag always count.", "bank"),
		switch("Hide in combat", "Keep the list out of the way while you are in a fight.", "combat"),
		{
			type = lib.ST_BUTTON,
			label = "Put it back",
			buttonText = "Put it back",
			tooltip = "Back to where it started, at the size it started.",
			clickHandler = function()
				M:Reset()
			end,
		},
	})
end

-- ---- start ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

local function watchScene(scene, key)
	if not scene then
		return
	end
	scene:RegisterCallback("StateChange", function(_, newState)
		M.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
		M.hud = M.scenes.hud or M.scenes.hudui or false
		M:Refresh()
	end)
end

-- The bags an ingredient can be in.
local function isStore(bag)
	return bag == BAG_BACKPACK or bag == BAG_VIRTUAL or bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	MissingIngredientsSaved = M.Sane(MissingIngredientsSaved)
	M.saved = MissingIngredientsSaved
	M.labels, M.lines, M.scanPending, M.previewing, M.styleItems = {}, {}, false, false, nil

	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	M.window = window

	-- Without the HUD's scenes to follow, it is simply there whenever something is missing.
	M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	M.hud = (not HUD_SCENE and not HUD_UI_SCENE) or M.scenes.hud or M.scenes.hudui
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")
	M.inCombat = IsUnitInCombat ~= nil and IsUnitInCombat("player") or false

	M:Update()

	local function wake()
		M:Wake()
	end
	for _, event in ipairs({
		EVENT_QUEST_ADDED,
		EVENT_QUEST_REMOVED,
		EVENT_QUEST_ADVANCED,
		EVENT_QUEST_CONDITION_COUNTER_CHANGED,
		EVENT_QUEST_LIST_UPDATED,
		EVENT_RECIPE_LEARNED,
		EVENT_MULTIPLE_RECIPES_LEARNED,
		EVENT_CRAFTING_STATION_INTERACT,
		EVENT_END_CRAFTING_STATION_INTERACT,
	}) do
		EVENT_MANAGER:RegisterForEvent(NAME, event, wake)
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, _, _, _, reason)
		if not isStore(bag) then
			return
		end
		if reason ~= nil and INVENTORY_UPDATE_REASON_DEFAULT ~= nil and reason ~= INVENTORY_UPDATE_REASON_DEFAULT then
			return
		end
		M:Wake()
	end)
	if EVENT_MANAGER.AddFilterForEvent and REGISTER_FILTER_INVENTORY_UPDATE_REASON and INVENTORY_UPDATE_REASON_DEFAULT then
		EVENT_MANAGER:AddFilterForEvent(
			NAME,
			EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
			REGISTER_FILTER_INVENTORY_UPDATE_REASON,
			INVENTORY_UPDATE_REASON_DEFAULT
		)
	end
	if EVENT_STYLE_LEARNED then
		-- A style just learned is no longer one to go and find.
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_STYLE_LEARNED, function(_, style)
			local mine = M.Character() .. ":" .. tostring(style) .. ":"
			for key in pairs(M.saved.unknown) do
				if string.sub(key, 1, #mine) == mine then
					M.saved.unknown[key] = nil
				end
			end
			-- Its stones are of use now. It may be only one chapter, so for some pieces that
			-- can be too hopeful, until the next visit to the station puts it right.
			local _, stone = M.StyleItem(style)
			local who = M.Character() .. ":"
			for key, ids in pairs(M.saved.known) do
				if stone and string.sub(key, 1, #who) == who then
					ids[#ids + 1] = stone
				end
			end
			M:Wake()
		end)
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		if HUD_SCENE or HUD_UI_SCENE then
			M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
			M.hud = M.scenes.hud or M.scenes.hudui
		end
		M:Wake()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		M.inCombat = inCombat
		M:Refresh()
	end)

	SLASH_COMMANDS["/missingingredients"] = M.Command
	SLASH_COMMANDS["/mi"] = M.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
