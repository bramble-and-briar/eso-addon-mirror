-- What hits the player: who is wearing Corrosive Armor, and a list of the last hits (/pbca hits).
--
-- ---------------------------------------------------------------------------------------
-- WHO WEARS CORROSIVE ARMOR
-- ---------------------------------------------------------------------------------------
--
-- Corrosive Armor hurts in two ways: its own flame damage, every second within 5 m (the ability TICK_ID, one of
-- CcFace.lua's DANGER ids), and the knight's other direct attacks, which ignore the player's resistances while it
-- lasts. Those arrive as the skills they are, so they are told by WHO hits: a player known to wear it. Known from
--
--   aim      the buffs of the player under the reticle, read when the reticle's target changes,
--   effect   EVENT_EFFECT_CHANGED for the armor's own ability id (filtered in the engine), on anyone it is told for,
--   damage   the armor's own damage on the player: its source wears it.
--
-- The first two give its end. The third does not: its source counts for TICK_KEEP_S after the last tick and never
-- longer than ARMOR_S (the armor's length) after the first. A wearer is kept under the character's name (without
-- the grammar mark after "^") and under the unit id, whichever the game gives; both are forgotten at the end.
-- Whether the game tells an enemy player's buffs on a PS5 is not measured: /pbca status counts the enemies aimed
-- at and those whose own buffs could be read.
--
-- Damage over time does not ignore the resistances, so it does not count (DIRECT below); one absorbed by a shield
-- cannot be told from a direct attack and does.
--
-- ---------------------------------------------------------------------------------------
-- THE LAST HITS
-- ---------------------------------------------------------------------------------------
--
-- Every harmful result the add-on follows, not caused by the player, is kept with its id, name and source, the
-- same skill from the same source in one entry: LOG_MAX entries, the oldest replaced, their tables used again.
-- When a dangerous skill did not turn the face red, /pbca hits shows what the game called it. Nothing is saved.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local NS = A.name .. "Incoming"
local TARGET = "reticleover"
local ARMOR_ID = 17878 -- Corrosive Armor, the buff on the knight
local TICK_ID = 17879 -- its damage
-- the armor's ids: its own and its other ranks'
local ARMOR_IDS = { [ARMOR_ID] = true, [33844] = true, [33848] = true, [33852] = true }
local ARMOR_S = 10
local TICK_KEEP_S = 5
local LOG_MAX = 30
local LOG_SHOWN = 12
-- the results of a direct attack
local DIRECT = { "ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE", "ACTION_RESULT_DAMAGE_SHIELDED", "ACTION_RESULT_BLOCKED_DAMAGE" }
-- the results named in /pbca hits
local RESULTS = { "DAMAGE", "CRITICAL_DAMAGE", "DOT_TICK", "DOT_TICK_CRITICAL", "DAMAGE_SHIELDED", "BLOCKED_DAMAGE",
	"SILENCED", "STUNNED", "KNOCKBACK", "FEARED", "DISORIENTED", "LEVITATED", "CHARMED", "ROOTED", "SNARED" }

local inc = {
	wearers = {}, -- a character's name, or a unit id -> { finish, first, exact }
	direct = {}, -- ACTION_RESULT_* value -> true (filled at start-up)
	resultName = {}, -- ACTION_RESULT_* value -> its name
	armorNames = {}, -- the armor's name, in English and the player's language -> true
	log = {}, -- { at, count, result, abilityId, name, source, red }
	-- counted for /pbca status
	aimed = 0, -- enemy players the reticle was on
	readable = 0, -- those of them with a buff the game told
	found = { aim = 0, effect = 0, damage = 0 },
}
A.incoming = inc

-- A character's name without the grammar mark ("Name^Mx"), or nil. Byte-wise, as every name here.
function A.PlainName(name)
	if type(name) ~= "string" then
		return nil
	end
	local mark = name:find("^", 1, true)
	if mark then
		name = name:sub(1, mark - 1)
	end
	return name ~= "" and name or nil
end

-- ---------------------------------------------------------------------------------------
-- The wearers
-- ---------------------------------------------------------------------------------------

local function Prune(now)
	for key, w in pairs(inc.wearers) do
		if w.finish <= now then
			inc.wearers[key] = nil
		end
	end
end

local function Keep(key, finish, exact, now)
	local w = inc.wearers[key]
	if not w then
		w = { first = now }
		inc.wearers[key] = w
	elseif w.exact and not exact then
		return false -- its end is known already
	end
	if not exact then
		finish = math.min(finish, w.first + ARMOR_S)
	end
	w.finish, w.exact = finish, exact
	return true
end

-- Someone wears it until finish (exact: the game told the end). how: "aim", "effect" or "damage".
local function Wears(name, unitId, finish, exact, how, now)
	Prune(now)
	name = A.PlainName(name)
	local new = false
	if name then
		new = inc.wearers[name] == nil
		Keep(name, finish, exact, now)
	end
	if type(unitId) == "number" and unitId ~= 0 then
		new = new or (not name and inc.wearers[unitId] == nil)
		Keep(unitId, finish, exact, now)
	end
	if new then
		inc.found[how] = inc.found[how] + 1
	end
end

local function Running(key, now)
	local w = key ~= nil and inc.wearers[key] or nil
	return w ~= nil and w.finish > now
end

-- Does this source wear Corrosive Armor now?
function A:WearsArmor(name, unitId, now)
	if next(inc.wearers) == nil then
		return false -- nobody does: no name is even looked at
	end
	return Running(A.PlainName(name), now) or Running(unitId, now)
end

local function EndOf(beginTime, endTime, now)
	if type(beginTime) == "number" and type(endTime) == "number" and endTime > beginTime then
		return endTime
	end
	return now + ARMOR_S
end

-- The reticle is on someone else: the armor among a player's buffs?
local function OnReticle()
	local sv = A.sv
	if not (sv and sv.enabled and sv.danger) or not IsUnitPlayer(TARGET) then
		return
	end
	local now = A.Now()
	local own = false
	for index = 1, GetNumBuffs(TARGET) do
		local name, started, finish, _, _, _, _, effectType, _, _, abilityId = GetUnitBuffInfo(TARGET, index)
		if effectType == BUFF_EFFECT_TYPE_BUFF then
			own = true
		end
		if ARMOR_IDS[abilityId] or inc.armorNames[name] then
			Wears(GetRawUnitName(TARGET), nil, EndOf(started, finish, now), true, "aim", now)
		end
	end
	if IsUnitAttackable(TARGET) then
		inc.aimed = inc.aimed + 1
		if own then
			inc.readable = inc.readable + 1
		end
	end
end

-- (eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType,
--  effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType): the armor itself, on anyone
local function OnArmor(_, changeType, _, _, unitTag, beginTime, endTime, _, _, _, _, _, _, unitName, unitId)
	if unitTag == "player" then
		return -- the player's own
	end
	local now = A.Now()
	if changeType == EFFECT_RESULT_FADED then
		local name = A.PlainName(unitName)
		if name then
			inc.wearers[name] = nil
		end
		if unitId ~= nil then
			inc.wearers[unitId] = nil
		end
		return
	end
	Wears(unitName, unitId, EndOf(beginTime, endTime, now), true, "effect", now)
end

-- ---------------------------------------------------------------------------------------
-- The hits
-- ---------------------------------------------------------------------------------------

-- The entry of a skill from a source, new or used again.
local function Log(result, abilityId, name, sourceName, now)
	local entry
	for _, e in ipairs(inc.log) do
		if e.abilityId == abilityId and e.source == sourceName and e.name == name then
			entry = e
			break
		end
	end
	if not entry then
		if #inc.log < LOG_MAX then
			entry = {}
			inc.log[#inc.log + 1] = entry
		else
			entry = inc.log[1]
			for _, e in ipairs(inc.log) do
				if e.at < entry.at then
					entry = e
				end
			end
		end
		entry.abilityId, entry.source, entry.name, entry.count, entry.red = abilityId, sourceName, name, 0, nil
	end
	entry.at, entry.result, entry.count = now, result, entry.count + 1
	return entry
end

-- A harmful result aimed at the player (Watch.lua's CC results, CcFace.lua's hits and slow results). cc: a hard
-- crowd control, an attack whatever its result says. Returns true when it turned the face red.
function A:HitBy(result, abilityId, name, sourceName, sourceType, sourceUnitId, cc)
	if sourceType == COMBAT_UNIT_TYPE_PLAYER then
		return false
	end
	local now = A.Now()
	local entry = Log(result, abilityId, name, sourceName, now)
	if self:DangerResult(abilityId, name, now) then
		if abilityId == TICK_ID then
			Wears(sourceName, sourceUnitId, now + TICK_KEEP_S, false, "damage", now)
		end
		entry.red = "one of the four"
		return true
	end
	if (cc or inc.direct[result]) and self:WearsArmor(sourceName, sourceUnitId, now)
		and self:DangerWearer(abilityId, name, now) then
		entry.red = "its source wears Corrosive Armor"
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------------------
-- What it knows
-- ---------------------------------------------------------------------------------------

-- /pbca hits: the last hits, the newest first.
function A:HitLines()
	local now = A.Now()
	local sorted = {}
	for i, e in ipairs(inc.log) do
		sorted[i] = e
	end
	table.sort(sorted, function(a, b)
		return a.at > b.at
	end)
	local lines = {}
	for i = 1, math.min(#sorted, LOG_SHOWN) do
		local e = sorted[i]
		lines[i] = string.format("%.1f s ago, %d times: \"%s\" (id %s) from \"%s\", %s%s", now - e.at, e.count, tostring(e.name),
			tostring(e.abilityId), tostring(A.PlainName(e.source)), inc.resultName[e.result] or tostring(e.result),
			e.red and (" -> RED, " .. e.red) or "")
	end
	return lines
end

-- /pbca status: the wearers' line.
function A:WearerLine()
	local now = A.Now()
	local running = 0
	for key, w in pairs(inc.wearers) do
		if type(key) == "string" and w.finish > now then
			running = running + 1
		end
	end
	return string.format("Corrosive Armor's wearers: enemies aimed at %d, buffs readable on %d; found by aim %d, by effect %d, by its damage %d; known now %d; their attacks counted %d; hits remembered %d",
		inc.aimed, inc.readable, inc.found.aim, inc.found.effect, inc.found.damage, running, self.ccFace.danger.seen.wearer, #inc.log)
end

function A:InitIncoming()
	for _, constant in ipairs(DIRECT) do
		if _G[constant] ~= nil then
			inc.direct[_G[constant]] = true
		end
	end
	for _, name in ipairs(RESULTS) do
		local value = _G["ACTION_RESULT_" .. name]
		if value ~= nil then
			inc.resultName[value] = name
		end
	end
	inc.armorNames["Corrosive Armor"] = true
	if GetAbilityName then
		local ok, name = pcall(GetAbilityName, ARMOR_ID)
		if ok and type(name) == "string" and name ~= "" then
			inc.armorNames[name] = true
		end
	end
	em:RegisterForEvent(NS, EVENT_EFFECT_CHANGED, A.Guard(OnArmor))
	em:AddFilterForEvent(NS, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, ARMOR_ID)
	em:RegisterForEvent(NS, EVENT_RETICLE_TARGET_CHANGED, A.Guard(OnReticle))
end

PBS_COMBAT_ASSISTANT_MARK("Incoming")
