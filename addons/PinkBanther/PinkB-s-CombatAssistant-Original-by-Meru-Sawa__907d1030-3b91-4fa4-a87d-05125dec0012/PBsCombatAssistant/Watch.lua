-- What is going on in the game: the player's Resolve buffs and health, and when they are worth a word from Ember.
-- It only decides; Ember.lua (A:Raise / A:Settle / A:Withdraw) does the showing.
--
-- ---------------------------------------------------------------------------------------
-- RESOLVE AND BRUTALITY
-- ---------------------------------------------------------------------------------------
--
-- Every effect on the player is seen through EVENT_EFFECT_CHANGED (filtered to the player). The ones whose name
-- says Major or Minor Resolve, or Major Brutality (A.BuffKind) are kept with their end time: gained and refreshed set it, faded
-- removes it. A scan of GetUnitBuffInfo("player", i) at the start of a fight and after a loading screen picks
-- up what is already there. Effects with no end (end time not after the start) are permanent and never
-- "about to run out".
--
-- A kind is ARMED at first. When its remaining time falls to the set number of seconds (and it is still
-- running), Ember is told once and the kind is disarmed, so one running-out gives one alert. It is armed again
-- when the buff is longer than that plus a margin (it was refreshed) or is gone. If the buff ends while she
-- is talking about it she says it ran out; if it is refreshed she is relieved.
--
-- ---------------------------------------------------------------------------------------
-- HEALTH
-- ---------------------------------------------------------------------------------------
--
-- The share of health is value / effective maximum, from EVENT_POWER_UPDATE and GetUnitPower. Below the first
-- level (default 70 %) she worries; below the second (default 35 %) she panics, and that replaces the first.
-- Each is armed again once health is HP_MARGIN points above its level, so health hovering around a level does
-- not make her appear and leave over and over. Dead, nothing is said.
--
-- ---------------------------------------------------------------------------------------
-- CROWD CONTROL
-- ---------------------------------------------------------------------------------------
--
-- EVENT_COMBAT_EVENT with the player as the target and one of the hard-CC results (stunned, knocked down, feared,
-- disoriented, levitated, charmed): the results the client's own gamepad vibration reacts to. One registration
-- per result, each filtered in the engine (result, target = the player, not an error), so the add-on is not
-- woken for the hits and heals of a fight. A result the player caused (sourceType = the player) is not counted.
-- EVENT_PLAYER_STUNNED_STATE_CHANGED is a second source (true = stunned, in a fight only) and its false says
-- the player is free again (Ember is relieved). One CC can arrive by both within a moment: an alert within
-- CC_GAP_S of the last one plays no new sound and only keeps her line up.
-- Both designs play the chosen sound; in the Ember Style she also comes and says it. Not gated by "only in
-- combat": a CC is a fight. Every effect and hard-CC result is also handed to CcFace.lua (A:CcEffect, A:CcResult),
-- which shows the face with the time left; being free again (stunned false) and death end it there too.
--
-- ---------------------------------------------------------------------------------------
-- WHEN
-- ---------------------------------------------------------------------------------------
--
-- With "only while in combat" the check runs every CHECK_MS ms from the start of a fight to its end (the
-- end also clears everything and arms everything again). Without it the check runs always.
-- The effect and health events themselves are cheap and are always followed, so the state is current when a
-- fight begins.

local A = PBS_COMBAT_ASSISTANT
local em = EVENT_MANAGER

local BUFF_KINDS = { "major", "minor", "brutal" } -- the effects followed; each has a switch of the same name
local CHECK_MS = 250
local REARM_MARGIN_S = 0.8 -- seconds above the limit before a refreshed buff is armed again
local HP_MARGIN = 10 -- points above a level before it is armed again
local CACHE_MAX = 300 -- names remembered at most; every effect the player ever gets is a new id, so it is emptied when full
local NS_EFFECT = A.name .. "Effect"
local NS_POWER = A.name .. "Power"
local NS_STATE = A.name .. "State"
local NS_CHECK = A.name .. "Check"
local NS_CC = A.name .. "Cc"
local CC_GAP_S = 1.5
-- the hard-CC results followed, by the name of their constant -> the line she says (a string key)
local CC_RESULTS = {
	{ "ACTION_RESULT_STUNNED", "ccStun" },
	{ "ACTION_RESULT_KNOCKBACK", "ccKnock" },
	{ "ACTION_RESULT_FEARED", "ccFear" },
	{ "ACTION_RESULT_DISORIENTED", "ccDisorient" },
	{ "ACTION_RESULT_LEVITATED", "ccLevitate" },
	{ "ACTION_RESULT_CHARMED", "ccCharm" },
}

local watch = {
	inCombat = false,
	dead = false,
	buffs = {}, -- abilityId -> { kind, name, begin, finish }
	armed = { major = true, minor = true, brutal = true, hp = true, danger = true },
	hp = nil, -- share of health, 0..100
	checking = false,
	cache = {}, -- abilityId -> kind or false: the answer of A.BuffKind for that effect's name
	cacheSize = 0,
	cacheResets = 0,
	said = { major = {}, minor = {}, brutal = {}, hp = {}, danger = {}, cc = {} }, -- kind -> the data table handed to A:Raise, filled again each time
	ccKey = {}, -- ACTION_RESULT_* value -> the line's string key (filled at start-up)
	ccAt = nil, -- when the last CC alert played
	stunned = false,
	-- counted for /pbca status
	effects = 0,
	recognised = 0,
	ccSeen = 0, -- CC events that reached the add-on
	ccLast = nil, -- the string key of the last one
	fired = { major = 0, minor = 0, brutal = 0, hp = 0, danger = 0, cc = 0 },
	lastName = {}, -- kind -> the name it was recognised under
}
A.watch = watch

local function Kind(abilityId, name)
	local cached = watch.cache[abilityId]
	if cached ~= nil then
		return cached or nil
	end
	local kind = A.BuffKind(name)
	if abilityId ~= nil then
		if watch.cacheSize >= CACHE_MAX then
			watch.cache = {}
			watch.cacheSize = 0
			watch.cacheResets = watch.cacheResets + 1
		end
		watch.cache[abilityId] = kind or false
		watch.cacheSize = watch.cacheSize + 1
	end
	return kind
end

-- ---------------------------------------------------------------------------------------
-- Buffs
-- ---------------------------------------------------------------------------------------

local function Remember(kind, abilityId, name, begin, finish)
	if abilityId == nil then
		return
	end
	local buff = watch.buffs[abilityId]
	if not buff then
		buff = {}
		watch.buffs[abilityId] = buff
	end
	buff.kind, buff.name, buff.begin, buff.finish = kind, name, begin, finish
	watch.lastName[kind] = name
end

-- What a reason says, in the kind's own table (a check four times a second makes no new one).
local function Said(kind, name, endTime, pct)
	local data = watch.said[kind]
	data.name, data.endTime, data.pct = name, endTime, pct
	return data
end

-- Reads everything the player has now.
function A:ScanBuffs()
	watch.buffs = {}
	if not (GetNumBuffs and GetUnitBuffInfo) then
		return 0
	end
	local count = 0
	for index = 1, GetNumBuffs("player") do
		local name, started, finish, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
		local kind = Kind(abilityId, name)
		if kind then
			Remember(kind, abilityId, name, started, finish)
			count = count + 1
		end
	end
	return count
end

-- (eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType,
--  effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)
local function OnEffectChanged(_, changeType, _, effectName, _, beginTime, endTime, stackCount, _, _, effectType, abilityType, statusType, _, _, abilityId, sourceType)
	watch.effects = watch.effects + 1
	-- a CC or a slow on the player: its time for the crowd-control face (CcFace.lua)
	A:CcEffect(changeType, effectName, beginTime, endTime, effectType, abilityType, statusType, abilityId, sourceType)
	-- Seething Fury's and Bound Armaments' stacks: the crystals (Crystals.lua)
	A:StacksEffect(changeType, effectName, beginTime, endTime, stackCount, abilityId)
	local kind = Kind(abilityId, effectName)
	if not kind then
		return
	end
	watch.recognised = watch.recognised + 1
	if changeType == EFFECT_RESULT_FADED then
		watch.buffs[abilityId] = nil
		A:WatchBuffGone(kind)
		return
	end
	Remember(kind, abilityId, effectName, beginTime, endTime)
end

-- The latest end time of the effects of a kind, or nil when none is running.
local function EndOf(kind, now)
	local best
	for _, buff in pairs(watch.buffs) do
		if buff.kind == kind then
			local finish = buff.finish
			-- no end (not after the start) = permanent: it never runs out
			if finish and buff.begin and finish > buff.begin and (not best or finish > best) then
				best = finish
			end
		end
	end
	return best
end

-- Seconds the buff of a kind has left: nil when none is running, math.huge when one has no end (the tiles).
function A:BuffLeft(kind, now)
	local best
	for _, buff in pairs(watch.buffs) do
		if buff.kind == kind then
			local finish = buff.finish
			if not (finish and buff.begin and finish > buff.begin) then
				return math.huge
			end
			if not best or finish > best then
				best = finish
			end
		end
	end
	return best and (best - now) or nil
end

local function NameOfKind(kind)
	return watch.lastName[kind]
end

-- A buff of this kind is gone (faded): if she was talking about it, it ran out.
function A:WatchBuffGone(kind)
	for _, other in pairs(watch.buffs) do
		if other.kind == kind then
			return -- another effect of the same kind is still running
		end
	end
	if self:ReasonState(kind) == "active" then
		self:Settle(kind, "lost")
	end
	watch.armed[kind] = true
end

-- the setting holding each buff's "about to run out" seconds (a fixed table: no string built per check)
local SECONDS_KEY = { major = "majorSeconds", minor = "minorSeconds", brutal = "brutalSeconds" }

local function CheckResolve(kind, now)
	local sv = A.sv
	local enabled = sv[kind] -- the switches are named like the kinds
	if not enabled then
		if A:ReasonState(kind) == "active" then
			A:Withdraw(kind)
		end
		return
	end
	local finish = EndOf(kind, now)
	if not finish then
		return
	end
	local left = finish - now
	local limit = sv[SECONDS_KEY[kind]] or 3
	if left <= 0 then
		-- it has run out and the fade has not arrived yet: the same as a fade
		if A:ReasonState(kind) == "active" then
			A:Settle(kind, "lost")
		end
		return
	end
	if left <= limit then
		if watch.armed[kind] then
			watch.armed[kind] = false
			watch.fired[kind] = watch.fired[kind] + 1
			A:Raise(kind, Said(kind, NameOfKind(kind), finish))
		elseif A:ReasonState(kind) == "active" then
			A:Raise(kind, Said(kind, NameOfKind(kind), finish))
		end
	elseif left > limit + REARM_MARGIN_S then
		-- refreshed
		if A:ReasonState(kind) == "active" then
			A:Settle(kind, "relief")
		end
		watch.armed[kind] = true
	end
end

-- ---------------------------------------------------------------------------------------
-- Health
-- ---------------------------------------------------------------------------------------

local function ReadHealth()
	if not (GetUnitPower and COMBAT_MECHANIC_FLAGS_HEALTH) then
		return nil
	end
	local value, max, effective = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH)
	local top = (type(effective) == "number" and effective > 0) and effective or max
	if type(value) ~= "number" or type(top) ~= "number" or top <= 0 then
		return nil
	end
	return 100 * value / top
end

local function CheckHealth()
	local sv = A.sv
	local pct = watch.hp
	if not pct then
		return
	end
	if not sv.hp or watch.dead then
		return
	end
	local shown = math.floor(pct + 0.5)
	local danger = sv.hpDanger
	-- the more urgent level
	if danger > 0 then
		if pct < danger and watch.armed.danger then
			watch.armed.danger = false
			watch.armed.hp = false
			watch.fired.danger = watch.fired.danger + 1
			A:Withdraw("hp")
			A:Raise("danger", Said("danger", nil, nil, shown))
		elseif A:ReasonState("danger") == "active" then
			if pct >= danger + HP_MARGIN then
				A:Settle("danger", "relief")
				watch.armed.danger = true
			else
				A:Raise("danger", Said("danger", nil, nil, shown))
			end
		elseif pct >= danger + HP_MARGIN then
			watch.armed.danger = true
		end
	end
	-- the first level
	if pct < sv.hpWarn and watch.armed.hp and A:ReasonState("danger") ~= "active" then
		watch.armed.hp = false
		watch.fired.hp = watch.fired.hp + 1
		A:Raise("hp", Said("hp", nil, nil, shown))
	elseif A:ReasonState("hp") == "active" then
		if pct >= sv.hpWarn + HP_MARGIN then
			A:Settle("hp", "relief")
			watch.armed.hp = true
		elseif A:ReasonState("danger") ~= "active" then
			A:Raise("hp", Said("hp", nil, nil, shown))
		end
	elseif pct >= sv.hpWarn + HP_MARGIN then
		watch.armed.hp = true
	end
end

-- (eventCode, unitTag, powerIndex, powerType, powerValue, powerMax, powerEffectiveMax)
local function OnPower(_, _, _, _, value, max, effective)
	local top = (type(effective) == "number" and effective > 0) and effective or max
	if type(value) == "number" and type(top) == "number" and top > 0 then
		watch.hp = 100 * value / top
		if A.sv and A.sv.enabled and (watch.inCombat or not A.sv.combatOnly) then
			CheckHealth()
		end
	end
end

-- ---------------------------------------------------------------------------------------
-- Crowd control
-- ---------------------------------------------------------------------------------------

-- The player is crowd controlled (what = the line's string key). Returns true when an alert was given. quiet: one
-- of the dangerous skills (CcFace.lua) did it, whose own sound is played instead of the crowd-control sound.
function A:CrowdControlled(what, now, quiet)
	watch.ccSeen = watch.ccSeen + 1
	watch.ccLast = what
	local sv = self.sv
	if not (sv.enabled and sv.cc) or watch.dead then
		return false
	end
	now = now or A.Now()
	local ember = sv.style ~= 2
	if watch.ccAt and now - watch.ccAt < CC_GAP_S and now >= watch.ccAt then
		-- the same CC seen a second time (the hit and the stunned state): no new sound, her line stays up
		if ember then
			self:Raise("cc", Said("cc", what))
		end
		return false
	end
	watch.ccAt = now
	watch.fired.cc = watch.fired.cc + 1
	if not quiet then
		self:PlayCcSound()
	end
	if ember then
		self:Raise("cc", Said("cc", what))
	end
	return true
end

-- (eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType,
--  targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
local function OnCombatCc(_, result, isError, abilityName, _, _, sourceName, sourceType, _, targetType, _, _, _, _, sourceUnitId, _, abilityId)
	if isError or targetType ~= COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER then
		return
	end
	local what = watch.ccKey[result]
	if what then
		-- one of the dangerous skills, or by a wearer of Corrosive Armor: the red face and its own sound (Incoming.lua)
		local danger = A:HitBy(result, abilityId, abilityName, sourceName, sourceType, sourceUnitId, true)
		A:CrowdControlled(what, nil, danger)
		-- the face shows it whether or not the sound is on (its own switch)
		A:CcResult(what, abilityId, abilityName)
	end
end

local function OnStunned(_, stunned)
	local was = watch.stunned
	watch.stunned = stunned and true or false
	if was and not watch.stunned then
		-- free again (also Break Free): the hard CCs are over
		A:CcFree()
	end
	if watch.stunned then
		if watch.inCombat then
			A:CrowdControlled("ccStun", nil, A:DangerActive())
		end
	elseif A:ReasonState("cc") == "active" then
		A:Settle("cc", "relief")
	end
end

local function WatchCrowdControl()
	local filtered = REGISTER_FILTER_COMBAT_RESULT and REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE and REGISTER_FILTER_IS_ERROR and COMBAT_UNIT_TYPE_PLAYER
	if EVENT_COMBAT_EVENT and filtered then
		for _, entry in ipairs(CC_RESULTS) do
			local result = _G[entry[1]]
			if result ~= nil then
				watch.ccKey[result] = entry[2]
				local ns = NS_CC .. entry[1]
				em:RegisterForEvent(ns, EVENT_COMBAT_EVENT, A.Guard(OnCombatCc))
				em:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result,
					REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
			end
		end
	end
	if EVENT_PLAYER_STUNNED_STATE_CHANGED then
		em:RegisterForEvent(NS_CC .. "Stunned", EVENT_PLAYER_STUNNED_STATE_CHANGED, A.Guard(OnStunned))
	end
end

-- ---------------------------------------------------------------------------------------
-- The check
-- ---------------------------------------------------------------------------------------

function A:WatchCheck()
	local sv = self.sv
	if not sv.enabled or watch.dead then
		return
	end
	if sv.combatOnly and not watch.inCombat then
		return
	end
	local now = A.Now()
	for _, kind in ipairs(BUFF_KINDS) do
		CheckResolve(kind, now)
	end
	CheckHealth()
end

local function SafeCheck()
	local ok, err = pcall(A.WatchCheck, A)
	if not ok then
		A.errors = A.errors + 1
		A.lastError = "check: " .. tostring(err)
	end
end

-- The periodic check runs in a fight, or always when "only in combat" is off.
function A:WatchUpdateState()
	local want = self.sv and self.sv.enabled and (watch.inCombat or not self.sv.combatOnly)
	if want and not watch.checking then
		watch.checking = true
		em:RegisterForUpdate(NS_CHECK, CHECK_MS, SafeCheck)
	elseif not want and watch.checking then
		watch.checking = false
		em:UnregisterForUpdate(NS_CHECK)
	end
end

local function Rearm()
	for key in pairs(watch.armed) do
		watch.armed[key] = true
	end
end

local function OnCombatState(_, inCombat)
	watch.inCombat = inCombat and true or false
	if watch.inCombat then
		Rearm()
		A:ScanBuffs()
		A:StacksScan()
		watch.hp = ReadHealth() or watch.hp
	else
		-- the fight is over: she leaves (unless she is allowed outside fights), and everything is armed again
		if A.sv.combatOnly then
			A:ClearReasons()
		end
		Rearm()
	end
	A:WatchUpdateState()
	A:TilesUpdateState()
	A:StacksUpdateState() -- the empty sockets are a fight's
end

local function OnDead()
	watch.dead = true
	A:CcClear()
	A:StacksClear()
	A:CurseClear()
	A:ClearReasons()
	A:TilesUpdateState()
end

local function OnAlive()
	watch.dead = false
	Rearm()
	watch.hp = ReadHealth() or watch.hp
	A:TilesUpdateState()
	A:StacksUpdateState()
end

-- After a loading screen: read everything again.
function A:WatchSync()
	watch.inCombat = IsUnitInCombat and IsUnitInCombat("player") and true or false
	watch.dead = IsUnitDead and IsUnitDead("player") and true or false
	self:ScanBuffs()
	self:StacksScan()
	self:CurseClear()
	watch.hp = ReadHealth()
	Rearm()
	self:WatchUpdateState()
	self:TilesUpdateState()
end

-- ---------------------------------------------------------------------------------------
-- Starting and stopping
-- ---------------------------------------------------------------------------------------

function A:InitWatch()
	em:RegisterForEvent(NS_EFFECT, EVENT_EFFECT_CHANGED, A.Guard(OnEffectChanged))
	em:AddFilterForEvent(NS_EFFECT, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
	em:RegisterForEvent(NS_POWER, EVENT_POWER_UPDATE, A.Guard(OnPower))
	em:AddFilterForEvent(NS_POWER, EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH, REGISTER_FILTER_UNIT_TAG, "player")
	em:RegisterForEvent(NS_STATE, EVENT_PLAYER_COMBAT_STATE, A.Guard(OnCombatState))
	em:RegisterForEvent(NS_STATE .. "Dead", EVENT_PLAYER_DEAD, A.Guard(OnDead))
	em:RegisterForEvent(NS_STATE .. "Alive", EVENT_PLAYER_ALIVE, A.Guard(OnAlive))
	WatchCrowdControl()
	self:WatchSync()
end

-- ---------------------------------------------------------------------------------------
-- What the player has now, and how each was recognised (/pbca buffs)
-- ---------------------------------------------------------------------------------------

-- The game's own buff type of an effect, asked only here (it is documented but nothing in the client calls it, so
-- it is measured by this command before anything relies on it). Skipped when the game says the function is private.
local function BuffTypeOf(abilityId)
	if not GetAbilityBuffType then
		return "n/a"
	end
	if IsPrivateFunction then
		local ok, private = pcall(IsPrivateFunction, "GetAbilityBuffType")
		if not ok or private then
			return "skipped"
		end
	end
	local ok, value = pcall(GetAbilityBuffType, abilityId, "player")
	if not ok then
		return "error"
	end
	return tostring(value)
end

function A:BuffLines()
	local lines = {}
	local total = GetNumBuffs and GetNumBuffs("player") or 0
	lines[#lines + 1] = string.format(PBS_COMBAT_ASSISTANT_STRINGS.buffsHeader, total)
	if total == 0 then
		lines[#lines + 1] = PBS_COMBAT_ASSISTANT_STRINGS.buffsNone
		return lines
	end
	local now = A.Now()
	for index = 1, total do
		local name, started, finish, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
		local left = (finish and started and finish > started) and string.format("%.1fs", finish - now) or "no end"
		local kind = A.BuffKind(name)
		lines[#lines + 1] = string.format("%2d  id %s  \"%s\"  %s  x%s  -> %s  (game buff type %s)", index, tostring(abilityId), tostring(name), left,
			tostring(stacks), kind or "-", BuffTypeOf(abilityId))
	end
	return lines
end

PBS_COMBAT_ASSISTANT_MARK("Watch")
