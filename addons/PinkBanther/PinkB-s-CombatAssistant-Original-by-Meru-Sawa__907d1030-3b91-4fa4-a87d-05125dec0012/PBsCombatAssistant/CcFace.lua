-- The crowd-control face: while the player is crowd controlled or slowed, the user's blue line drawing (a stitched
-- grin under two slanted brows, assets/ccface.dds, made by scripts/build_ccface.py) is on the game screen with a bar
-- under it that runs down with the time the CC has left, and the seconds beside it. The Meru-Sawa Style only: in
-- the Ember Style she says it instead, with the seconds left (A:EmberDrive below), as long as it lasts.
--
--   hard   stunned, knocked down, feared, disoriented, levitated, charmed: a light blue bar
--   slow   rooted or snared (slowed): a lavender bar; with "slows too" off they are not shown
--
-- When both are on the player, the hard one is shown; of one kind, the one that lasts longest. The face fades in
-- with a small swell, glows gently while it is up, and fades out when nothing is left. It plays no sound: the
-- crowd-control sound (Watch.lua, hard CC only) is its own setting.
--
-- ---------------------------------------------------------------------------------------
-- HOW LONG A CC LASTS (the way the CC trackers of PC and console add-ons find it: LuiExtended, CrutchAlerts,
-- barny's CC Tracker; none of it measured on a PS5 by this add-on yet, see /pbca cc)
-- ---------------------------------------------------------------------------------------
--
--   effect    EVENT_EFFECT_CHANGED on the player (Watch.lua passes every one here): a debuff whose ability type
--             or status-effect type is a CC or a snare, with its own begin and end. The best source: it also
--             says when the CC is refreshed or removed.
--   duration  EVENT_COMBAT_EVENT ACTION_RESULT_EFFECT_GAINED_DURATION aimed at the player: its hitValue is the
--             effect's length in ms. It belongs to the CC result of the same abilityId that came just before (or
--             just after) it. That constant is not in the game's documentation; it is looked up and skipped when
--             missing.
--   guess     the CC result alone (Watch.lua's hard results, and ROOTED / SNARED followed here): GUESS_S seconds,
--             corrected by either of the above when it comes.
--
-- A hard CC also ends when the game says the player is no longer stunned (EVENT_PLAYER_STUNNED_STATE_CHANGED
-- false, also after Break Free). Death clears everything. Results the player caused are left out, as Watch.lua
-- does. At most MAX_ENTRIES are kept (they end within seconds); the last TRACE_MAX are kept for /pbca cc.
--
-- Its update runs every TICK_MS ms only while the face is up. In the Ember Style a second update (EMBER_MS) runs
-- while a CC is on and keeps her "cc" line up with what it is and its seconds left (A:Raise with an end time);
-- when a hard CC is over she says she is free, when a slow is over she just stops saying it. Her line follows the
-- crowd-control switch ("cc"), and slows the "slows too" switch, as the face does.
--
-- ---------------------------------------------------------------------------------------
-- DANGEROUS SKILLS: THE RED FACE (both designs)
-- ---------------------------------------------------------------------------------------
--
-- A hit or a debuff on the player from one of four skills, their morphs included, turns the face red, with a
-- quicker glow, and plays its own sound (the "danger" switch, the "dangerSound" choice):
--
--   corrosive  Corrosive Armor (腐食する鎧): the damage it deals round the knight, and the direct attacks and crowd
--              controls of an enemy known to wear it (Incoming.lua). Magma Armor and Magma Shell deal no damage
--              since Update 49; their ids are kept
--   petrify    Petrify (石化), Fossilize, Shattering Rocks: the stun, its root and its damage
--   colossus   Frozen Colossus (凍えた巨像), Pestilent Colossus, Glacial Colossus: the smashes, the stun
--   negate     Negate Magic (魔法無効化), Suppression Field, Absorption Field: the silence or stun, the damage
--
-- Known by the ability id (DANGER below: the ids LuiExtended's data gives these skills, checked against UESP's
-- mined skill data, with the Vengeance campaign's own versions; none measured on a PS5 by this add-on) or by the name (the names of the skills' own ids read from the client at start-up, so in the
-- player's language, and the English and Japanese ones written here). The Major Vulnerability, Minor Breach and
-- Minor Vulnerability they apply are left out: those carry their own names and last 12 s or more. What counts:
--
--   a hit      EVENT_COMBAT_EVENT aimed at the player with a harmful result (damage, damage over time, absorbed
--              by a shield, blocked, silenced; and the CC and slow results the face already follows), not caused
--              by the player: red for HOLD_S seconds after the last one.
--   a debuff   EVENT_EFFECT_CHANGED on the player, a debuff not from the player: red until it ends (or fades).
--
-- Buffs (an ally's Magma Shell, Absorption Field's heal) and heals are no attack, so they do nothing; the
-- player's own casts neither. The red face comes before the blue one; it is up in both designs (in the Ember
-- Style the blue face is not, she says the CC). Its sound plays once when it turns red, and again for another of
-- the four skills while red (DANGER_GAP_S apart); a CC that is one of them plays the danger sound instead of the
-- crowd-control sound. Size and place are the face's.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local WINDOW_NAME = "PBsCombatAssistantCc"
local TICK_NAME = A.name .. "CcFace"
local NS = A.name .. "CcFace"
local TICK_MS = 50
local EMBER_NAME = A.name .. "CcEmber"
local EMBER_MS = 100
local ATLAS = A.name .. "/assets/ccface.dds"
local TEX = 512 -- the texture's size in texels
-- the parts of the texture, in texels (scripts/build_ccface.py)
local FACE = { 0, 0, 512, 304 }
local FRAME = { 0, 320, 512, 384 }
local FILL = { 0, 400, 512, 448 }
local WIDTH = 300 -- the face's width at 100 %
local GAP = -6 -- between the face and the bar (the face's lower edge is glow)
local LABEL_GAP = 6
local GUESS_S = { hard = 2.0, slow = 3.0 }
local MATCH_S = 0.5 -- a CC result and its duration event belong together within this
local MAX_ENTRIES = 12
local TRACE_MAX = 8
local FADE_IN_S, FADE_OUT_S, SWELL_S, SWELL = 0.15, 0.3, 0.3, 0.12
local GLOW_HZ, GLOW_DEPTH = 1.6, 0.12
local COLOR = {
	hard = { 0.45, 0.92, 1, 1 },
	slow = { 0.72, 0.62, 1, 1 },
	danger = { 1, 0.32, 0.28, 1 },
}

-- The four dangerous skills and their morphs. ids: the ability ids LuiExtended's data gives them (its
-- Debug/DebugAuras.lua and Effects/Override.lua), without the Major / Minor effects they apply; nameIds: the
-- skills' own ids, whose names are read from the client at start-up; names: written here (English, and the
-- Japanese names the user gave).
local DANGER = {
	corrosive = {
		ids = { 15957, 15959, 17874, 17875, 76483, 17878, 17879 },
		nameIds = { 15957, 17874, 17878 },
		names = { "Magma Armor", "Magma Shell", "Corrosive Armor", "腐食する鎧" },
	},
	petrify = {
		ids = { 29037, 54918, 259090, 32685, 54931, 259128, 61785, 32678, 259136, 259138, 32684,
			237787, 261043 },
		nameIds = { 29037, 32685, 32678, 237787 },
		names = { "Petrify", "Fossilize", "Shattering Rocks", "石化", "Vengeance Petrify" },
	},
	colossus = {
		ids = { 122174, 122380, 122184, 122178, 122395, 122396, 122398, 122399, 122400, 122401, 122388, 122390, 122391,
			122392, 122394, 238129, 238130, 238132 },
		nameIds = { 122174, 122395, 122388, 238129 },
		names = { "Frozen Colossus", "Pestilent Colossus", "Glacial Colossus", "凍えた巨像", "Vengeance Frozen Colossus" },
	},
	negate = {
		ids = { 27706, 29824, 47147, 28341, 28343, 47159, 47160, 80435, 28348, 47167, 47168, 80405,
			237856, 237857, 237858, 237860 },
		nameIds = { 27706, 28341, 28348, 237856 },
		names = { "Negate Magic", "Suppression Field", "Absorption Field", "魔法無効化", "Vengeance Negate Magic" },
	},
}
A.DANGER = DANGER
local dangerById, dangerByName = {}, {}
for family, d in pairs(DANGER) do
	for _, id in ipairs(d.ids) do
		dangerById[id] = family
	end
	for _, name in ipairs(d.names) do
		dangerByName[name] = family
	end
end
-- the harmful results a hit is counted by (the CC and slow results come through Watch.lua and OnSlowResult)
local DANGER_RESULTS = { "ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE", "ACTION_RESULT_DOT_TICK",
	"ACTION_RESULT_DOT_TICK_CRITICAL", "ACTION_RESULT_DAMAGE_SHIELDED", "ACTION_RESULT_BLOCKED_DAMAGE", "ACTION_RESULT_SILENCED" }
local PREVIEW_ANCHOR = { x = 60, y = 230 } -- from the right and the top edge: below the skill tiles' preview
local PREVIEW_UNIT = 0.8
-- the test and the preview, one after the other (those not wanted are left out: DemoList)
local DEMO = { { kind = "danger", s = 3 }, { kind = "hard", s = 3 }, { kind = "slow", s = 4 } }
local ATLAS_RED = A.name .. "/assets/ccface_red.dds" -- the same face drawn red (scripts/build_ccface.py)
local HOLD_S = 2.5 -- red this long after the last hit
local DANGER_GAP_S = 1.0 -- the danger sound again for another skill, at least this far apart
local DANGER_GLOW_HZ, DANGER_GLOW_DEPTH = 3.2, 0.3
local FONTS = {
	{ upTo = 0.85, font = "ZoFontGamepad22" },
	{ upTo = 1.3, font = "ZoFontGamepad27" },
	{ upTo = math.huge, font = "ZoFontGamepad34" },
}

local floor, max, min, sin, pi = math.floor, math.max, math.min, math.sin, math.pi

-- what an effect's ability type / status-effect type is, as the word Ember says (a string key); filled at start-up
-- from the constants that exist
local TYPE_NAMES = {
	ability = {
		ABILITY_TYPE_STUN = "ccStun", ABILITY_TYPE_KNOCKBACK = "ccKnock", ABILITY_TYPE_FEAR = "ccFear",
		ABILITY_TYPE_DISORIENT = "ccDisorient", ABILITY_TYPE_LEVITATE = "ccLevitate", ABILITY_TYPE_SNARE = "ccSlow",
	},
	status = {
		STATUS_EFFECT_TYPE_STUN = "ccStun", STATUS_EFFECT_TYPE_FEAR = "ccFear", STATUS_EFFECT_TYPE_CHARM = "ccCharm",
		STATUS_EFFECT_TYPE_LEVITATE = "ccLevitate", STATUS_EFFECT_TYPE_MESMERIZE = "ccDisorient",
		STATUS_EFFECT_TYPE_ROOT = "ccRoot", STATUS_EFFECT_TYPE_SNARE = "ccSlow",
	},
}
-- the words that are slows; every other is hard
local SLOW_WORDS = { ccRoot = true, ccSlow = true }
-- the slow results followed here (the hard ones come from Watch.lua)
local SLOW_RESULTS = { ACTION_RESULT_ROOTED = "ccRoot", ACTION_RESULT_SNARED = "ccSlow" }

local cc = {
	entries = {}, -- abilityId -> { kind, word, begin, finish, source, name } (seconds, A.Now's clock)
	count = 0,
	byAbility = {}, -- ABILITY_TYPE_* value -> word
	byStatus = {}, -- STATUS_EFFECT_TYPE_* value -> word
	slowKey = {}, -- ACTION_RESULT_* value -> word, for the slow results
	-- Ember's line (the Ember Style)
	driving = false,
	emberKind = nil, -- the kind her line is about
	said = { name = nil, endTime = nil, kind = nil }, -- the data handed to A:Raise, filled again each time
	-- the last duration event: kept alone (it arrives for every effect with a length on the player)
	durId = nil,
	durMs = nil,
	durAt = nil,
	-- the face
	hud = false,
	preview = false,
	previewStart = nil,
	demoStart = nil,
	testPending = false,
	shown = false, -- the face is up (or fading out)
	ticking = false,
	since = nil, -- when it appeared
	swellAt = nil,
	fadeFrom = nil, -- when it began to fade out
	kind = nil, -- the kind it shows
	labelText = nil, -- the tenths shown
	unit = nil,
	-- counted for /pbca status and /pbca cc
	seen = { effect = 0, duration = 0, guess = 0 },
	shows = 0,
	frames = 0,
	trace = {}, -- the last TRACE_MAX CCs: { at, kind, source, abilityId, name, seconds }
	traceNext = 1,
	-- the dangerous skills (the red face)
	danger = {
		kind = "danger", -- an entry like the CCs' (CcPick's shape), the one shown
		begin = 0,
		finish = 0,
		hitUntil = 0, -- red until then from the hits
		effects = {}, -- abilityId -> end of a debuff of theirs on the player
		family = nil, -- the skill it is
		name = nil,
		abilityId = nil,
		soundAt = nil,
		seen = { hit = 0, effect = 0, wearer = 0, sounds = 0, times = 0 },
		names = 0, -- names known (written here and read from the client)
		followed = 0, -- the harmful results registered
	},
}
A.ccFace = cc

local view = {}
cc.view = view -- the controls (the offline tests look at them)

-- ---------------------------------------------------------------------------------------
-- Pure parts (the offline tests call them with made-up numbers)
-- ---------------------------------------------------------------------------------------

-- The entry to show: a hard one before a slow one, of one kind the one that ends last; only those still running
-- (and slows only when wanted). Returns the entry, or nil.
function A.CcPick(entries, now, slows)
	local best
	for _, e in pairs(entries) do
		if e.finish > now and (e.kind == "hard" or slows) then
			if not best or (e.kind == "hard" and best.kind ~= "hard") or (e.kind == best.kind and e.finish > best.finish) then
				best = e
			end
		end
	end
	return best
end

-- The share of the bar that is left, 0..1.
function A.CcShare(entry, now)
	local length = entry.finish - entry.begin
	if length <= 0 then
		return 0
	end
	return max(0, min(1, (entry.finish - now) / length))
end

-- Which of the four dangerous skills an ability is (by its id, else by its name): its family key, or nil.
function A.DangerFamily(abilityId, name)
	return (abilityId ~= nil and dangerById[abilityId]) or (type(name) == "string" and dangerByName[name]) or nil
end

-- The seconds beside the bar: tenths, never below 0.0.
function A.CcSeconds(left)
	return string.format("%.1f", max(0, floor(left * 10 + 0.5) / 10))
end

-- ---------------------------------------------------------------------------------------
-- What is on the player
-- ---------------------------------------------------------------------------------------

local function Trace(kind, source, abilityId, name, seconds, now)
	local t = cc.trace[cc.traceNext]
	if not t then
		t = {}
		cc.trace[cc.traceNext] = t
	end
	t.at, t.kind, t.source, t.abilityId, t.name, t.seconds = now, kind, source, abilityId, name, seconds
	cc.traceNext = cc.traceNext % TRACE_MAX + 1
end

-- Drops what has ended; when still full, the one that ends first.
local function Prune(now)
	for id, e in pairs(cc.entries) do
		if e.finish <= now then
			cc.entries[id] = nil
			cc.count = cc.count - 1
		end
	end
	while cc.count >= MAX_ENTRIES do
		local first, firstId
		for id, e in pairs(cc.entries) do
			if not first or e.finish < first.finish then
				first, firstId = e, id
			end
		end
		cc.entries[firstId] = nil
		cc.count = cc.count - 1
	end
end

local function Put(abilityId, kind, word, begin, finish, source, name, now)
	-- dead: nothing is kept (death cleared it all)
	if A.watch and A.watch.dead then
		return
	end
	local e = cc.entries[abilityId]
	if not e then
		Prune(now)
		e = {}
		cc.entries[abilityId] = e
		cc.count = cc.count + 1
	end
	e.kind, e.word, e.begin, e.finish, e.source, e.name = kind, word, begin, finish, source, name
	cc.seen[source] = cc.seen[source] + 1
	Trace(kind, source, abilityId, name, finish - begin, now)
	A:CcUpdateState()
end

local function Drop(abilityId)
	if cc.entries[abilityId] then
		cc.entries[abilityId] = nil
		cc.count = cc.count - 1
		A:CcUpdateState()
	end
end

-- ---------------------------------------------------------------------------------------
-- The dangerous skills
-- ---------------------------------------------------------------------------------------

local danger = cc.danger

local function DangerOn()
	local sv = A.sv
	return (sv and sv.enabled and sv.danger and not (A.watch and A.watch.dead)) and true or false
end

-- The red time from the hits and the debuffs; a longer one fills the bar again.
local function Refigure(now)
	local finish = danger.hitUntil
	for id, e in pairs(danger.effects) do
		if e <= now then
			danger.effects[id] = nil
		elseif e > finish then
			finish = e
		end
	end
	if finish > danger.finish then
		danger.begin = now
	end
	danger.finish = finish
end

-- The red entry while it lasts, or nil.
local function DangerEntry(now)
	if danger.finish > now and DangerOn() then
		return danger
	end
	return nil
end

function A:DangerActive(now)
	return DangerEntry(now or A.Now()) ~= nil
end

function A:PlayDangerNow(now)
	danger.soundAt = now
	danger.seen.sounds = danger.seen.sounds + 1
	return self:PlayDangerSound()
end

-- One of the four hit the player (source "hit") or put a debuff on them ("effect"), or someone wearing Corrosive
-- Armor attacked them ("wearer"): red, a sound when it turns
-- red or another of them comes. Returns true.
local function Danger(family, abilityId, name, source, now)
	local fresh = danger.finish <= now
	local other = danger.family ~= family
	danger.seen[source] = danger.seen[source] + 1
	Refigure(now)
	if fresh or other then
		Trace("danger", source, abilityId, name, danger.finish - now, now)
	end
	if fresh then
		danger.seen.times = danger.seen.times + 1
	end
	danger.family, danger.abilityId = family, abilityId
	if type(name) == "string" and name ~= "" then
		danger.name = name
	end
	if fresh or (other and not (danger.soundAt and now - danger.soundAt < DANGER_GAP_S and now >= danger.soundAt)) then
		A:PlayDangerNow(now)
	end
	A:CcUpdateState()
	return true
end

-- A hit aimed at the player (every one comes through Incoming.lua's HitBy, which leaves out the player's own): true when it was one of
-- the four (and the red face is on), so the caller plays no crowd-control sound for it.
function A:DangerResult(abilityId, name, now)
	if not DangerOn() then
		return false
	end
	local family = A.DangerFamily(abilityId, name)
	if not family then
		return false
	end
	now = now or A.Now()
	danger.hitUntil = math.max(danger.hitUntil, now + HOLD_S)
	return Danger(family, abilityId, name, "hit", now)
end

-- A direct attack or a crowd control by someone wearing Corrosive Armor (Incoming.lua): true when it is red.
function A:DangerWearer(abilityId, name, now)
	if not DangerOn() then
		return false
	end
	danger.hitUntil = math.max(danger.hitUntil, now + HOLD_S)
	return Danger("corrosive", abilityId, name, "wearer", now)
end

local function DangerEffect(changeType, name, beginTime, endTime, effectType, abilityId, sourceType)
	local family = A.DangerFamily(abilityId, name)
	if not family then
		return
	end
	local now = A.Now()
	if changeType == EFFECT_RESULT_FADED then
		-- over before its end (Break Free, a purge): only the hits keep it red
		if danger.effects[abilityId] then
			danger.effects[abilityId] = nil
			local begin = danger.begin
			danger.finish = 0
			Refigure(now)
			danger.begin = begin
			A:CcUpdateState()
		end
		return
	end
	if (BUFF_EFFECT_TYPE_DEBUFF and effectType ~= BUFF_EFFECT_TYPE_DEBUFF) or sourceType == COMBAT_UNIT_TYPE_PLAYER or not DangerOn() then
		return
	end
	if type(beginTime) == "number" and type(endTime) == "number" and endTime > beginTime and endTime > now then
		danger.effects[abilityId] = endTime
	else
		-- no end (an aura): as a hit
		danger.hitUntil = math.max(danger.hitUntil, now + HOLD_S)
	end
	Danger(family, abilityId, name, "effect", now)
end

local function DangerClear()
	danger.finish, danger.hitUntil, danger.begin, danger.family = 0, 0, 0, nil
	for id in pairs(danger.effects) do
		danger.effects[id] = nil
	end
end

-- From Watch.lua's effect handler: every effect on the player.
function A:CcEffect(changeType, name, beginTime, endTime, effectType, abilityType, statusType, abilityId, sourceType)
	if abilityId == nil then
		return
	end
	-- one of the dangerous skills: the red face (it may be a CC too, followed below)
	DangerEffect(changeType, name, beginTime, endTime, effectType, abilityId, sourceType)
	if changeType == EFFECT_RESULT_FADED then
		Drop(abilityId)
		return
	end
	local word = cc.byAbility[abilityType] or cc.byStatus[statusType]
	if not word or (BUFF_EFFECT_TYPE_DEBUFF and effectType ~= BUFF_EFFECT_TYPE_DEBUFF) or sourceType == COMBAT_UNIT_TYPE_PLAYER then
		return
	end
	-- no end (end not after the start): nothing to count down
	if type(beginTime) ~= "number" or type(endTime) ~= "number" or endTime <= beginTime then
		return
	end
	local now = A.Now()
	if endTime <= now then
		return
	end
	local kind = SLOW_WORDS[word] and "slow" or "hard"
	-- the hard kind of a result that came first wins over a snare type on the same ability
	local e = cc.entries[abilityId]
	if e and e.kind == "hard" and kind ~= "hard" then
		kind, word = "hard", e.word
	end
	Put(abilityId, kind, word, beginTime, endTime, "effect", name, now)
end

-- A CC result aimed at the player (hard from Watch.lua, slow from here); word = what it is (a string key).
function A:CcResult(word, abilityId, name, now)
	if abilityId == nil then
		return
	end
	local kind = SLOW_WORDS[word] and "slow" or "hard"
	now = now or A.Now()
	local e = cc.entries[abilityId]
	if e and e.finish > now and e.source ~= "guess" then
		-- already timed by its effect or its duration: only the kind may become hard
		if kind == "hard" then
			e.kind, e.word = "hard", word
		end
		return
	end
	-- its duration came first
	if cc.durId == abilityId and cc.durAt and now - cc.durAt <= MATCH_S then
		Put(abilityId, kind, word, cc.durAt, cc.durAt + cc.durMs / 1000, "duration", name, now)
		return
	end
	Put(abilityId, kind, word, now, now + GUESS_S[kind], "guess", name, now)
end

-- (eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType,
--  targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
local function OnDuration(_, _, isError, name, _, _, _, sourceType, _, targetType, hitValue, _, _, _, _, _, abilityId)
	if isError or targetType ~= COMBAT_UNIT_TYPE_PLAYER or type(hitValue) ~= "number" or hitValue <= 0 or abilityId == nil then
		return
	end
	local now = A.Now()
	cc.durId, cc.durMs, cc.durAt = abilityId, hitValue, now
	local e = cc.entries[abilityId]
	-- it belongs to a CC result that came just before it
	if e and e.source == "guess" and now - e.begin <= MATCH_S then
		Put(abilityId, e.kind, e.word, e.begin, e.begin + hitValue / 1000, "duration", e.name or name, now)
	end
end

local function OnSlowResult(_, result, isError, name, _, _, sourceName, sourceType, _, targetType, _, _, _, _, sourceUnitId, _, abilityId)
	if isError or targetType ~= COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER then
		return
	end
	A:HitBy(result, abilityId, name, sourceName, sourceType, sourceUnitId)
	A:CcResult(cc.slowKey[result] or "ccSlow", abilityId, name)
end

-- A harmful hit on the player (damage, absorbed, blocked, silenced): one of the dangerous skills?
local function OnDangerHit(_, result, isError, name, _, _, sourceName, sourceType, _, targetType, _, _, _, _, sourceUnitId, _, abilityId)
	if isError or targetType ~= COMBAT_UNIT_TYPE_PLAYER then
		return
	end
	A:HitBy(result, abilityId, name, sourceName, sourceType, sourceUnitId)
end

-- The player is no longer stunned: every hard CC is over (Break Free too).
function A:CcFree()
	local any = false
	for id, e in pairs(cc.entries) do
		if e.kind == "hard" then
			cc.entries[id] = nil
			cc.count = cc.count - 1
			any = true
		end
	end
	if any then
		self:CcUpdateState()
	end
end

-- ---------------------------------------------------------------------------------------
-- The face
-- ---------------------------------------------------------------------------------------

local function Coords(c, part)
	c:SetTextureCoords(part[1] / TEX, part[3] / TEX, part[2] / TEX, part[4] / TEX)
end

local function Texture(name, parent, part, level)
	local c = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
	c:SetTexture(ATLAS)
	Coords(c, part)
	c:SetDrawLayer(DL_CONTROLS)
	c:SetDrawLevel(level)
	c:SetMouseEnabled(false)
	return c
end

local function Demo()
	return cc.preview or cc.demoStart ~= nil
end

-- What the demo shows: red when the danger switch is on, blue (the Meru-Sawa Style's) when the face is on.
local demoList = {}
local function DemoList()
	local sv = A.sv
	local n = 0
	for _, d in ipairs(DEMO) do
		if (d.kind == "danger" and sv.danger) or (d.kind ~= "danger" and sv.ccFace and sv.style == 2) then
			n = n + 1
			demoList[n] = d
		end
	end
	for i = n + 1, #demoList do
		demoList[i] = nil
	end
	return demoList
end

-- The made-up CC of the preview and the test at t seconds: a dangerous skill, a hard CC, a slow one (those
-- wanted), then a short gap.
local demoEntry = { kind = "hard", begin = 0, finish = 0 }
local function DemoEntry(t)
	local list = DemoList()
	local period = 0
	for _, d in ipairs(list) do
		period = period + d.s
	end
	period = period + 1
	local at = cc.preview and (t % period) or t
	local start = 0
	for _, d in ipairs(list) do
		if at < start + d.s then
			demoEntry.kind, demoEntry.begin, demoEntry.finish = d.kind, start, start + d.s
			return demoEntry, at
		end
		start = start + d.s
	end
	return nil, at
end

local function Unit()
	local u = (A.sv and A.sv.ccSize or 100) / 100
	if cc.preview then
		u = PREVIEW_UNIT
	end
	return u
end

local function FontFor(unit)
	for _, row in ipairs(FONTS) do
		if unit <= row.upTo then
			return row.font
		end
	end
end

local function Layout()
	local unit = Unit()
	cc.unit = unit
	cc.fillPx, cc.swell = nil, nil
	local w = WIDTH * unit
	local faceH = w * (FACE[4] - FACE[2]) / (FACE[3] - FACE[1])
	local barH = w * (FRAME[4] - FRAME[2]) / (FRAME[3] - FRAME[1])
	local window = view.window
	window:SetDimensions(w, faceH + GAP * unit + barH)
	window:ClearAnchors()
	if cc.preview then
		window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -PREVIEW_ANCHOR.x, PREVIEW_ANCHOR.y)
	else
		window:SetAnchor(CENTER, GuiRoot, CENTER, A.sv.ccX, A.sv.ccY)
	end
	-- the face swells round its middle, so it is anchored by its middle; the bar does not move with it
	view.face:ClearAnchors()
	view.face:SetAnchor(CENTER, window, TOP, 0, faceH / 2)
	view.face:SetDimensions(w, faceH)
	view.frame:ClearAnchors()
	view.frame:SetAnchor(TOP, window, TOP, 0, faceH + GAP * unit)
	view.frame:SetDimensions(w, barH)
	view.barW = w
	view.fillH = w * (FILL[4] - FILL[2]) / (FILL[3] - FILL[1])
	view.fill:ClearAnchors()
	view.fill:SetAnchor(LEFT, view.frame, LEFT, 0, 0)
	view.fill:SetDimensions(w, view.fillH)
	view.label:ClearAnchors()
	view.label:SetAnchor(LEFT, view.frame, RIGHT, LABEL_GAP * unit, 0)
	view.label:SetFont(FontFor(unit))
	view.root:ClearAnchors()
	view.root:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
	view.root:SetDimensions(w, faceH + GAP * unit + barH)
end

local function SetKind(kind)
	if cc.kind == kind then
		return
	end
	local red = kind == "danger"
	if (cc.kind == "danger") ~= red or cc.kind == nil then
		view.face:SetTexture(red and ATLAS_RED or ATLAS)
		view.frame:SetTexture(red and ATLAS_RED or ATLAS)
	end
	cc.kind = kind
	local c = COLOR[kind]
	view.fill:SetColor(c[1], c[2], c[3], c[4])
	view.label:SetColor(c[1], c[2], c[3], c[4])
end

-- The bar: changed only when its width changes by a whole pixel.
local function SetShare(share)
	local px = floor(view.barW * share + 0.5)
	if cc.fillPx == px then
		return
	end
	cc.fillPx = px
	share = px / view.barW
	local w = max(1, px)
	view.fill:SetDimensions(w, view.fillH)
	view.fill:SetTextureCoords(FILL[1] / TEX, (FILL[1] + (FILL[3] - FILL[1]) * share) / TEX, FILL[2] / TEX, FILL[4] / TEX)
	view.fill:SetHidden(share <= 0)
end

-- The seconds: written only when the tenths change (no new string on the other updates).
local function SetLabel(left)
	local tenths = max(0, floor(left * 10 + 0.5))
	if cc.labelText ~= tenths then
		cc.labelText = tenths
		view.label:SetText(A.CcSeconds(left))
	end
end

-- The real entry to show: red first, then the blue face's CC (the Meru-Sawa Style's).
local function Live(now)
	local sv = A.sv
	local e = DangerEntry(now)
	if e then
		return e
	end
	if sv.ccFace and sv.style == 2 then
		return A.CcPick(cc.entries, now, sv.ccSlow)
	end
	return nil
end

-- What is shown now: the entry, and the time on its clock (the demo has its own clock).
local function Current(now)
	if Demo() then
		local start = cc.demoStart or cc.previewStart or now
		return DemoEntry(now - start)
	end
	return Live(now), now
end

-- The face's alpha and size for its age (in, glow, out).
local function Fade(now)
	local alpha = 1
	if cc.fadeFrom then
		alpha = max(0, 1 - (now - cc.fadeFrom) / FADE_OUT_S)
	elseif cc.since and now - cc.since < FADE_IN_S then
		alpha = (now - cc.since) / FADE_IN_S
	end
	local hz, depth = GLOW_HZ, GLOW_DEPTH
	if cc.kind == "danger" then
		hz, depth = DANGER_GLOW_HZ, DANGER_GLOW_DEPTH
	end
	local glow = 1 - depth * (0.5 + 0.5 * sin(2 * pi * hz * (now - (cc.since or now))))
	local swell = 1
	if cc.swellAt and now - cc.swellAt < SWELL_S then
		swell = 1 + SWELL * sin(pi * (now - cc.swellAt) / SWELL_S)
	end
	return alpha, glow, swell
end

function A:CcRender(now)
	local entry, clock = Current(now)
	if entry then
		if cc.fadeFrom then
			-- back before it had faded out: in again
			cc.fadeFrom = nil
			cc.swellAt = now
		end
		if entry.kind ~= cc.kind and (entry.kind == "hard" or entry.kind == "danger") then
			cc.swellAt = now
		end
		SetKind(entry.kind)
		SetShare(A.CcShare(entry, clock))
		SetLabel(entry.finish - clock)
	elseif not cc.fadeFrom then
		cc.fadeFrom = now
	end
	local alpha, glow, swell = Fade(now)
	view.root:SetAlpha(alpha)
	view.face:SetAlpha(glow)
	if cc.swell ~= swell then
		cc.swell = swell
		local w = WIDTH * cc.unit
		local faceH = w * (FACE[4] - FACE[2]) / (FACE[3] - FACE[1])
		view.face:SetDimensions(w * swell, faceH * swell)
	end
	return alpha > 0
end

local function Wanted(now)
	local sv = A.sv
	-- the blue face is the Meru-Sawa Style's (in the Ember Style she says it: EmberUpdate); the red one is both's
	if not (sv and sv.enabled and view.window) then
		return false
	end
	if not (sv.danger or (sv.ccFace and sv.style == 2)) then
		return false
	end
	if cc.preview then
		return true
	end
	if not cc.hud then
		return false
	end
	if cc.demoStart then
		return true
	end
	local watch = A.watch
	if watch and watch.dead then
		return false
	end
	return Live(now) ~= nil
end

local function Stop()
	view.root:SetHidden(true)
	cc.shown, cc.since, cc.fadeFrom, cc.swellAt, cc.kind, cc.labelText = false, nil, nil, nil, nil, nil
	if cc.ticking then
		cc.ticking = false
		em:UnregisterForUpdate(TICK_NAME)
	end
end

local function Tick()
	local now = A.Now()
	if cc.demoStart and (DemoEntry(now - cc.demoStart)) == nil then
		cc.demoStart = nil
	end
	cc.frames = cc.frames + 1
	-- faded out: stopped, except in the preview, which loops (its gap is only a pause)
	if not A:CcRender(now) and not cc.preview then
		Stop()
		Prune(now)
	end
end

local function SafeTick()
	local ok, err = pcall(Tick)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "cc face: " .. tostring(err)
		cc.demoStart = nil
		pcall(Stop)
	end
end

-- ---------------------------------------------------------------------------------------
-- Ember's line (the Ember Style)
-- ---------------------------------------------------------------------------------------

local function EmberWanted()
	local sv = A.sv
	return (sv and sv.enabled and sv.cc and sv.style ~= 2 and not (A.watch and A.watch.dead)) and true or false
end

local function EmberStop()
	if cc.driving then
		cc.driving = false
		em:UnregisterForUpdate(EMBER_NAME)
	end
	cc.emberKind = nil
end

-- One update: her line says the CC to show and its end (A:Raise keeps a "cc" line up while it is raised again);
-- when none is left she is free again (a hard CC) or simply stops (a slow). Returns whether to go on.
function A:EmberDrive(now)
	local e = EmberWanted() and A.CcPick(cc.entries, now, A.sv.ccSlow)
	if e then
		local said = cc.said
		said.name, said.endTime, said.kind = e.word or (e.kind == "slow" and "ccSlow" or "ccStun"), e.finish, e.kind
		self:Raise("cc", said)
		cc.emberKind = e.kind
		return true
	end
	if cc.emberKind and self:ReasonState("cc") == "active" then
		if cc.emberKind == "hard" then
			self:Settle("cc", "relief")
		else
			self:Withdraw("cc")
		end
	end
	return false
end

local function EmberTick()
	local ok, goOn = pcall(A.EmberDrive, A, A.Now())
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "cc line: " .. tostring(goOn)
		goOn = false
	end
	if not goOn then
		EmberStop()
	end
end

local function EmberUpdate(now)
	if not cc.driving and EmberWanted() and A.CcPick(cc.entries, now, A.sv.ccSlow) then
		cc.driving = true
		em:RegisterForUpdate(EMBER_NAME, EMBER_MS, EmberTick)
		A:EmberDrive(now)
	end
end

-- Shows the face when something is to be shown; called when an entry, the screen or a setting changes. Once up,
-- the face stays until its update has faded it out. In the Ember Style it starts her line instead.
function A:CcUpdateState()
	local now = A.Now()
	EmberUpdate(now)
	if not view.window then
		return
	end
	local want = Wanted(now)
	if want and not cc.shown then
		cc.shown, cc.since, cc.swellAt, cc.fadeFrom, cc.kind, cc.labelText = true, now, now, nil, nil, nil
		cc.shows = cc.shows + 1
		Layout()
		view.root:SetHidden(false)
		self:CcRender(now)
		if not cc.ticking then
			cc.ticking = true
			em:RegisterForUpdate(TICK_NAME, TICK_MS, SafeTick)
		end
	elseif cc.shown and not (cc.preview or cc.hud) then
		-- a menu: gone at once
		Stop()
	end
end

-- Death: everything is over, and the face goes at once (no fading over the death screen).
function A:CcClear()
	for id in pairs(cc.entries) do
		cc.entries[id] = nil
	end
	cc.count = 0
	DangerClear()
	if cc.shown and not Demo() then
		Stop()
	end
	EmberStop()
end

-- The settings changed (size, place, the switches): laid out again when it is up.
function A:CcLayout()
	if not view.window then
		return
	end
	if cc.shown then
		if Wanted(A.Now()) then
			Layout()
		else
			Stop()
		end
	end
	self:CcUpdateState()
end

function A:CcPreview(on)
	on = on and true or false
	if cc.preview == on or not view.window then
		return
	end
	cc.preview = on
	cc.previewStart = A.Now()
	Stop()
	view.window:SetHidden(not (on or cc.hud))
	self:CcUpdateState()
end

-- The test: a made-up hard CC, then a slow one, on the game screen.
function A:CcTest()
	if cc.preview then
		return false
	end
	if not cc.hud then
		cc.testPending = true
		return false
	end
	cc.testPending = false
	local list = DemoList()
	if #list == 0 then
		return false
	end
	Stop()
	cc.demoStart = A.Now()
	-- the red one comes first: its sound with it
	if list[1].kind == "danger" then
		self:PlayDangerNow(cc.demoStart)
	end
	self:CcUpdateState()
	return true
end

-- /pbca status: the dangerous skills' line.
function A:DangerLine()
	local sv = self.sv
	local s = danger.seen
	return string.format("dangerous skills: on %s, sound %d; names %d, results followed %d; red %d times (hits %d, debuffs %d, wearers' attacks %d), sounds %d; last %s \"%s\" (id %s); red now %s",
		sv.danger and "yes" or "no", sv.dangerSound or 0, danger.names, danger.followed, s.times, s.hit, s.effect, s.wearer, s.sounds,
		tostring(danger.family), tostring(danger.name), tostring(danger.abilityId), DangerEntry(A.Now()) and "yes" or "no")
end

-- /pbca cc: the last CCs and how their time was found.
function A:CcLines()
	local lines = {}
	local now = A.Now()
	for i = 0, TRACE_MAX - 1 do
		local t = cc.trace[(cc.traceNext - 1 - i - 1) % TRACE_MAX + 1]
		if t and t.at then
			lines[#lines + 1] = string.format("%.1f s ago: %s %s \"%s\" (id %s), %.2f s", now - t.at, t.kind, t.source,
				tostring(t.name), tostring(t.abilityId), t.seconds)
		end
	end
	return lines
end

function A:InitCcFace()
	local window = _G[WINDOW_NAME]
	if not window then
		error("the crowd-control window is missing: PBsCombatAssistant.xml did not load")
	end
	view.window = window
	local root = WINDOW_MANAGER:CreateControl(WINDOW_NAME .. "Root", window, CT_CONTROL)
	root:SetMouseEnabled(false)
	root:SetHidden(true)
	view.root = root
	view.face = Texture(WINDOW_NAME .. "Face", root, FACE, 10)
	view.fill = Texture(WINDOW_NAME .. "Fill", root, FILL, 11)
	view.frame = Texture(WINDOW_NAME .. "Frame", root, FRAME, 12)
	local label = WINDOW_MANAGER:CreateControl(WINDOW_NAME .. "Seconds", root, CT_LABEL)
	label:SetMouseEnabled(false)
	label:SetDrawLayer(DL_CONTROLS)
	label:SetDrawLevel(13)
	view.label = label
	cc.root = root

	-- the dangerous skills' names in the player's language
	if GetAbilityName then
		for family, d in pairs(DANGER) do
			for _, id in ipairs(d.nameIds) do
				local ok, name = pcall(GetAbilityName, id)
				if ok and type(name) == "string" and name ~= "" then
					dangerByName[name] = family
				end
			end
		end
	end
	for _ in pairs(dangerByName) do
		danger.names = danger.names + 1
	end
	for name, word in pairs(TYPE_NAMES.ability) do
		if _G[name] ~= nil then
			cc.byAbility[_G[name]] = word
		end
	end
	for name, word in pairs(TYPE_NAMES.status) do
		if _G[name] ~= nil then
			cc.byStatus[_G[name]] = word
		end
	end

	local filtered = EVENT_COMBAT_EVENT and REGISTER_FILTER_COMBAT_RESULT and REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE and REGISTER_FILTER_IS_ERROR and COMBAT_UNIT_TYPE_PLAYER
	if filtered then
		for constant, word in pairs(SLOW_RESULTS) do
			local result = _G[constant]
			if result ~= nil then
				cc.slowKey[result] = word
				local ns = NS .. constant
				em:RegisterForEvent(ns, EVENT_COMBAT_EVENT, A.Guard(OnSlowResult))
				em:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
					REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
			end
		end
		-- the dangerous skills' harmful hits
		for _, constant in ipairs(DANGER_RESULTS) do
			local result = _G[constant]
			if result ~= nil then
				danger.followed = danger.followed + 1
				local ns = NS .. "Danger" .. constant
				em:RegisterForEvent(ns, EVENT_COMBAT_EVENT, A.Guard(OnDangerHit))
				em:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
					REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
			end
		end
		local gained = _G.ACTION_RESULT_EFFECT_GAINED_DURATION
		if gained ~= nil then
			cc.durationFollowed = true
			em:RegisterForEvent(NS .. "Duration", EVENT_COMBAT_EVENT, A.Guard(OnDuration))
			em:AddFilterForEvent(NS .. "Duration", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, gained,
				REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
		end
	end

	local fragment = ZO_SimpleSceneFragment:New(window)
	cc.fragment = fragment
	fragment:RegisterCallback("StateChange", function(_, newState)
		if newState == SCENE_FRAGMENT_SHOWN then
			cc.hud = true
			if cc.testPending then
				A:CcTest()
			end
		elseif newState == SCENE_FRAGMENT_HIDING or newState == SCENE_FRAGMENT_HIDDEN then
			cc.hud = false
		end
		A:CcUpdateState()
	end)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)
end

PBS_COMBAT_ASSISTANT_MARK("CcFace")
