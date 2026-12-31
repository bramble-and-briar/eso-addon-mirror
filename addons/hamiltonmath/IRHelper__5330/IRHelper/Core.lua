-- IR Helper : fight state and decision logic (no UI in this file)
IRHelper = IRHelper or {}
local IRH = IRHelper
IRH.name = "IRHelper"

---------------------------------------------------------------------------
-- Timings in seconds. Tune these after a few pulls if your logs disagree.
---------------------------------------------------------------------------
IRH.T = {
    enrage = 180, countdown = 150, dormant = 45, -- countdown: age the enrage timer flips
    cone = 21, coneFirst = 10.4,
    bolts = 12, boltsFirst = 12,
    gas = 25, gasFirst = 0,
    felmsJump = 20.5, felmsFirst = 10.7,
    storm = 40, steam = 28, charges = 12, fire = 27,
}
IRH.THRESHOLDS = { 90, 75, 50, 25 }
IRH.JUMP_WARN = 3 -- start the jump announcement this many percent early
IRH.MINI_MAX = 9314480 -- veteran; replaced by the real value once you look at a mini

IRH.SPOTS = { "ef", "eb", "ub", "mb", "xf", "xb" }
IRH.SPOT_NAMES = {
    ef = "ENTRANCE FRONT", eb = "ENTRANCE BACK", ub = "UNDER BOSS",
    mb = "MIDDLE BACK", xf = "EXIT FRONT", xb = "EXIT BACK",
}
IRH.MINI_KEYS = { "llothis", "felms" }
IRH.MINI_NAMES = { llothis = "Llothis", felms = "Felms" }

IRH.defaults = {
    x = 100, y = 200, scale = 1,
    split = false,    -- alerts and timers as two panels
    timers = true,    -- false shows the priority target and alerts only
    damage = true,    -- the group damage and Olms health line
    coneMarker = true, -- floating CONE over the teammate Llothis is coning
    dpsOverride = 0,  -- 0 = measure it
    spots = {         -- protector spots, measured in game; /irh setspot overrides one
        ef = { x = 97074, z = 100726 }, eb = { x = 97117, z = 98634 },
        ub = { x = 98541, z = 100700 }, mb = { x = 98757, z = 98596 },
        xf = { x = 100658, z = 100727 }, xb = { x = 100704, z = 98860 },
    },
    flip = false,
    lookahead = 0,    -- Coming Up shows only the next x seconds; 0 shows all
    opacity = 60,     -- panel background, percent
    show = {          -- the tick boxes on the settings page
        olms = true, protectors = true, llothis = true,
        felmsJumps = true, felms = true, fire = true,
    },
    ding = true,      -- dings before Llothis channels
    marker = 8,       -- target marker put on Llothis (1-8, 0 = off); whole group should match
}

function IRH.Now() return GetGameTimeMilliseconds() / 1000 end

local function NewMini()
    return { seen = false, active = false, activeSince = 0, returnAt = 0, hp = nil,
             maxHp = IRH.MINI_MAX, enraged = false, unitId = nil, next = {},
             jumps = 0, lastJump = 0, zone = nil, zoneAt = 0, committed = false }
end

function IRH.Reset()
    IRH.S = {
        fighting = false,
        olms = { hp = 0, max = 0 },
        mini = { llothis = NewMini(), felms = NewMini() },
        next = {},          -- Olms cooldowns: absolute times
        protectors = {},    -- unitId -> spawn time
        shield = false, shieldAt = 0,
        pZone = nil, pZoneAt = 0, pCount = 1,
        rays = { protector = {}, llothis = {} },
        jumpUntil = 0, stormUntil = 0, fireUntil = 0, ultsUntil = 0,
        jumped = {}, crossed = {}, -- per health threshold
        coneUntil = 0, coneTarget = nil, coneOnMe = false,
        boltsUp = false, boltsAt = 0, boltsSeen = 0, lastBolt = 0, boltsEnded = 0, gasUntil = 0, felmsUntil = 0, felmsTarget = nil,
        dps = { buckets = {}, value = 0, t = nil, hp = nil, dirty = false },
    }
end
IRH.Reset()

---------------------------------------------------------------------------
-- Damage measurement: how fast Olms' health is actually dropping.
-- 5 second buckets, last 12 kept; we average the best half so that time spent
-- on minis, protectors and jumps does not drag the estimate down.
---------------------------------------------------------------------------
function IRH.SampleDPS(now)
    local S = IRH.S
    local d, hp = S.dps, S.olms.hp
    if hp <= 0 then return end
    if not d.t then d.t, d.hp, d.dirty = now, hp, false return end
    if IRH.ProtectorUp(now) or now < S.jumpUntil then d.dirty = true end
    if now - d.t >= 5 then
        local rate = (d.hp - hp) / (now - d.t)
        if not d.dirty and rate > 0 then
            table.insert(d.buckets, rate)
            if #d.buckets > 12 then table.remove(d.buckets, 1) end
            local sorted = {}
            for i, v in ipairs(d.buckets) do sorted[i] = v end
            table.sort(sorted, function(a, b) return a > b end)
            local n, sum = math.ceil(#sorted / 2), 0
            for i = 1, n do sum = sum + sorted[i] end
            d.value = sum / n
        end
        d.t, d.hp, d.dirty = now, hp, false
    end
end

function IRH.GetDPS()
    if IRH.sv.dpsOverride > 0 then return IRH.sv.dpsOverride end
    return IRH.S.dps.value
end

---------------------------------------------------------------------------
-- Minis
---------------------------------------------------------------------------
function IRH.ActivateMini(key, now)
    local m = IRH.S.mini[key]
    m.seen, m.active, m.activeSince, m.enraged, m.enragedAt = true, true, now, false, nil
    m.committed = false
    m.hp, m.jumps, m.lastJump = m.maxHp, 0, 0
    if key == "llothis" then
        m.next.cone = now + IRH.T.coneFirst
        m.next.bolts = now + IRH.T.boltsFirst
        m.next.gas = now + IRH.T.gasFirst
    else
        m.next.jump = now + IRH.T.felmsFirst
    end
end

function IRH.DormantMini(key, now)
    local m = IRH.S.mini[key]
    m.seen, m.active, m.enraged = true, false, false
    m.committed = false
    m.returnAt, m.hp, m.next, m.zone = now + IRH.T.dormant, m.maxHp, {}, nil
    if key == "llothis" then IRH.S.rays.llothis = {} end
    if key == "llothis" then IRH.S.boltsUp, IRH.S.coneUntil = false, 0 end
end

function IRH.EnrageLeft(key, now)
    local m = IRH.S.mini[key]
    if m.enraged then return 0 end
    return math.max(0, m.activeSince + IRH.T.enrage - now)
end

-- Seconds to kill from the last health reading; nil if damage is unknown yet.
function IRH.TimeToKill(key)
    local dps = IRH.GetDPS()
    if dps <= 0 then return nil end
    local m = IRH.S.mini[key]
    return (m.hp or m.maxHp) / (dps * 0.85) -- 0.85: swapping and movement
end

---------------------------------------------------------------------------
-- Olms
---------------------------------------------------------------------------
function IRH.OlmsPercent()
    local o = IRH.S.olms
    if o.max <= 0 then return 100 end
    return o.hp * 100 / o.max
end

function IRH.NextThreshold()
    local pct = IRH.OlmsPercent()
    for _, t in ipairs(IRH.THRESHOLDS) do
        if pct > t then return t end
    end
    return nil
end

-- Seconds until Olms reaches `pct` at the measured damage.
function IRH.TimeToPercent(pct)
    local dps, o = IRH.GetDPS(), IRH.S.olms
    if dps <= 0 or o.max <= 0 then return nil end
    return math.max(0, (o.hp - o.max * pct / 100) / dps)
end

function IRH.ProtectorUp(now)
    local S = IRH.S
    for id, since in pairs(S.protectors) do
        if now - since > 120 then S.protectors[id] = nil end -- missed death event
    end
    return S.shield or next(S.protectors) ~= nil
end

function IRH.ProtectorZone(now)
    local S = IRH.S
    if S.pZone and now - S.pZoneAt < 90 then return S.pZone end
    return nil
end

function IRH.Execute()
    return IRH.S.olms.max > 0 and IRH.OlmsPercent() <= 25
end

local function Secs(s) return string.format("%ds", math.max(0, math.ceil(s))) end
IRH.Secs = Secs

---------------------------------------------------------------------------
-- The priority target. Returns target, reason, severity (3 red, 2 orange,
-- 1 yellow, 0 green).
-- If Olms dies before any mini has been enraged for more than 5 seconds:
-- protector, then Olms.
-- Otherwise: the first line of RULES that applies, top to bottom.
-- A mini called by a 2 minute rule stays the target until it is dead, and only
-- the other mini enraging takes priority over it.
---------------------------------------------------------------------------
local JUMP_COST = 8 -- seconds lost to each Olms jump still to come
local FINISH = 6    -- Olms this close to death beats everything but a protector
local GRACE = 5     -- Olms stays the target if he dies this soon after an enrage

-- Seconds until the first mini enrages; negative once one has been enraged a while.
local function SoonestEnrage(now)
    local soonest
    for _, key in ipairs(IRH.MINI_KEYS) do
        local m = IRH.S.mini[key]
        if m.active then
            local at = m.activeSince + IRH.T.enrage
            if m.enraged then at = math.min(at, m.enragedAt or now) end
            if not soonest or at - now < soonest then soonest = at - now end
        end
    end
    return soonest
end

local function OlmsTimeToDie()
    local t = IRH.TimeToPercent(0)
    if not t then return nil end
    for _, threshold in ipairs(IRH.THRESHOLDS) do
        if IRH.OlmsPercent() > threshold then t = t + JUMP_COST end
    end
    return t
end

function IRH.MiniPercent(key)
    local m = IRH.S.mini[key]
    return (m.hp or m.maxHp) * 100 / m.maxHp
end

local RULES = {
    { "llothis", enraged = true },
    { "felms",   enraged = true },
    { "felms",   age = 120, over = 60 },
    { "llothis", age = 120, over = 80 },
    { "protector" },
    { "felms",   age = 60,  over = 90 },
    { "llothis", age = 60,  over = 90 },
}

-- Is something this many seconds away close enough to be worth showing?
function IRH.Within(seconds)
    local limit = IRH.sv.lookahead
    return limit == 0 or seconds <= limit
end

function IRH.Shows(what)
    return IRH.sv.show[what] ~= false
end

local function Protector(now)
    if not IRH.Shows("protectors") then return "PROTECTOR", "", 2 end
    local zone = IRH.ProtectorZone(now)
    return "PROTECTOR" .. (zone and (": " .. zone) or ""), zone and "" or "Not spotted yet", 2
end

local function Applies(rule, now)
    local m = IRH.S.mini[rule[1]]
    if not m.active then return nil end
    if rule.enraged then
        -- only the game can say "enraged"; our own clock just says it is due
        if m.enraged then return "Enraged" end
        if IRH.EnrageLeft(rule[1], now) <= 0 then return "Enrage due" end
    elseif now - m.activeSince >= rule.age and IRH.MiniPercent(rule[1]) > rule.over then
        return string.format("Over %d%% at %d min", rule.over, rule.age / 60)
    end
end

local function Mini(key, why)
    return string.upper(IRH.MINI_NAMES[key]), why, 3
end

function IRH.Priority(now)
    local prot = IRH.ProtectorUp(now)
    local soonest = SoonestEnrage(now)
    local die = OlmsTimeToDie()

    -- 0. killing Olms ends the fight
    local left = IRH.TimeToPercent(0)
    if not prot and left and left <= FINISH then
        return "OLMS", "Finish him - dies in ~" .. Secs(left), 1
    end
    -- 1. Olms dies before an enrage matters
    if soonest and die and die <= soonest + GRACE then
        if prot then return Protector(now) end
        if die <= soonest then return "OLMS", "Dies before any enrage", 1 end
        return "OLMS", "Dies within " .. Secs(die - soonest) .. " of an enrage", 1
    end
    -- 2. enraged minis must die
    for _, rule in ipairs(RULES) do
        local why = rule.enraged and Applies(rule, now)
        if why then return Mini(rule[1], why) end
    end
    -- 3. finish a 2 minute mini that has already been called
    for _, key in ipairs(IRH.MINI_KEYS) do
        local m = IRH.S.mini[key]
        if m.active and m.committed then return Mini(key, "Stay until dead") end
    end
    -- 4. the rest of the list, in order
    for _, rule in ipairs(RULES) do
        if rule[1] == "protector" then
            if prot then return Protector(now) end
        else
            local why = Applies(rule, now)
            if why then
                if rule.age == 120 then IRH.S.mini[rule[1]].committed = true end
                return Mini(rule[1], why)
            end
        end
    end
    return "OLMS", "", 0
end

---------------------------------------------------------------------------
-- Poison bolts. 95687 events are counted when the game shows them to us; the
-- channel timing (1s wind-up, then about one a second, six in all) fills gaps.
---------------------------------------------------------------------------
local WORDS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten" }

function IRH.BoltCount(now)
    local S = IRH.S
    if S.boltsAt == 0 then return 0 end
    local stop = S.boltsUp and now or S.boltsEnded
    local timed = math.max(0, math.min(6, math.floor(stop - S.boltsAt + 0.05)))
    return math.max(timed, S.boltsSeen)
end

function IRH.BoltText(now)
    local n = IRH.BoltCount(now)
    if n == 0 then return nil end
    return (WORDS[n] or tostring(n)) .. " out"
end

---------------------------------------------------------------------------
-- The jump announcement overrides everything. Returns nil when there is none.
---------------------------------------------------------------------------
function IRH.JumpWarning(now)
    local S = IRH.S
    if now < S.jumpUntil then return "Jumping!!" end
    if S.olms.max <= 0 then return nil end
    local pct = IRH.OlmsPercent()
    for _, t in ipairs(IRH.THRESHOLDS) do
        -- the lower bound stops a missed cast being announced long afterwards
        if not S.jumped[t] and pct <= t + IRH.JUMP_WARN and pct > t - 5 then
            if pct > t then
                local left = pct - t
                return left >= .05 and string.format("Jumping in %.1f%%", left) or "Jumping!!"
            end
            -- at the threshold but no cast seen yet: hold it briefly
            S.crossed[t] = S.crossed[t] or now
            if now - S.crossed[t] < 5 then return "Jumping!!" end
        end
    end
end

-- The cast was seen: this threshold is done, do not announce it again.
function IRH.JumpSeen(now)
    local S = IRH.S
    S.jumpUntil = now + 7
    for _, t in ipairs(IRH.THRESHOLDS) do
        if IRH.OlmsPercent() <= t + IRH.JUMP_WARN then S.jumped[t] = true end
    end
end

-- The big lines at the top of the alerts, most urgent first.
function IRH.Urgent(now)
    local S, out = IRH.S, {}
    local function add(kind, text, lines, quiet)
        out[#out + 1] = { kind = kind, text = text, lines = lines or 1, quiet = quiet }
    end
    local cone = IRH.Shows("llothis") and now < S.coneUntil and S.coneTarget
    if cone and S.coneOnMe then add("cone", "Cone on you, DON'T MOVE") end
    -- the time limit covers a missed "channel ended" event
    if IRH.Shows("llothis") and S.boltsUp and now - S.boltsAt < 12 then
        local count = IRH.BoltText(now)
        add("bash", "BASH LLOTHIS" .. (count and (" - " .. count) or ""))
    end
    local jump = IRH.JumpWarning(now) -- always called: it tracks each threshold
    if jump and IRH.Shows("olms") then add("jump", jump) end
    if cone and not S.coneOnMe then add("cone", "Cone on " .. S.coneTarget .. ", MOVE AWAY", 1, true) end
    for _, key in ipairs(IRH.MINI_KEYS) do
        local m = S.mini[key]
        if IRH.Shows(key) and m.active and m.enraged then
            add("enrage_" .. key, IRH.MINI_NAMES[key] .. " ENRAGED")
        end
    end
    if IRH.Shows("protectors") and now < S.ultsUntil then add("ults", "Use ultimates now!!") end
    return out
end

-- A single ding 5 seconds before Llothis is due to channel, once per channel.
IRH.DING_LEAD = 5
function IRH.BoltDing(now)
    local S = IRH.S
    local l = S.mini.llothis
    local due = l.active and not S.boltsUp and l.next.bolts
    if not due or due == S.dinged or due <= now or due - now > IRH.DING_LEAD then return false end
    S.dinged = due
    return true
end

-- Call when a protector or its shield goes away.
function IRH.ProtectorGone(now)
    if not IRH.ProtectorUp(now) then IRH.S.ultsUntil = now + 3 end
end

---------------------------------------------------------------------------
-- Alerts: what is happening right now, most urgent first.
---------------------------------------------------------------------------
function IRH.Alerts(now)
    local S, out = IRH.S, {}
    local function add(color, text) out[#out + 1] = { color = color, text = text } end

    if IRH.Shows("fire") and now < S.fireUntil then add("ff3300", "TRIAL BY FIRE - move, block if stuck") end
    for _, key in ipairs(IRH.MINI_KEYS) do -- 5 second countdown before a mini gets back up
        local m = S.mini[key]
        local left = m.seen and not m.active and m.returnAt - now
        if IRH.Shows(key) and left and left > 0 and left <= 5 then
            add("ffffff", IRH.MINI_NAMES[key] .. " returns in " .. math.ceil(left - .05))
        end
    end
    if IRH.Shows("llothis") and not S.boltsUp and now - S.boltsEnded < 4 and IRH.BoltText(now) then add("3a9dd6", "Bolts: " .. IRH.BoltText(now)) end
    if IRH.Shows("olms") and now < S.stormUntil then add("66ccff", "STORM - kite") end
    if IRH.Shows("llothis") and now < S.gasUntil then add("b070ff", "Llothis poison - find him") end
    if IRH.Shows("felmsJumps") and now < S.felmsUntil and S.felmsTarget then
        add("ff8844", "Felms JUMP on " .. S.felmsTarget)
    end
    for _, key in ipairs(IRH.MINI_KEYS) do
        local m, name = S.mini[key], IRH.MINI_NAMES[key]
        if m.active and IRH.Shows(key) then
            local left = IRH.EnrageLeft(key, now)
            if not m.enraged and left > 0 and left <= 30 and IRH.Within(left) then add("ff5555", name .. " enrages in " .. Secs(left)) end
            if not m.enraged and left <= 0 then add("ff5555", name .. " enrage due - check him") end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- The rolling list: everything coming up, soonest first.
---------------------------------------------------------------------------
function IRH.Upcoming(now)
    local S, out = IRH.S, {}
    local function add(label, at, color, approx)
        if at and at - now > -4 then
            out[#out + 1] = { label = label, eta = math.max(0, at - now), color = color, approx = approx }
        end
    end
    local l, f = S.mini.llothis, S.mini.felms
    if IRH.Shows("llothis") then
        if l.active then
            add("Llothis CONE", l.next.cone, "64c200")
            add("Llothis INTERRUPT", l.next.bolts, "3a9dd6")
            add("Llothis POISON + jump", l.next.gas, "b070ff")
            if now - l.activeSince >= IRH.T.countdown then add("Llothis ENRAGE", l.activeSince + IRH.T.enrage, "ff5555") end
        elseif l.seen then
            add("Llothis returns", l.returnAt, "bbbbbb")
        end
    end
    if f.active then
        if IRH.Shows("felmsJumps") then add("Felms JUMP", f.next.jump, "ff8844") end
        if IRH.Shows("felms") and now - f.activeSince >= IRH.T.countdown then
            add("Felms ENRAGE", f.activeSince + IRH.T.enrage, "ff5555")
        end
    elseif f.seen and IRH.Shows("felms") then
        add("Felms returns", f.returnAt, "bbbbbb")
    end
    if IRH.Shows("fire") then add("Trial by Fire", S.next.fire, "ff3300") end
    if IRH.Shows("olms") then
        add("Olms storm (kite)", S.next.storm, "66ccff")
        add("Olms steam breath", S.next.steam, "dddddd")
        add("Olms charges", S.next.charges, "99aaff")
        local t = IRH.NextThreshold()
        local eta = t and IRH.TimeToPercent(t)
        if eta then add("Olms jump (" .. t .. "%)", now + eta, "ffdd00", true) end
    end
    for i = #out, 1, -1 do
        if not IRH.Within(out[i].eta) then table.remove(out, i) end
    end
    table.sort(out, function(a, b) return a.eta < b.eta end)
    return out
end

---------------------------------------------------------------------------
-- Protector / Llothis location. A "sighting" is where someone stood and which
-- way they were aiming while their crosshair was on the target.
--   one spotter  -> the calibrated spot closest to their line of sight
--   two or more  -> where the lines cross, then the spot closest to that point
---------------------------------------------------------------------------
local FRESH = { protector = 20, llothis = 1.6 } -- Llothis moves, protectors don't
local CROSS_MIN = math.sin(math.rad(15)) -- flatter crossings are too sloppy
local MISS_MAX = 300   -- cm: lines passing further apart are not the same target
local SPOT_MAX = 1200  -- cm: a crossing this far from every spot is rejected

function IRH.Forward(h)
    local fx, fz = -math.sin(h), -math.cos(h)
    if IRH.sv.flip then return -fx, -fz end
    return fx, fz
end

local function Join(a, b)
    return b and (IRH.SPOT_NAMES[a] .. " / " .. IRH.SPOT_NAMES[b]) or IRH.SPOT_NAMES[a]
end

function IRH.SpotFromRay(px, pz, h)
    local fx, fz = IRH.Forward(h)
    local best, bestAng, second, secondAng
    for _, key in ipairs(IRH.SPOTS) do
        local s = IRH.sv.spots[key]
        if s then
            local dx, dz = s.x - px, s.z - pz
            local len = math.sqrt(dx * dx + dz * dz)
            if len > 200 then
                local cos = math.max(-1, math.min(1, (dx * fx + dz * fz) / len))
                local ang = math.deg(math.acos(cos))
                if not bestAng or ang < bestAng then
                    second, secondAng, best, bestAng = best, bestAng, key, ang
                elseif not secondAng or ang < secondAng then
                    second, secondAng = key, ang
                end
            end
        end
    end
    if not best or bestAng > 35 then return nil end
    if second and secondAng - bestAng < 6 then return Join(best, second), best end
    return Join(best), best
end

function IRH.SpotFromPoint(x, z)
    local best, bestD, second, secondD
    for _, key in ipairs(IRH.SPOTS) do
        local s = IRH.sv.spots[key]
        if s then
            local d = math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2)
            if not bestD or d < bestD then
                second, secondD, best, bestD = best, bestD, key, d
            elseif not secondD or d < secondD then
                second, secondD = key, d
            end
        end
    end
    if not best or bestD > SPOT_MAX then return nil end
    if second and secondD - bestD < 150 then return Join(best, second), best end
    return Join(best), best
end

-- Least-squares crossing point of several lines; nil if they don't agree.
function IRH.Cross(rays)
    local a, b, c, p, q = 0, 0, 0, 0, 0
    local crossing = false
    for i, r in ipairs(rays) do
        local fx, fz = IRH.Forward(r.h)
        local m11, m12, m22 = 1 - fx * fx, -fx * fz, 1 - fz * fz
        a, b, c = a + m11, b + m12, c + m22
        p, q = p + m11 * r.x + m12 * r.z, q + m12 * r.x + m22 * r.z
        for j = 1, i - 1 do
            local gx, gz = IRH.Forward(rays[j].h)
            if math.abs(fx * gz - fz * gx) >= CROSS_MIN then crossing = true end
        end
    end
    local det = a * c - b * b
    if not crossing or math.abs(det) < 1e-9 then return nil end
    local x, z = (c * p - b * q) / det, (a * q - b * p) / det
    for _, r in ipairs(rays) do
        local fx, fz = IRH.Forward(r.h)
        local dx, dz = x - r.x, z - r.z
        if dx * fx + dz * fz <= 0 or math.abs(dx * fz - dz * fx) > MISS_MAX then return nil end
    end
    return x, z
end

-- A protector stays put, so one odd reading should not move the callout. A new
-- spot from a single spotter has to be seen again .6s later before it replaces
-- the old one, and it never replaces a crossing from two spotters.
local function Steady(zone, count, now)
    local S = IRH.S
    local old = S.pZone
    if count > 1 or not old or zone == old or now - S.pZoneAt >= 90 or old:find(zone, 1, true) then
        S.pPend = nil
        return true
    end
    if S.pCount > 1 or zone:find(old, 1, true) then return false end
    local p = S.pPend
    if not p or p.zone ~= zone or now - p.last > 3 then
        S.pPend = { zone = zone, first = now, last = now }
        return false
    end
    p.last = now
    if now - p.first < .6 then return false end
    S.pPend = nil
    return true
end

-- Record one player's sighting and recompute the answer.
function IRH.AddSighting(kind, who, x, z, h, now)
    local S = IRH.S
    local set = S.rays[kind]
    set[who] = { x = x, z = z, h = h, t = now }
    local list = {}
    for name, r in pairs(set) do
        if now - r.t > FRESH[kind] then set[name] = nil else list[#list + 1] = r end
    end
    local zone, count = nil, 1
    if #list > 1 then
        local cx, cz = IRH.Cross(list)
        if cx then zone = IRH.SpotFromPoint(cx, cz) end
        if zone then count = #list end
    end
    zone = zone or IRH.SpotFromRay(x, z, h)
    if not zone then return end
    if kind == "protector" then
        if Steady(zone, count, now) then S.pZone, S.pZoneAt, S.pCount = zone, now, count end
    else
        local m = S.mini.llothis
        m.zone, m.zoneAt, m.zoneCount = zone, now, count
    end
end

function IRH.ClearSightings(kind)
    IRH.S.rays[kind] = {}
    if kind == "protector" then IRH.S.pZone = nil else IRH.S.mini.llothis.zone = nil end
end

function IRH.AimSpot()
    local _, px, _, pz = GetUnitRawWorldPosition("player")
    return IRH.SpotFromRay(px, pz, GetPlayerCameraHeading())
end

-- Backup for players without the data library: "IRH protector xb" in group chat
function IRH.ParseCall(text, now)
    local what, where = string.lower(text or ""):match("^%s*irh%s+(%a+)%s+(%a+)")
    if (what == "p" or what == "protector") and IRH.SPOT_NAMES[where] then
        IRH.S.pZone, IRH.S.pZoneAt, IRH.S.pCount = IRH.SPOT_NAMES[where], now, 1
        return true
    end
    return false
end
