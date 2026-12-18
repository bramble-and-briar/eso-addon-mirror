--[[
  Where are the enemies?

  While the crosshair is on an enemy, it stands somewhere on the line the camera looks along. How far along
  comes from:
    - how far away the enemies you kill usually are, and which of your skills reach this one
    - the floor: the camera looks down at something not far above the ground
    - you move: lines from different places cross where the enemy is
  Every look adds one line to a small least-squares fit (a 2x2 matrix: across the line it is known to half a
  metre, along it only roughly). Old looks fade, because enemies move.

  Which enemy it is: effects on the crosshair's target come with its unit id, deaths carry the same id. If no
  effect came while the crosshair was on it, the name has to do.
]]
local SB = SoulBeacon
local T = {}
SB.Tracker = T

local FADE = 1.5                 -- seconds after which a look counts for a third
local KEEP = 12                  -- seconds a place is good for (91 % were still within 3 m then)
local KEEP_BY_NAME = 5           -- the same without a unit id
local ACROSS = 0.5               -- metres: half an enemy's width
local FAR, FAR_SPREAD = 4.8, 2.8 -- metres: how far away the enemies you kill usually are
local BODY, BODY_SPREAD = 0.7, 0.8 -- metres above the floor the crosshair passes an enemy
local REACH_MAX = 35             -- metres: further away nothing is hit

local sqrt, exp, max, min = math.sqrt, math.exp, math.max, math.min
local remove = table.remove

local byId = {}                  -- [unit id] = track
local nameless = {}              -- tracks without an id yet, oldest first
local cur                        -- the one under the crosshair
local lastCur, lastCurAt         -- the one before
T.serial = 0                     -- goes up whenever the crosshair moves to something else

--------------------------------------------------------------------------------
-- one enemy's place
--------------------------------------------------------------------------------
-- t: last look. w: how many looks, faded. a, b, c: the matrix [a b; b c]; p, q: the matrix times the place
local function New(name, now)
    return { name = name, t = now, since = now, w = 0, a = 0, b = 0, c = 0, p = 0, q = 0 }
end

local function Fade(tr, now)
    local k = exp(-max(0, now - tr.t) / FADE)
    tr.w, tr.a, tr.b, tr.c, tr.p, tr.q = tr.w * k, tr.a * k, tr.b * k, tr.c * k, tr.p * k, tr.q * k
    tr.t = now
end

-- the crosshair is on it now. lo, hi: between which distances it is, by what T.Reach found out
local function AddLook(tr, now, cam, px, floorY, pz, lo, hi)
    local fh = sqrt(cam.fx * cam.fx + cam.fz * cam.fz)
    if fh < 0.15 then return end -- straight down
    Fade(tr, now)
    local ux, uz = cam.fx / fh, cam.fz / fh
    local me = (px - cam.x) * ux + (pz - cam.z) * uz -- how far along the line you are
    -- along the line: the usual distance ...
    local far, spread = FAR, FAR_SPREAD
    if lo > 0 then
        local top = min(hi, lo + 15)
        far, spread = lo + (top - lo) * 0.4, max(0.8, (top - lo) * 0.42)
    elseif hi < 10 then
        far, spread = hi * 0.5, hi * 0.28
    end
    local wa = 1 / (spread * spread)
    local s = (me + far) * wa
    -- ... and where the line comes down to the body
    local slope = -cam.fy / fh
    if slope > 0.03 then
        local at = SB.Clamp((cam.y - floorY - BODY) / slope, me + max(0.3, lo), me + hi)
        local sd = max(0.4, BODY_SPREAD / slope)
        local w = 1 / (sd * sd)
        s, wa = s + at * w, wa + w
    end
    s = s / wa
    local wc = 1 / (ACROSS * ACROSS)
    local x, z = cam.x + ux * s, cam.z + uz * s
    -- wa along (ux, uz), wc across (-uz, ux)
    local a = wa * ux * ux + wc * uz * uz
    local b = (wa - wc) * ux * uz
    local c = wa * uz * uz + wc * ux * ux
    tr.a, tr.b, tr.c = tr.a + a, tr.b + b, tr.c + c
    tr.p, tr.q = tr.p + a * x + b * z, tr.q + b * x + c * z
    tr.w, tr.floorY = tr.w + 1, floorY
end

-- x, z and by how many metres it may be off; nil: nothing known
function T.Place(tr, now)
    local det = tr.a * tr.c - tr.b * tr.b
    if tr.w <= 0 or det <= 1e-12 * tr.w * tr.w then return nil end
    local x = (tr.c * tr.p - tr.b * tr.q) / det
    local z = (tr.a * tr.q - tr.b * tr.p) / det
    -- the direction it is known worst in. (Looks are not independent: many don't count for more than one.)
    local half = (tr.a + tr.c) / 2
    local worst = (half - sqrt(((tr.a - tr.c) / 2) ^ 2 + tr.b * tr.b)) / tr.w
    return x, z, sqrt(1 / max(worst, 0.01)) + 0.15 * max(0, now - tr.t)
end

-- the same as a place with its variances, for Map.lua. more: additional variance (m^2)
function T.Known(tr, now, more)
    local x, z = T.Place(tr, now)
    if not x then return nil end
    more = more + 0.09 + (0.15 * max(0, now - tr.t)) ^ 2
    local det = (tr.a * tr.c - tr.b * tr.b) / tr.w
    return { x = x, z = z, xx = tr.c / det + more, xz = -tr.b / det, zz = tr.a / det + more }
end

--------------------------------------------------------------------------------
-- the crosshair
--------------------------------------------------------------------------------
function T.ReticleChanged()
    T.serial = T.serial + 1
    if cur then lastCur, lastCurAt = cur, SB.Now() end
    cur = nil
end

-- [slot] = range of the skill there; looked up again every three seconds and after a weapon swap
local slots, slotsAt, slotsBar = {}, -10, nil
local function SlotRanges(now, bar)
    if bar == slotsBar and now - slotsAt < 3 then return slots end
    slotsAt, slotsBar = now, bar
    for slot = 1, 8 do
        slots[slot] = nil
        local id = slot ~= 2 and GetSlotBoundId(slot, bar) or 0
        if id > 0 and GetSlotType(slot, bar) == ACTION_TYPE_CRAFTED_ABILITY then id = GetAbilityIdForCraftedAbilityId(id) end
        if id and id > 0 then
            local _, range = GetAbilityRange(id, nil, "player")
            if range and range >= 300 and range <= 4000 then slots[slot] = range / 100 end
        end
    end
    return slots
end

-- What the game gives away about the distance to the crosshair's target: which of your skills reach it.
-- Returns the least and the greatest distance it can be at
function T.Reach(now)
    local lo, hi = 0, REACH_MAX
    local bar = GetActiveHotbarCategory()
    for slot, range in pairs(SlotRanges(now, bar)) do
        if ActionSlotHasRangeFailure(slot, bar) then lo = max(lo, range)
        else hi = min(hi, range + 1) end -- (measured to its skin, not its middle)
    end
    if hi <= lo then return 0, REACH_MAX end -- makes no sense: forget it
    return lo, hi
end

-- again and again while you fight
function T.Look()
    if not DoesUnitExist("reticleover") then return end
    if IsUnitDead("reticleover") then
        if cur and not cur.deadAt then
            cur.deadAt = SB.Now()
            SB.Soul.Body(cur.id, cur.name, cur)
        end
        SB.Soul.LookAtCorpse(cur)
        return
    end
    local now = SB.Now()
    if not cur then
        if IsUnitPlayer("reticleover") or GetUnitReaction("reticleover") ~= UNIT_REACTION_HOSTILE then return end
        cur = New(SB.CleanName(GetUnitName("reticleover")), now)
        nameless[#nameless + 1] = cur
        if #nameless > 16 then remove(nameless, 1) end
    end
    local px, floorY, pz = SB.PlayerPos()
    local x, z = T.Place(cur, now)
    if x then floorY = SB.GroundAt(x, z, floorY) end
    AddLook(cur, now, SB.ReadCamera(), px, floorY, pz, T.Reach(now))
end

-- an effect on the crosshair's target tells its unit id
function T.OnTargetEffect(unitName, unitId)
    SB.Soul.Learn(unitId, unitName)
    if not cur or cur.id or not unitId or unitId == 0 or IsUnitDead("reticleover") then return end
    unitName = SB.CleanName(unitName)
    if unitName ~= "" and unitName ~= cur.name then return end
    local old = byId[unitId]
    if old then -- seen before: put both together
        Fade(old, cur.t)
        cur.w, cur.a, cur.b, cur.c, cur.p, cur.q = cur.w + old.w, cur.a + old.a, cur.b + old.b, cur.c + old.c, cur.p + old.p, cur.q + old.q
    end
    cur.id = unitId
    byId[unitId] = cur
    for i = #nameless, 1, -1 do if nameless[i] == cur then remove(nameless, i) end end
end

-- a light attack of mine hit an enemy: it flies at the crosshair's target
function T.OnLightAttack(unitName, unitId)
    if cur and not cur.id and not cur.deadAt and SB.Now() - cur.since > 0.6 and SB.CleanName(unitName) == cur.name then
        T.OnTargetEffect(unitName, unitId)
    end
end

--------------------------------------------------------------------------------
-- asked by Soul.lua and Display.lua
--------------------------------------------------------------------------------
-- the track of the enemy with this id or, if that was never learned, this name; and whether it is only the name
function T.Find(unitId, name, now)
    local tr = unitId and byId[unitId]
    if tr then
        if now - tr.t <= KEEP then return tr, false end
        return nil
    end
    if not name then return nil end
    for i = #nameless, 1, -1 do
        tr = nameless[i]
        if tr.name == name and now - tr.t <= KEEP_BY_NAME then return tr, true end
    end
end

-- the enemy under the crosshair, if it died just now
function T.JustDied(now)
    if not DoesUnitExist("reticleover") or not IsUnitDead("reticleover") then return nil end
    local tr = cur
    if not tr and lastCur and now - lastCurAt < 0.3 and lastCur.name == SB.CleanName(GetUnitName("reticleover")) then tr = lastCur end
    if tr and now - tr.t < 0.4 then return tr end
end

-- the enemy the crosshair was on last
function T.Latest(now)
    local best
    for _, tr in pairs(byId) do if not best or tr.t > best.t then best = tr end end
    for _, tr in ipairs(nameless) do if not best or tr.t > best.t then best = tr end end
    if best and now - best.t < 2 then return best end
end

function T.Current() return cur end

-- now and then: forget what is too old
function T.Prune()
    local now = SB.Now()
    for id, tr in pairs(byId) do if now - tr.t > KEEP and tr ~= cur then byId[id] = nil end end
    while nameless[1] and now - nameless[1].t > KEEP do remove(nameless, 1) end
    if not IsUnitInCombat("player") and not SB.Soul.active then SB.Soul.Forget() end -- (unit ids get used again)
end

function T.Clear()
    byId, nameless, cur, lastCur = {}, {}, nil, nil
end
