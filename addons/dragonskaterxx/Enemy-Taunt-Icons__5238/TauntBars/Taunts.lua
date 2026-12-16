--[[
  Which enemy is taunted, by whom, until when.

  The game sends EVENT_EFFECT_CHANGED for the taunt debuff on enemies near you: yours and
  other players'. It says which enemy (unitId, different on every client) and when the taunt
  ends, but for other players only "someone in your group", not who. Who it was comes from,
  in this order:
    1. the taunting player's own addon, through Share.lua
    2. EVENT_COMBAT_EVENT, when it carries the source's unitId and that id is known
    3. a guess, when only one other tank is in the group (shown with a "?")
]]
local TB = TauntBars
local T = {}
TB.Taunts = T

T.units = {}     -- [unitId] = unit (ids like "net:@Name:3" are enemies only known from a message)
T.byMarker = {}  -- [marker 1-8] = unit
T.count = 0

local TAUNT_IDS = { 38254 }                -- (38541 comes with it, but on the player who taunts)
local IMMUNE_IDS = { 52788 }             -- over-taunted: can't be taunted for a while
local DEFAULT_DURATION = 15
local MESSAGE_DELAY, SLACK = 0.4, 1.6     -- group messages take a moment, and not always the same
local isTaunt = {}
for _, id in ipairs(TAUNT_IDS) do isTaunt[id] = true end
T.isTaunt = isTaunt

local groupKeyOfId = {}                  -- [unitId] = account name of a group member
local pendingSource = {}                 -- [enemy unitId] = { key, time }: combat event before effect event
local announced = {}                     -- recent messages that matched no enemy yet

function T.Hash(raw)
    if not raw or raw == "" then return 0 end
    return HashString(raw) % 4096
end

function T.Remove(u)
    if T.units[u.id] ~= u then return end
    T.units[u.id] = nil
    if u.marker and T.byMarker[u.marker] == u then T.byMarker[u.marker] = nil; TB.Ring.Urgent(u.marker) end
    T.count = T.count - 1
end

function T.Clear()
    T.units, T.byMarker = {}, {}
    pendingSource, announced = {}, {}
    T.count, T.reticleId = 0, nil
end

local function New(id, raw)
    local u = { id = id, name = TB.CleanName(raw) }
    if TB.Share.PROTOCOL_ID then u.hash = T.Hash(raw) end
    if not T.units[id] then T.count = T.count + 1 end
    T.units[id] = u
    return u
end

-- marker m is on this enemy
function T.Link(u, m)
    if u.marker == m and T.byMarker[m] == u then return end
    local old = T.byMarker[m]
    if old and old ~= u then
        old.marker = nil
        if old.net then T.Remove(old) end
    end
    if u.marker and T.byMarker[u.marker] == u then T.byMarker[u.marker] = nil; TB.Ring.Urgent(u.marker) end
    u.marker, u.linkedAt = m, TB.Now()
    T.byMarker[m] = u
    TB.Ring.Urgent(m)
end

-- marker m goes to another enemy
function T.Unlink(m)
    local u = T.byMarker[m]
    if not u then return end
    T.byMarker[m], u.marker = nil, nil
    if u.net then T.Remove(u) end
end

-- the marker disappeared from the world (enemy died or is out of range, or someone removed it)
function T.MarkerGone(m)
    local u = T.byMarker[m]
    if not u or TB.Now() - (u.linkedAt or 0) < 1 then return end -- (a marker just moved to u)
    T.Unlink(m)
end

local function SetWho(u, who, key, guess)
    u.who, u.whoKey, u.guess = who, key, guess or nil
end

local function MatchAnnounced(u)
    local now = TB.Now()
    for i = #announced, 1, -1 do
        local a = announced[i]
        if now - a.time > 4 then
            table.remove(announced, i)
        elseif a.hash == u.hash and math.abs(a.finish - u.finish) < SLACK then
            table.remove(announced, i)
            SetWho(u, "group", a.key)
            if a.marker > 0 then T.Link(u, a.marker) end
            return true
        end
    end
end

local function ResolveWho(u)
    local p = pendingSource[u.id]
    if p and math.abs(TB.Now() - p.time) < 1 then
        pendingSource[u.id] = nil
        SetWho(u, "group", p.key)
        MatchAnnounced(u)
        return
    end
    if MatchAnnounced(u) then return end
    local m = TB.Roster.GuessTank(TB.Share.IsSharer)
    SetWho(u, "group", m and m.key or nil, m ~= nil)
end

local function OnTaunt(_, change, slot, _, unitTag, beginTime, endTime, _, _, _, _, _, _, unitName, unitId, _, sourceType)
    if not TB.sv.enabled then return end
    if not unitId or unitId == 0 then return end
    if unitTag and (unitTag:sub(1, 5) == "group" or unitTag:sub(1, 6) == "player") then return end
    if unitTag == "reticleover" then T.reticleId = unitId end
    local now = TB.Now()
    local u = T.units[unitId]
    local isBoss = unitTag and unitTag:sub(1, 4) == "boss"

    if change == EFFECT_RESULT_FADED then
        -- when another tank takes over, the old taunt fades too, before or after the new one arrives:
        -- only the one shown counts
        if u and u.slot == slot and not u.lostAt then
            u.early = u.finish > now + 0.3 or nil -- gone before its time: the enemy most likely died
            u.finish, u.lostAt = math.min(now, u.finish), now
        end
        return
    end
    if endTime <= beginTime then beginTime, endTime = now, now + DEFAULT_DURATION end
    if endTime <= now then return end

    if u then
        if isBoss then u.tag = unitTag end
        if u.slot == slot and math.abs(u.finish - endTime) < 0.01 then return end -- same event, other unit tag
        if u.slot and u.slot ~= slot and u.start > beginTime + 0.01 then return end -- an older taunt, delivered late
    else
        u = New(unitId, unitName)
        if isBoss then u.tag = unitTag end
    end
    u.slot, u.start, u.finish = slot, beginTime, endTime
    u.duration = endTime - beginTime
    u.lostAt, u.early = nil, nil
    u.retryAt = nil

    local mine = sourceType == COMBAT_UNIT_TYPE_PLAYER
    if mine then
        TB.Fact("taunts mine")
        SetWho(u, "me", TB.Roster.me and TB.Roster.me.key)
        u.announceAt = now + 0.4 -- (a moment to get its marker, so one message is enough)
    elseif sourceType == COMBAT_UNIT_TYPE_PLAYER_COMPANION or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then
        TB.Fact("taunts companion")
        SetWho(u, "companion")
    else
        TB.Fact("taunts by others, source type " .. tostring(sourceType))
        ResolveWho(u)
    end
    TB.Wake()
    if mine then TB.Markers.Landed(u, unitTag, now) return end
    if unitTag == "reticleover" then TB.Markers.Check(now) end
    if u.marker then TB.Ring.Urgent(u.marker) end
    TB.Ring.Flush(now)
end

local function OnImmune(_, change, _, _, _, _, endTime, _, _, _, _, _, _, unitName, unitId)
    local u = unitId and T.units[unitId]
    if not u then return end
    u.immune = change ~= EFFECT_RESULT_FADED and endTime > TB.Now() and endTime or nil
end

-- some clients get a combat event for other players' taunts, with the source's unitId
local function OnTauntCombat(_, result, isError, _, _, _, _, sourceType, _, _, _, _, _, _, sourceUnitId, targetUnitId)
    if not TB.sv.enabled then return end
    if isError or sourceType == COMBAT_UNIT_TYPE_PLAYER or not targetUnitId or targetUnitId == 0 then return end
    if result ~= ACTION_RESULT_EFFECT_GAINED and result ~= ACTION_RESULT_EFFECT_GAINED_DURATION then return end
    TB.Fact("others' taunt combat events")
    local key = sourceUnitId and groupKeyOfId[sourceUnitId]
    if not key then return end
    TB.Fact("others' taunt combat events with a known source")
    -- it may come before or after the effect event of the same taunt
    local now = TB.Now()
    -- Only the last second of combat events can match an incoming effect.
    for id, p in pairs(pendingSource) do
        if now - p.time >= 1 then pendingSource[id] = nil end
    end
    pendingSource[targetUnitId] = { key = key, time = now }
    local u = T.units[targetUnitId]
    if u and u.who ~= "me" and now - u.start < 0.5 then SetWho(u, "group", key) end
end

local function OnDeath(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    local u = targetUnitId and T.units[targetUnitId]
    if u then T.Remove(u) end
end

--------------------------------------------------------------------------------
-- unitIds of group members: learned from their buffs, until everyone is known
--------------------------------------------------------------------------------
local NS_GROUP = "TauntBars_GroupIds"
local groupListening = false

local function OnGroupEffect(_, _, _, _, unitTag, _, _, _, _, _, _, _, _, _, unitId)
    if not unitId or unitId == 0 then return end
    local m = TB.Roster.FromTag(unitTag)
    if not m then return end
    if m.idKnown and groupKeyOfId[unitId] == m.key then return end
    for id, key in pairs(groupKeyOfId) do
        if key == m.key then groupKeyOfId[id] = nil end
    end
    groupKeyOfId[unitId] = m.key
    m.idKnown = true
    for _, o in ipairs(TB.Roster.list) do
        if not o.idKnown then return end
    end
    groupListening = false
    EVENT_MANAGER:UnregisterForEvent(NS_GROUP, EVENT_EFFECT_CHANGED)
end

function T.GroupChanged()
    TB.Roster.Refresh()
    if (GetGroupSize() or 0) == 0 then
        if groupListening then EVENT_MANAGER:UnregisterForEvent(NS_GROUP, EVENT_EFFECT_CHANGED) end
        groupListening, groupKeyOfId, pendingSource = false, {}, {}
        return
    end
    for id, key in pairs(groupKeyOfId) do
        if not TB.Roster.byKey[key] then groupKeyOfId[id] = nil end
    end
    if groupListening then return end
    groupListening = true
    EVENT_MANAGER:RegisterForEvent(NS_GROUP, EVENT_EFFECT_CHANGED, OnGroupEffect)
    EVENT_MANAGER:AddFilterForEvent(NS_GROUP, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
end

--------------------------------------------------------------------------------
-- a group member's addon: "I taunted <name hash>, marker m, n seconds left"
--------------------------------------------------------------------------------
-- a member playing in another language has other enemy names, so other hashes: when just one enemy
-- here fits by time, its name must be what that member's hash stands for
local translated = {}
local function Translate(hash, marker, finish)
    if translated[hash] then return translated[hash] end
    local fit, n = nil, 0
    for _, u in pairs(T.units) do
        if not u.net and u.who ~= "me" then
            if u.hash == hash then return hash end
            if math.abs(u.finish - finish) < SLACK and (not u.marker or u.marker == marker) then fit, n = u, n + 1 end
        end
    end
    if n ~= 1 then return hash end
    translated[hash] = fit.hash
    return fit.hash
end

function T.OnAnnounce(key, marker, left, hash)
    local now = TB.Now()
    local finish = now + left - MESSAGE_DELAY
    hash = Translate(hash, marker, finish)
    local best, bestDiff
    for _, u in pairs(T.units) do
        if not u.net and u.who ~= "me" and u.hash == hash then
            local diff = math.abs(u.finish - finish)
            -- two enemies with the same name taunted together: the marker tells them apart
            if marker > 0 and u.marker == marker then diff = diff - 1 end
            if marker > 0 and u.marker and u.marker ~= marker then diff = diff + 1 end
            if diff < SLACK and (not bestDiff or diff < bestDiff) then best, bestDiff = u, diff end
        end
    end
    if best then
        SetWho(best, "group", key)
        if marker > 0 then T.Link(best, marker) end
        return
    end
    if marker == 0 then
        announced[#announced + 1] = { key = key, marker = 0, finish = finish, hash = hash, time = now }
        return
    end
    -- no event for this taunt on this client (too far away, or not here yet)
    local u = T.byMarker[marker]
    if not u or u.hash ~= hash then
        u = New("net:" .. key .. ":" .. marker, "")
        u.net, u.hash = true, hash
        T.Link(u, marker)
    end
    if u.who == "me" and u.finish > finish then return end
    u.start, u.finish, u.duration = finish - DEFAULT_DURATION, finish, DEFAULT_DURATION
    u.slot, u.lostAt, u.early = nil, nil, nil
    SetWho(u, "group", key)
    announced[#announced + 1] = { key = key, marker = marker, finish = finish, hash = hash, time = now }
    TB.Wake()
end

--------------------------------------------------------------------------------
-- upkeep, ten times a second
--------------------------------------------------------------------------------
function T.Tick(now)
    local keep = TB.sv.lostShow
    for id, u in pairs(T.units) do
        if not u.lostAt and u.finish <= now then u.lostAt = u.finish end
        if u.immune and u.immune <= now then u.immune = nil end
        if u.lostAt and now - u.lostAt > math.max(keep, u.net and 0 or 20) then
            T.Remove(u) -- (real enemies are remembered longer: a re-taunt keeps their marker)
        elseif u.tag then
            if not DoesUnitExist(u.tag) or IsUnitDead(u.tag) then
                u.tag = nil
            else
                local m = GetUnitTargetMarkerType(u.tag)
                if m and m > 0 and TB.CleanName(GetUnitName(u.tag)) == u.name then T.Link(u, m) end
            end
        end
    end
end

function T.Init()
    local EM = EVENT_MANAGER
    for _, id in ipairs(TAUNT_IDS) do
        local ns = "TauntBars_Taunt" .. id
        EM:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, TB.Guard(OnTaunt))
        EM:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
        EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnTauntCombat)
        EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id)
    end
    for _, id in ipairs(IMMUNE_IDS) do
        local ns = "TauntBars_Immune" .. id
        EM:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, OnImmune)
        EM:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
    end
    -- any effect changing on the enemy under the crosshair tells which unitId that enemy has
    EM:RegisterForEvent("TauntBars_Reticle", EVENT_EFFECT_CHANGED, function(_, _, _, _, _, _, _, _, _, _, _, _, _, _, unitId)
        if unitId and unitId ~= 0 then T.reticleId = unitId end
    end)
    EM:AddFilterForEvent("TauntBars_Reticle", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
    EM:RegisterForEvent("TauntBars_Reticle", EVENT_RETICLE_TARGET_CHANGED, TB.Guard(function()
        T.reticleId = nil
        TB.Markers.ReticleChanged()
    end))

    for i, result in ipairs({ ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP, ACTION_RESULT_DIED_COMPANION_XP }) do
        local ns = "TauntBars_Death" .. i
        EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnDeath)
        EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    for _, ev in ipairs({ EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_GROUP_MEMBER_ROLE_CHANGED }) do
        EM:RegisterForEvent("TauntBars_Roster", ev, T.GroupChanged)
    end
    T.GroupChanged()
end
