--[[
  Which enemy left the soul, and where?

  The soul's event only says "you have a soul", so the enemy is the one that died in the same moment. 77 % have a
  death event right before. The rest are mostly summoned enemies (hounds, atronachs), which die without one. For
  those: a hit of mine that did more damage than the enemy had health left, the enemy under the crosshair being
  dead, or several of my effects ending on one enemy at once.

  Where it is, Map.lua works out: from where the crosshair last had that enemy, from every look at its corpse and
  from where you have been without picking the soul up.
]]
local SB = SoulBeacon
local S = {}
SB.Soul = S

local BEFORE, AFTER = 0.15, 0.08 -- seconds around the soul in which its enemy died
local LIE = 25                   -- seconds a corpse may lie around
local LATE = 0.3                 -- seconds until a pickup is known here
local LYING = 0.4                -- metres: the middle of a corpse over the ground
local LOOK_EVERY = 0.1           -- seconds between two looks at the same corpse
local RECENT = 50                -- so many souls are remembered for /soul stats
S.SURE = 2.75                    -- metres: known at least this well counts as "here"

local sqrt, abs, floor, remove = math.sqrt, math.abs, math.floor, table.remove

-- The soul that lies there now, or nil. start, finish: when; x, y, z: where; off: how many metres it may be off;
-- name, id, track: its enemy as far as known; died: by a death event; floorY: the floor there; map: see Map.lua
S.active = nil
local deaths, kills, fades = {}, {}, {} -- signs of a death in the last second: { t, id, name }
local bodies = {}                -- { id, name, t, x, z }: who died lately, and where if known
local names = {}                 -- [unit id] = name (death events often come without one)
local told = {}                  -- [unit id] = the same as the game last wrote it
local way = {}                   -- where you were, up to LATE seconds ago

local function Named(name)
    name = SB.CleanName(name)
    return name ~= "" and name or nil
end

local function Note(list, unitId, name)
    local now = SB.Now()
    while list[1] and now - list[1].t > 1 do remove(list, 1) end
    list[#list + 1] = { t = now, id = unitId, name = Named(name) or names[unitId] }
end

local function IsGroup(unitType) return unitType == COMBAT_UNIT_TYPE_PLAYER or unitType == COMBAT_UNIT_TYPE_GROUP end

--------------------------------------------------------------------------------
-- signs of a death (the events are registered in Main.lua)
--------------------------------------------------------------------------------
-- (comes with every hit and effect of yours: most of the time there is nothing new)
function S.Learn(unitId, name)
    if not unitId or unitId == 0 or not name or name == "" or told[unitId] == name then return end
    told[unitId] = name
    names[unitId] = Named(name) or names[unitId]
end

-- somebody lies there now. track: what the crosshair knew about it, if anything
function S.Body(unitId, name, track)
    local now = SB.Now()
    while bodies[1] and now - bodies[1].t > LIE do remove(bodies, 1) end
    name = Named(name) or names[unitId or 0]
    if unitId then
        for _, b in ipairs(bodies) do if b.id == unitId then return end end
        track = track or SB.Tracker.Find(unitId, name, now)
    end
    local x, z
    if track then x, z = SB.Tracker.Place(track, now) end
    bodies[#bodies + 1] = { id = unitId, name = name, t = now, x = x, z = z }
end

function S.OnDeath(_, _, _, _, _, _, _, _, targetName, targetType, _, _, _, _, _, targetUnitId)
    if not targetUnitId or targetUnitId == 0 or IsGroup(targetType) then return end
    Note(deaths, targetUnitId, targetName)
    S.Body(targetUnitId, targetName)
end

-- my hits: more damage than there was health left
function S.OnMyHit(_, _, isError, _, _, slotType, _, _, targetName, targetType, _, _, _, _, _, targetUnitId, _, overflow)
    if isError or not targetUnitId or targetUnitId == 0 or IsGroup(targetType) then return end
    S.Learn(targetUnitId, targetName)
    if slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then SB.Tracker.OnLightAttack(targetName, targetUnitId) end
    if overflow and overflow > 0 then
        Note(kills, targetUnitId, targetName)
        S.Body(targetUnitId, targetName)
    end
end

-- my effects
function S.OnMyEffect(_, change, _, _, unitTag, _, _, _, _, _, _, _, _, unitName, unitId)
    if not unitId or unitId == 0 or unitTag == "player" or string.sub(unitTag or "", 1, 5) == "group" then return end
    S.Learn(unitId, unitName)
    if change == EFFECT_RESULT_FADED then Note(fades, unitId, unitName) end
end

function S.Forget() names, told, bodies = {}, {}, {} end

local function Near(list, at)
    local best, bestTrack
    for i = #list, 1, -1 do
        local e = list[i]
        if at - e.t <= BEFORE and e.t - at <= AFTER then
            local track = SB.Tracker.Find(e.id, e.name, SB.Now())
            -- several at once: one whose place is known
            if not best or (track and not bestTrack) then best, bestTrack = e, track end
        end
    end
    return best
end

local function MostFaded(at)
    local count, best = {}, nil
    for _, e in ipairs(fades) do
        if at - e.t <= BEFORE and e.t - at <= AFTER then
            count[e.id] = (count[e.id] or 0) + 1
            if count[e.id] >= 2 and (not best or count[e.id] > count[best.id]) then best = e end
        end
    end
    return best
end

--------------------------------------------------------------------------------
-- the place
--------------------------------------------------------------------------------
local function Take(a)
    a.x, a.z, a.off = a.map.x, a.map.z, a.map.off
    a.y = SB.GroundAt(a.x, a.z, a.floorY)
end

-- again: a better sign may have come since the first time
local function Resolve(a, again)
    local now, T = SB.Now(), SB.Tracker
    local e = Near(deaths, a.start)
    local died, track, byName = e ~= nil, nil, false
    if not e then e = Near(kills, a.start) end
    if not e then
        track = T.JustDied(now)
        e = track or MostFaded(a.start)
    end
    if e and not track then track, byName = T.Find(e.id, e.name, now) end
    if again and (not e or (e.id == a.id and (track == nil) == (a.track == nil))) then return end

    a.name, a.id, a.died, a.track = e and e.name, e and e.id, died, track
    local px, floorY, pz = SB.PlayerPos()
    a.floorY = floorY
    local known
    if track then
        known = T.Known(track, now, byName and 1 or 0)
        if known then
            a.floorY = track.floorY
            if byName then known.trust = 0.5 end -- (can be another one with that name)
        end
    elseif not e then -- no idea who: perhaps the enemy you aimed at last
        local latest = T.Latest(now)
        known = latest and T.Known(latest, now, 9)
        if known then known.trust, a.floorY = 0.5, latest.floorY end
    end
    local cam = SB.ReadCamera()
    local fh = sqrt(cam.fx * cam.fx + cam.fz * cam.fz)
    local fx, fz = 0, 1
    if fh > 0.01 then fx, fz = cam.fx / fh, cam.fz / fh end
    a.map = SB.Map.New(px, pz, fx, fz, known)
    Take(a)
end

-- the other bodies that can be mistaken for the soul's
local NOBODY, NOWHERE = {}, {}      -- an empty list; a body without a place
local function Others(a, now)
    local list = {}
    for _, b in ipairs(bodies) do
        local mine
        if a.id then mine = b.id == a.id else mine = abs(b.t - a.start) < 0.3 end
        if not mine and (not b.name or not a.name or b.name == a.name) and now - b.t < LIE then list[#list + 1] = b end
    end
    if not a.name then list[#list + 1] = NOWHERE end
    return list
end

-- the crosshair has somebody dead. tr: the track of it if it died under the crosshair
function S.LookAtCorpse(tr)
    local a = S.active
    local m = a and a.map
    if not m then return end
    local now, serial = SB.Now(), SB.Tracker.serial
    local same = m.serial == serial
    if same and now - m.lookedAt < LOOK_EVERY then return end
    local certain = tr and (tr == a.track or (tr.id and tr.id == a.id))
    if not same then
        if IsUnitPlayer("reticleover") or (a.name and a.name ~= SB.CleanName(GetUnitName("reticleover"))) then return end
        if not certain and tr and tr.id and a.id then return end -- no doubt: another one
    end
    local cam = SB.ReadCamera()
    if not same then SB.Map.Target(m, serial, certain and NOBODY or Others(a, now))
    elseif SB.Map.SameView(m, cam) then return end -- looking at the same spot from the same place again says nothing new
    local px, _, pz = SB.PlayerPos()
    SB.Map.Look(m, cam, a.y + LYING, now, px, pz, SB.Tracker.Reach(now))
    Take(a)
end

-- every frame: where you have been without picking it up
local function Walk(a, now)
    local last = way[#way]
    if not last or now - last.t >= 0.1 then
        local x, _, z = SB.PlayerPos()
        way[#way + 1] = { t = now, x = x, z = z }
    end
    while way[1] and now - way[1].t >= LATE do
        local w = remove(way, 1)
        if SB.Map.NotHere(a.map, w.x, w.z) then Take(a) end
    end
end

--------------------------------------------------------------------------------
-- the soul
--------------------------------------------------------------------------------
local function Round(v) return floor(v * 10 + 0.5) / 10 end

local function Finish(picked)
    local a = S.active
    S.active = nil
    SB.Refresh()
    if a.test then return end
    local st, recent = SB.sv.stats, SB.sv.recent
    local dist
    st.souls = st.souls + 1
    if picked then
        st.picked = st.picked + 1
        if SB.sv.pickupSound then PlaySound(SOUNDS.POSITIVE_CLICK) end
        local x, _, z = SB.PlayerPos()
        dist = Round(sqrt((x - a.x) ^ 2 + (z - a.z) ^ 2))
    else st.missed = st.missed + 1 end
    recent[#recent + 1] = { off = Round(a.off), dist = dist }
    if #recent > RECENT then remove(recent, 1) end
end

local function Start(duration)
    local now = SB.Now()
    local a = { start = now, finish = now + duration }
    S.active, way = a, {}
    Resolve(a)
    if not a.died then -- a better sign may come a moment later
        zo_callLater(function() if S.active == a then Resolve(a, true) end end, 90)
    end
    SB.Refresh() -- (follow the crosshair to the corpse, also after the fight)
    SB.Display.Run()
end

function S.OnSoul(_, result, isError, _, _, _, _, sourceType, _, targetType, hitValue)
    if isError then return end
    local now, a = SB.Now(), S.active
    if result == ACTION_RESULT_EFFECT_GAINED_DURATION or result == ACTION_RESULT_EFFECT_GAINED then
        if sourceType ~= COMBAT_UNIT_TYPE_PLAYER then return end -- someone else's
        -- two events per soul: one without its time (1), one with it (6200 ms)
        local secs = (hitValue or 0) > 500 and hitValue / 1000 or nil
        if a and not a.test and now - a.start < 0.25 then
            if secs then a.finish = a.start + secs end
            return
        end
        if a then Finish(now < a.finish - 0.25) end
        Start(secs or SB.SOUL_TIME)
    elseif result == ACTION_RESULT_EFFECT_FADED then
        if targetType ~= COMBAT_UNIT_TYPE_PLAYER or not a or a.test then return end
        -- this early it is the one before that ends (a pickup ends this one in S.OnBuff)
        if now - a.start < 0.25 then return end
        Finish(now < a.finish - 0.25)
    end
end

-- the buff on you, new or renewed: picked up
function S.OnBuff(_, change)
    if change ~= EFFECT_RESULT_GAINED and change ~= EFFECT_RESULT_UPDATED then return end
    if S.active and not S.active.test then Finish(true) end
end

-- every frame while there is one
function S.Update(now)
    local a = S.active
    if not a then return end
    if now > a.finish + (a.test and 0 or 0.4) then Finish(false) -- gone without an event (or a test)
    elseif not a.test then Walk(a, now) end
end

function S.Cancel() S.active = nil end

-- /soul test: 8 m in front of you; guess: how an unsure place looks
function S.Test(guess)
    local now = SB.Now()
    local px, floorY, pz = SB.PlayerPos()
    local cam = SB.ReadCamera()
    local fh = math.max(0.01, sqrt(cam.fx * cam.fx + cam.fz * cam.fz))
    local x, z = px + cam.fx / fh * 8, pz + cam.fz / fh * 8
    S.active = { start = now, finish = now + 10, test = true, x = x, y = SB.GroundAt(x, z, floorY), z = z, off = guess and 5 or 1 }
    SB.Display.Run()
end
