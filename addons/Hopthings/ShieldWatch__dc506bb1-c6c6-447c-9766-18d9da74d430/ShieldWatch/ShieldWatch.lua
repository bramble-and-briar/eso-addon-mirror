-- ShieldWatch, a test version, for healers who shield their group.
--
-- 1. The marks. Around those of you, your group and your companion who need a shield, as they are hurt
--    or losing health fast and have none: two orange curves like parentheses, and the picture of the
--    spell to cast. In PvP, also a picture framed in blue of each of your shields that somebody well is
--    without. In PvP it looks all the time, elsewhere only in a fight (unless you want it always).
--    Only spells that shield others count, and no ultimates.
-- 2. What the game tells add-ons of the shields on other people, which the marks depend on. After each
--    shield spell you cast it watches for some seconds, and /sw look lists what it saw. It has to be kept,
--    as a shield is gone before a command can be typed.
--
-- How it knows whose shield it is: the game gives one amount for all the shields on a person. When that
-- grows just after you cast a shield spell, it is put down to that spell, for as long as the spell lasts
-- or until the amount is nought. The spell's own effect on the person counts as well, where there is one.

ShieldWatch = ShieldWatch or {}
local S = ShieldWatch
local NAME = "ShieldWatch"

S.FOLLOW = 8 -- how many seconds it watches after a cast
S.LAND = 1.5 -- and in how many a shield has to come to be put down to it
S.LOOK_MS = 250
S.EARLY = 0.5 -- seconds before a cast that an effect of it may seem to begin, by the server's clock
S.SHOW_MS = 30000 -- how long the example stays
S.PEOPLE = 4 -- in the example
S.LIVE_MS = 200
S.BARS = 1 -- how often your bars are read, in seconds
S.NAMES = 500 -- how many names are kept in their plain form
S.NEAR = 40 -- metres; those further off have no marks
S.CLOSE = 15 -- somebody this close should have got a shield
S.TRIES = 5 -- casts without a trace on anybody before a spell is given up
S.ENDING = 1.5 -- seconds left, or
S.THIN = 0.05 -- a share of health, at which a shield is nearly gone
S.HURT, S.LEAST_HURT, S.MOST_HURT = 70, 30, 100 -- per cent of health, below which somebody without a shield needs one
S.FALL = 0.25 -- or when they have lost this share of it
S.FALL_IN = 2 -- in so many seconds
S.HOLD = 1.5 -- how long a need is shown after they are well again, so that it does not flicker
S.NEEDS = 200 -- how many of those are kept for FightLog
S.SIDE = 14 -- how many small pieces make a curve
S.BODY = 200 -- how tall somebody is taken to be, in centimetres
S.LEAST = 130 -- the least height the marks shrink to, far off
S.EDGE = 60 -- how far from the edge of the screen a picture waits
S.BLUE, S.ORANGE = { 0.35, 0.7, 1, 0.9 }, { 1, 0.55, 0.15, 0.9 }

-- Spells that give a shield, listed even when nothing was seen of it.
S.SPELLS = {
	"Chakram Shields", "Chakram of Destiny", "Tidal Chakram", "Runespite Ward", "Spiteward of the Lucid Mind", "Impervious Runeward",
	"Gibbering Shield", "Sanctum of the Abyssal Sea", "Gibbering Shelter",
	"Obsidian Shield", "Igneous Shield", "Fragmented Shield", "Stonefist", "Superheated Ward", "Volcanic Ward", "Earthshield Mantle", "Magma Shell", "Ferocious Leap",
	"Conjured Ward", "Hardened Ward", "Regenerative Ward", "Daedric Refuge", "Sun Shield", "Radiant Ward", "Blazing Shield",
	"Crystallized Shield", "Crystallized Slab", "Shimmering Shield",
	"Steadfast Ward", "Ward Ally", "Healing Ward", "Life Giver", "Wall of Frost", "Unstable Wall of Frost", "Blockade of Frost",
	"Defensive Posture", "Defensive Stance", "Absorb Missile", "Shielded Assault", "Cleave", "Brawler",
	"Annulment", "Dampen Magic", "Harness Magicka", "Bone Shield", "Spiked Bone Shield", "Bone Surge",
	"Barrier", "Reviving Barrier", "Replenishing Barrier",
	"Warding Burst", "Warding Soul", "Warding Smash", "Warding Contingency", -- scribed
}
-- Those whose shields come later than the others', or last longer, in seconds after the cast.
S.TIMES = {
	["Gibbering Shelter"] = { land = 10, follow = 15 }, -- the others get theirs when you are hit
	["Warding Contingency"] = { land = 10, follow = 19 }, -- waits for your next spell
	["Barrier"] = { follow = 31 },
	["Reviving Barrier"] = { follow = 31 },
	["Replenishing Barrier"] = { follow = 31 },
}
-- Those the marks are for: they shield others, and can be cast again and again. In seconds.
S.OTHERS = {
	["Chakram Shields"] = 6, ["Chakram of Destiny"] = 6, ["Tidal Chakram"] = 6,
	["Superheated Ward"] = 6, ["Volcanic Ward"] = 6, ["Obsidian Shield"] = 6, ["Igneous Shield"] = 6, ["Fragmented Shield"] = 6,
	["Steadfast Ward"] = 6, ["Ward Ally"] = 6, ["Healing Ward"] = 6,
	["Warding Burst"] = 6, ["Warding Soul"] = 6,
}
S.EXAMPLES = { 183447, 41310 } -- Chakram Shields and Steadfast Ward, for their pictures

local HELP = "ShieldWatch (test version): cast your shield spells near your group or companion, then /sw look lists what it saw. "
	.. "/sw marks: marks round those who need a shield, on or off. /sw hurt 70: below how much health, in per cent, somebody does. /sw always: outside PvP, show them all the time or only in a fight. "
	.. "/sw show draws an example for half a minute (again to stop it)."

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

-- A name without the game's grammar marks. Kept, as the same few are asked for many times a second.
local names, kept = {}, 0
local function plain(name)
	if type(name) ~= "string" then
		return ""
	end
	local short = names[name]
	if not short then
		if kept >= S.NAMES then
			names, kept = {}, 0
		end
		short = string.gsub(name, "%^.*$", "")
		names[name], kept = short, kept + 1
	end
	return short
end

-- ---- reading the game ----

-- How much shield somebody has in all, or nil where the game does not say.
local function shieldOn(tag)
	if not (GetUnitAttributeVisualizerEffectInfo and ATTRIBUTE_VISUAL_POWER_SHIELDING and STAT_MITIGATION
		and ATTRIBUTE_HEALTH and COMBAT_MECHANIC_FLAGS_HEALTH) then
		return nil
	end
	return GetUnitAttributeVisualizerEffectInfo(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH) or 0
end

local function here(tag)
	if not GetUnitRawWorldPosition then
		return true
	end
	local mine, theirs = GetUnitRawWorldPosition("player"), GetUnitRawWorldPosition(tag)
	return mine == theirs
end

-- Whether your companion is out, and has arrived.
local function withCompanion()
	return HasActiveCompanion ~= nil and HasActiveCompanion() and DoesUnitExist("companion")
end

-- The tags of you, your group and your companion, in that order: those alive, connected and in the same place.
local function people()
	local tags = { "player" }
	for i = 1, GetGroupSize() do
		local tag = GetGroupUnitTagByIndex(i)
		if tag and not AreUnitsEqual(tag, "player") and not IsUnitDead(tag) and IsUnitOnline(tag) and here(tag) then
			tags[#tags + 1] = tag
		end
	end
	if withCompanion() and not IsUnitDead("companion") and here("companion") then
		tags[#tags + 1] = "companion"
	end
	return tags
end

-- The name of the spell in a slot of a bar, or of the one you are on.
local function spellIn(slot, bar)
	bar = bar or GetActiveHotbarCategory()
	local kind = GetSlotType and GetSlotType(slot, bar)
	if kind ~= nil and kind == ACTION_TYPE_NOTHING then
		return ""
	elseif kind ~= nil and kind ~= ACTION_TYPE_ABILITY then
		return GetSlotName and plain(GetSlotName(slot, bar)) or "" -- a scribed one's number is of another kind
	end
	return plain(GetAbilityName(GetSlotBoundId(slot, bar)))
end

-- ---- watching what a cast does ----

-- Reading effects is the costly part, as each gives several names and pictures. So only shield spells
-- are watched, and after the time a shield takes to land only those who got something of yours.

-- What is on somebody now, against what the cast left. `on` is used again for each person.
local on = {}
local function readEffects(person, cast, since)
	for id in pairs(on) do
		on[id] = nil
	end
	for i = 1, GetNumBuffs(person.tag) do
		local name, from, ends, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(person.tag, i)
		on[id] = true
		if since <= cast.land and from >= cast.at - S.EARLY then
			local effect = person.new[id]
			if not effect then
				effect = { id = id }
				person.new[id] = effect
				person.order[#person.order + 1] = effect
			end
			if not effect.name or (mine and not effect.mine) then -- another's of the same spell does not hide yours
				effect.name, effect.lasts, effect.mine = plain(name), ends - from, mine
			end
		end
	end
	for _, effect in ipairs(person.order) do
		if not on[effect.id] then
			effect.gone = effect.gone or since
		end
	end
end

local function anyLeft(person)
	for _, effect in ipairs(person.order) do
		if effect.mine and not effect.gone then
			return true
		end
	end
	return false
end

-- Looks at everybody a cast may have reached; whether there is more to come.
local function follow(cast, now)
	local since, more = now - cast.at, false
	local landing = since <= cast.land
	for _, person in ipairs(cast.people) do
		local shielded = person.most > person.before and not person.empty
		local wearing = anyLeft(person)
		if (landing or shielded or wearing) and GetUnitName(person.tag) == person.unit then -- the group may have changed
			local shield = shieldOn(person.tag)
			if shield and landing then
				person.most = math.max(person.most, shield)
			end
			if shield == 0 and person.most > person.before then
				person.empty = person.empty or since
			end
			if landing or wearing then
				readEffects(person, cast, since)
			end
			more = true
		end
	end
	return more
end

local function followAll()
	local now, busy = GetFrameTimeSeconds(), false
	for _, cast in ipairs(S.casts) do
		if not cast.done then
			cast.done = not follow(cast, now) or now - cast.at >= cast.follow
			busy = busy or not cast.done
		end
	end
	if not busy then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Follow")
	end
end

-- Each shield spell is kept once, as it was last cast. Others are left alone: this runs at every skill
-- and every light attack.
function S.Cast(slot)
	local name = spellIn(slot)
	if not S.known[name] then
		return
	end
	for i, cast in ipairs(S.casts) do
		if cast.name == name then
			table.remove(S.casts, i)
			break
		end
	end
	S.LiveCast(name)
	local times = S.TIMES[name] or {}
	local cast = {
		name = name, at = GetFrameTimeSeconds(), size = GetGroupSize(), people = {},
		land = times.land or S.LAND, follow = times.follow or S.FOLLOW,
	}
	cast.companion = cast.size == 0 and withCompanion()
	cast.pvp = (IsPlayerInAvAWorld and IsPlayerInAvAWorld()) or (IsActiveWorldBattleground and IsActiveWorldBattleground()) or false
	for i, tag in ipairs(people()) do
		local shield = shieldOn(tag) or 0
		local _, health = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
		cast.people[i] = {
			tag = tag, unit = GetUnitName(tag), name = tag == "player" and cast.size == 0 and "you" or plain(GetUnitName(tag)),
			before = shield, most = shield, health = health, new = {}, order = {},
		}
	end
	S.casts[#S.casts + 1] = cast
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Follow", S.LOOK_MS, followAll)
end

-- ---- saying what it saw ----

local function describe(person)
	local parts, effects, yours = {}, {}, false
	if person.most > person.before then
		parts[1] = string.format("shield %d to %d (%d%% of health).", person.before, person.most, math.floor(person.most / math.max(1, person.health or 1) * 100 + 0.5))
	end
	for _, effect in ipairs(person.order) do
		yours = yours or effect.mine
	end
	local gone
	for _, effect in ipairs(person.order) do
		if effect.mine or not yours then
			effects[#effects + 1] = string.format("%s %d (%s, %.1f s)", effect.name, effect.id, effect.mine and "yours" or "not yours", effect.lasts)
			gone = gone or effect.gone
		end
	end
	if #effects > 0 then
		parts[#parts + 1] = table.concat(effects, ", ") .. "."
	end
	if #parts == 0 then
		return nil
	end
	if person.empty then
		parts[#parts + 1] = string.format("Shield gone after %.1f s.", person.empty)
	elseif person.most > person.before then
		parts[#parts + 1] = "Shield still there."
	end
	if gone then
		parts[#parts + 1] = string.format("Effect gone after %.1f s.", gone)
	end
	return person.name .. ": " .. table.concat(parts, " ")
end

-- What it saw of the shield spells cast since a time, or of all.
function S.Report(since)
	local lines, now = {}, GetFrameTimeSeconds()
	if S.live.seconds > 0 then
		lines[1] = string.format("Marks: on for %d s; shield amounts on others: %s; places of others: %s.", S.live.seconds + 0.5,
			S.live.readable and "seen" or "not seen", S.live.placed and "given" or "not given")
	end
	local lowest = {}
	for _, low in pairs(S.live.low) do
		lowest[#lowest + 1] = string.format("%s %d%% (%s)", low.name, math.floor(low.any * 100 + 0.5),
			low.bare and math.floor(low.bare * 100 + 0.5) .. "% without a shield" or "always shielded")
	end
	table.sort(lowest)
	if #lowest > 0 then
		lines[#lines + 1] = "Lowest health: " .. table.concat(lowest, ", ") .. "."
	end
	local people, had = {}, {}
	for _, need in ipairs(S.live.needs) do
		if need.at >= (since or 0) then
			local one = had[need.name]
			if not one then
				one = { name = need.name, times = 0, seconds = 0, shielded = 0 }
				had[need.name], people[#people + 1] = one, one
			end
			one.times, one.seconds = one.times + 1, one.seconds + need.last - need.at
			one.shielded = one.shielded + (need.shielded and 1 or 0)
		end
	end
	local function times(n)
		return n == 0 and "never" or n == 1 and "once" or n .. " times"
	end
	for i, one in ipairs(people) do
		people[i] = string.format("%s %s, %d s in all, shielded %s", one.name, times(one.times), math.floor(one.seconds + 0.5), times(one.shielded))
	end
	if #people > 0 then
		lines[#lines + 1] = "In need of a shield: " .. table.concat(people, "; ") .. "."
	end
	if shieldOn("player") == nil then
		lines[#lines + 1] = "ShieldWatch: the game does not give add-ons the amount of a shield here."
	end
	local any = false
	for _, cast in ipairs(S.casts) do
		if cast.at >= (since or 0) then
			any = true
			lines[#lines + 1] = string.format("%s, %d s ago. %s, %s.", cast.name, math.floor(now - cast.at + 0.5),
				cast.companion and "Alone with your companion" or cast.size == 0 and "Alone" or "Group of " .. cast.size, cast.pvp and "PvP" or "not PvP")
			local without = {}
			for _, person in ipairs(cast.people) do
				local line = describe(person)
				if line then
					lines[#lines + 1] = line
				else
					without[#without + 1] = person.name
				end
			end
			if #without > 0 then
				lines[#lines + 1] = "Nothing seen on: " .. table.concat(without, ", ") .. "."
			end
		end
	end
	if not any and since then
		return lines
	elseif not any then
		lines[#lines + 1] = "ShieldWatch has seen no shield spell yet. Cast yours near your group or companion, wait eight seconds (half a minute for Barrier), then /sw look."
	end
	return lines
end

-- FightLog puts this in its log of a fight, if that add-on is there.
FightLogSources = FightLogSources or {}
FightLogSources.ShieldWatch = { version = "0.3.2", start = function() S.live.low = {} end, report = function(since) return S.Report(since or 0) end }

-- ---- drawing ----

local function build()
	if not (WINDOW_MANAGER and GuiRoot) then
		return
	end
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Marks")
	window:SetDrawTier(DT_LOW)
	window:SetDrawLayer(DL_BACKGROUND)
	window:SetAnchorFill(GuiRoot)
	window:SetMouseEnabled(false)
	S.camera = WINDOW_MANAGER:CreateControl(NAME .. "Camera", GuiRoot, CT_CONTROL)
	if S.camera.Create3DRenderSpace then
		S.camera:Create3DRenderSpace()
	end
	S.window, S.marks = window, {}
	for i = 1, S.PEOPLE do
		S.Mark(i)
	end
end

-- The mark of a place in the list, made when it is first needed.
function S.Mark(i)
	if S.marks[i] then
		return S.marks[i]
	end
	local holder = WINDOW_MANAGER:CreateControl(NAME .. "Person" .. i, S.window, CT_CONTROL)
	holder:SetDimensions(1, 1)
	holder:SetHidden(true)
	local mark = { holder = holder, pieces = {}, frames = {}, icons = {} }
	local function make(kind, n, level)
		local control = WINDOW_MANAGER:CreateControl(NAME .. kind .. i .. "_" .. n, holder, CT_TEXTURE)
		control:SetDrawLevel(level)
		control:SetHidden(true)
		return control
	end
	for n = 1, 2 * S.SIDE do
		mark.pieces[n] = make("Piece", n, 1)
	end
	for n = 1, 4 do
		mark.frames[n], mark.icons[n] = make("Frame", n, 2), make("Icon", n, 3)
	end
	S.marks[i] = mark
	return mark
end

local function put(control, holder, x, y, size)
	control:ClearAnchors()
	control:SetAnchor(CENTER, holder, CENTER, x, y)
	control:SetDimensions(size, size)
	control:SetHidden(false)
end

-- Where the middle of a body is on the screen, from its middle, and how tall it looks. One that is out
-- of sight is put at the edge on its side, with no height.
local function along(x, y, z, i, j, k)
	return x * i + y * j + z * k
end
local function onScreen(tag)
	local halfWide, halfHigh = GuiRoot:GetWidth() / 2, GuiRoot:GetHeight() / 2
	local _, x, y, z = GetUnitRawWorldPosition(tag)
	local a, b, c = GuiRender3DPositionToWorldPosition(S.camera:Get3DRenderSpaceOrigin())
	x, y, z = x - a, y + S.BODY / 2 - b, z - c
	local ahead = along(x, y, z, S.camera:Get3DRenderSpaceForward())
	local right, up = along(x, y, z, S.camera:Get3DRenderSpaceRight()), along(x, y, z, S.camera:Get3DRenderSpaceUp())
	local edge = halfWide - S.EDGE
	if ahead <= 1 then
		return right < 0 and -edge or edge, 0, nil
	end
	local wide, high = GetWorldDimensionsOfViewFrustumAtDepth(ahead)
	local across, down = right / wide * 2 * halfWide, -up / high * 2 * halfHigh
	if math.abs(across) > halfWide or math.abs(down) > halfHigh then
		return clamp(across, -edge, edge), clamp(down, S.EDGE - halfHigh, halfHigh - S.EDGE), nil
	end
	return across, down, S.BODY / high * 2 * halfHigh
end

-- Draws one mark: the pictures of what is missing, and for somebody in need the curves. Nothing is done
-- when it looks as it did, as this is asked at every frame.
local function draw(mark, pictures, needy, height)
	local tall = math.floor(math.max(height or 0, S.LEAST) / 4 + 0.5) * 4
	local edge, same = height == nil, mark.tall == tall
	same = same and mark.edge == edge and mark.needy == needy
	for n = 1, 4 do
		same = same and mark[n] == pictures[n]
		mark[n] = pictures[n]
	end
	if same then
		return
	end
	mark.tall, mark.edge, mark.needy = tall, edge, needy
	local out, up = tall * 0.42, tall * 0.6
	for n, piece in ipairs(mark.pieces) do
		local onLeft = n <= S.SIDE
		local step = (onLeft and n or n - S.SIDE) - 1
		local angle = math.rad(-50 + 100 * step / (S.SIDE - 1))
		if height and needy then
			piece:SetColor(unpack(S.ORANGE))
			put(piece, mark.holder, (onLeft and -out or out) * math.cos(angle), up * math.sin(angle), clamp(tall * 0.04, 6, 14))
		else
			piece:SetHidden(true)
		end
	end
	local size = clamp(tall * 0.25, 40, 72)
	for n, icon in ipairs(mark.icons) do
		if pictures[n] then
			local x = height and (n % 2 == 1 and -out or out) or (n - 1) * size
			local y = height and n > 2 and size + 6 or 0
			icon:SetTexture(pictures[n])
			mark.frames[n]:SetColor(unpack(needy and S.ORANGE or S.BLUE))
			put(mark.frames[n], mark.holder, x, y, size + 6)
			put(icon, mark.holder, x, y, size)
		else
			mark.frames[n]:SetHidden(true)
			icon:SetHidden(true)
		end
	end
end

-- Keeps the marks around the people: { tag, pictures, needy } each. It runs at every frame, but only
-- while there are marks to show.
local function frame()
	Set3DRenderSpaceToCurrentCamera(NAME .. "Camera")
	local list = S.shown or S.live.list
	for i = 1, math.max(#list, #S.marks) do
		local one = list[i]
		local seen = one ~= nil and (one.needy or #one.pictures > 0) and DoesUnitExist(one.tag) and here(one.tag)
		if seen then
			local mark = S.Mark(i)
			local x, y, height = onScreen(one.tag)
			mark.holder:ClearAnchors()
			mark.holder:SetAnchor(CENTER, GuiRoot, CENTER, x, y)
			draw(mark, one.pictures, one.needy, height)
			mark.holder:SetHidden(false)
		elseif S.marks[i] then
			S.marks[i].holder:SetHidden(true)
		end
	end
end

local function framing(on)
	S.framed = on
	if on then
		frame()
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Frame", 0, frame)
	else
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Frame")
		for _, mark in ipairs(S.marks or {}) do
			mark.holder:SetHidden(true)
		end
	end
end

local function canMark()
	return S.marks and Set3DRenderSpaceToCurrentCamera and GetWorldDimensionsOfViewFrustumAtDepth
		and GuiRender3DPositionToWorldPosition and GetUnitRawWorldPosition
end

-- ---- the marks, live ----

-- Your spells that shield others, on either bar: { name, picture }.
local function spells()
	local list, had = {}, {}
	for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
		for slot = 3, 7 do
			local name = spellIn(slot, bar)
			if S.OTHERS[name] and not had[name] then
				had[name] = true
				list[#list + 1] = { name = name, picture = GetSlotTexture and GetSlotTexture(slot, bar) or GetAbilityIcon(GetSlotBoundId(slot, bar)) }
			end
		end
	end
	return list
end

-- How far off somebody is in metres, or nil where the game does not give their place.
local function metres(tag)
	local _, a, b, c = GetUnitRawWorldPosition("player")
	local _, x, y, z = GetUnitRawWorldPosition(tag)
	if x == 0 and y == 0 and z == 0 and tag ~= "player" and not (a == 0 and b == 0 and c == 0) then
		return nil
	end
	return math.sqrt((x - a) ^ 2 + (y - b) ^ 2 + (z - c) ^ 2) / 100
end

-- A shield spell was cast: what grows in the next moment is put down to it.
function S.LiveCast(name)
	local live, now = S.live, GetFrameTimeSeconds()
	live.cast = { name = name, at = now, seen = false, near = false }
	live.casts[name] = now
end

-- After the time a shield takes to land: a spell that leaves no trace on others again and again is one
-- the game does not show, and marks for it would never go.
local function judge(cast, now)
	if cast and not cast.judged and now - cast.at > S.LAND then
		cast.judged = true
		if S.OTHERS[cast.name] and cast.near and not cast.seen then
			local tries = (S.live.blind[cast.name] or 0) + 1
			S.live.blind[cast.name] = tries
			if tries == S.TRIES then
				say("ShieldWatch: nothing of " .. cast.name .. " has been seen on the people near you, so it can't mark who is without it. It will if that changes.")
			end
		end
	end
end

-- Whether somebody has each spell's shield, by what is known of it; keeps what is known up to date.
-- The two lists are used again for each person, so what it gives is good until the next.
local mine, has = {}, {}
local function shields(person, list, now)
	local live, tag = S.live, person.tag
	local key = GetUnitName(tag)
	local amount = shieldOn(tag)
	local known = live.people[key] or { amount = 0, ends = {} }
	live.people[key] = known
	local others = tag ~= "player"
	if others and (amount or 0) > 0 then
		live.readable = true
	end
	local cast = live.cast
	local fresh = cast and now - cast.at <= S.LAND and cast or nil
	if fresh and others and person.metres <= S.CLOSE then
		fresh.near = true
	end
	if (amount or 0) > known.amount and fresh and S.OTHERS[fresh.name] then
		known.ends[fresh.name] = fresh.at + S.OTHERS[fresh.name]
		if others then
			fresh.seen, live.blind[fresh.name] = true, 0
		end
	end
	if amount == 0 then
		known.ends = {}
	end
	known.amount = amount or 0
	for name in pairs(mine) do
		mine[name] = nil
	end
	for name in pairs(has) do
		has[name] = nil
	end
	-- With no shield left the effects say nothing, so they are not read: that is the costly part.
	-- Where no amounts have been seen, or just after a cast, they may.
	if amount ~= 0 or (others and (fresh or not live.readable)) then
		for i = 1, GetNumBuffs(tag) do
			local name, _, ends, _, _, _, _, _, _, _, _, _, yours = GetUnitBuffInfo(tag, i)
			name = yours and plain(name)
			if name and S.OTHERS[name] then
				mine[name] = math.max(mine[name] or 0, ends)
			end
		end
	end
	for _, spell in ipairs(list) do
		local name = spell.name
		local ends, last = known.ends[name], live.casts[name]
		-- Cast again on a shield still whole, the amount does not grow, but its time starts anew.
		if ends and now >= ends and last and last + S.OTHERS[name] > ends then
			ends = last + S.OTHERS[name]
			known.ends[name] = ends
		end
		local effect = mine[name]
		if effect and others then
			live.blind[name] = 0
			if fresh and fresh.name == name then
				fresh.seen = true
			end
			if amount == 0 and live.readable then
				effect = nil -- used up, though the effect is still there
			end
		elseif effect and amount == 0 then
			effect = nil
		end
		ends = math.max(ends or 0, effect or 0)
		has[name] = ends > now and ends or nil
	end
	return has, amount
end

-- Whether what somebody has will do: a shield that is neither nearly used up nor about to end.
local function covered(has, amount, health, now)
	if (amount or 0) > 0 and amount < S.THIN * (health or 0) then
		return false
	end
	local latest
	for _, ends in pairs(has) do
		latest = math.max(latest or ends, ends)
	end
	if latest then
		return latest - now > S.ENDING
	end
	return (amount or 0) > 0 -- another's, whose end is not known
end

-- Whether somebody needs a shield now: hurt or losing health fast, and without one that will do.
local function inNeed(tag, safe, now)
	local known, power, most = S.live.people[GetUnitName(tag)], GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
	local need = known.need
	if need and now - need.last > 1 then
		need = nil -- it was not looking for a while
	end
	local left = most and most > 0 and power / most or nil
	if left and not safe then
		known.past = known.past or {}
		known.past[#known.past + 1] = { at = now, left = left }
	elseif not left then
		known.past = nil
	end
	local top = left or 0
	while known.past and known.past[1] and now - known.past[1].at > S.FALL_IN do
		table.remove(known.past, 1)
	end
	for _, sample in ipairs(known.past or {}) do
		top = math.max(top, sample.left)
	end
	if left then
		local name = tag == "player" and "you" or plain(GetUnitName(tag))
		local low = S.live.low[name] or { name = name, any = left }
		S.live.low[name] = low
		low.any = math.min(low.any, left)
		if not safe then
			low.bare = math.min(low.bare or left, left)
		end
	end
	if safe then
		if need then
			need.shielded = true
		end
		known.need = nil
		return false
	end
	local why = left ~= nil and (left < S.saved.hurt / 100 or top - left >= S.FALL)
	if why and not need then
		need = { name = tag == "player" and "you" or plain(GetUnitName(tag)), at = now }
		local needs = S.live.needs
		needs[#needs + 1] = need
		if #needs > S.NEEDS then
			table.remove(needs, 1)
		end
	end
	if need then
		need.last = now
		need.why = why and now or need.why
		if now - need.why > S.HOLD then
			need = nil
		end
	end
	known.need = need
	return need ~= nil
end

local function inPvP()
	return (IsPlayerInAvAWorld and IsPlayerInAvAWorld()) or (IsActiveWorldBattleground and IsActiveWorldBattleground()) or false
end

local function lookLive()
	local live, now = S.live, GetFrameTimeSeconds()
	live.seconds = live.seconds + math.min(now - (live.at or now), 1)
	live.at, live.list = now, {}
	judge(live.cast, now)
	if not live.spells or now - live.read >= S.BARS then
		live.spells, live.read = spells(), now
	end
	local list, around, pvp = live.spells, people(), inPvP()
	if #list == 0 or #around < 2 or IsUnitDead("player") then
		around = {}
	end
	local any = false -- whether there is something to draw
	for _, tag in ipairs(around) do
		local far = metres(tag)
		live.placed = live.placed or (far ~= nil and tag ~= "player")
		if far and far <= S.NEAR then
			local has, amount = shields({ tag = tag, metres = far }, list, now)
			local _, health = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
			local needy = inNeed(tag, covered(has, amount, health, now), now)
			local missing, all = {}, {}
			for _, spell in ipairs(list) do
				if (live.blind[spell.name] or 0) < S.TRIES and #all < 4 then
					all[#all + 1] = spell.picture
					if not has[spell.name] then
						missing[#missing + 1] = spell.picture
					end
				end
			end
			if #all > 0 then
				-- One in need whose shields are all but gone is asked for all of them again.
				local pictures = needy and #missing == 0 and all or (needy or pvp) and missing or {}
				live.list[#live.list + 1] = { tag = tag, pictures = pictures, needy = needy }
				any = any or needy or #pictures > 0
			end
		end
	end
	live.any = any
	if not S.shown and any ~= S.framed then
		framing(any) -- it runs at every frame, so only while there is something
	end
end

-- Starts or stops the marks: after a loading screen, a fight, a menu or a change of the settings.
function S.Refresh()
	local live = S.live
	local hud = not (HUD_SCENE or HUD_UI_SCENE) or (HUD_SCENE and HUD_SCENE:IsShowing()) or (HUD_UI_SCENE and HUD_UI_SCENE:IsShowing())
	local wanted = canMark() and S.world and S.saved.marks and hud and (inPvP() or S.saved.always or IsUnitInCombat("player"))
	if wanted and not live.on then
		live.on, live.at = true, nil
		lookLive()
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Live", S.LIVE_MS, lookLive)
	elseif live.on and not wanted then
		live.on, live.any, live.list = false, false, {}
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Live")
	end
	if canMark() and not S.shown then
		framing(live.any)
	end
end

local function watchScene(scene)
	if scene then
		scene:RegisterCallback("StateChange", function(_, state)
			if state == SCENE_SHOWN or state == SCENE_SHOWING or state == SCENE_HIDDEN then
				S.Refresh()
			end
		end)
	end
end

-- ---- the example ----

-- In need of two, in need of one, safe but without one (as in PvP), and shielded; alone, in need of one.
local function example(tags)
	local first, second = GetAbilityIcon(S.EXAMPLES[1]), GetAbilityIcon(S.EXAMPLES[2])
	if #tags == 1 then
		return { { tag = tags[1], pictures = { first }, needy = true } }
	end
	local looks = { { { first, second }, true }, { { first }, true }, { { first }, false }, { {}, false } }
	local list = {}
	for i = 1, math.min(#tags, S.PEOPLE) do
		list[i] = { tag = tags[i], pictures = looks[i][1], needy = looks[i][2] }
	end
	return list
end

local function stop()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Show")
	S.shown = nil
	framing(S.live.any)
end

function S.Show()
	if not canMark() then
		say("ShieldWatch: the game does not let add-ons place marks around people here.")
		return
	end
	if S.shown then
		stop()
		return
	end
	S.shown = example(people())
	local parts = { "Round you: in need of a shield, with two to choose from.", "Round the next: in need, with one.", "Then safe but without one, as shown in PvP.", "The last is shielded, so there is nothing." }
	say("ShieldWatch, an example for half a minute. " .. (#S.shown == 1 and "Round you: in need of a shield."
		or table.concat(parts, " ", 1, math.min(#S.shown, #parts))))
	framing(true)
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Show", S.SHOW_MS, stop)
end

-- ---- chat, settings, start ----

local function look()
	for _, line in ipairs(S.Report()) do
		say(line)
	end
end

function S.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	if word == "look" then
		look()
	elseif word == "show" then
		S.Show()
	elseif word == "marks" then
		S.saved.marks = not S.saved.marks
		say(S.saved.marks and "ShieldWatch: marks those who need a shield." or "ShieldWatch: no marks.")
		S.Refresh()
	elseif word == "hurt" then
		local number = tonumber(string.match(text, "%d+"))
		if number then
			S.saved.hurt = clamp(number, S.LEAST_HURT, S.MOST_HURT)
		end
		say("ShieldWatch: somebody without a shield needs one below " .. S.saved.hurt .. "% of health, or when losing it fast.")
	elseif word == "always" then
		S.saved.always = not S.saved.always
		say(S.saved.always and "ShieldWatch: marks all the time, everywhere." or "ShieldWatch: marks all the time in PvP, elsewhere only in a fight.")
		S.Refresh()
	else
		say(HELP)
	end
end

local function addSettings()
	local lib = LibHarvensAddonSettings
	local panel = lib and lib:AddAddon(NAME)
	if not panel then
		return
	end
	local function button(label, tooltip, act)
		return { type = lib.ST_BUTTON, label = label, buttonText = label, tooltip = tooltip, clickHandler = act }
	end
	local function box(label, tooltip, key, default)
		return {
			type = lib.ST_CHECKBOX, label = label, tooltip = tooltip, default = default,
			getFunction = function() return S.saved[key] end,
			setFunction = function(on)
				S.saved[key] = on
				S.Refresh()
			end,
		}
	end
	panel:AddSettings({
		box("Mark those who need a shield", "Orange curves round you, your group and your companion when hurt or losing health fast without a shield, with the spell to cast. In PvP also a picture, framed in blue, of each shield of yours that the others are without. Only spells on your bars that shield others.", "marks", true),
		box("Outside PvP, all the time too", "In PvP it always looks. Elsewhere only in a fight, unless this is on.", "always", false),
		{
			type = lib.ST_SLIDER, label = "How hurt", tooltip = "Somebody without a shield needs one below this much health. Higher speaks up sooner.",
			min = S.LEAST_HURT, max = S.MOST_HURT, step = 5, format = "%d", unit = "%", default = S.HURT,
			getFunction = function() return S.saved.hurt end,
			setFunction = function(value)
				S.saved.hurt = value
			end,
		},
		button("List what it saw", "Lists in chat what the game showed of the shield spells you cast: how much, on whom, and for how long.", look),
		button("Show the example", "Draws an example around you, your group and your companion for half a minute. Press again to stop it.", S.Show),
	})
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	local old = type(ShieldWatchSaved) == "table" and ShieldWatchSaved or {}
	S.saved = { marks = old.marks ~= false, always = old.always == true, hurt = type(old.hurt) == "number" and clamp(old.hurt, S.LEAST_HURT, S.MOST_HURT) or S.HURT }
	ShieldWatchSaved = S.saved
	S.casts, S.known, S.shown, S.world, S.greeted = {}, {}, nil, false, false
	S.live = { list = {}, people = {}, casts = {}, blind = {}, needs = {}, low = {}, seconds = 0, any = false }
	for _, name in ipairs(S.SPELLS) do
		S.known[name] = true
	end
	build()
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
		S.Cast(slot)
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		S.world, S.live.people = true, {}
		S.Refresh()
		if not S.greeted then
			S.greeted = true
			say("ShieldWatch is on (test version). It marks people who need a shield: always in PvP, elsewhere in a fight. /sw look lists what it saw.")
		end
	end)
	if EVENT_PLAYER_COMBAT_STATE then
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function()
			S.Refresh()
		end)
	end
	watchScene(HUD_SCENE)
	watchScene(HUD_UI_SCENE)
	SLASH_COMMANDS["/shieldwatch"] = S.Command
	SLASH_COMMANDS["/sw"] = S.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
