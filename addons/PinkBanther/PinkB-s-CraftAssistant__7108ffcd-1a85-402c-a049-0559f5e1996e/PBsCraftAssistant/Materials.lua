-- What is missing, and how much of it, when a writ line could not be made.
--
-- When a craft cannot be started, everything that one line still needs is listed with what the player holds: the
-- backpack, the bank and the craft bag together (what a station reads). If anything is short, the line's needs are
-- added to one table for the whole visit, so that two lines wanting the same ingot add up before the holding is taken
-- off. The panel shows that table, the log gets one line, "/pbwrit" prints it.
--
-- The holding is the game's own count where there is one (smithing material, style stones, ingredients); runes and the
-- solvent have none and are counted slot by slot. For reagents the game does not say which ones the player lacks: the
-- effect is known only through a reagent in hand, so the row says how many fitting kinds there are.

local A = PBS_CRAFT_ASSIST
local S = PBS_CRAFT_ASSIST_STRINGS

-- the table of the visit (reused records): key, name, need, have, atLeast, text (a row that is words, not a count)
A.short = { n = 0, rows = {} }
-- the needs of the line being looked at
local cur = { n = 0, rows = {} }

local function Add(list, key, name, need, have, atLeast, text)
	for i = 1, list.n do
		local r = list.rows[i]
		if r.key == key then
			r.need, r.have, r.text = r.need + need, have, text
			r.atLeast = r.atLeast or atLeast
			return
		end
	end
	list.n = list.n + 1
	local r = list.rows[list.n]
	if not r then
		r = {}
		list.rows[list.n] = r
	end
	r.key, r.name, r.need, r.have, r.atLeast, r.text = key, name, need, have, atLeast or false, text
end

local function IsShort(r)
	return r.text ~= nil or r.need > r.have
end

function A:ClearShort()
	self.short.n = 0
end

-- "Rubedite Ingot: 8 more (held 5, needed 13)"
function A:ShortText(r)
	if r.text then
		return r.text
	end
	return string.format(r.atLeast and S.shortRowMin or S.shortRow, r.name, r.need - r.have, r.have, r.need)
end

-- The known styles the setting allows: how many stones there are, and the name of the first (any of them will do, and the
-- panel row has no room for more).
function A:StyleStock(pattern)
	local total, first = 0, nil
	local universal = GetUniversalStyleId and GetUniversalStyleId() or -1
	local function Look(styleId)
		if styleId and styleId > 0 and styleId ~= universal and IsSmithingStyleKnown(styleId, pattern) then
			total = total + (GetCurrentSmithingStyleItemCount(styleId) or 0)
			first = first or (GetItemStyleMaterialLink and self:LinkName(GetItemStyleMaterialLink(styleId, LINK_STYLE_DEFAULT)))
		end
	end
	if self.sv.styleScope == "all" and GetNumValidItemStyles then
		for i = 1, GetNumValidItemStyles() do
			Look(GetValidItemStyleId(i))
		end
	else
		for i = 1, #self.BASIC_STYLES do
			Look(self.BASIC_STYLES[i])
		end
	end
	return total, first
end

function A:NeedSmithing(job)
	local ct = job.craftType
	local pattern, material = GetSmithingPatternInfoForItemId(job.itemId, job.materialItemId, ct)
	if not (pattern and material) then
		return
	end
	local name, _, quantity = GetSmithingPatternMaterialItemInfo(pattern, material)
	if zo_strformat and name and name ~= "" then
		name = zo_strformat("<<1>>", name)
	end
	Add(cur, "m" .. tostring(ct) .. "." .. job.materialItemId, name, (quantity or 0) * job.need,
		GetCurrentSmithingMaterialItemCount(pattern, material) or 0)
	if not (DoesSmithingTypeIgnoreStyleItems and DoesSmithingTypeIgnoreStyleItems(ct)) then
		local total, name = self:StyleStock(pattern)
		if name then -- none: no style is known at all; that is not a shortage of stones
			Add(cur, "style", string.format(S.matStyle, name), job.need, total)
		end
	end
end

function A:NeedEnchanting(job)
	local potency, essence, aspect = GetRunesForItemIdIfKnown(job.itemId, job.materialItemId, job.quality)
	if not (potency and essence and aspect) then
		return
	end
	Add(cur, potency, self:ItemName(potency), job.need, self:CountCraft(potency))
	Add(cur, essence, self:ItemName(essence), job.need, self:CountCraft(essence))
	Add(cur, aspect, self:ItemName(aspect), job.need, self:CountCraft(aspect))
end

-- The solvent's name from the line's material item id, when that id is a solvent.
function A:SolventName(itemId)
	if itemId and itemId ~= 0 and GetItemLinkItemType and IsAlchemySolvent then
		local link = string.format("|H1:item:%d:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
		if IsAlchemySolvent((GetItemLinkItemType(link))) then
			return self:ItemName(itemId)
		end
	end
	return S.matSolvent
end

function A:NeedAlchemy(job)
	local trait = GetTraitIdFromBasePotion(job.itemId)
	if not trait or trait == 0 then
		return
	end
	local n, sb, ss, _, total = self:AlchemyCandidates(job.itemId, job.materialItemId, trait, self:CraftBags(), 4)
	-- how many potions one craft makes depends on the player's passives and is asked of a solvent in hand; without one
	-- the need is "at least" one craft
	local iterations, pair = 1, nil
	if sb then
		local yield = (GetAlchemyResultQuantity and GetAlchemyResultQuantity(sb, ss, 1)) or 1
		iterations = math.ceil(job.need / math.max(1, yield))
		pair = self:BestPair(n, sb, ss, job.itemId)
	end
	Add(cur, "solvent" .. tostring(job.materialItemId), sb and self:LinkName(GetItemLink(sb, ss)) or self:SolventName(job.materialItemId),
		iterations, total, not sb)
	if not pair and (sb or n < 2) then
		local names = ""
		local r = self.reagentScratch
		for i = 1, math.min(n, 2) do
			names = names .. (i > 1 and S.listSep or "") .. tostring(self:LinkName(GetItemLink(r.rb[i], r.rs[i]))) .. " x" .. r.rc[i]
		end
		Add(cur, "reagents" .. tostring(trait), nil, 0, 0, nil, string.format(S.shortReagents, n, n > 0 and names or "-"))
	end
end

function A:NeedProvisioning(job)
	local _, list, index = GetRecipeInfoFromItemId(job.itemId)
	if not (list and index) then
		return
	end
	local yield = (GetRecipeResultQuantity and GetRecipeResultQuantity(list, index, 1)) or 1
	local iterations = math.ceil(job.need / math.max(1, yield))
	for k = 1, select(3, GetRecipeInfo(list, index)) or 0 do
		local name, _, per = GetRecipeIngredientItemInfo(list, index, k)
		if zo_strformat and name and name ~= "" then
			name = zo_strformat("<<1>>", name)
		end
		local link = GetRecipeIngredientItemLink(list, index, k, LINK_STYLE_DEFAULT)
		local id = link and GetItemLinkItemId(link) or 0
		Add(cur, id ~= 0 and id or name, name, (per or 1) * iterations, GetCurrentRecipeIngredientCount(list, index, k) or 0)
	end
end

-- A line that could not be made: add what it needs to the visit's table when something of it is short. Returns the
-- names of what is short for this line, or nil.
function A:NoteShort(job)
	cur.n = 0
	local ct = job.craftType
	if IsSmithingCraftingType and IsSmithingCraftingType(ct) then
		self:NeedSmithing(job)
	elseif ct == CRAFTING_TYPE_ENCHANTING then
		self:NeedEnchanting(job)
	elseif ct == CRAFTING_TYPE_ALCHEMY then
		self:NeedAlchemy(job)
	elseif ct == CRAFTING_TYPE_PROVISIONING then
		self:NeedProvisioning(job)
	end
	local names
	for i = 1, cur.n do
		local r = cur.rows[i]
		if IsShort(r) then
			local name = r.name or S.matReagents
			names = names and (names .. S.listSep .. name) or name
		end
	end
	if names then
		for i = 1, cur.n do
			local r = cur.rows[i]
			Add(self.short, r.key, r.name, r.need, r.have, r.atLeast, r.text)
		end
	end
	return names
end

function A:HasShort()
	for i = 1, self.short.n do
		if IsShort(self.short.rows[i]) then
			return true
		end
	end
	return false
end

-- fn(position, row) for every short row of the visit.
function A:EachShort(fn)
	local n = 0
	for i = 1, self.short.n do
		local r = self.short.rows[i]
		if IsShort(r) then
			n = n + 1
			fn(n, r)
		end
	end
	return n
end

-- All of it in one line, or nil.
function A:ShortSummary()
	local text
	self:EachShort(function(_, r)
		local t = self:ShortText(r)
		text = text and (text .. S.listSep .. t) or t
	end)
	return text
end

PBS_CA_MARK("Materials")
