-- ShieldWatch, a first test version. It answers two questions on the PS5, before the real thing is made:
--
-- 1. What does the game tell add-ons of the shields on other people? After each spell you cast it
--    watches your group and your companion for some seconds, and /sw look lists what it saw: how much shield each had,
--    which effects came with it, and when they went. It has to be kept, as a shield is gone before
--    a command can be typed.
-- 2. Do the marks sit well around a body? /sw show draws an example around you and three of your group:
--    two curves like parentheses, with the picture of each missing shield on them.
--
-- Once on, it says so in chat, then nothing more by itself. Only you see the example.

ShieldWatch = ShieldWatch or {}
local S = ShieldWatch
local NAME = "ShieldWatch"

S.FOLLOW = 8 -- how many seconds it watches after a cast
S.LAND = 1.5 -- and in how many a shield has to come to be put down to it
S.LOOK_MS = 100
S.SHOW_MS = 30000 -- how long the example stays
S.PEOPLE = 4
S.SIDE = 14 -- how many small pieces make a curve
S.BODY = 200 -- how tall somebody is taken to be, in centimetres
S.LEAST = 130 -- the least height the marks shrink to, far off
S.EDGE = 60 -- how far from the edge of the screen a picture waits
S.BLUE, S.ORANGE = { 0.35, 0.7, 1, 0.9 }, { 1, 0.55, 0.15, 0.9 }

-- Spells that give a shield, listed even when nothing was seen of it.
S.SPELLS = {
	"Chakram Shields", "Chakram of Destiny", "Tidal Chakram", "Runespite Ward", "Spiteward of the Lucid Mind", "Impervious Runeward",
	"Gibbering Shield", "Sanctum of the Abyssal Sea", "Gibbering Shelter",
	"Obsidian Shield", "Igneous Shield", "Fragmented Shield", "Stonefist", "Volcanic Ward", "Earthshield Mantle", "Magma Shell", "Ferocious Leap",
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
S.EXAMPLES = { 183447, 41310 } -- Chakram Shields and Steadfast Ward, for their pictures

local HELP = "ShieldWatch (test version): cast your shield spells near your group or companion, then /sw look lists what it saw. "
	.. "/sw show draws an example around you and them for half a minute (again to stop it)."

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

local function plain(name)
	return type(name) == "string" and (string.gsub(name, "%^.*$", "")) or ""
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

local function effectsOn(tag)
	local list = {}
	for i = 1, GetNumBuffs(tag) do
		local name, from, ends, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
		if not (list[id] and list[id].mine) then -- another's of the same spell does not hide yours
			list[id] = { name = plain(name), id = id, from = from, lasts = ends - from, mine = mine }
		end
	end
	return list
end

-- The name of the spell in a slot of the bar you are on.
local function spellIn(slot)
	local bar = GetActiveHotbarCategory()
	local kind = GetSlotType and GetSlotType(slot, bar)
	if kind ~= nil and kind == ACTION_TYPE_NOTHING then
		return ""
	elseif kind ~= nil and kind ~= ACTION_TYPE_ABILITY then
		return GetSlotName and plain(GetSlotName(slot, bar)) or "" -- a scribed one's number is of another kind
	end
	return plain(GetAbilityName(GetSlotBoundId(slot, bar)))
end

-- ---- watching what a cast does ----

local function follow(cast, now)
	local since, land = now - cast.at, cast.land
	for _, person in ipairs(cast.people) do
		if GetUnitName(person.tag) == person.unit then -- the group may have changed
			local shield, on = shieldOn(person.tag), effectsOn(person.tag)
			if shield and since <= land then
				person.most = math.max(person.most, shield)
			end
			if shield == 0 and person.most > person.before then
				person.empty = person.empty or since
			end
			for id, effect in pairs(on) do
				local had = person.had[id]
				if since <= land and not person.new[id] and not (had and had.from == effect.from) then
					person.new[id] = effect
					person.order[#person.order + 1] = effect
				end
			end
			for _, effect in ipairs(person.order) do
				if not on[effect.id] then
					effect.gone = effect.gone or since
				end
			end
		end
	end
end

local function followAll()
	local now, busy = GetFrameTimeSeconds(), false
	for _, cast in ipairs(S.casts) do
		if not cast.done then
			follow(cast, now)
			cast.done = now - cast.at >= cast.follow
			busy = busy or not cast.done
		end
	end
	if not busy then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Follow")
	end
end

-- Each spell is kept once, as it was last cast.
function S.Cast(slot)
	local name = spellIn(slot)
	if name == "" then
		return
	end
	for i, cast in ipairs(S.casts) do
		if cast.name == name then
			table.remove(S.casts, i)
			break
		end
	end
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
			tag = tag, unit = GetUnitName(tag), name = tag == "player" and GetGroupSize() == 0 and "you" or plain(GetUnitName(tag)),
			before = shield, most = shield, health = health, had = effectsOn(tag), new = {}, order = {},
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

local function worthSaying(cast)
	if S.known[cast.name] then
		return true
	end
	for _, person in ipairs(cast.people) do
		if person.most > person.before then
			return true
		end
	end
	return false
end

-- What it saw of the shield spells cast since a time, or of all.
function S.Report(since)
	local lines, now = {}, GetFrameTimeSeconds()
	if shieldOn("player") == nil then
		lines[1] = "ShieldWatch: the game does not give add-ons the amount of a shield here."
	end
	local any = false
	for _, cast in ipairs(S.casts) do
		if cast.at >= (since or 0) and worthSaying(cast) then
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
		return {}
	elseif not any then
		lines[#lines + 1] = "ShieldWatch has seen no shield spell yet. Cast yours near your group or companion, wait eight seconds (half a minute for Barrier), then /sw look."
	end
	return lines
end

-- FightLog puts this in its log of a fight, if that add-on is there.
FightLogSources = FightLogSources or {}
FightLogSources.ShieldWatch = { version = "0.1.3", report = function(since) return S.Report(since or 0) end }

-- ---- the example ----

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
	S.marks = {}
	for i = 1, S.PEOPLE do
		local holder = WINDOW_MANAGER:CreateControl(NAME .. "Person" .. i, window, CT_CONTROL)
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
		for n, id in ipairs(S.EXAMPLES) do
			mark.frames[n], mark.icons[n] = make("Frame", n, 2), make("Icon", n, 3)
			mark.frames[n]:SetColor(unpack(S.BLUE))
			mark.icons[n]:SetTexture(GetAbilityIcon(id))
		end
		S.marks[i] = mark
	end
end

local function put(control, holder, x, y, size)
	control:ClearAnchors()
	control:SetAnchor(CENTER, holder, CENTER, x, y)
	control:SetDimensions(size, size)
	control:SetHidden(false)
end

-- Where the middle of a body is on the screen, from its middle, and how tall it looks. One that is out
-- of sight is put at the edge on its side, with no height.
local function onScreen(tag)
	local halfWide, halfHigh = GuiRoot:GetWidth() / 2, GuiRoot:GetHeight() / 2
	local _, x, y, z = GetUnitRawWorldPosition(tag)
	local a, b, c = GuiRender3DPositionToWorldPosition(S.camera:Get3DRenderSpaceOrigin())
	local function along(i, j, k)
		return (x - a) * i + (y + S.BODY / 2 - b) * j + (z - c) * k
	end
	local ahead = along(S.camera:Get3DRenderSpaceForward())
	local right, up = along(S.camera:Get3DRenderSpaceRight()), along(S.camera:Get3DRenderSpaceUp())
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

-- What each person in the example is short of, and the colour of what they have.
local function example(i)
	if #S.shown == 1 then
		return 1, S.BLUE
	end
	return ({ 2, 1, 0, 0 })[i], ({ false, S.BLUE, S.BLUE, S.ORANGE })[i]
end

local function draw(mark, missing, colour, height)
	local tall = math.max(height or 0, S.LEAST)
	local out, up = tall * 0.42, tall * 0.6
	for n, piece in ipairs(mark.pieces) do
		local onLeft = n <= S.SIDE
		local step = (onLeft and n or n - S.SIDE) - 1
		local angle = math.rad(-50 + 100 * step / (S.SIDE - 1))
		if height and colour then
			piece:SetColor(unpack(colour))
			put(piece, mark.holder, (onLeft and -out or out) * math.cos(angle), up * math.sin(angle), clamp(tall * 0.04, 6, 14))
		else
			piece:SetHidden(true)
		end
	end
	local size = clamp(tall * 0.25, 40, 72)
	for n, icon in ipairs(mark.icons) do
		if n <= missing then
			local x = height and (n == 1 and -out or out) or (n - 1) * size
			put(mark.frames[n], mark.holder, x, 0, size + 6)
			put(icon, mark.holder, x, 0, size)
		else
			mark.frames[n]:SetHidden(true)
			icon:SetHidden(true)
		end
	end
end

-- Keeps the example around the people. It runs at every frame, but only while the example is on.
local function frame()
	Set3DRenderSpaceToCurrentCamera(NAME .. "Camera")
	for i, mark in ipairs(S.marks) do
		local tag = S.shown[i]
		local seen = tag ~= nil and here(tag)
		mark.holder:SetHidden(not seen)
		if seen then
			local x, y, height = onScreen(tag)
			mark.holder:ClearAnchors()
			mark.holder:SetAnchor(CENTER, GuiRoot, CENTER, x, y)
			local missing, colour = example(i)
			draw(mark, missing, colour, height)
		end
	end
end

local function stop()
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Frame")
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Show")
	S.shown = nil
	for _, mark in ipairs(S.marks) do
		mark.holder:SetHidden(true)
	end
end

function S.Show()
	if not (S.marks and Set3DRenderSpaceToCurrentCamera and GetWorldDimensionsOfViewFrustumAtDepth
		and GuiRender3DPositionToWorldPosition and GetUnitRawWorldPosition) then
		say("ShieldWatch: the game does not let add-ons place marks around people here.")
		return
	end
	if S.shown then
		stop()
		return
	end
	S.shown = people()
	local parts = { "Round you: two shields missing.", "Round the next: one missing.", "Then plenty of shield (blue).", "Then nearly gone (orange)." }
	say("ShieldWatch, an example for half a minute. " .. (#S.shown == 1 and "Round you: one shield missing."
		or table.concat(parts, " ", 1, math.min(#S.shown, #parts))))
	frame()
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Frame", 0, frame)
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
	panel:AddSettings({
		button("List what it saw", "Lists in chat what the game showed of the shield spells you cast: how much, on whom, and for how long.", look),
		button("Show the example", "Draws an example around you, your group and your companion for half a minute. Press again to stop it.", S.Show),
	})
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	S.casts, S.known = {}, {}
	for _, name in ipairs(S.SPELLS) do
		S.known[name] = true
	end
	build()
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
		S.Cast(slot)
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
		say("ShieldWatch is on (test version). Cast your shield spells near your group or companion, then use /sw look.")
	end)
	SLASH_COMMANDS["/shieldwatch"] = S.Command
	SLASH_COMMANDS["/sw"] = S.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
