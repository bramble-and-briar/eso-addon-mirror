-- MissingBuffs: which of your heals and buffs to cast again, and who is without it.
--
-- It works from the gap to the spell. It reads the skills on your two bars and knows which heals
-- over time and which buffs (such as Minor Berserk) each leaves on the group; when people near you
-- are without one, it shows the fewest of your spells that would put that right, and who they are
-- for. While everybody is covered nothing is shown, so an empty screen means no need to cast.
--
-- Each spell is shown as its own picture with the controller button that casts it on top, in a
-- frame of the colour of its bar, and with how many people are without it.
--
-- Those are the spells worth casting from where you stand. Somebody who is without one but too far
-- off for it is marked in the world instead: the spell's picture over their head, or at the edge of
-- the screen on their side, with how much closer you have to go. Only you see it. It goes when they
-- have what they were without.
--
-- A buff counts whoever cast it and with whatever spell, since two do not add up. A heal counts only
-- when it is yours. It tells you what to cast; it cannot cast, or choose who a skill lands on.

local NAME = "MissingBuffs"

local M = {
	DEFAULTS = {
		x = 0, -- from the middle of the screen, in UI units
		y = -220,
		icon = 56, -- how big each picture is
		vertical = false, -- the pictures go down instead of across
		names = true, -- who is without it, beside each picture when they go down
		least = 1, -- how many people must be without it
		early = 1, -- how many seconds before it runs out it counts as gone
		combatOnly = true,
		alone = false, -- watch yourself when you are in no group
		marks = true, -- mark people your spells do not reach
		away = 40, -- how far off, in metres, somebody is still worth going to
	},
	MIN_ICON = 32,
	MAX_ICON = 96,
	CELLS = 5, -- the most spells shown at once
	MARKS = 3, -- the most people marked at once
	MIN_AWAY = 10,
	MAX_AWAY = 80,
	OVERHEAD = 260, -- how far above their feet a mark is, in centimetres
	EDGE = 40, -- how far a mark stays from the top and bottom of the screen
	GAP = 6,
	FRAME = 3, -- how thick the coloured frame is
	NAMES_WIDTH = 360,
	FONTS = { 48, 42, 34, 27, 22, 18 }, -- the game's bold controller fonts
	LOOK_MS = 300, -- how often it looks
	LAND = 1.5, -- seconds a cast has to arrive before anybody is named
	BLIND = 3, -- casts never once seen on anybody before it gives up on a skill
	PREVIEW_MS = 4000,
	FIRST_SLOT = 3,
	LAST_SLOT = 7, -- the five skills; an ultimate is not something to keep up
	COLOURS = {
		front = { 0.45, 0.88, 0.45, 1 }, -- as WhichBar: green
		back = { 1, 0.55, 0.15, 1 }, -- orange
		patch = { 0, 0, 0, 0.75 }, -- behind the button
	},
}
MissingBuffs = M

-- The skills it knows. `buffs` are the ends of the game's own names for the buffs a skill leaves
-- (BUFF_TYPE_...); one without is a heal over time, which goes by the skill's own name. Minor
-- Fortitude is left out: nobody should cast for it. `reach` is in metres. `stays` is how many
-- seconds it lies on the ground, when people walk in to get it. A kind that is `off` to begin with
-- is one people carry for its passives or keep for a bad moment.
M.KINDS = {
	{ key = "regeneration", label = "Regeneration", skills = {
		{ id = 41271, name = "Regeneration", reach = 28 },
		{ id = 41276, name = "Rapid Regeneration", reach = 28 },
		{ id = 41288, name = "Radiating Regeneration", reach = 28 },
	} },
	{ key = "vigor", label = "Vigor", skills = {
		{ id = 63240, name = "Vigor", reach = 8 },
		{ id = 63247, name = "Echoing Vigor", reach = 15 },
	} },
	{ key = "blessing", label = "Combat Prayer and Blessings", skills = {
		{ id = 41151, name = "Blessing of Protection", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 41169, name = "Blessing of Restoration", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 41189, name = "Combat Prayer", reach = 20, buffs = { "MINOR_BERSERK", "MINOR_RESOLVE" } },
	} },
	{ key = "cloak", label = "Frost Cloak", skills = {
		{ id = 86125, name = "Frost Cloak", buffs = { "MAJOR_RESOLVE" } },
		{ id = 86129, name = "Expansive Frost Cloak", reach = 36, buffs = { "MAJOR_RESOLVE" } },
		{ id = 86133, name = "Ice Fortress", buffs = { "MAJOR_RESOLVE" } },
	} },
	{ key = "weapons", label = "Molten Weapons", skills = {
		{ id = 32156, name = "Molten Weapons", reach = 28, buffs = { "MAJOR_BRUTALITY" } },
		{ id = 32166, name = "Igneous Weapons", reach = 36, buffs = { "MAJOR_BRUTALITY" } },
		{ id = 32173, name = "Molten Armaments", reach = 28, buffs = { "MAJOR_BRUTALITY" } },
	} },
	{ key = "elder", label = "Blood of the Elder Dragon", skills = {
		{ id = 33646, name = "Blood of the Elder Dragon", reach = 10, buffs = { "MINOR_COURAGE" } },
	} },
	{ key = "keeper", label = "Fire Keeper", skills = {
		{ id = 33797, name = "Fire Keeper", reach = 22, buffs = { "MINOR_HEROISM" }, stays = 15 },
	} },
	{ key = "growth", label = "Enchanted Growth", skills = {
		{ id = 93774, name = "Enchanted Growth", reach = 20, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
	} },
	{ key = "domain", label = "Arcanist's Domain", skills = {
		{ id = 183555, name = "Arcanist's Domain", reach = 8, buffs = { "MINOR_COURAGE", "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 186229, name = "Zenas' Empowering Disc", reach = 8, buffs = { "MINOR_COURAGE", "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 186234, name = "Reconstructive Domain", reach = 8, buffs = { "MINOR_COURAGE", "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 20 },
	} },
	{ key = "rune", label = "Runic Defense", skills = {
		{ id = 185912, name = "Runic Defense", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 183401, name = "Runeguard of Still Waters", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 186489, name = "Runeguard of Freedom", reach = 20, buffs = { "MINOR_RESOLVE" } },
	} },
	{ key = "ward", label = "Regenerative Ward", skills = {
		{ id = 30486, name = "Regenerative Ward", reach = 20, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
	} },
	{ key = "aura", label = "Restoring Aura", skills = {
		{ id = 27007, name = "Restoring Aura", reach = 12, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
		{ id = 27030, name = "Radiant Aura", reach = 12, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
	} },
	{ key = "shroud", label = "Vibrant Shroud", skills = {
		{ id = 30107, name = "Vibrant Shroud", reach = 18, buffs = { "MINOR_VITALITY" } },
	} },
	{ key = "path", label = "Refreshing Path", off = true, skills = {
		{ id = 37816, name = "Refreshing Path", reach = 15, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 10 },
	} },
	{ key = "circle", label = "Circle of Protection", off = true, skills = {
		{ id = 42509, name = "Circle of Protection", reach = 5, buffs = { "MINOR_PROTECTION", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 42529, name = "Turn Evil", reach = 5, buffs = { "MINOR_PROTECTION", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 42548, name = "Ring of Preservation", reach = 5, buffs = { "MINOR_PROTECTION", "MINOR_ENDURANCE" }, stays = 10 },
	} },
	{ key = "totem", label = "Bone Totem", off = true, skills = {
		{ id = 115093, name = "Bone Totem", reach = 6, buffs = { "MINOR_PROTECTION" }, stays = 11 },
		{ id = 118380, name = "Remote Totem", reach = 28, buffs = { "MINOR_PROTECTION" }, stays = 11 },
		{ id = 118404, name = "Agony Totem", reach = 6, buffs = { "MINOR_PROTECTION" }, stays = 13 },
	} },
	{ key = "brood", label = "Protect the Brood", off = true, skills = {
		{ id = 33759, name = "Protect the Brood", reach = 12, buffs = { "MINOR_PROTECTION" } },
	} },
}
M.SHORT_REACH = 8 -- for a skill whose reach neither the list nor the game says

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

local function clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

-- A name as it is read, without the grammar marks some languages carry ("Kampfgebet^n").
local function plain(name)
	return type(name) == "string" and (string.gsub(name, "%^.*$", "")) or ""
end

-- "MINOR_BERSERK" as English players read it.
local function english(buff)
	return (string.gsub(string.lower(string.gsub(buff, "_", " ")), "%f[%a]%a", string.upper))
end

-- ---- settings kept between sessions ----

function M.Sane(saved)
	local out = { skip = {} }
	saved = type(saved) == "table" and saved or {}
	for key, usual in pairs(M.DEFAULTS) do
		out[key] = type(saved[key]) == type(usual) and saved[key] or usual
		if type(usual) == "boolean" and type(saved[key]) == "boolean" then
			out[key] = saved[key]
		end
	end
	out.icon = clamp(math.floor(out.icon), M.MIN_ICON, M.MAX_ICON)
	out.least = clamp(math.floor(out.least), 1, 6)
	out.early = clamp(out.early, 0, 3)
	out.away = clamp(out.away, M.MIN_AWAY, M.MAX_AWAY)
	local skip = type(saved.skip) == "table" and saved.skip or {}
	for _, kind in ipairs(M.KINDS) do
		local kept = skip[kind.key]
		if type(kept) ~= "boolean" then
			kept = kind.off == true
		end
		out.skip[kind.key] = kept
	end
	return out
end

-- ---- your skills ----

-- Skills are known by name, in the game's own language: each rank of one has a number of its own.
function M.Learn()
	M.known = {}
	for _, kind in ipairs(M.KINDS) do
		for _, skill in ipairs(kind.skills) do
			skill.kind = kind.key
			M.known[skill.name] = skill
			local name = GetAbilityName and plain(GetAbilityName(skill.id, "player")) or ""
			if name ~= "" then
				M.known[name] = skill
			end
		end
	end
end

-- The watched skill in a slot of a bar, or nil: { name, skill, id, bar }.
function M.InSlot(slot, hotbar)
	if GetSlotType and ACTION_TYPE_ABILITY and GetSlotType(slot, hotbar) ~= ACTION_TYPE_ABILITY then
		return nil -- a scribed skill's number is of another kind
	end
	local id = GetSlotBoundId(slot, hotbar)
	local name = id and id ~= 0 and plain(GetAbilityName(id, "player")) or ""
	local skill = M.known[name]
	if skill and not M.saved.skip[skill.kind] then
		return { name = name, skill = skill, id = id, slot = slot, bar = hotbar == HOTBAR_CATEGORY_BACKUP and "back" or "front" }
	end
end

-- Those on your bars, front first, each once. One that is on both goes by the bar you are on, so
-- that you are not told to swap for it.
function M.Watched()
	local list, at = {}, {}
	local active = GetActiveHotbarCategory()
	for _, hotbar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
		for slot = M.FIRST_SLOT, M.LAST_SLOT do
			local found = M.InSlot(slot, hotbar)
			if found and not at[found.name] then
				list[#list + 1] = found
				at[found.name] = #list
			elseif found and hotbar == active then
				list[at[found.name]] = found
			end
		end
	end
	return list
end

local function reach(watched)
	if watched.skill.reach then
		return watched.skill.reach
	end
	local radius = GetAbilityRadius and GetAbilityRadius(watched.id, nil, "player") or 0
	return radius > 0 and radius / 100 or M.SHORT_REACH
end

-- ---- the group ----

-- How far off somebody is in metres; nil when they are somewhere else altogether.
local function metres(tag)
	if not GetUnitRawWorldPosition then
		return 0
	end
	local zone, x, y, z = GetUnitRawWorldPosition("player")
	local theirs, a, b, c = GetUnitRawWorldPosition(tag)
	if zone ~= theirs then
		return nil
	end
	return math.sqrt((x - a) ^ 2 + (y - b) ^ 2 + (z - c) ^ 2) / 100
end

-- What is on somebody, as when it runs out: `types` by the game's kind of buff, `names` by name,
-- and `mine` by name for what you cast.
local function read(tag)
	local on = { types = {}, names = {}, mine = {} }
	local function keep(list, key, ends)
		if key ~= nil and (list[key] == nil or ends > list[key]) then
			list[key] = ends
		end
	end
	for i = 1, GetNumBuffs(tag) do
		local name, from, ends, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
		if ends == from then
			ends = math.huge -- it has no end
		end
		name = plain(name)
		keep(on.names, name, ends)
		if mine then
			keep(on.mine, name, ends)
		end
		if GetAbilityBuffType then
			local kind = M.types[id]
			if kind == nil then
				kind = GetAbilityBuffType(id, "player") or false
				M.types[id] = kind
			end
			keep(on.types, kind, ends)
		end
	end
	return on
end

-- What a skill leaves on people: its buffs, or its own heal, which goes by its name.
local function leaves(watched)
	return watched.skill.buffs or { watched.name }
end

-- When one of those runs out on somebody, or nil when it is not there.
local function ends(on, watched, effect)
	if not watched.skill.buffs then
		return on.mine[effect]
	end
	local kind = _G["BUFF_TYPE_" .. effect]
	return kind ~= nil and on.types[kind] or on.names[english(effect)]
end

-- Everybody a skill might be for: alive, connected and in the same place.
function M.People()
	local people = {}
	local function add(tag, me)
		if IsUnitDead(tag) or (IsUnitOnline and not IsUnitOnline(tag)) then
			return
		end
		local far = metres(tag)
		if far then
			people[#people + 1] = { name = me and "you" or plain(GetUnitName(tag)), far = far, tag = tag, on = read(tag) }
		end
	end
	local size = GetGroupSize()
	for i = 1, size do
		local tag = GetGroupUnitTagByIndex(i)
		if tag then
			add(tag, AreUnitsEqual(tag, "player"))
		end
	end
	if size == 0 and M.saved.alone then
		add("player", true)
	end
	return people
end

-- ---- deciding ----

-- Notes which heals and buffs are to be seen on anybody. One that never shows after being cast is
-- not asked for again: the game does not show it to add-ons, or calls it something else, and it
-- would nag for ever.
local function judge(watched, people, now)
	local cast = M.casts[watched.name]
	local due = cast and not cast.judged and now - cast.at >= M.LAND
	local lost = {}
	for _, effect in ipairs(leaves(watched)) do
		for _, person in ipairs(people) do
			if ends(person.on, watched, effect) then
				M.seen[effect] = true
			end
		end
		if due and not M.seen[effect] then
			M.misses[effect] = (M.misses[effect] or 0) + 1
			if M.misses[effect] == M.BLIND then
				lost[#lost + 1] = watched.skill.buffs and english(effect) or "it"
			end
		end
	end
	if due then
		cast.judged = true
	end
	if #lost > 0 then
		say("MissingBuffs: after " .. M.BLIND .. " casts of " .. watched.name .. " it cannot see " .. table.concat(lost, " or ")
			.. " on anybody, so it has stopped asking for that. /mb look lists what it does see.")
	end
end

local function visible(effect)
	return M.seen[effect] or (M.misses[effect] or 0) < M.BLIND
end

-- Whether somebody is without something a spell leaves, or about to be.
local function lacks(person, watched, effect, now)
	local till = ends(person.on, watched, effect)
	return visible(effect) and (not till or till - now <= M.saved.early)
end

-- The gaps a spell would fill: how many in all, and the people they are on. `filled` holds those
-- that another spell is already seeing to.
local function fills(watched, people, filled, now)
	local gaps, without, near = {}, {}, 0
	for _, person in ipairs(people) do
		if person.far <= watched.reach then
			near = near + 1
			local before = #gaps
			for _, effect in ipairs(leaves(watched)) do
				if not filled[person][effect] and lacks(person, watched, effect, now) then
					gaps[#gaps + 1] = { person = person, effect = effect }
				end
			end
			if #gaps > before then
				without[#without + 1] = person.name
			end
		end
	end
	return gaps, without, near
end

-- Who to go to: those without something that no spell of yours reaches them with, the nearest first,
-- as { id, bar, tag, closer = metres to go }. Once marked for something they stay marked for it until
-- they have it, with no `closer` when you are near enough, but not while a cast is on its way.
local function strays(spells, people, sent, now)
	local marks, marked = {}, {}
	for _, person in ipairs(M.saved.marks and people or {}) do
		local reached, before, still = {}, M.marked[person.name] or {}, {}
		for _, watched in ipairs(spells) do
			for _, effect in ipairs(person.far <= watched.reach and leaves(watched) or {}) do
				reached[effect] = true
			end
		end
		local best, most = nil, 0
		for _, watched in ipairs(person.far <= M.saved.away and spells or {}) do
			local gaps = 0
			for _, effect in ipairs(leaves(watched)) do
				if (before[effect] or not reached[effect]) and lacks(person, watched, effect, now) then
					still[effect] = true
					gaps = gaps + (sent[person][effect] and 0 or 1)
				end
			end
			if gaps > most then
				best, most = watched, gaps
			end
		end
		marked[person.name] = still
		if best then
			local closer = math.ceil(person.far - best.reach)
			marks[#marks + 1] = { id = best.id, bar = best.bar, tag = person.tag, far = person.far, closer = closer > 0 and closer or nil }
		end
	end
	M.marked = marked
	table.sort(marks, function(a, b)
		return a.far < b.far
	end)
	return marks
end

-- What to cast: { name, id, slot, bar, without = { names }, all }, the one most people need first,
-- and then who to go to.
-- Several spells can give the same buff, so the one that fills most gaps is taken, then the one
-- that fills most of what is left, until nothing is.
function M.Needed()
	local needed, now = {}, GetFrameTimeSeconds()
	local spells = not IsUnitDead("player") and M.Watched() or {}
	local people = #spells > 0 and M.People() or {}
	local filled, ready = {}, {}
	for _, person in ipairs(people) do
		filled[person] = {}
	end
	local function take(gaps)
		for _, gap in ipairs(gaps) do
			filled[gap.person][gap.effect] = true
		end
	end
	for order, watched in ipairs(spells) do
		judge(watched, people, now)
		watched.order, watched.reach = order, reach(watched)
	end
	for _, watched in ipairs(spells) do
		local cast = M.casts[watched.name]
		if cast and now - cast.at < (watched.skill.stays or M.LAND) then
			take((fills(watched, people, filled, now))) -- just cast, and on its way
		else
			ready[#ready + 1] = watched
		end
	end
	local marks = strays(spells, people, filled, now)
	while true do
		local best
		for i, watched in ipairs(ready) do
			local gaps, without, near = fills(watched, people, filled, now)
			if #without >= M.saved.least and (not best or #gaps > #best.gaps) then
				best = { i = i, watched = watched, gaps = gaps, without = without, near = near }
			end
		end
		if not best then
			break
		end
		take(best.gaps)
		table.remove(ready, best.i)
		needed[#needed + 1] = {
			name = best.watched.name,
			id = best.watched.id,
			slot = best.watched.slot,
			bar = best.watched.bar,
			order = best.watched.order,
			without = best.without,
			all = best.near > 1 and #best.without == best.near,
		}
	end
	table.sort(needed, function(a, b)
		if #a.without ~= #b.without then
			return #a.without > #b.without
		end
		return a.order < b.order
	end)
	return needed, marks
end

-- ---- drawing ----

local function who(need)
	local names = need.without
	if need.all then
		return "everyone"
	elseif #names > 2 then
		return names[1] .. ", " .. names[2] .. " and " .. (#names - 2) .. " more"
	end
	return table.concat(names, ", ")
end

-- The button that casts what is in a slot: the game's own picture of it and how many times as wide
-- as high that is, or else its name. It follows buttons the player has moved.
function M.Button(slot)
	if not GetHighestPriorityActionBindingInfoFromName then
		return nil
	end
	local key = GetHighestPriorityActionBindingInfoFromName("GAMEPAD_ACTION_BUTTON_" .. slot, true)
	if key == nil or key == KEY_INVALID then
		return nil
	end
	local picture, width, height
	if GetGamepadIconPathForKeyCode then
		picture, width, height = GetGamepadIconPathForKeyCode(key, false)
	end
	if picture and picture ~= "" then
		return picture, (width or 0) > 0 and (height or 0) > 0 and width / height or 1
	end
	return nil, 1, GetKeyName and GetKeyName(key) or nil
end

M.EXAMPLE = {
	{ id = 41189, slot = 3, bar = "front", without = { "Anna", "Bob" } },
	{ id = 63247, slot = 4, bar = "back", without = { "you" } },
}

M.EXAMPLE_MARK = { id = 41189, bar = "front", tag = "player", closer = 7 }

local function font(high)
	for _, size in ipairs(M.FONTS) do
		if size <= high then
			return "ZoFontGamepadBold" .. size
		end
	end
	return "ZoFontGamepadBold" .. M.FONTS[#M.FONTS]
end

local function paint(control, colour)
	control:SetColor(colour[1], colour[2], colour[3], colour[4])
end

local function put(control, x, y, width, height)
	control:ClearAnchors()
	control:SetAnchor(TOPLEFT, M.window, TOPLEFT, x, y)
	control:SetDimensions(width, height)
end

-- Where the i-th picture goes in the window. The first never moves.
local function place(i)
	local along = (i - 1) * (M.saved.icon + M.GAP)
	if M.saved.vertical then
		return 0, along
	end
	return along, 0
end

local function drawCell(i, need)
	local cell, saved = M.cells[i], M.saved
	for _, control in pairs(cell) do
		control:SetHidden(true)
	end
	if not need then
		return
	end
	local size = saved.icon
	local x, y = place(i)
	paint(cell.Frame, M.COLOURS[need.bar])
	cell.Frame:SetHidden(false)
	cell.Icon:SetTexture(GetAbilityIcon(need.id))
	cell.Icon:SetHidden(false)

	local picture, shape, name = M.Button(need.slot)
	if picture or name then
		local high = math.floor(size / 2)
		local wide = math.min(size, math.floor(high * shape))
		put(cell.Patch, x + math.floor((size - wide) / 2), y + size - high, wide, high)
		cell.Patch:SetHidden(false)
		local top = picture and cell.Button or cell.Key
		put(top, x + math.floor((size - wide) / 2), y + size - high, wide, high)
		if picture then
			top:SetTexture(picture)
		else
			top:SetText(name)
		end
		top:SetHidden(false)
	end

	if saved.vertical and saved.names then
		cell.Names:SetText(who(need))
		cell.Names:SetHidden(false)
	elseif #need.without > 1 then
		cell.Count:SetText(tostring(#need.without))
		cell.Count:SetHidden(false)
	end
end

function M:Draw(needed)
	for i = 1, M.CELLS do
		drawCell(i, needed[i])
	end
	self.window:SetHidden(#needed == 0)
end

-- ---- the marks in the world ----

-- Where a place in the world is on the screen, from its middle: across and down. One that is out of
-- sight is put at the edge on its side.
local function onScreen(x, y, z)
	local camera, halfWide, halfHigh = M.camera, GuiRoot:GetWidth() / 2, GuiRoot:GetHeight() / 2
	local a, b, c = GuiRender3DPositionToWorldPosition(camera:Get3DRenderSpaceOrigin())
	local function along(i, j, k)
		return (x - a) * i + (y - b) * j + (z - c) * k
	end
	local ahead = along(camera:Get3DRenderSpaceForward())
	local right, up = along(camera:Get3DRenderSpaceRight()), along(camera:Get3DRenderSpaceUp())
	local size = M.saved.icon
	local wide, high = halfWide - size * 1.5, halfHigh - size / 2 - M.EDGE -- the words are wider than the picture
	if ahead <= 1 then
		return right < 0 and -wide or wide, 0
	end
	local across, down = GetWorldDimensionsOfViewFrustumAtDepth(ahead)
	-- The distance is written under the picture, so there is more to keep clear below.
	return clamp(right / across * 2 * halfWide, -wide, wide), clamp(-up / down * 2 * halfHigh, -high, high - size / 2)
end

-- Keeps the marks over the people they are for. It runs at every frame, but only while there are any.
function M:Frame()
	Set3DRenderSpaceToCurrentCamera(NAME .. "Camera")
	local here = GetUnitRawWorldPosition("player")
	for i, mark in ipairs(self.marks) do
		local zone, x, y, z = GetUnitRawWorldPosition(mark.tag)
		local holder = self.signs[i].holder
		holder:SetHidden(zone ~= here)
		if zone == here then
			local across, down = onScreen(x, y + M.OVERHEAD, z)
			holder:ClearAnchors()
			holder:SetAnchor(CENTER, GuiRoot, CENTER, across, down)
		end
	end
end

function M:Mark(marks)
	if not (Set3DRenderSpaceToCurrentCamera and GetWorldDimensionsOfViewFrustumAtDepth
		and GuiRender3DPositionToWorldPosition and GetUnitRawWorldPosition) then
		return
	end
	self.marks = {}
	for i, sign in ipairs(self.signs) do
		local mark = marks[i]
		self.marks[i] = mark
		if mark then
			paint(sign.Frame, M.COLOURS[mark.bar])
			sign.Icon:SetTexture(GetAbilityIcon(mark.id))
			sign.Far:SetText(mark.closer and mark.closer .. " m closer" or "")
		else
			sign.holder:SetHidden(true)
		end
	end
	if #self.marks == 0 then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Frame")
	else
		self:Frame()
		if not self.following then
			EVENT_MANAGER:RegisterForUpdate(NAME .. "Frame", 0, function()
				M:Frame()
			end)
		end
	end
	self.following = #self.marks > 0
end

function M:Look()
	local needed, marks = {}, {}
	if self.looking then
		needed, marks = M.Needed()
	end
	if #needed == 0 and self.previewing then
		needed = M.EXAMPLE
	end
	if #marks == 0 and self.previewing and self.saved.marks then
		marks = { M.EXAMPLE_MARK }
	end
	self:Draw(needed)
	self:Mark(marks)
end

-- Puts the window in its place, all of it on the screen however many spells there are, with
-- everything in it at the saved size. The place is that of the middle of the first picture.
function M:Layout()
	local saved = self.saved
	local size = saved.icon
	local long, names = M.CELLS * (size + M.GAP) - M.GAP, M.GAP + M.NAMES_WIDTH
	local width = saved.vertical and size + (saved.names and names or 0) or long
	local height = saved.vertical and long or size
	local halfWide, halfHigh = math.floor(GuiRoot:GetWidth() / 2), math.floor(GuiRoot:GetHeight() / 2)
	local half = math.floor(size / 2)
	saved.x = clamp(saved.x, half - halfWide, halfWide - width + half)
	saved.y = clamp(saved.y, half - halfHigh, halfHigh - height + half)
	self.window:ClearAnchors()
	self.window:SetAnchor(TOPLEFT, GuiRoot, CENTER, saved.x - half, saved.y - half)
	self.window:SetDimensions(width, height)
	for i, cell in ipairs(self.cells) do
		local x, y = place(i)
		put(cell.Frame, x, y, size, size)
		put(cell.Icon, x + M.FRAME, y + M.FRAME, size - 2 * M.FRAME, size - 2 * M.FRAME)
		put(cell.Count, x, y, size - M.FRAME, math.floor(size / 2))
		put(cell.Names, x + size + M.GAP, y, M.NAMES_WIDTH, size)
		cell.Count:SetFont(font(size / 2))
		cell.Key:SetFont(font(size / 3))
		cell.Names:SetFont(font(size / 2))
	end
	for _, sign in ipairs(self.signs) do
		sign.holder:SetDimensions(size, size)
		sign.Frame:SetDimensions(size, size)
		sign.Icon:SetDimensions(size - 2 * M.FRAME, size - 2 * M.FRAME)
		sign.Far:SetFont(font(size / 2))
	end
end

-- The marks, on a layer under the rest of the screen's furniture, and what finds the camera.
local function buildMarks()
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Marks")
	window:SetDrawTier(DT_LOW)
	window:SetDrawLayer(DL_BACKGROUND)
	window:SetAnchorFill(GuiRoot)
	window:SetMouseEnabled(false)
	M.camera = WINDOW_MANAGER:CreateControl(NAME .. "Camera", GuiRoot, CT_CONTROL)
	if M.camera.Create3DRenderSpace then
		M.camera:Create3DRenderSpace()
	end
	M.signs, M.marks = {}, {}
	for i = 1, M.MARKS do
		local holder = WINDOW_MANAGER:CreateControl(NAME .. "Mark" .. i, window, CT_CONTROL)
		holder:SetHidden(true)
		local sign = { holder = holder }
		for level, part in ipairs({ "Frame", "Icon", "Far" }) do
			local control = WINDOW_MANAGER:CreateControl(NAME .. "Mark" .. part .. i, holder, part == "Far" and CT_LABEL or CT_TEXTURE)
			control:SetDrawLevel(level)
			sign[part] = control
		end
		sign.Frame:SetAnchor(CENTER, holder, CENTER, 0, 0)
		sign.Icon:SetAnchor(CENTER, holder, CENTER, 0, 0)
		sign.Far:SetAnchor(TOP, holder, BOTTOM, 0, 0)
		M.signs[i] = sign
	end
end

-- The pictures and letters, made once.
function M:Build()
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	self.window, self.cells = window, {}
	local function make(i, part, kind, level)
		local control = WINDOW_MANAGER:CreateControl(NAME .. part .. i, window, kind)
		control:SetDrawLevel(level)
		control:SetHidden(true)
		self.cells[i][part] = control
		return control
	end
	local function letters(i, part, level, align)
		local label = make(i, part, CT_LABEL, level)
		label:SetHorizontalAlignment(align)
		label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
			label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
		end
		if label.SetMaxLineCount then
			label:SetMaxLineCount(1)
		end
	end
	for i = 1, M.CELLS do
		self.cells[i] = {}
		make(i, "Frame", CT_TEXTURE, 1)
		make(i, "Icon", CT_TEXTURE, 2)
		paint(make(i, "Patch", CT_TEXTURE, 3), M.COLOURS.patch)
		make(i, "Button", CT_TEXTURE, 4)
		letters(i, "Key", 4, TEXT_ALIGN_CENTER)
		letters(i, "Count", 4, TEXT_ALIGN_RIGHT)
		letters(i, "Names", 4, TEXT_ALIGN_LEFT)
	end
	buildMarks()
end

-- It looks only in a fight (unless that is switched off) and with no menu open.
function M:Refresh()
	local wanted = self.hud and (self.inCombat or not self.saved.combatOnly)
	if wanted and not self.looking then
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Look", M.LOOK_MS, function()
			M:Look()
		end)
	elseif self.looking and not wanted then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Look")
	end
	self.looking = wanted
	self:Look()
end

-- After any change to the settings: show it for a moment, with an example if there is nothing to say.
function M:Changed()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", M.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		M.previewing = false
		M:Look()
	end)
	self:Layout()
	self:Refresh()
end

function M:Reset()
	for key, usual in pairs(M.Sane()) do
		self.saved[key] = usual
	end
	self:Changed()
end

-- ---- chat ----

local HELP = "MissingBuffs: /mb look (what it watches, and what of yours it sees on each person), "
	.. "/mb combat (only in a fight, on or off), /mb alone (watch yourself when not in a group, on or off), "
	.. "/mb marks (mark people who are too far off, on or off), "
	.. "/mb horizontal or /mb vertical, /mb reset."

-- What it watches and what it reads, for when something looks wrong. It changes nothing.
function M.Report()
	local watching = {}
	for _, watched in ipairs(M.Watched()) do
		local gives = {}
		for i, buff in ipairs(watched.skill.buffs or {}) do
			gives[i] = english(buff)
		end
		watching[#watching + 1] = watched.name .. " (" .. (#gives > 0 and table.concat(gives, " and ") or "your own heal") .. ")"
	end
	local lines = { #watching > 0 and "Watching: " .. table.concat(watching, ", ") .. "."
		or "There is nothing on your bars that it watches." }
	local function person(tag)
		local yours = {}
		for i = 1, GetNumBuffs(tag) do
			local name, _, _, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
			if mine then
				yours[#yours + 1] = plain(name) .. " " .. tostring(id)
			end
		end
		local far = metres(tag)
		lines[#lines + 1] = plain(GetUnitName(tag)) .. (far and string.format(" (%d m): ", far) or " (elsewhere): ")
			.. (#yours > 0 and table.concat(yours, ", ") or "nothing of yours") .. "."
	end
	for i = 1, GetGroupSize() do
		local tag = GetGroupUnitTagByIndex(i)
		if tag then
			person(tag)
		end
	end
	if GetGroupSize() == 0 then
		person("player")
	end
	return lines
end

function M.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	local saved = M.saved
	if word == "look" then
		for _, report in ipairs(M.Report()) do
			say(report)
		end
	elseif word == "combat" then
		saved.combatOnly = not saved.combatOnly
		say(saved.combatOnly and "MissingBuffs: only in a fight." or "MissingBuffs: in and out of a fight.")
		M:Changed()
	elseif word == "alone" then
		saved.alone = not saved.alone
		say(saved.alone and "MissingBuffs: watches you when you are not in a group." or "MissingBuffs: only in a group.")
		M:Changed()
	elseif word == "marks" then
		saved.marks = not saved.marks
		say(saved.marks and "MissingBuffs: marks people your spells do not reach." or "MissingBuffs: marks nobody.")
		M:Changed()
	elseif word == "horizontal" or word == "vertical" then
		saved.vertical = word == "vertical"
		M:Changed()
	elseif word == "reset" then
		M:Reset()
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
	local halfWide = math.floor(GuiRoot:GetWidth() / 20) * 10
	local halfHigh = math.floor(GuiRoot:GetHeight() / 20) * 10
	local function slider(label, tooltip, key, low, high, step, unit)
		return {
			type = lib.ST_SLIDER,
			label = label,
			tooltip = tooltip,
			min = low,
			max = high,
			step = step,
			format = "%d",
			unit = unit or "",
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
	local function switch(label, tooltip, usual, get, set)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = usual,
			getFunction = get,
			setFunction = function(value)
				set(value and true or false)
				M:Changed()
			end,
		}
	end
	local function option(label, tooltip, key)
		return switch(label, tooltip, M.DEFAULTS[key], function()
			return M.saved[key]
		end, function(value)
			M.saved[key] = value
		end)
	end
	local layouts = { { name = "Horizontal", data = false }, { name = "Vertical", data = true } }
	local list = {
		{
			type = lib.ST_DROPDOWN,
			label = "Layout",
			tooltip = "Whether the spells go across or down. The first is always in the same place.",
			items = layouts,
			default = layouts[1].name,
			getFunction = function()
				return M.saved.vertical and layouts[2].name or layouts[1].name
			end,
			setFunction = function(_, name)
				M.saved.vertical = name == layouts[2].name
				M:Changed()
			end,
		},
		option("Names", "With the vertical layout: who is without it, beside each spell. Off: how many, as in the horizontal one.", "names"),
		slider("How many people", "Says nothing until this many people near you are without it. 1 suits a group of four; 2 or 3 is calmer in a trial.", "least", 1, 6, 1),
		slider("How early", "Counts a heal or buff as gone this long before it runs out, so there is time to cast.", "early", 0, 3, 1, " s"),
		option("Only in combat", "Off: it watches all the time.", "combatOnly"),
		option("When alone too", "Watches you when you are not in a group, which is a way to try it out.", "alone"),
		option("Mark people out of reach", "Puts the spell's picture over anybody who is without it and too far off for you to give it, with how much closer to go. Only you see it. An example shows over you for a few seconds as you change this.", "marks"),
		slider("How far to look", "Nobody further off than this is marked.", "away", M.MIN_AWAY, M.MAX_AWAY, 5, " m"),
		slider("Left and right", "0 is the middle of the screen. An example shows for a few seconds as you change it.", "x", -halfWide, halfWide, 10),
		slider("Up and down", "0 is the middle of the screen. Lower numbers are higher up.", "y", -halfHigh, halfHigh, 10),
		slider("Size", "How big the pictures are.", "icon", M.MIN_ICON, M.MAX_ICON, 4),
	}
	for _, kind in ipairs(M.KINDS) do
		local names = {}
		for i, skill in ipairs(kind.skills) do
			names[i] = skill.name
		end
		list[#list + 1] = switch(kind.label, "Watched when it is on one of your bars: " .. table.concat(names, ", ") .. ".", not kind.off, function()
			return not M.saved.skip[kind.key]
		end, function(value)
			M.saved.skip[kind.key] = not value
		end)
	end
	list[#list + 1] = {
		type = lib.ST_BUTTON,
		label = "Put it back",
		buttonText = "Put it back",
		tooltip = "Every setting back to how it started.",
		clickHandler = function()
			M:Reset()
		end,
	}
	panel:AddSettings(list)
end

-- ---- start ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

local function watchScene(scene, key)
	if scene then
		scene:RegisterCallback("StateChange", function(_, newState)
			M.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
			M.hud = M.scenes.hud or M.scenes.hudui or false
			M:Refresh()
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	MissingBuffsSaved = M.Sane(MissingBuffsSaved)
	M.saved = MissingBuffsSaved
	M.casts, M.seen, M.misses, M.types, M.marked = {}, {}, {}, {}, {}
	M.Learn()

	M:Build()
	M:Layout()

	-- Without the HUD's scenes to follow, it is simply there whenever combat allows.
	M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	M.hud = (not HUD_SCENE and not HUD_UI_SCENE) or M.scenes.hud or M.scenes.hudui
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		if HUD_SCENE or HUD_UI_SCENE then
			M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
			M.hud = M.scenes.hud or M.scenes.hudui
		end
		M.inCombat = IsUnitInCombat("player")
		M.Learn()
		M:Layout()
		M:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		M.inCombat = inCombat
		M:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
		local watched = M.InSlot(slot, GetActiveHotbarCategory())
		if watched then
			M.casts[watched.name] = { at = GetFrameTimeSeconds() }
			M:Look()
		end
	end)

	SLASH_COMMANDS["/missingbuffs"] = M.Command
	SLASH_COMMANDS["/mb"] = M.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
