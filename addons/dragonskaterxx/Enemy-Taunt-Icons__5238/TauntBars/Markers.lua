--[[
  Target markers: the game's own eight signs over an enemy's head. The game can draw
  something over an enemy only if it carries one, so every enemy that should get a ring needs one.

  A marker can only be put on the enemy under the crosshair. So it has to happen when the taunt is CAST:
  all taunts fly for a while (0.3 to 0.95 s in 1341 taunts of a real Encounter.log), they hit the enemy that
  was aimed at when they were cast, and by then a tank has often turned to the next enemy. The marker is
  on its way while the taunt flies, and when it lands only the picture is missing (M.Landed).

  Taunts that were not seen coming get their marker as soon as the crosshair is on the enemy (M.Check).
  Markers someone else placed are never touched.
]]
local TB = TauntBars
local M = {}
TB.Markers = M

local FLIGHT = 1.15       -- seconds: no taunt flies longer
local GIVE_UP = 2         -- a cast that has not landed by then missed
local CONFIRM = 1         -- so long a new marker may take until the game shows it

local serial = 0          -- goes up whenever the crosshair moves to something else
local casts = {}          -- my latest skills, oldest first
local placed = {}         -- [marker] = { marker, time, serial, sure }: markers on enemies that this addon placed
local last                -- the latest of them
local foreign = {}        -- [marker] = when the crosshair last saw it on an enemy, placed by someone else
local fails, pauseUntil = 0, 0
M.lastCheck = -10

local function OnEnemy()
    return DoesUnitExist("reticleover") and not IsUnitDead("reticleover") and GetUnitReaction("reticleover") == UNIT_REACTION_HOSTILE
end

--------------------------------------------------------------------------------
-- small enemies can do without a marker (setting markRank)
--------------------------------------------------------------------------------
-- The game's ranks: 1 trash, 2 elite (ogre brutes, lurchers), 3 strong elite (behemoths, gargoyles), 4 boss.
-- Everything with a boss health bar counts as 4. nil: the game doesn't say, then it is never left out.
local function Rank()
    local rank = GetUnitDifficulty("reticleover") or 0
    if rank <= 0 then return nil end
    if rank < TB.sv.markRank then
        for i = 1, 12 do
            if AreUnitsEqual("reticleover", "boss" .. i) then return 4 end
        end
    end
    return rank
end
function M.TooSmall(rank) return rank ~= nil and rank < TB.sv.markRank end

--------------------------------------------------------------------------------
-- placing markers
--------------------------------------------------------------------------------
local function IsFree(m, now)
    if not TB.sv.useMarker[m] or TB.Taunts.byMarker[m] then return false end
    local p = placed[m]
    if p then return now - p.time > GIVE_UP end -- (mine, and its enemy is dead or forgotten; or a taunt that missed)
    return not TB.Pins.InUse(m) and now - (foreign[m] or -99) > 30
end

local function FreeMarker(now)
    -- tanks start at different ends of the row, so two of them rarely pick the same one
    local me = TB.Roster.me
    local tanks = math.max(1, TB.Roster.tanks or 1)
    local start = me and me.tank and math.floor((me.index - 1) * 8 / tanks) or 0
    local first
    for i = 0, 7 do
        local m = (start + i) % 8 + 1
        if IsFree(m, now) then
            if TB.Ring.IsBlank(m) then return m end -- (no old picture on it)
            first = first or m
        end
    end
    if first then return first end
    -- all in use: take the one whose enemy has been without a taunt the longest
    local T, best = TB.Taunts
    for m = 1, 8 do
        local u = T.byMarker[m]
        if TB.sv.useMarker[m] and u and u.lostAt and now - u.lostAt > 3 and (not best or u.lostAt < T.byMarker[best].lostAt) then best = m end
    end
    return best
end

-- a marker for the enemy under the crosshair, which has none
local function Place(now)
    if not TB.sv.autoMark or now < pauseUntil then return end
    if last and last.serial == serial and now - last.time < CONFIRM then return last.marker end -- already on its way
    local m = FreeMarker(now)
    if not m then return end
    TB.Taunts.Unlink(m)
    last = { marker = m, time = now, serial = serial }
    placed[m] = last
    TB.Ring.Urgent(m) -- (take an old picture away before it shows up over this enemy)
    AssignTargetMarkerToReticleTarget(m)
    return m
end

-- the game shows marker m on an enemy: seen under the crosshair or on the compass
local function Seen(m, now)
    local p = placed[m]
    if not p or p.sure then return end
    p.sure, fails = true, 0
    TB.Fact("markers placed")
    p.took = math.floor((now - p.time) * 1000 + 0.5)
    if p.entry then p.entry.marker = p.took end
    if TB.Taunts.byMarker[m] then TB.Ring.Again(m) end -- (its picture was set before there was a marker: once more, to be safe)
end

-- (from Pins.lua) a pin for marker m came up on the compass; old: they all did, the compass was hidden
function M.PinAdded(m, now, old)
    local p = placed[m]
    if p and (old or now - p.time < GIVE_UP or TB.Taunts.byMarker[m]) then Seen(m, now)
    elseif not old then placed[m] = nil end -- someone else uses it now
end

--------------------------------------------------------------------------------
-- my skills: which of them taunt?
--------------------------------------------------------------------------------
-- A skill counts as a taunt with 2 points. Taunts by their description start with 3, so do these; a skill
-- that taunted gets more, one that did not loses one. So new or scribed skills are learned after one use.
-- These here are sure, a few misses don't change that (the first four are from that log).
local KNOWN = { [42056] = true, [20496] = true, [217784] = true, [222966] = true, [39475] = true, [42060] = true,
    [28306] = true, [38250] = true, [38256] = true }

local function Points(id)
    local n = TB.sv.skills[id]
    if n then return n end
    if KNOWN[id] then return 3 end
    local text = GetAbilityDescription(id)
    return text and text:lower():find("taunt", 1, true) and 3 or 0
end
local function Learn(id, change) TB.sv.skills[id] = TB.Clamp(Points(id) + change, KNOWN[id] and 2 or 0, 6) end

-- note the enemy under the crosshair as a target of this cast, and mark it
local function Aim(c, now)
    c.serial = serial
    if not OnEnemy() then return end
    local marker, rank
    if c.taunt then
        rank = Rank()
        marker = GetUnitTargetMarkerType("reticleover") or 0
        if marker == 0 then
            if M.TooSmall(rank) then TB.Fact("taunts on small enemies, not marked") else marker = Place(now) end
        end
    end
    c.targets[#c.targets + 1] = { name = TB.CleanName(GetUnitName("reticleover")), marker = marker, rank = rank }
end

function M.OnSkill(slot)
    if slot < 3 or slot > 8 or not TB.ready or not TB.sv.enabled then return end
    local id = GetSlotBoundId(slot)
    if GetSlotType(slot) == ACTION_TYPE_CRAFTED_ABILITY then id = GetAbilityIdForCraftedAbilityId(id) end
    if not id or id == 0 then return end
    local now = TB.Now()
    local c = { id = id, time = now, taunt = Points(id) >= 2, targets = {} }
    casts[#casts + 1] = c
    if #casts > 6 then table.remove(casts, 1) end
    Aim(c, now)
    if not c.taunt then return end
    TB.Fact("taunt skills used")
    -- pressed while the last skill still blocks: it is cast later, at whatever is under the crosshair then
    local remain, duration = GetSlotCooldownInfo(slot)
    if remain and remain > 30 and remain < 0.9 * duration then c.startsAt = now + remain / 1000 end
    TB.Wake()
end

-- every frame
function M.Casts(now)
    for i = 1, #casts do
        local c = casts[i]
        if c.startsAt and not c.started and now >= c.startsAt then
            c.started = true
            if c.serial ~= serial then Aim(c, now) end
        end
    end
end

-- is a taunt in the air?
function M.Busy()
    for i = 1, #casts do
        if casts[i].taunt and not casts[i].landed then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- a taunt of mine landed on u: which of my casts was it?
--------------------------------------------------------------------------------
local function FindCast(u, now)
    local late, lateTarget
    for _, c in ipairs(casts) do
        if c.taunt and not c.landed then
            local age = now - (c.startsAt or c.time)
            for i = #c.targets, 1, -1 do
                local t = c.targets[i]
                if t.name == u.name then
                    if age < FLIGHT then return c, t end -- the first that can still be in the air
                    late, lateTarget = c, t
                    break
                end
            end
        end
    end
    if late then return late, lateTarget end
    -- none: then one of the other skills is a taunt as well
    for i = #casts, 1, -1 do
        local c = casts[i]
        if not c.taunt and not c.landed and now - c.time > 0.1 and now - c.time < FLIGHT then
            for _, t in ipairs(c.targets) do if t.name == u.name then return c, t end end
        end
    end
end

function M.Landed(u, tag, now)
    local T = TB.Taunts
    local c, t = FindCast(u, now)
    local m, sure = t and t.marker or 0, false
    if t and t.rank then u.rank = t.rank end
    if c then
        c.landed = true
        Learn(c.id, c.taunt and 1 or 2)
    end
    if tag == "reticleover" then -- still aimed at it: then its marker can be read
        local read = GetUnitTargetMarkerType("reticleover") or 0
        if read > 0 then m, sure = read, true end
    end
    if m > 0 and u.marker ~= m then
        local holder = T.byMarker[m]
        if sure or not holder or holder.lostAt then T.Link(u, m) end
    end
    -- what happened, for /tauntbars status
    local log = TB.sv.log
    local p = u.marker and placed[u.marker]
    local entry = { name = u.name, skill = c and c.id or 0, flight = c and math.floor((now - (c.startsAt or c.time)) * 1000 + 0.5) or -1,
        marked = p ~= nil and p.time < now and (p.sure and "yes" or "on its way") or u.marker and "had one" or M.TooSmall(u.rank) and "none (small enemy)" or "no" }
    log[#log + 1] = entry
    if #log > 20 then table.remove(log, 1) end
    if p then p.entry, entry.marker = entry, p.took end
    u.landedAt, u.entry = now, entry

    if tag == "reticleover" then M.Check(now) end
    if u.marker then TB.Ring.Urgent(u.marker) end
    TB.Ring.Flush(now)
end

--------------------------------------------------------------------------------
-- the enemy under the crosshair
--------------------------------------------------------------------------------
-- the taunt on it: finish time, cast by me?
local function TauntOnTarget()
    for i = 1, GetNumBuffs("reticleover") do
        local _, _, finish, _, _, _, _, _, _, _, abilityId, _, mine = GetUnitBuffInfo("reticleover", i)
        if TB.Taunts.isTaunt[abilityId] then return finish, mine end
    end
end

-- which tracked enemy is it?
local function TrackedTarget(marker, finish)
    local T = TB.Taunts
    local linked = marker > 0 and T.byMarker[marker]
    if linked and (not finish or math.abs(linked.finish - finish) < 0.3) then return linked end
    if not finish then return nil end
    local name = TB.CleanName(GetUnitName("reticleover"))
    local best, bestDiff
    for _, o in pairs(T.units) do
        if not o.net and o.name == name then
            local diff = math.abs(o.finish - finish)
            if o.marker and o.marker ~= marker then diff = diff + 0.2 end -- (that one wears another marker)
            if diff < 0.3 and (not bestDiff or diff < bestDiff) then best, bestDiff = o, diff end
        end
    end
    return best
end

-- may I mark this enemy? My own taunts: yes. Someone else's: their addon does it if they have one;
-- if not, one of us does.
local function MyJob(u, mine)
    if mine or u.who == "me" then return true end
    if u.whoKey and not u.guess and TB.Share.IsSharer(u.whoKey) then return false end
    return TB.Share.IsDeputy()
end

-- whenever the crosshair finds a new target, and some 30 times a second
function M.Check(now)
    M.lastCheck = now
    if not OnEnemy() then return end
    local T = TB.Taunts
    local marker = GetUnitTargetMarkerType("reticleover") or 0
    -- A known unit with a marker needs no buff scan. Unmarked targets still
    -- need a live taunt check before assigning a marker.
    local u = T.reticleId and T.units[T.reticleId]
    local finish, mine
    if not u or marker == 0 then
        finish, mine = TauntOnTarget()
        u = u or TrackedTarget(marker, finish)
    end
    M.target, M.targetAt = u, now
    if u then u.rank = Rank() end
    if marker > 0 then
        if placed[marker] then Seen(marker, now) else foreign[marker] = now end
        TB.Pins.Check(marker, now)
        if u then T.Link(u, marker) end
        return
    end
    if not u then return end
    if u.marker then
        if now - (u.linkedAt or 0) < CONFIRM then return end -- on its way
        local p = placed[u.marker]
        if p and not p.sure then
            fails = fails + 1
            TB.Fact("markers that did not stick")
            -- Two clients can toggle the same marker off. Give the taunt
            -- owner first retry, then stagger observers by roster order.
            if not mine and u.who ~= "me" and not TB.Share.PROTOCOL_ID then
                local me = TB.Roster.me
                u.retryAt = now + 0.2 + 0.05 * (me and me.index or 1)
            end
            if fails >= 4 then pauseUntil, fails = now + 20, 0 end -- (not allowed here? don't keep hammering)
        end
        placed[u.marker] = nil
        T.MarkerGone(u.marker)
    end
    if not finish or M.TooSmall(u.rank) or not MyJob(u, mine) then return end
    if u.retryAt and now < u.retryAt and not mine and u.who ~= "me" then return end
    local m = Place(now)
    if m then T.Link(u, m) end
end

function M.ReticleChanged()
    serial = serial + 1
    if TB.ready and TB.sv.enabled and TB.Taunts.count > 0 then M.Check(TB.Now()) end
end

--------------------------------------------------------------------------------
-- ten times a second
--------------------------------------------------------------------------------
-- Another tank's addon marks at the cast as well. Here a marker comes up on the compass then, and shortly
-- after a taunt lands: if there is just one of each, they belong together, without anyone having to look.
local function MatchOthers(now)
    local T, marker = TB.Taunts
    for m = 1, 8 do
        if not T.byMarker[m] and not placed[m] and now - TB.Pins.Since(m) < 2.5 then
            if marker then return end
            marker = m
        end
    end
    if not marker then return end
    local since, fit = TB.Pins.Since(marker)
    for _, u in pairs(T.units) do
        if u.who ~= "me" and not u.net and not u.marker and not u.lostAt and u.start > since - 0.5 and u.start < since + FLIGHT then
            if fit then return end
            fit = u
        end
    end
    if fit then
        T.Link(fit, marker)
        TB.Fact("markers of others matched")
    end
end

function M.Tick(now)
    for i = #casts, 1, -1 do
        local c = casts[i]
        if now - (c.startsAt or c.time) > GIVE_UP then
            if c.taunt and not c.landed and #c.targets > 0 then Learn(c.id, -1) end
            table.remove(casts, i)
        end
    end
    MatchOthers(now)
end

function M.Clear()
    casts, placed, foreign, last = {}, {}, {}, nil
    M.target = nil
end
