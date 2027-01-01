-- WhichUltimate: shows one of the two ultimates on your bars when there is a good reason to use it,
-- with the reason in a word or two. Both are paid for from the same points, so using one puts off
-- the other. It only advises: it never uses anything.

local NAME = "WhichUltimate"
local W = {
	DEFAULTS = {
		x = 0, -- of the picture's middle, from the middle of the screen, in UI units
		y = -340, -- above where MissingBuffs starts out
		icon = 56,
		role = "auto",
		low = 50, -- per cent of health
		keep = true, -- a healer keeps points back for an emergency
		damage = true,
		buffs = true,
		name = true, -- of the ultimate, under its picture
		words = true,
	},
	ROLES = { "auto", "tank", "healer", "damage" },
	ROLE_NAMES = { auto = "Automatic", tank = "Tank", healer = "Healer", damage = "Damage" },
	SLOT = 8, -- the ultimate's place on a bar
	MIN_ICON = 32,
	MAX_ICON = 96,
	MIN_LOW = 20,
	MAX_LOW = 80,
	LOOK_MS = 300,
	PREVIEW_MS = 4000,
	HOLD = 1, -- seconds it stays after the reason has gone, so that it does not flicker
	SETTLE = 3, -- seconds a heal or shield has to work before another is asked for
	FALL = 0.25, -- how much of their health somebody loses for it to be falling fast
	FALL_IN = 2, -- in how many seconds
	BACK = 4, -- how many seconds Undo goes back
	BACK_GAIN = 0.3, -- and how much health that must give
	WORTH = 0.2, -- how much of its health an enemy must have left
	GLANCE = 5, -- seconds a strong enemy counts after you stop aiming at it
	STRONG = 3, -- the game's rank for one with a fancier health bar (MONSTER_DIFFICULTY_HARD)
	FONTS = { 48, 42, 34, 27, 22, 18 }, -- the game's bold controller fonts
	FRAME = 3,
	COLOURS = {
		front = { 0.45, 0.88, 0.45, 1 }, -- as WhichBar: green
		back = { 1, 0.55, 0.15, 1 }, -- orange
		patch = { 0, 0, 0, 0.75 },
	},
}
WhichUltimate = W

-- Every ultimate and its two morphs, by number and English name. For each: `cost`, for when the game
-- does not give it; `lasts`, how many seconds before it is worth using again; `reach` in metres, for
-- what helps others; and what it is good for:
--   heal (one = one person at a time), guard (protects the group), self (protects you),
--   undo (gives you back the health you had), raise (the dead), buff (the group),
--   damage (single = one enemy).
-- `least` is for one that is switched on and drains points: how many make it worth it.
W.ULTIMATES = {
	-- Dragonknight
	{ cost = 200, lasts = 15, reach = 8, buff = true, { 33963, "Dragonknight Standard" }, { 34021, "Standard of Might" } },
	{ cost = 200, lasts = 15, damage = true, { 33987, "Shifting Standard" } },
	{ cost = 125, damage = true, { 33658, "Dragon Leap" }, { 33668, "Take Flight" }, { 33679, "Ferocious Leap" } },
	{ cost = 200, lasts = 15, self = true, { 19982, "Magma Armor" } },
	{ cost = 200, lasts = 15, reach = 10, self = true, guard = true, { 33841, "Magma Shell" } },
	{ cost = 200, lasts = 10, self = true, damage = true, { 33852, "Corrosive Armor" } },
	-- Templar
	{ cost = 75, lasts = 6, damage = true, { 23784, "Radial Sweep" }, { 23794, "Everlasting Sweep" }, { 23788, "Crescent Sweep" } },
	{ cost = 250, lasts = 8, damage = true, { 24063, "Nova" }, { 24301, "Solar Prison" }, { 24320, "Solar Disturbance" } },
	{ cost = 125, lasts = 4, reach = 20, heal = true, { 27396, "Rite of Passage" }, { 27413, "Remembrance" }, { 27427, "Practiced Incantation" } },
	-- Sorcerer
	{ cost = 200, lasts = 15, damage = true, { 30538, "Summon Storm Atronach" }, { 30575, "Greater Storm Atronach" }, { 30553, "Summon Charged Atronach" } },
	{ cost = 225, lasts = 12, reach = 28, guard = true, { 29844, "Negate Magic" } },
	{ cost = 225, lasts = 12, reach = 28, guard = true, damage = true, { 29861, "Suppression Field" } },
	{ cost = 225, lasts = 12, reach = 28, heal = true, { 29881, "Absorption Field" } },
	{ cost = 25, least = 100, damage = true, { 30354, "Overload" }, { 30366, "Power Overload" }, { 30381, "Energy Overload" } },
	-- Nightblade
	{ cost = 70, lasts = 8, damage = true, single = true, { 37518, "Death Stroke" }, { 37532, "Incapacitating Strike" }, { 37545, "Soul Harvest" } },
	{ cost = 200, lasts = 13, reach = 5, guard = true, { 37696, "Consuming Darkness" }, { 37744, "Bolstering Darkness" } },
	{ cost = 200, lasts = 13, reach = 5, guard = true, damage = true, { 37713, "Veil of Blades" } },
	{ cost = 150, damage = true, { 36166, "Soul Shred" }, { 36207, "Soul Tether" } },
	{ cost = 150, lasts = 4, reach = 8, heal = true, { 36186, "Soul Siphon" } },
	-- Warden
	{ cost = 75, damage = true, single = true, bear = true, { 85985, "Feral Guardian" }, { 85989, "Eternal Guardian" }, { 85993, "Wild Guardian" } },
	{ cost = 90, lasts = 6, reach = 28, heal = true, { 93968, "Secluded Grove" }, { 93971, "Enchanted Forest" }, { 93974, "Healing Thicket" } },
	{ cost = 200, lasts = 8, reach = 10, guard = true, damage = true, { 86112, "Sleet Storm" }, { 86116, "Northern Storm" }, { 86120, "Permafrost" } },
	-- Necromancer
	{ cost = 250, lasts = 20, self = true, { 115001, "Bone Goliath Transformation" }, { 118664, "Pummeling Goliath" } },
	{ cost = 250, lasts = 20, self = true, damage = true, { 118279, "Ravenous Goliath" } },
	{ cost = 150, lasts = 12, damage = true, { 122174, "Frozen Colossus" }, { 122395, "Pestilent Colossus" }, { 122388, "Glacial Colossus" } },
	{ cost = 335, reach = 28, raise = true, { 115410, "Reanimate" }, { 118367, "Renewing Animation" }, { 118379, "Animate Blastbones" } },
	-- Arcanist
	{ cost = 200, lasts = 15, reach = 28, heal = true, buff = true, { 183709, "Vitalizing Glyphic" }, { 193794, "Glyphic of the Tides" }, { 193558, "Resonating Glyphic" } },
	{ cost = 175, lasts = 6, damage = true, { 189791, "The Unblinking Eye" }, { 189837, "The Tide King's Gaze" }, { 189867, "The Languid Eye" } },
	{ cost = 200, lasts = 10, self = true, { 183676, "Gibbering Shield" }, { 192372, "Sanctum of the Abyssal Sea" } },
	{ cost = 200, lasts = 10, reach = 10, self = true, guard = true, { 192380, "Gibbering Shelter" } },
	-- Weapons
	{ cost = 175, lasts = 4, damage = true, single = true, { 86586, "Rapid Fire" }, { 86603, "Toxic Barrage" }, { 86620, "Ballista" } },
	{ cost = 250, lasts = 7, damage = true, { 86485, "Elemental Storm" }, { 86510, "Elemental Rage" }, { 86534, "Eye of the Storm" } },
	{ cost = 150, lasts = 8, damage = true, { 86370, "Lacerate" }, { 86393, "Rend" }, { 86410, "Thrive in Chaos" } },
	{ cost = 135, lasts = 6, self = true, { 86322, "Shield Wall" }, { 86333, "Spell Wall" }, { 86345, "Shield Discipline" } },
	{ cost = 125, lasts = 5, reach = 28, heal = true, one = true, { 86425, "Panacea" }, { 86454, "Life Giver" } },
	{ cost = 125, lasts = 5, reach = 28, heal = true, one = true, buff = true, { 86475, "Light's Champion" } },
	{ cost = 150, damage = true, { 86275, "Berserker Strike" }, { 86284, "Onslaught" }, { 86295, "Berserker Rage" } },
	-- Guilds, Alliance War and world
	{ cost = 125, lasts = 6, damage = true, { 42566, "Dawnbreaker" }, { 42586, "Flawless Dawnbreaker" }, { 42598, "Dawnbreaker of Smiting" } },
	{ cost = 200, lasts = 10, damage = true, { 42467, "Meteor" }, { 42478, "Ice Comet" }, { 42492, "Shooting Star" } },
	{ cost = 165, undo = true, { 103478, "Undo" }, { 103557, "Precognition" }, { 103564, "Temporal Guard" } },
	{ cost = 250, lasts = 30, reach = 20, buff = true, { 46529, "War Horn" }, { 46537, "Aggressive Horn" }, { 46546, "Sturdy Horn" } },
	{ cost = 250, lasts = 30, reach = 12, guard = true, { 46609, "Barrier" }, { 46614, "Reviving Barrier" }, { 46622, "Replenishing Barrier" } },
	{ cost = 175, lasts = 5, damage = true, single = true, { 43093, "Soul Strike" }, { 43099, "Soul Assault" }, { 43109, "Shatter Soul" } },
	{ cost = 335, lasts = 20, self = true, { 41920, "Blood Scion" }, { 41926, "Swarming Scion" }, { 41937, "Perfect Scion" } },
	{ cost = 100, lasts = 30, damage = true, { 42358, "Werewolf Transformation" }, { 42367, "Pack Leader" }, { 42379, "Werewolf Berserker" } },
}

W.EXAMPLE = { id = 86454, name = "Life Giver", bar = "back", words = "2 low" } -- for when there is none on your bars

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

-- A name as it is read, without the grammar marks some languages carry ("Lebensspender^m").
local function plain(name)
	return type(name) == "string" and (string.gsub(name, "%^.*$", "")) or ""
end

-- ---- settings kept between sessions ----

function W.Sane(saved)
	local out = {}
	saved = type(saved) == "table" and saved or {}
	for key, usual in pairs(W.DEFAULTS) do
		if type(saved[key]) == type(usual) then
			out[key] = saved[key]
		else
			out[key] = usual
		end
	end
	if saved.y == -320 and saved.name == nil then
		out.y = W.DEFAULTS.y -- where 0.1.0 started out, before there was a name to make room for
	end
	out.icon = clamp(math.floor(out.icon), W.MIN_ICON, W.MAX_ICON)
	out.low = clamp(math.floor(out.low), W.MIN_LOW, W.MAX_LOW)
	out.role = W.ROLE_NAMES[out.role] and out.role or "auto"
	return out
end

-- ---- what the game says ----

-- Ultimates are known by name, in the game's own language: each rank of one has a number of its own.
function W.Learn()
	W.known = {}
	for _, ultimate in ipairs(W.ULTIMATES) do
		ultimate.names = {}
		for _, form in ipairs(ultimate) do
			local name = plain(GetAbilityName(form[1], "player"))
			for _, called in ipairs({ form[2], name }) do
				if called ~= "" then
					W.known[called] = ultimate
					ultimate.names[called] = true
				end
			end
		end
		W.bear = ultimate.bear and ultimate or W.bear
	end
end

-- The ultimate on a bar: { name, id, picture, bar, active, cost, listed, what }. `what` is nil for one it does
-- not know, and `listed` true when the cost is from the list above. Nil when there is none.
function W.OnBar(hotbar)
	local id = GetSlotBoundId(W.SLOT, hotbar)
	if not id or id == 0 then
		return nil
	end
	local name = plain(GetAbilityName(id, "player"))
	-- With the bear out, the slot holds its attack instead ("Guardian's Wrath").
	local what = W.known[name] or (string.find(name, "^Guardian's ") and W.bear) or nil
	local cost = GetSlotAbilityCost and COMBAT_MECHANIC_FLAGS_ULTIMATE
		and GetSlotAbilityCost(W.SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, hotbar) or 0
	local listed = cost <= 0
	if listed then
		cost = what and what.cost or 0
	end
	-- The picture on the bar itself: the ability's own can be another than the one you know.
	local picture = GetSlotTexture and GetSlotTexture(W.SLOT, hotbar) or ""
	return { name = name, id = id, picture = picture ~= "" and picture or GetAbilityIcon(id), bar = hotbar == HOTBAR_CATEGORY_BACKUP and "back" or "front",
		active = GetActiveHotbarCategory() == hotbar, cost = cost, listed = listed, what = what }
end

local function points()
	if not COMBAT_MECHANIC_FLAGS_ULTIMATE then
		return nil
	end
	local now, most = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
	return now, most and most > 0 and most or 500
end

-- What part of their health somebody has left, or nil when the game does not say.
local function left(tag)
	local now, most = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
	if now and most and most > 0 then
		return now / most
	end
end

-- How far off somebody is in metres, or nil when they are in another zone.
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

function W.Pvp()
	return (IsPlayerInAvAWorld and IsPlayerInAvAWorld()) or (IsActiveWorldBattleground and IsActiveWorldBattleground()) or false
end

-- Your role, and where that is from.
function W.Role()
	if W.saved.role ~= "auto" then
		return W.saved.role, "your setting"
	end
	local function called(role)
		return role and ((role == LFG_ROLE_TANK and "tank") or (role == LFG_ROLE_HEAL and "healer") or (role == LFG_ROLE_DPS and "damage")) or nil
	end
	local role = GetGroupSize() > 0 and GetGroupMemberSelectedRole and called(GetGroupMemberSelectedRole("player"))
	if role then
		return role, "from your group"
	end
	role = GetSelectedLFGRole and called(GetSelectedLFGRole())
	if role then
		return role, "from what you chose for dungeons"
	end
	return "damage", "the game does not say"
end

-- You, your group and your companion: { name, you, companion, dead, far, left, fell, before }.
-- `fell` is how much was lost in the last moments, and `before` what they had four seconds ago.
function W.People()
	local list, now = {}, GetFrameTimeSeconds()
	local function add(tag, more)
		local person = more or {}
		person.name = plain(GetUnitName(tag))
		person.dead = IsUnitDead(tag)
		person.far = person.you and 0 or metres(tag)
		person.left = left(tag)
		list[#list + 1] = person
		if person.dead or not person.left then
			W.past[person.name] = nil
			return
		end
		local past = W.past[person.name] or {}
		W.past[person.name] = past
		past[#past + 1] = { at = now, left = person.left }
		while now - past[1].at > W.BACK + 0.5 do
			table.remove(past, 1)
		end
		local most = person.left
		for _, sample in ipairs(past) do
			if now - sample.at <= W.FALL_IN then
				most = math.max(most, sample.left)
			end
		end
		person.fell = most - person.left
		person.before = now - past[1].at >= W.BACK - 0.5 and past[1].left or nil
	end
	add("player", { you = true })
	for i = 1, GetGroupSize() do
		local tag = GetGroupUnitTagByIndex(i)
		if tag and DoesUnitExist(tag) and IsUnitOnline(tag) and not AreUnitsEqual(tag, "player") then
			add(tag)
		end
	end
	if DoesUnitExist("companion") then
		add("companion", { companion = true })
	end
	return list
end

local function hostile(tag)
	return DoesUnitExist(tag) and not IsUnitDead(tag) and (not IsUnitAttackable or IsUnitAttackable(tag))
end

-- The best reason to spend points on the enemy: the words, and the same for the fight's report.
-- Then whether you aim at any enemy, and whether at a hurt enemy player.
function W.Enemies()
	local now, words, reason = GetFrameTimeSeconds(), nil, nil
	for i = 1, MAX_BOSSES or 12 do
		if hostile("boss" .. i) and (left("boss" .. i) or 1) >= W.WORTH then
			words, reason = "Boss", "boss"
		end
	end
	local aimed, hurt = hostile("reticleover"), false
	if aimed then
		local health = left("reticleover") or 1
		if IsUnitPlayer and IsUnitPlayer("reticleover") then
			hurt = health <= W.saved.low / 100
		elseif GetUnitDifficulty and GetUnitDifficulty("reticleover") >= (MONSTER_DIFFICULTY_HARD or W.STRONG) then
			W.strong = health >= W.WORTH and now or nil
		end
	end
	if not words and W.strong and now - W.strong <= W.GLANCE then
		words, reason = "Strong enemy", "strong enemy"
	end
	return words, reason, aimed, hurt
end

-- Whether an ultimate, or another form of it, is already on you, whoever cast it.
local function onYou(what)
	if not GetNumBuffs then
		return false
	end
	for i = 1, GetNumBuffs("player") do
		local name, _, ends = GetUnitBuffInfo("player", i)
		if what.names[plain(name)] and (not ends or ends == 0 or ends > GetFrameTimeSeconds()) then
			return true
		end
	end
	return false
end

-- ---- which one, and why ----

-- The people an ultimate would help: how many are alive, low, falling fast and dead; the worst off;
-- and how many must be in trouble for it to be the group and not one person.
local function around(people, reach)
	local low = W.saved.low / 100
	local a = { alive = 0, players = 0, low = 0, falling = 0, dead = 0 }
	for _, person in ipairs(people) do
		if person.far and person.far <= reach then
			if person.dead then
				a.dead = a.dead + (person.companion and 0 or 1)
			elseif person.left then
				a.alive = a.alive + 1
				a.players = a.players + (person.companion and 0 or 1)
				a.low = a.low + (person.left <= low and 1 or 0)
				a.falling = a.falling + (person.fell >= W.FALL and 1 or 0)
				if not person.companion and (not a.worst or person.left < a.worst.left) then
					a.worst = person
				end
			end
		end
	end
	a.alone = a.players <= 1
	a.need = a.alone and 1 or math.max(2, math.ceil(a.alive / 4))
	return a
end

local function isLow(person)
	return person.you and "You are low" or person.name .. " is low"
end

-- An emergency this ultimate would help with: how urgent (lowest first), the words, and the reason.
local function rescue(what, people, role)
	local you, low, best = people[1], W.saved.low / 100, nil
	local function offer(rank, words, reason)
		if not best or rank < best.rank then
			best = { rank = rank, words = words, reason = reason }
		end
	end
	local fallen = you.fell and you.fell >= W.FALL
	if what.self and you.left then
		if you.left <= low then
			offer(role == "tank" and 0.5 or 1.5, "You are low", "you low")
		elseif role == "tank" and fallen then
			offer(2, "Health falling", "health falling")
		end
	end
	if what.undo and you.left and you.left <= low and you.before and you.before - you.left >= W.BACK_GAIN then
		offer(1.5, "You are low", "you low")
	end
	if what.heal or what.guard or what.raise then
		local near = around(people, what.reach)
		local many = near.low >= near.need
		if near.alone then
			many = false
			if (what.heal or what.guard) and you.left and you.left <= low then
				offer(what.heal and 1 or 1.4, "You are low", "you low")
			end
		end
		if many then
			offer(what.heal and (what.one and 1.2 or 1) or 1.4, near.low .. " low", "people low")
		elseif what.heal and near.worst and near.worst.left <= low / 2 then
			offer(what.one and 1 or 1.2, isLow(near.worst), near.worst.you and "you low" or "people low")
		end
		if what.guard and near.falling >= near.need and not (near.alone and not fallen) then
			offer(2, "Health falling", "health falling")
		end
		if what.raise and near.dead >= 2 then
			offer(4, near.dead .. " down", "people down")
		end
	end
	return best
end

-- What the two ultimates are worth now. Gives the best { picture, name, bar, words, reason, cost }, or nil
-- and, where there is one, why not.
function W.Choose()
	local now, have, most = GetFrameTimeSeconds(), points()
	local people, active = W.People(), GetActiveHotbarCategory()
	local words, reason, aimed, hurt = W.Enemies()
	if not have or people[1].dead or (active ~= HOTBAR_CATEGORY_PRIMARY and active ~= HOTBAR_CATEGORY_BACKUP) then
		return nil
	end
	local role, both, kept = W.Role(), {}, nil
	for _, hotbar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
		local ultimate = W.OnBar(hotbar)
		if ultimate and ultimate.what then
			both[#both + 1] = ultimate
			if ultimate.what.heal or ultimate.what.guard then
				kept = math.min(kept or ultimate.cost, ultimate.cost)
			end
		end
	end
	if role ~= "healer" or not W.saved.keep then
		kept = nil
	end

	local best, short, wanted, spends = nil, nil, nil, {}
	local function offer(ultimate, rank, why, because)
		rank = rank + (ultimate.active and 0 or 0.01) -- as good as each other: no need to swap
		if not best or rank < best.rank then
			best = { rank = rank, picture = ultimate.picture, name = ultimate.name, bar = ultimate.bar, cost = ultimate.cost, words = why, reason = because }
		end
	end
	for _, ultimate in ipairs(both) do
		local what = ultimate.what
		if now >= (W.rest[ultimate.name] or 0) then
			local help = now >= W.settled and rescue(what, people, role)
			if help then
				if have >= ultimate.cost then
					offer(ultimate, help.rank, help.words, help.reason)
				else
					short = short or "there are not enough points for " .. ultimate.name
				end
			end
			local ready = not (what.buff or what.least) or not onYou(what)
			local function spend(kind, rank, why, because)
				spends[#spends + 1] = { ultimate = ultimate, kind = kind, rank = rank, words = why, reason = because }
				if not wanted or rank < wanted.rank then
					wanted = spends[#spends]
				end
			end
			if ready and what.damage and W.saved.damage then
				local first = role == "damage" and 10 or 20
				if words then
					spend("damage", first + (what.single and 0 or 1), words, reason)
				elseif hurt then
					spend("damage", first + (what.single and 0 or 1), "Enemy low", "enemy low")
				elseif aimed and have >= most then
					spend("damage", first + (what.single and 1 or 0), "Points full", "points full")
				end
			end
			if ready and what.buff and W.saved.buffs and words then
				local near, all = around(people, what.reach), 0
				for _, person in ipairs(people) do
					all = all + (person.companion and 0 or 1)
				end
				if near.players * 2 >= all then
					spend("buff", role == "damage" and 20 or 10, words, reason)
				end
			end
		end
	end
	-- Both are paid for from the same points: the lesser use waits while the better one is saved for.
	for _, use in ipairs(spends) do
		local cost = math.max(use.ultimate.cost, use.ultimate.what.least or 0)
		if use.kind == wanted.kind then
			if have < cost then
				short = short or "there are not enough points for " .. use.ultimate.name
			elseif kept and have < math.min(most, cost + kept) then
				short = short or "points are kept for an emergency"
			else
				offer(use.ultimate, use.rank, use.words, use.reason)
			end
		end
	end
	return best, short
end

-- ---- the picture ----

-- The controller's picture for the ultimate's buttons and its shape, or their name.
local function button()
	if not GetHighestPriorityActionBindingInfoFromName then
		return nil
	end
	local key = GetHighestPriorityActionBindingInfoFromName("GAMEPAD_ACTION_BUTTON_" .. W.SLOT, true)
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

local function font(high)
	for _, size in ipairs(W.FONTS) do
		if size <= high then
			return "ZoFontGamepadBold" .. size
		end
	end
	return "ZoFontGamepadBold" .. W.FONTS[#W.FONTS]
end

local function paint(control, colour)
	control:SetColor(colour[1], colour[2], colour[3], colour[4])
end

local function put(control, x, y, width, height)
	control:ClearAnchors()
	control:SetAnchor(TOPLEFT, W.window, TOPLEFT, x, y)
	control:SetDimensions(width, height)
end

function W:Build()
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	self.window, self.parts = window, {}
	for i, part in ipairs({ "Frame", "Icon", "Patch", "Button", "Key", "Name", "Words" }) do
		local letters = part == "Key" or part == "Name" or part == "Words"
		local made = WINDOW_MANAGER:CreateControl(NAME .. part, window, letters and CT_LABEL or CT_TEXTURE)
		made:SetDrawLevel(i)
		if letters then
			made:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
			made:SetVerticalAlignment(TEXT_ALIGN_CENTER)
			if made.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
				made:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
			end
			if made.SetMaxLineCount then
				made:SetMaxLineCount(1)
			end
		end
		self.parts[part] = made
	end
	paint(self.parts.Patch, W.COLOURS.patch)
end

-- The name and the words go under the picture, in a wider space with the picture in its middle.
function W:Layout()
	local saved, parts = self.saved, self.parts
	local size = saved.icon
	local line = math.floor(size / 2)
	local first = size + 4
	local second = first + (saved.name and line or 0)
	local width, height = size * 6, second + line
	local halfWide, halfHigh = math.floor(GuiRoot:GetWidth() / 2), math.floor(GuiRoot:GetHeight() / 2)
	local half = math.floor(size / 2)
	saved.x = clamp(saved.x, width / 2 - halfWide, halfWide - width / 2)
	saved.y = clamp(saved.y, half - halfHigh, halfHigh - height + half)
	self.window:ClearAnchors()
	self.window:SetAnchor(TOPLEFT, GuiRoot, CENTER, saved.x - width / 2, saved.y - half)
	self.window:SetDimensions(width, height)
	local x = (width - size) / 2
	put(parts.Frame, x, 0, size, size)
	put(parts.Icon, x + W.FRAME, W.FRAME, size - 2 * W.FRAME, size - 2 * W.FRAME)
	put(parts.Name, 0, first, width, line)
	put(parts.Words, 0, second, width, line)
	parts.Key:SetFont(font(size / 3))
	parts.Name:SetFont(font(size / 2.5))
	parts.Words:SetFont(font(size / 2))
end

function W:Draw(shown)
	local parts, size = self.parts, self.saved.icon
	self.window:SetHidden(shown == nil)
	if not shown then
		return
	end
	paint(parts.Frame, W.COLOURS[shown.bar])
	parts.Icon:SetTexture(shown.picture or GetAbilityIcon(shown.id))
	parts.Name:SetText(shown.name)
	parts.Name:SetHidden(not self.saved.name)
	parts.Words:SetText(shown.words)
	parts.Words:SetHidden(not self.saved.words)
	local picture, shape, name = button()
	parts.Patch:SetHidden(not (picture or name))
	parts.Button:SetHidden(not picture)
	parts.Key:SetHidden(picture ~= nil or not name)
	if picture or name then
		local high = math.floor(size / 2)
		local wide = math.min(size, math.floor(high * shape))
		local top = picture and parts.Button or parts.Key
		-- Beside the picture: over it, it would hide the half that tells the forms of a skill apart.
		for _, control in ipairs({ parts.Patch, top }) do
			put(control, size * 3 + math.floor(size / 2) + 4, math.floor((size - high) / 2), wide, high)
		end
		if picture then
			top:SetTexture(picture)
		else
			top:SetText(name)
		end
	end
end

-- One of your own, so that it looks as it will in a fight.
local function example()
	local mine = W.OnBar(HOTBAR_CATEGORY_BACKUP) or W.OnBar(HOTBAR_CATEGORY_PRIMARY)
	return mine and { picture = mine.picture, name = mine.name, bar = mine.bar, words = W.EXAMPLE.words } or W.EXAMPLE
end

function W:Look()
	local now, shown = GetFrameTimeSeconds(), nil
	if self.looking then
		shown = W.Choose()
		if shown then
			self.held = { what = shown, at = now }
		elseif self.held then
			local active, have = GetActiveHotbarCategory(), points()
			if now - self.held.at <= W.HOLD and have and have >= self.held.what.cost and not IsUnitDead("player")
				and (active == HOTBAR_CATEGORY_PRIMARY or active == HOTBAR_CATEGORY_BACKUP) then
				shown = self.held.what
			else
				self.held = nil
			end
		end
	else
		self.held = nil
	end
	W.Tally(shown)
	self:Draw(shown or (self.previewing and example()) or nil)
end

-- It looks only in a fight, or all the time in PvP, and with no menu open.
function W:Refresh()
	local wanted = self.hud and (self.inCombat or W.Pvp())
	if wanted and not self.looking then
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Look", W.LOOK_MS, function()
			W:Look()
		end)
	elseif self.looking and not wanted then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Look")
	end
	self.looking = wanted
	self:Look()
end

-- After any change to the settings: show it for a moment, with an example if there is nothing to say.
function W:Changed()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", W.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		W.previewing = false
		W:Look()
	end)
	self:Layout()
	self:Refresh()
end

function W:Reset()
	for key, usual in pairs(W.DEFAULTS) do
		self.saved[key] = usual
	end
	self:Changed()
end

-- ---- what it suggested, and what you did ----

local function entry(shown)
	local key = shown.name .. " (" .. shown.reason .. ")"
	W.asked[key] = W.asked[key] or { times = 0, total = 0, followed = 0, wait = 0 }
	return W.asked[key], key
end

function W.Tally(shown)
	local now, on = GetFrameTimeSeconds(), W.on
	local key = shown and shown.name .. " (" .. shown.reason .. ")"
	if on and on.key ~= key then
		W.asked[on.key].total = W.asked[on.key].total + now - on.since
		on.gone, W.last, W.on = now, on, nil
	end
	if shown and not W.on then
		local asked = entry(shown)
		asked.times = asked.times + 1
		W.on = { key = key, name = shown.name, since = now }
	end
end

function W.Used()
	local ultimate = W.OnBar(GetActiveHotbarCategory())
	if not ultimate then
		return
	end
	local now, what = GetFrameTimeSeconds(), ultimate.what or {}
	-- One that has only just gone from the screen still counts as asked for.
	local on = W.on or (W.last and now - W.last.gone <= W.HOLD and W.last) or nil
	if on and on.name == ultimate.name then
		local asked = W.asked[on.key]
		asked.followed, asked.wait = asked.followed + 1, asked.wait + now - on.since
	else
		W.unasked[ultimate.name] = (W.unasked[ultimate.name] or 0) + 1
	end
	W.Tally(nil)
	W.last, W.held = nil, nil
	W.rest[ultimate.name] = now + (what.lasts or 3)
	if what.heal or what.guard or what.self or what.undo or what.raise then
		W.settled = now + W.SETTLE
	end
	W:Look()
end

function W.Begin()
	W.asked, W.unasked, W.last = {}, {}, nil
	if W.on then
		W.asked[W.on.key] = { times = 1, total = 0, followed = 0, wait = 0 }
		W.on.since = GetFrameTimeSeconds()
	end
end

local function times(n)
	return n == 1 and "once" or n .. " times"
end

local function sorted(list)
	local keys = {}
	for key in pairs(list) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	return keys
end

function W.FightReport()
	local lines, now, saved = {}, GetFrameTimeSeconds(), W.saved
	for _, key in ipairs(sorted(W.asked)) do
		local asked = W.asked[key]
		local total = asked.total + (W.on and W.on.key == key and now - W.on.since or 0)
		local followed = "not followed."
		if asked.followed > 0 then
			followed = string.format("followed %s, after %d s%s.", times(asked.followed), math.floor(asked.wait / asked.followed + 0.5),
				asked.followed > 1 and " on average" or "")
		end
		lines[#lines + 1] = string.format("Suggested %s %s, %d s in all; %s", key, times(asked.times), math.floor(total + 0.5), followed)
	end
	if #lines == 0 then
		lines[1] = "It suggested nothing in this fight."
	end
	for _, name in ipairs(sorted(W.unasked)) do
		lines[#lines + 1] = "Used " .. name .. " " .. times(W.unasked[name]) .. " without being asked."
	end
	local function set(on)
		return on and "on" or "off"
	end
	lines[#lines + 1] = "Set to: role " .. saved.role .. "; low " .. saved.low .. "%; keep points " .. set(saved.keep)
		.. "; damage " .. set(saved.damage) .. "; buffs " .. set(saved.buffs) .. "."
	for _, line in ipairs(W.Report()) do
		lines[#lines + 1] = line
	end
	return lines
end

FightLogSources = FightLogSources or {}
FightLogSources.WhichUltimate = {
	version = "0.1.2",
	start = function() W.Begin() end,
	report = function() return W.FightReport() end,
}

-- ---- chat ----

local HELP = "WhichUltimate: /wu look (what it reads, and what it would say now), /wu show (an example), "
	.. "/wu role auto, tank, healer or damage, /wu low 50 (what counts as low, in per cent), /wu reset."

local function uses(what)
	local list = {}
	local function add(on, text)
		if on then
			list[#list + 1] = text
		end
	end
	add(what.heal, what.one and "heals one person at a time" or "heals the group")
	add(what.guard, "protects the group")
	add(what.self, "protects you")
	add(what.undo, "gives you back the health you had")
	add(what.raise, "raises the dead")
	add(what.buff, "strengthens the group")
	add(what.damage, what.single and "hurts one enemy" or "hurts enemies")
	return table.concat(list, ", ")
end

-- A picture's name without its folder.
local function short(picture)
	return picture and picture ~= "" and (string.gsub(string.gsub(picture, "^.*/", ""), "%.dds$", "")) or "not given"
end

-- The picture of the form of a skill you have chosen, as the skills screen has it.
local function chosen(id)
	if not (GetAbilityProgressionXPInfoFromAbilityId and GetAbilityProgressionInfo and GetAbilityProgressionAbilityInfo) then
		return nil
	end
	local has, index = GetAbilityProgressionXPInfoFromAbilityId(id)
	if not has then
		return nil
	end
	local _, morph, rank = GetAbilityProgressionInfo(index)
	local _, picture = GetAbilityProgressionAbilityInfo(index, morph, rank)
	return picture
end

-- What it reads and what it makes of it, for when something looks wrong. It changes nothing.
function W.Report()
	local role, from = W.Role()
	local lines = { "Role: " .. role .. " (" .. from .. ")." }
	local have, most = points()
	lines[2] = have and "Points: " .. have .. " of " .. most .. "." or "The game does not say how many points you have."
	for _, bar in ipairs({ { "Front", HOTBAR_CATEGORY_PRIMARY }, { "Back", HOTBAR_CATEGORY_BACKUP } }) do
		local ultimate, text = W.OnBar(bar[2]), "no ultimate."
		if ultimate and ultimate.what then
			text = ultimate.name .. ", " .. ultimate.cost .. " points (from " .. (ultimate.listed and "its own list" or "the game") .. "): " .. uses(ultimate.what) .. "."
		elseif ultimate then
			text = ultimate.name .. ", which it does not know."
		end
		lines[#lines + 1] = bar[1] .. " bar: " .. text
		if ultimate then
			lines[#lines + 1] = "Pictures, " .. string.lower(bar[1]) .. " bar: on the bar " .. short(GetSlotTexture and GetSlotTexture(W.SLOT, bar[2]))
				.. "; of the ability " .. short(GetAbilityIcon(ultimate.id)) .. "; of its skill " .. short(chosen(ultimate.id)) .. "."
		end
	end
	local people = {}
	for i, person in ipairs(W.People()) do
		local health = person.dead and "dead" or person.left and math.floor(person.left * 100 + 0.5) .. "%" or "unknown"
		local far = not person.far and " in another place" or person.far >= 1 and " at " .. math.floor(person.far + 0.5) .. " m" or ""
		people[i] = (person.you and "you" or person.name) .. " " .. health .. far
	end
	lines[#lines + 1] = "Health: " .. table.concat(people, ", ") .. "."
	lines[#lines + 1] = (W.Enemies() or "No boss or strong enemy") .. "."
	local best, short = W.Choose()
	lines[#lines + 1] = best and "Now: " .. best.name .. ", " .. best.words .. "."
		or "Now: nothing to say" .. (short and ", as " .. short or "") .. "."
	return lines
end

function W.Command(text)
	local word, value = string.match(string.lower(text or ""), "^%s*(%a+)%s*(%w*)")
	local saved = W.saved
	if word == "look" then
		for _, line in ipairs(W.Report()) do
			say(line)
		end
	elseif word == "show" then
		W:Changed()
	elseif word == "role" then
		if W.ROLE_NAMES[value] then
			saved.role = value
			say("WhichUltimate: role " .. value .. ".")
			W:Changed()
		else
			say("WhichUltimate: the role can be auto, tank, healer or damage.")
		end
	elseif word == "low" and tonumber(value) then
		saved.low = clamp(math.floor(tonumber(value)), W.MIN_LOW, W.MAX_LOW)
		say("WhichUltimate: low is " .. saved.low .. "% of health.")
		W:Changed()
	elseif word == "reset" then
		W:Reset()
		say("WhichUltimate: every setting is back to how it started.")
	else
		say(HELP)
	end
end

-- ---- settings screen ----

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
			default = W.DEFAULTS[key],
			getFunction = function()
				return W.saved[key]
			end,
			setFunction = function(value)
				W.saved[key] = value
				W:Changed()
			end,
		}
	end
	local function option(label, tooltip, key)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = W.DEFAULTS[key],
			getFunction = function()
				return W.saved[key]
			end,
			setFunction = function(value)
				W.saved[key] = value and true or false
				W:Changed()
			end,
		}
	end
	local roles = {}
	for i, key in ipairs(W.ROLES) do
		roles[i] = { name = W.ROLE_NAMES[key], data = key }
	end
	panel:AddSettings({
		{
			type = lib.ST_DROPDOWN,
			label = "Your role",
			tooltip = "Automatic takes the role you have in your group, or the one you chose for dungeons. A tank looks after themselves first, a healer keeps points back, and a damage dealer hurts before buffing.",
			items = roles,
			default = W.ROLE_NAMES[W.DEFAULTS.role],
			getFunction = function()
				return W.ROLE_NAMES[W.saved.role]
			end,
			setFunction = function(_, name)
				for key, called in pairs(W.ROLE_NAMES) do
					if called == name then
						W.saved.role = key
					end
				end
				W:Changed()
			end,
		},
		slider("How low is low", "Two people this low, or one at half of it, is an emergency. Higher speaks up sooner.", "low", W.MIN_LOW, W.MAX_LOW, 5, "%"),
		option("Keep points for an emergency", "As a healer: suggests damage and buffs only when there would be enough left to heal or shield.", "keep"),
		option("Damage", "Suggests ultimates that hurt: on bosses and strong enemies, on a hurt enemy player, and when your points are full.", "damage"),
		option("Buffs", "Suggests ultimates that strengthen the group, when there is a boss or strong enemy.", "buffs"),
		option("Name", "The name of the ultimate, under its picture.", "name"),
		option("Say why", "The reason, in a word or two, under the picture.", "words"),
		slider("Left and right", "0 is the middle of the screen. An example shows for a few seconds as you change it.", "x", -halfWide, halfWide, 10),
		slider("Up and down", "0 is the middle of the screen. Lower numbers are higher up.", "y", -halfHigh, halfHigh, 10),
		slider("Size", "How big the picture is.", "icon", W.MIN_ICON, W.MAX_ICON, 4),
		{
			type = lib.ST_BUTTON,
			label = "Put it back",
			buttonText = "Put it back",
			tooltip = "Every setting back to how it started.",
			clickHandler = function()
				W:Reset()
			end,
		},
	})
end

-- ---- start ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

-- Without the HUD's scenes to follow, it is simply there whenever a fight allows.
local function onHud()
	W.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	W.hud = (not HUD_SCENE and not HUD_UI_SCENE) or W.scenes.hud or W.scenes.hudui
end

local function watchScene(scene, key)
	if scene then
		scene:RegisterCallback("StateChange", function(_, newState)
			W.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
			W.hud = W.scenes.hud or W.scenes.hudui or false
			W:Refresh()
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	WhichUltimateSaved = W.Sane(WhichUltimateSaved)
	W.saved = WhichUltimateSaved
	W.past, W.rest, W.settled = {}, {}, 0
	W.asked, W.unasked = {}, {}
	W.Learn()
	W:Build()
	W:Layout()
	onHud()
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		onHud()
		W.inCombat = IsUnitInCombat("player")
		W.past, W.strong = {}, nil
		W.Learn()
		W:Layout()
		W:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		W.inCombat = inCombat
		W.strong = inCombat and W.strong or nil
		W:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
		if slot == W.SLOT then
			W.Used()
		end
	end)

	SLASH_COMMANDS["/whichultimate"] = W.Command
	SLASH_COMMANDS["/wu"] = W.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
