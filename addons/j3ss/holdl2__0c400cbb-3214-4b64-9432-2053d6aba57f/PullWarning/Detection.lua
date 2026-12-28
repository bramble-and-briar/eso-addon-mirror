-- Reads combat events and decides what to show.
local PW = PullWarning
local EM = EVENT_MANAGER
local ROA, DC = "roa", "dc"

-- Seed IDs. Other IDs that share the set's name are matched by name, in any client language.
local SET_IDS = {
    [159275] = ROA, [159277] = ROA,
    [159386] = DC, [159387] = DC, [159391] = DC, [160317] = DC,
}
-- Skills that can trigger Rush of Agony. One hitting you means a pull MAY follow in 0.8s.
local GAP_CLOSER_IDS = {
    28448, 38788, 38778, 28719, 38405, 38401, 22149, 22161, 15540, 18342, 25484,
    25493, 20492, 20496, 20499, 40336, 29012, 32719, 32715, 23236,
    22155, 22165, 15544, 28449, 38782, 38791, 28720, 38406, 38402,     -- the hits themselves
    18346, 25485, 25494, 23239, 28482, 40340, 35113, 20499, 62023,
    32632, 32645, 39105, 39104, 39107,                                 -- werewolf Pounce line
    217663, 220541, 220542,                                            -- Trample (scribing)
    29014, 32716, 32720, 118928, 118938, 118936, 259323, 259372, 262681, 262683, -- dragon leaps
}
local LEAP_IDS     = { 29012, 32719, 32715, 259323, 259372, 262681 }
local NEGATE_IDS   = { 27706, 28341, 28348, 29824, 47147, 47159, 47160, 47167 }
local VIGOR_IDS    = { 61506, 61509 }
-- Potions (crafted, alliance, crown) first, then the heavy armour skill and its morphs.
local IMMOVABLE_IDS = { 45239, 45463, 72930, 86698, 92416, 126581, 126582, 126583, 29552, 39205, 39197 }
local CHARM_IDS    = { [220630] = true, [220639] = true, [221173] = true, [221174] = true }
local IMMUNITY_IDS = { 28301, 38117, 16566 }

local INFO = {
    -- pull = delay before the pull, total = until the damage lands (ms), radius in metres
    [ROA] = { label = "Rush Of Agony",    cooldown = 8000,  pull = 800,  total = 2000, radius = 12, again = 3000 },
    [DC]  = { label = "Dark Convergence", cooldown = 12000, pull = 1000, total = 4000, radius = 10, again = 4500 },
}
PW.SET_INFO = INFO

local SHOW_MS, GAP_REPEAT_MS, CHARM_REPEAT_MS = 1500, 2500, 2500
local GROUP_RANGE = 1500        -- cm; pull radius is 10-12 m plus a little movement
local HISTORY_MAX = 200

-- These results work but are missing from the game's documentation, hence the numbers.
local GAINED_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245
local FADED = ACTION_RESULT_EFFECT_FADED or 2250

local function Set(...)
    local t = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v then t[v] = true end
    end
    return t
end
local DAMAGE = Set(ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DAMAGE_SHIELDED,
    ACTION_RESULT_BLOCKED_DAMAGE, ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL,
    ACTION_RESULT_PRECISE_DAMAGE, ACTION_RESULT_WRECKING_DAMAGE)
local TICKS = Set(ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL)
local CONTROL = Set(ACTION_RESULT_STUNNED, ACTION_RESULT_LEVITATED, ACTION_RESULT_KNOCKBACK, ACTION_RESULT_STAGGERED)
local IGNORED = Set(ACTION_RESULT_BLOCKED, ACTION_RESULT_DODGED, ACTION_RESULT_IMMUNE, ACTION_RESULT_MISS,
    ACTION_RESULT_PARRIED, ACTION_RESULT_RESIST, ACTION_RESULT_REFLECTED, ACTION_RESULT_ABSORBED,
    ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP, ACTION_RESULT_KILLING_BLOW, FADED)

-- text, priority, on/off setting, colour. hard = cleared when the game says you are free.
local CC = {
    [ACTION_RESULT_STUNNED]     = { "STUNNED",     5, "stun",    "stun", hard = true },
    [ACTION_RESULT_KNOCKBACK]   = { "KNOCKED BACK",5, "stun",    "stun", hard = true },
    [ACTION_RESULT_LEVITATED]   = { "LIFTED",      5, "stun",    "stun", hard = true },
    [ACTION_RESULT_CHARMED]     = { "CHARMED",     5, "charm",   "charm", hard = true },
    [ACTION_RESULT_FEARED]      = { "FEARED",      4, "fear",    "stun", hard = true },
    [ACTION_RESULT_DISORIENTED] = { "DISORIENTED", 3, "stun",    "stun", hard = true },
    [ACTION_RESULT_SILENCED]    = { "SILENCED",    2, "silence", "stun" },
    [ACTION_RESULT_STAGGERED]   = { "STAGGERED",   1, "stagger", "stun" },
    [ACTION_RESULT_ROOTED]      = { "ROOTED",      0, "root",    "root" },
    [ACTION_RESULT_SNARED]      = { "SNARED",     -1, "snare",   "snare" },
}

local setNames, gapNames, gapIds = {}, {}, {}
local negate, vigor, immunity, immovable = {}, {}, {}, {}      -- ids and names together
local leaps = {}                                -- ids and names together
local groupUnitIds, lastWarn, durations, cooldownUntil = {}, {}, {}, {}
local lastGap, lastGroupGap = -100000, -100000
local logged = {}
local hardCC = false
local lastCC = {}
local muteIds, muteNames = {}, {}
local charmCache = {}

local function Learn(ids, names, idTable)
    for _, id in ipairs(ids) do
        idTable[id] = true
        local name = PW.Clean(GetAbilityName(id))
        if name ~= "" then names[name] = true end
    end
end

local function Identify(id, name)
    if PW.sv.ignore[id] then return nil end
    return PW.sv.extra[id] or SET_IDS[id] or setNames[PW.Clean(name)]
end

local function IsOurs(source)
    return source == COMBAT_UNIT_TYPE_PLAYER or source == COMBAT_UNIT_TYPE_PLAYER_PET
        or source == COMBAT_UNIT_TYPE_PLAYER_COMPANION or source == COMBAT_UNIT_TYPE_GROUP
end

local function IsNearby(unitTag, range)
    range = range or GROUP_RANGE
    if not unitTag then return false end
    local z1, x1, y1, w1 = GetUnitRawWorldPosition("player")
    local z2, x2, y2, w2 = GetUnitRawWorldPosition(unitTag)
    if z1 ~= z2 then return false end
    local dx, dy, dw = x1 - x2, y1 - y2, w1 - w2
    return dx * dx + dy * dy + dw * dw <= range * range
end

local function Log(origin, id, name, result, source, value)
    local sv = PW.sv
    if not sv.log then return end
    local line = string.format("%d ms | %s | %s (%d) | result %s | source %s | value %s",
        GetGameTimeMilliseconds(), origin, tostring(name), id, tostring(result), tostring(source), tostring(value))
    sv.history[#sv.history + 1] = line
    if #sv.history > HISTORY_MAX then table.remove(sv.history, 1) end
    PW.Print(line)
end

local function IsCharm(id)
    local known = charmCache[id]
    if known == nil then
        known = CHARM_IDS[id] or IsCharmAbility(id) or false
        charmCache[id] = known
    end
    return known
end

---------------------------------------------------------------- pulls

-- stage: "early" = incoming, "late" = already being pulled
function PW.Warn(set, stage, where)
    local now, info = GetFrameTimeMilliseconds(), INFO[set]
    if lastWarn[set] and now - lastWarn[set] < info.again then return end
    -- A pull on somebody else must not swallow the warning for one on you.
    local key = where and (set .. "other") or set
    if lastWarn[key] and now - lastWarn[key] < info.again then return end
    lastWarn[key] = now

    PW.RainbowPull(info.total)
    local blocking = IsBlockActive()
    local tail = where and (" " .. where) or ""
    local color = blocking and "holding" or set
    if stage == "late" then
        PW.Show("warning", "HOLD BLOCK", info.label .. " Active", color, info.total - info.pull, 4)
    else
        PW.Show("warning", "HOLD BLOCK", info.label .. " Incoming" .. tail, color, info.total, where and 2 or 4, false,
            { info.pull, info.label .. " Active" .. tail })
    end
    if blocking then return end
    PW.Sound(SOUNDS.DUEL_START)
end

local lastCharm = -100000
function PW.WarnCharm(landed)
    if not PW.sv.charm then return end
    local now = GetFrameTimeMilliseconds()
    if not landed and now - lastCharm < CHARM_REPEAT_MS then return end
    if landed and PW.charmLandedAt and now - PW.charmLandedAt < CHARM_REPEAT_MS then return end
    lastCharm = now
    if landed then
        PW.charmLandedAt = now
        PW.Show("warning", "CHARMED", "Break free!", "charm", SHOW_MS, 3)
    else
        PW.Show("warning", "HOLD BLOCK", "Charm Incoming", IsBlockActive() and "holding" or "charm", SHOW_MS, 3)
    end
    PW.Sound(SOUNDS.DUEL_START)
end

function PW.ResetLog() logged = {} end
function PW.ResetWarnings() lastWarn, lastCharm, PW.charmLandedAt = {}, -100000, nil end

local function GapAllowed()
    return PW.InPvP() or not PW.sv.pvpOnly or GetDuelInfo() == DUEL_STATE_DUELING
end

local function WarnGapCloser(name, onGroup)
    if not GapAllowed() or not PW.sv[onGroup and "gapGroup" or "gap"] then return end
    local now = GetFrameTimeMilliseconds()
    -- A hit on you always gets through; hits on the group never repeat too fast.
    if now - lastGap < GAP_REPEAT_MS or onGroup and now - lastGroupGap < GAP_REPEAT_MS then return end
    if onGroup then lastGroupGap = now else lastGap = now end
    local text = zo_strformat(onGroup and "<<1>> next to you - possible Rush Of Agony" or "<<1>> - possible Rush Of Agony", name)
    if IsBlockActive() then
        PW.Show("warning", "HOLD BLOCK", text, "holding", SHOW_MS, 1)
        return
    end
    PW.Show("warning", "BLOCK?", text, "possible", SHOW_MS, 1)
    PW.Sound(SOUNDS.COUNTDOWN_TICK)
end

-- The ultimate, seen while it is still in the air: anything it reports before damage or control.
local lastLeap = -100000
function PW.WarnLeap(name, onGroup)
    if not PW.sv.leap or not GapAllowed() then return end
    local now = GetFrameTimeMilliseconds()
    if now - lastLeap < GAP_REPEAT_MS then return end
    lastLeap = now
    PW.Show("warning", "HOLD BLOCK", zo_strformat(onGroup and "<<1>> Incoming next to you" or "<<1>> Incoming", name),
        IsBlockActive() and "holding" or "leap", SHOW_MS, 3)
    PW.Sound(SOUNDS.DUEL_START)
end

local function IsGapCloser(id, name)
    return PW.sv.extraGap[id] or gapIds[id] or gapNames[PW.Clean(name)]
end

---------------------------------------------------------------- crowd control

local function IsKnown(t, id, name) return t[id] or t[PW.Clean(name)] end

local function ExtrasAllowed() return not PW.sv.pvpOnly or PW.InPvP() end

local function ShowImmunity(ms)
    if ms >= 500 and ms <= 20000 then
        PW.Show("immune", "CC IMMUNE", nil, "immune", ms, 0, true)
    end
end

local function IsMuted(id, name)
    if PW.sv.hidden[id] then return true end
    local key = muteIds[id] or muteNames[PW.Clean(name)]
    return key and PW.sv.mute[key]
end

-- "Hide the last one shown" in the settings menu.
function PW.HideLast()
    if not PW.lastShown then return nil end
    PW.sv.hidden[PW.lastShown.id] = true
    PW.Clear("cc")
    return PW.lastShown.name
end

local immovableSlots = {}      -- buff slot -> end time, as a potion and the skill can overlap
local function TrackImmovable(change, slot, beginTime, endTime)
    if change == EFFECT_RESULT_FADED then
        if not immovableSlots[slot] then return end
        immovableSlots[slot] = nil
    elseif endTime - beginTime >= 1 and endTime - beginTime <= 60 then
        immovableSlots[slot] = endTime
    else
        return
    end
    local last = 0
    for _, ending in pairs(immovableSlots) do last = math.max(last, ending) end
    local left = (last - GetFrameTimeSeconds()) * 1000
    PW.Clear("potion")
    if left > 50 then
        PW.Show("potion", "IMMOVABLE", nil, "potion", left, 0, true)
    elseif change == EFFECT_RESULT_FADED and not IsUnitDead("player") then
        PW.Show("potion", "IMMOVABLE ENDED", nil, "potion", 1500)
    end
end

local function TrackControl(result, id, name, value)
    if result == ACTION_RESULT_FEARED and IsCharm(id) then result = ACTION_RESULT_CHARMED end
    if result == ACTION_RESULT_CHARMED then PW.WarnCharm(true) end
    if not ExtrasAllowed() then return end
    if name == "" then name = GetAbilityName(id) end
    if result == GAINED_DURATION then
        durations[id] = { ms = value, at = GetFrameTimeMilliseconds() }
        if IsKnown(immunity, id, name) then ShowImmunity(value) end
        -- The length sometimes arrives just after the crowd control itself.
        if lastCC.id == id and GetFrameTimeMilliseconds() - lastCC.at < 300 and value > 0 and value < 15000 then
            PW.Show("cc", lastCC.cc[1], nil, lastCC.cc[4], value, lastCC.cc[2], true)
        end
        return
    end
    local cc = CC[result]
    if not cc or not PW.sv.control[cc[3]] or IsMuted(id, name) then return end
    if cc[3] ~= "snare" then PW.lastShown = { id = id, name = zo_strformat("<<1>>", name) } end
    local d = durations[id]
    local known = d and GetFrameTimeMilliseconds() - d.at < 300 and d.ms > 0 and d.ms < 15000
    if cc.hard then hardCC = true end
    lastCC = { id = id, at = GetFrameTimeMilliseconds(), cc = cc }
    PW.Show("cc", cc[1], nil, cc[4], known and d.ms or 1500, cc[2], known)
end

local function OnStunned(_, stunned)
    if not stunned and hardCC then
        hardCC = false
        PW.Clear("cc")
    end
end

---------------------------------------------------------------- event handlers

local function OnCombat(onGroup, result, name, source, value, targetUnitId, id)
    -- The name is often missing when the hit is on somebody else.
    if not name or name == "" then name = GetAbilityName(id) end
    local set = Identify(id, name)
    if not set and PW.sv.log and not logged[id] and not IsOurs(source) and (DAMAGE[result] or CONTROL[result]) then
        logged[id] = true       -- each enemy skill once, to find gap closers that are missing
        Log(onGroup and "hit/group" or "hit/you", id, name, result, source, value)
    end
    if set then
        Log(onGroup and "combat/group" or "combat/you", id, name, result, source, value)
        if not (IsOurs(source) or IGNORED[result] or DAMAGE[result]) then
            if not onGroup then
                PW.Warn(set, CONTROL[result] and "late" or "early")
                PW.MarkHit(set, "player")
            else
                local tag = groupUnitIds[targetUnitId]
                if IsNearby(tag) then
                    if PW.sv.group and not CONTROL[result] then PW.Warn(set, "early", "on your group") end
                    PW.MarkHit(set, tag)
                end
            end
        end
    elseif (DAMAGE[result] or CONTROL[result]) and not TICKS[result] and not IsOurs(source)
        and not PW.sv.ignore[id] and IsGapCloser(id, name) then
        -- Rush of Agony opens under whoever the gap closer hit, so remember that spot.
        if onGroup then
            local tag = groupUnitIds[targetUnitId]
            PW.RememberGapCloser(tag)
            if IsNearby(tag, PW.sv.gapRange * 100) then WarnGapCloser(name, true) end
        else
            PW.RememberGapCloser("player")
            WarnGapCloser(name)
        end
    elseif not IsOurs(source) and not IGNORED[result] and not DAMAGE[result] and not CONTROL[result]
        and not PW.sv.ignore[id] and (leaps[id] or leaps[PW.Clean(name)]) then
        if not onGroup or IsNearby(groupUnitIds[targetUnitId], PW.sv.gapRange * 100) then PW.WarnLeap(name, onGroup) end
    elseif not onGroup and not IsOurs(source) and not IGNORED[result] and not DAMAGE[result]
        and result ~= ACTION_RESULT_FEARED and result ~= ACTION_RESULT_CHARMED and IsCharm(id) then
        PW.WarnCharm(false)
    end
    if not onGroup then TrackControl(result, id, name, value) end
end

local function CombatOnPlayer(_, result, _, name, _, _, _, source, _, _, value, _, _, _, _, targetUnitId, id)
    OnCombat(false, result, name, source, value, targetUnitId, id)
end

local function CombatOnGroup(_, result, _, name, _, _, _, source, _, _, value, _, _, _, _, targetUnitId, id)
    OnCombat(true, result, name, source, value, targetUnitId, id)
end

-- Optional: anything else the game reports about these sets, aimed at you or not.
local function OnAnyone(_, result, _, name, _, _, _, source, _, targetType, value, _, _, _, _, _, id)
    if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_GROUP then return end
    local set = SET_IDS[id]
    if not set or PW.sv.ignore[id] or IsOurs(source) then return end
    Log("combat/other", id, name, result, source, value)
    if (PW.sv.wide or set == DC and PW.sv.instantDC) and not IGNORED[result] and not DAMAGE[result] then
        PW.Warn(set, "early", "nearby")
    end
end

-- The same for effects, which can arrive for people who have no unit tag.
local function OnAnyoneEffect(_, change, _, name, unitTag, _, _, _, _, _, _, _, _, _, _, id, source)
    if unitTag == "player" or unitTag and unitTag:sub(1, 5) == "group" then return end
    local set = SET_IDS[id]
    if not set or change ~= EFFECT_RESULT_GAINED or PW.sv.ignore[id] or IsOurs(source) then return end
    -- An enemy caught in it means it belongs to your side.
    if unitTag and unitTag ~= "" and IsUnitAttackable(unitTag) then return end
    Log("effect/other", id, name, change, source, 0)
    if PW.sv.wide or set == DC and PW.sv.instantDC then PW.Warn(set, "early", "nearby") end
end

-- Your own Rush of Agony / Dark Convergence: time the cooldown.
local function OnOwnProc(_, result, _, _, _, _, _, _, _, _, _, _, _, _, _, _, id)
    local set = SET_IDS[id]
    local now = GetFrameTimeMilliseconds()
    if not set or result == FADED or now < (cooldownUntil[set] or 0) then return end
    local info = INFO[set]
    cooldownUntil[set] = now + info.cooldown
    zo_callLater(function()
        PW.Show("ready", info.label .. " READY", nil, "ready", 2500)
    end, info.cooldown)
end

local function OnEffect(_, change, slot, name, unitTag, beginTime, endTime, _, _, _, effectType, _, _, _, unitId, id, source)
    local onGroup = unitTag ~= "player"
    if onGroup then
        if AreUnitsEqual(unitTag, "player") then return end
        groupUnitIds[unitId] = unitTag
    end

    local set = Identify(id, name)
    if set then
        Log(onGroup and "effect/group" or "effect/you", id, name, change, source, 0)
        if change ~= EFFECT_RESULT_GAINED or IsOurs(source) then return end
        if onGroup and not (PW.sv.group and IsNearby(unitTag)) then return end
        PW.Warn(set, "early", onGroup and "on your group" or nil)
        PW.MarkHit(set, unitTag)
        return
    end
    if onGroup then return end
    if change == EFFECT_RESULT_GAINED and not IsOurs(source) and IsCharm(id) then PW.WarnCharm(false) end
    if not ExtrasAllowed() then return end
    if IsKnown(immovable, id, name) then return TrackImmovable(change, slot, beginTime, endTime) end

    if change == EFFECT_RESULT_FADED then
        if PW.sv.vigor and vigor[id] and source == COMBAT_UNIT_TYPE_PLAYER and IsUnitInCombat("player") then
            PW.Show("notice", "VIGOR ENDED", nil, "notice", 2000, 0)
        end
    elseif IsKnown(immunity, id, name) then
        ShowImmunity((endTime - beginTime) * 1000)
    elseif change == EFFECT_RESULT_GAINED and PW.sv.negate and effectType == BUFF_EFFECT_TYPE_DEBUFF
        and not IsOurs(source) and IsKnown(negate, id, name) then
        PW.Show("notice", "NEGATE - MOVE!", nil, "notice", 2500, 2)
        PW.Sound(SOUNDS.COUNTDOWN_TICK)
    end
end

local function CountHots()
    local count, now = 0, GetFrameTimeSeconds()
    for i = 1, GetNumBuffs("player") do
        local _, started, ending, _, _, _, _, _, abilityType = GetUnitBuffInfo("player", i)
        if abilityType == ABILITY_TYPE_HEAL and ending > started and ending > now then count = count + 1 end
    end
    return count
end

local function OnTick()
    if PW.sv.show.blocking then
        if IsBlockActive() and ExtrasAllowed() then
            PW.Show("blocking", "BLOCKING", nil, "blocking", 300)
        elseif PW.IsShowing("blocking") then
            PW.Clear("blocking")
        end
    end
end

local function OnSlowTick()
    if not PW.sv.show.hots or not IsUnitInCombat("player") or not ExtrasAllowed() then return end
    local count = CountHots()
    if count > 0 then
        PW.Show("hots", "HoTs " .. count, nil, "hots", 900)
    end
end

local function OnCombatState(_, inCombat)
    if not inCombat and PW.sv.mount and IsPlayerInAvAWorld() and not IsMounted() and not IsUnitDead("player") then
        PW.Show("notice", "OUT OF COMBAT - MOUNT UP", nil, "notice", 2500, 0)
    end
end

function PW.InitDetection()
    for id, set in pairs(SET_IDS) do
        local name = PW.Clean(GetAbilityName(id))
        if name ~= "" then setNames[name] = set end
    end
    Learn(GAP_CLOSER_IDS, gapNames, gapIds)
    Learn(LEAP_IDS, leaps, leaps)
    Learn(NEGATE_IDS, negate, negate)
    Learn(IMMUNITY_IDS, immunity, immunity)
    Learn(IMMOVABLE_IDS, immovable, immovable)
    for _, id in ipairs(VIGOR_IDS) do vigor[id] = true end

    for _, m in ipairs(PW.MUTES) do
        for _, id in ipairs(m.ids) do
            muteIds[id] = m.key
            local name = PW.Clean(GetAbilityName(id))
            if name ~= "" then muteNames[name] = m.key end
        end
    end

    local n = PW.name
    EM:RegisterForEvent(n .. "CombatPlayer", EVENT_COMBAT_EVENT, CombatOnPlayer)
    EM:AddFilterForEvent(n .. "CombatPlayer", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    EM:RegisterForEvent(n .. "CombatGroup", EVENT_COMBAT_EVENT, CombatOnGroup)
    EM:AddFilterForEvent(n .. "CombatGroup", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_GROUP, REGISTER_FILTER_IS_ERROR, false)
    for id in pairs(SET_IDS) do
        EM:RegisterForEvent(n .. "Any" .. id, EVENT_COMBAT_EVENT, OnAnyone)
        EM:AddFilterForEvent(n .. "Any" .. id, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_IS_ERROR, false)
        EM:RegisterForEvent(n .. "AnyEffect" .. id, EVENT_EFFECT_CHANGED, OnAnyoneEffect)
        EM:AddFilterForEvent(n .. "AnyEffect" .. id, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
        for i, source in ipairs({ COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER_PET }) do
            local own = n .. "Own" .. id .. "_" .. i
            EM:RegisterForEvent(own, EVENT_COMBAT_EVENT, OnOwnProc)
            EM:AddFilterForEvent(own, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, source, REGISTER_FILTER_IS_ERROR, false)
        end
    end
    EM:RegisterForEvent(n .. "EffectPlayer", EVENT_EFFECT_CHANGED, OnEffect)
    EM:AddFilterForEvent(n .. "EffectPlayer", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(n .. "EffectGroup", EVENT_EFFECT_CHANGED, OnEffect)
    EM:AddFilterForEvent(n .. "EffectGroup", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EM:RegisterForEvent(n .. "Stunned", EVENT_PLAYER_STUNNED_STATE_CHANGED, OnStunned)
    EM:RegisterForEvent(n .. "Combat", EVENT_PLAYER_COMBAT_STATE, OnCombatState)

    -- Unit ids are only valid within a zone and a group.
    local function ResetGroup() groupUnitIds, durations, immovableSlots = {}, {}, {} end
    EM:RegisterForEvent(n .. "Zone", EVENT_PLAYER_ACTIVATED, ResetGroup)
    EM:RegisterForEvent(n .. "Joined", EVENT_GROUP_MEMBER_JOINED, ResetGroup)
    EM:RegisterForEvent(n .. "Left", EVENT_GROUP_MEMBER_LEFT, ResetGroup)

    EM:RegisterForUpdate(n .. "Tick", 100, OnTick)
    EM:RegisterForUpdate(n .. "Slow", 500, OnSlowTick)
end
