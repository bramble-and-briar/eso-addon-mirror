-- Fish Map: timer tracking.
-- One timer per player per display group. Timers come from effect events on the player and group members,
-- with a slow buff poll that repairs anything the events missed (reloads, late joins).

local FMAP = FMAP
local EFFECTS = FMAP.EFFECTS
local GROUPS = FMAP.GROUPS

local timers = {}          -- [key] = timer record, reused for the whole session
FMAP.timers = timers
local pollStamp = 0

local function Now()
	return GetGameTimeMilliseconds() / 1000
end
FMAP.Now = Now

local function Dbg(msg)
	if FMAP.sv and FMAP.sv.debug then d("[FMAP] " .. msg) end
end
FMAP.Dbg = Dbg

local function UnitLabel(tag)
	local n = GetUnitDisplayName(tag)
	if n == nil or n == "" then n = GetUnitName(tag) end
	if n ~= nil and string.sub(n, 1, 1) == "@" then n = string.sub(n, 2) end
	return n or tag
end

local function IsTrackedTag(tag)
	return tag == "player" or (tag ~= nil and string.sub(tag, 1, 5) == "group")
end
FMAP.UnitLabel = UnitLabel
FMAP.IsTrackedTag = IsTrackedTag

-- When the damage lands, in game-clock seconds.
local function ImpactFor(def, beginTime, endTime)
	if def.mode == "begin" then
		return beginTime + def.offset
	end
	return endTime + (def.extra or 0)
end

local function SetTimer(key, name, groupId, impact, srcId, now)
	local t = timers[key]
	if t == nil then
		t = {}
		timers[key] = t
	end
	t.name = name
	t.group = groupId
	t.impact = impact
	t.srcId = srcId
	t.lastGain = now
	t.seen = pollStamp
	t.miss = 0
	t.active = true
	t.test = false
	FMAP.Wake()
	return t
end

-- Effect event handler (registered once per tracked ability ID).
function FMAP.OnEffectChanged(_, changeType, _, _, unitTag, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
	local def = EFFECTS[abilityId]
	if def == nil or not IsTrackedTag(unitTag) then return end
	if not FMAP.sv.enabled[def.group] then return end

	local now = Now()
	local name = UnitLabel(unitTag)
	local key = name .. ":" .. def.group

	if changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
		if beginTime == nil or endTime == nil or endTime <= beginTime then return end
		local impact = ImpactFor(def, beginTime, endTime)
		if impact < now - 0.2 then return end
		SetTimer(key, name, def.group, impact, abilityId, now)
		Dbg(string.format("set %s id=%d impact in %.2f", key, abilityId, impact - now))
	elseif changeType == EFFECT_RESULT_FADED then
		-- Fade events carry no usable times. Only the effect that set the timer may clear it, and a fade
		-- right after a gain is a same-instant replacement (recast), not an end.
		local t = timers[key]
		if t ~= nil and t.active and t.srcId == abilityId and not def.chain and (now - t.lastGain) > 0.15 then
			t.active = false
			Dbg("clear " .. key)
		end
	end
end

local function PollTag(tag, now)
	if not DoesUnitExist(tag) then return end
	local n = GetNumBuffs(tag)
	if n == nil or n == 0 then return end
	local name = nil
	for i = 1, n do
		local _, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, i)
		local def = EFFECTS[abilityId]
		if def ~= nil and FMAP.sv.enabled[def.group] then
			name = name or UnitLabel(tag)
			local key = name .. ":" .. def.group
			local impact = ImpactFor(def, started, ending)
			local t = timers[key]
			if impact > now - 0.2 then
				if t == nil or not t.active then
					t = SetTimer(key, name, def.group, impact, abilityId, now)   -- recovery
				elseif t.srcId == abilityId then
					if math.abs(t.impact - impact) > 0.25 then t.impact = impact end
				else
					local cur = EFFECTS[t.srcId]
					if (def.rank or 1) > ((cur and cur.rank) or 1) then
						t.srcId = abilityId
						t.impact = impact
					end
				end
				if t.srcId == abilityId then t.seen = pollStamp end
			end
		end
	end
end

-- Slow reconcile pass (about once a second).
function FMAP.Poll()
	pollStamp = pollStamp + 1
	local now = Now()
	PollTag("player", now)
	for i = 1, GetGroupSize() do
		local tag = GetGroupUnitTagByIndex(i)
		if tag ~= nil and not AreUnitsEqual(tag, "player") then
			PollTag(tag, now)
		end
	end
	-- A timer whose source effect was missing from two polls in a row is dropped.
	for _, t in pairs(timers) do
		if t.active and not t.test then
			if t.seen == pollStamp then
				t.miss = 0
			elseif (now - t.lastGain) > 1.5 and (t.impact - now) > 1.0 then
				t.miss = t.miss + 1
				if t.miss >= 2 then t.active = false end
			end
		end
	end
end

function FMAP.Reset()
	for _, t in pairs(timers) do t.active = false end
end

-- Fake timers so the layout can be checked without casting anything.
function FMAP.StartTest()
	local now = Now()
	local plan = {
		{ "Alpha",   "DF",  9.0  },
		{ "Bravo",   "PD",  8.0  },
		{ "Charlie", "INC", 5.0  },
		{ "Delta",   "SOF", 4.35 },
		{ "Echo",    "DF",  8.6  },
		{ "Foxtrot", "SOF", 4.0  },
	}
	for i = 1, #plan do
		local p = plan[i]
		local t = SetTimer(p[1] .. ":" .. p[2], p[1], p[2], now + p[3], 0, now)
		t.test = true
	end
end
