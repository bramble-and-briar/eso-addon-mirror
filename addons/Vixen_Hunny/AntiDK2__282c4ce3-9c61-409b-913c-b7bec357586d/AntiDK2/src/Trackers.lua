--[[---------------------------------------------------------------------------
    AntiDK2 - Trackers
    All mechanic state lives here. Feed.lua calls in with normalised events,
    the UI modules read state back. No event registration in this file.

    enemies[name] = {
        name, firstSeen, lastSeen, damage, hits, lastAbility, abilityDamage{},
        whip, whipAt, whipsEmpowered, lash, lashAt, lashes,
        wings, wingsAt, rocks, fossilize, standard, corrosiveMs, killedMe
    }
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local T   = ADK.Trackers
local IDS = ADK.IDS

local WHIP_MAX, WHIP_DECAY_MS = 3, 12000
local LASH_MAX, LASH_DECAY_MS = 5, 15000
T.WHIP_MAX, T.LASH_MAX = WHIP_MAX, LASH_MAX
T.WING_STAGGER_MS = 4000
T.WING_SHOW_MS    = 8000  -- how long a Wing Buffet count stays on screen
T.testUntil       = 0     -- sample data is on the radar until then

local enemies    = {}     -- DKs seen this fight
local incoming   = {}     -- [name] = { damage, hits } for every source this fight
local lastDKName = nil    -- most recent DK that hit you (for self-reported effects)
local lastDKAt   = 0
local LAST_DK_MS = 15000  -- after this long, don't blame them for anything new
local fightId    = nil

-- Corrosive Armor state
local corrosive = { active = false, start = 0, lastTick = 0, ticks = 0, damage = 0, window = {}, crit = false, source = nil }
T.corrosive = corrosive

local function Radar()  return ADK.UI.Radar end

-- ── Enemy book-keeping ───────────────────────────────────────────────────────
local function Enemy(name)
    if not name or name == "" or ADK.IsPlayerName(name) then return nil end
    local e = enemies[name]
    if not e then
        local seen = incoming[name]
        e = {
            name = name, firstSeen = ADK.Now(), lastSeen = ADK.Now(),
            damage = seen and seen.damage or 0, hits = seen and seen.hits or 0,
            abilityDamage = {}, lastAbility = nil,
            whip = 0, whipAt = 0, whipsEmpowered = 0,
            lash = 0, lashAt = 0, lashes = 0,
            wings = 0, wingsAt = 0,
            rocks = 0, fossilize = 0, petrify = 0, standard = 0, corrosiveMs = 0, killedMe = false,
        }
        enemies[name] = e
    end
    return e
end

local function Touch(e, abilityId)
    e.lastSeen = ADK.Now()
    if abilityId then e.lastAbility = abilityId end
    lastDKName, lastDKAt = e.name, e.lastSeen
    if Radar() then Radar().MarkDirty() end
end

local function LastDK()
    if lastDKName and ADK.Now() - lastDKAt <= LAST_DK_MS then return lastDKName end
    return nil
end

function T.GetEnemies() return enemies end

--- Wing Buffet count to display: 0 once it's old news
function T.WingsShown(e)
    return (e.wings > 0 and ADK.Now() - e.wingsAt <= T.WING_SHOW_MS) and e.wings or 0
end

--- Enemies still on the radar, sorted by damage dealt to you.
function T.GetActiveEnemies()
    local now, timeout = ADK.Now(), ADK.Get("radarTimeout") * 1000
    local list = {}
    for _, e in pairs(enemies) do
        if e.whip > 0 and now - e.whipAt > WHIP_DECAY_MS then e.whip = 0 end
        if e.lash > 0 and now - e.lashAt > LASH_DECAY_MS then e.lash = 0 end
        if now - e.lastSeen <= timeout then list[#list + 1] = e end
    end
    table.sort(list, function(a, b)
        if a.damage ~= b.damage then return a.damage > b.damage end
        return a.lastSeen > b.lastSeen
    end)
    return list
end

-- ── Incoming damage (every source, so DK damage before detection counts) ─────
function T.OnIncomingDamage(sourceName, abilityId, hit, isDK)
    if not sourceName or sourceName == "" then return end
    local s = incoming[sourceName]
    if not s then s = { damage = 0, hits = 0 }; incoming[sourceName] = s end
    s.damage, s.hits = s.damage + hit, s.hits + 1

    local e = enemies[sourceName]
    if not e and isDK then e = Enemy(sourceName) end
    if not e then return end
    e.damage, e.hits = s.damage, s.hits
    if isDK then
        e.abilityDamage[abilityId] = (e.abilityDamage[abilityId] or 0) + hit
    end
    Touch(e, isDK and abilityId or nil)
end

-- ── Mechanics ────────────────────────────────────────────────────────────────
function T.OnCorrosiveTick(sourceName, hit, isCrit)
    if not ADK.Get("trackCorrosive") then return end
    local now = ADK.Now()
    if not corrosive.active then
        corrosive.active, corrosive.start = true, now
        corrosive.ticks, corrosive.damage, corrosive.window = 0, 0, {}
    end
    corrosive.lastTick = now
    corrosive.ticks    = corrosive.ticks + 1
    corrosive.damage   = corrosive.damage + (hit or 0)
    corrosive.crit     = isCrit
    corrosive.source   = (sourceName ~= "" and sourceName) or corrosive.source
    local w = corrosive.window
    w[#w + 1] = now
    while w[1] and now - w[1] > 1000 do table.remove(w, 1) end

    local e = Enemy(corrosive.source)
    if e then Touch(e, IDS.CORROSIVE_ARMOR) end
    if ADK.UI.Corrosive then ADK.UI.Corrosive.OnTick(corrosive) end
end

--- ticks in the last second (the old "xN" multiplier)
function T.CorrosiveRate()
    local now, w = ADK.Now(), corrosive.window
    while w[1] and now - w[1] > 1000 do table.remove(w, 1) end
    return #w
end

--- called by the Corrosive card when it fades out
function T.EndCorrosive()
    if corrosive.active then
        local e = corrosive.source and enemies[corrosive.source]
        if e then e.corrosiveMs = e.corrosiveMs + (corrosive.lastTick - corrosive.start) end
    end
    corrosive.active = false
end

function T.OnWingBuffet(sourceName)
    if not ADK.Get("trackWings") then return end
    -- The stagger is often self-reported (you as source); credit the last DK.
    local name = (sourceName ~= "" and not ADK.IsPlayerName(sourceName)) and sourceName or LastDK()
    local e = Enemy(name or "Unknown DK")
    if not e then return end
    e.wings, e.wingsAt = e.wings + 1, ADK.Now()
    Touch(e, IDS.WING_BUFFET)
end

function T.SetWhipStacks(sourceName, stacks)
    if not ADK.Get("trackMoltenWhip") then return end
    if stacks <= 0 then   -- a buff running out is not a new sighting
        local known = enemies[sourceName]
        if known then known.whip = 0 end
        return
    end
    local e = Enemy(sourceName)
    if not e then return end
    e.whip, e.whipAt = zo_clamp(stacks, 0, WHIP_MAX), ADK.Now()
    Touch(e, nil)
end

function T.AddWhipStack(sourceName)
    local e = enemies[sourceName]
    T.SetWhipStacks(sourceName, (e and e.whip or 0) + 1)
end

function T.OnMoltenWhipHit(sourceName)
    local e = enemies[sourceName]
    if not e then return end
    if e.whip >= WHIP_MAX then e.whipsEmpowered = e.whipsEmpowered + 1 end
    e.whip = 0
    Touch(e, IDS.MOLTEN_ATTACK)
end

function T.SetLashStacks(sourceName, stacks)
    if not ADK.Get("trackPowerLash") then return end
    if stacks <= 0 then
        local known = enemies[sourceName]
        if known then known.lash = 0 end
        return
    end
    local e = Enemy(sourceName)
    if not e then return end
    e.lash, e.lashAt = zo_clamp(stacks, 0, LASH_MAX), ADK.Now()
    Touch(e, nil)
end

function T.OnPowerLashHit(sourceName)
    if not ADK.Get("trackPowerLash") then return end
    local e = enemies[sourceName]
    if not e then return end
    e.lashes = e.lashes + 1
    if e.lash > 0 then e.lash, e.lashAt = e.lash - 1, ADK.Now() end
    Touch(e, IDS.POWER_LASH)
end

-- Alert families. One cast produces several events with different ids (cast,
-- damage, stun, immobilize...), so alerts are keyed by family, not by id.
local FAMILIES = {
    Petrify            = { key = "trackPetrify",          field = "petrify",   roll = true,  text = "textPetrify" },
    Fossilize          = { key = "trackFossilize",        field = "fossilize", roll = true,  text = "textFossilize" },
    ["Shattering Rocks"] = { key = "trackShatteringRocks", field = "rocks",    roll = true,  text = "textRocks" },
    Standard           = { key = "trackShiftingStandard", field = "standard",  roll = false, text = "textStandard" },  -- empty = skill name
}
local FAMILY_BY_NAME = {
    ["petrify"] = "Petrify", ["fossilize"] = "Fossilize", ["shattering rocks"] = "Shattering Rocks",
    ["shifting standard"] = "Standard", ["dragonknight standard"] = "Standard", ["standard of might"] = "Standard",
}
local FAMILY_BY_ID = {
    [IDS.SHATTERING_ROCKS] = "Shattering Rocks", [IDS.FOSSILIZE] = "Fossilize", [IDS.SHIFTING_STANDARD] = "Standard",
}
local CAST_WINDOW_MS = 3000     -- events of one cast arrive within this window
local lastCast = {}             -- [family .. source] = time of the alert

function T.FamilyForId(abilityId) return FAMILY_BY_ID[abilityId] end
function T.FamilyForName(name)
    if not name or name == "" then return nil end
    return FAMILY_BY_NAME[zo_strlower(name)]
end

--- sourceName "" = unknown or self-reported: credit the last DK that hit you
function T.OnDangerFamily(family, abilityId, sourceName)
    local a = FAMILIES[family]
    if not a or not ADK.Get(a.key) then return end
    local name = (sourceName and sourceName ~= "" and not ADK.IsPlayerName(sourceName)) and sourceName or LastDK()

    -- sliding window: a stream of events (standing in a Standard, a DoT
    -- refreshing) keeps extending the window, so it alerts once, not every 3s
    local now, key = ADK.Now(), family .. ":" .. tostring(name)
    local prev = lastCast[key]
    lastCast[key] = now
    if prev and now - prev < CAST_WINDOW_MS then return end

    local e = name and Enemy(name)
    if e then
        e[a.field] = (e[a.field] or 0) + 1
        Touch(e, abilityId)
    end
    if ADK.UI.Alerts then
        ADK.UI.Alerts.Show({
            abilityId = abilityId, family = family, source = e and e.name or nil, roll = a.roll,
            title = (ADK.Text(a.text) ~= "" and ADK.Text(a.text)) or ADK.Data.Name(abilityId),
        })
    end
end

-- ── Death / fight lifecycle ──────────────────────────────────────────────────
local function TopAbility(e)
    local best, bestDmg = nil, 0
    for id, dmg in pairs(e.abilityDamage) do
        if dmg > bestDmg then best, bestDmg = id, dmg end
    end
    return best, bestDmg
end
T.TopAbility = TopAbility

--- newest hits from a LibFights death recap: { abilityId, name, hit, crit }
function T.RecapHits(recap, max)
    local hits = {}
    if type(recap) ~= "table" then return hits end
    for i = #recap, 1, -1 do
        local r = recap[i]
        if (r.hit or 0) > 0 and r.source and r.source ~= "" and not ADK.IsPlayerName(r.source) then
            hits[#hits + 1] = {
                abilityId = r.abilityId, hit = r.hit,
                name = (r.abilityName and r.abilityName ~= "") and r.abilityName or ADK.Data.Name(r.abilityId),
                crit = r.result == ACTION_RESULT_CRITICAL_DAMAGE or r.result == ACTION_RESULT_DOT_TICK_CRITICAL
                    or (type(r.resultName) == "string" and r.resultName:upper():find("CRIT") ~= nil),
            }
            if #hits >= max then break end
        end
    end
    return hits
end

--- recap: LibFights death recap rows ({ abilityId, abilityName, hit, source, ... })
function T.OnPlayerDeath(recap)
    local killer
    if type(recap) == "table" then
        for i = #recap, 1, -1 do
            local r = recap[i]
            if (r.hit or 0) > 0 and r.source and r.source ~= "" and not ADK.IsPlayerName(r.source) then
                killer = r.source
                break
            end
        end
    end
    local e = killer and enemies[killer]
    if e then e.killedMe = true end

    if ADK.UI.Recap and e and ADK.UI.Kit.IsEnabled("recap") then
        ADK.UI.Recap.Show(e, recap)
        ADK.PlaySound("death")
    end

    -- stacks and timers mean nothing once you are dead
    for _, en in pairs(enemies) do en.whip, en.lash = 0, 0 end
    corrosive.active = false
    if ADK.UI.Corrosive then ADK.UI.Corrosive.Hide(true) end
    if ADK.UI.Alerts then ADK.UI.Alerts.Clear() end
    if Radar() then Radar().MarkDirty() end
end

function T.OnFightStarted(id)
    fightId = id
end

-- History rows are buffered and written to LibESQL only once you are out of
-- combat: each LibESQL insert rewrites the saved copy of the whole table, and
-- in PvP LibFights ends a fight every few seconds.
local pendingRows = {}
local MAX_PENDING = 200
local FLUSH_DELAY_MS = 8000
local flushQueued = false

function T.FlushHistory()
    flushQueued = false
    if #pendingRows == 0 then return end
    local rows = pendingRows
    pendingRows = {}
    ADK.Data.SaveEncounters(rows)
end

--- called when you leave combat: write once you've stayed out for a while
function T.ScheduleHistoryFlush()
    if flushQueued or #pendingRows == 0 then return end
    flushQueued = true
    zo_callLater(function()
        flushQueued = false
        if IsUnitInCombat("player") then return end   -- next combat exit retries
        T.FlushHistory()
    end, FLUSH_DELAY_MS)
end

function T.OnFightEnded(id)
    local zone = zo_strformat("<<C:1>>", GetUnitZone("player"))
    local rows, now = pendingRows, GetTimeStamp()
    for _, e in pairs(enemies) do
        local top = TopAbility(e)
        -- skip DKs carried over from the last fight that did nothing in this one
        if not e.test and (e.damage > 0 or e.hits > 0 or e.wings > 0 or e.rocks > 0 or e.fossilize > 0
            or (e.petrify or 0) > 0 or e.standard > 0 or e.killedMe) then
        if #rows >= MAX_PENDING then table.remove(rows, 1) end
        rows[#rows + 1] = {
            at = now, zone = zone, enemy = e.name, damage = math.floor(e.damage), hits = e.hits,
            top_ability = top and ADK.Data.Name(top) or nil,
            wings = e.wings, whips_empowered = e.whipsEmpowered, lashes = e.lashes,
            corrosive_ms = e.corrosiveMs, rocks = e.rocks, fossilize = e.fossilize,
            standard = e.standard, killed_me = e.killedMe, fight_id = id or fightId,
        }
        end
    end
    if not IsUnitInCombat("player") then T.ScheduleHistoryFlush() end
    T.Reset(true)
end

--- keepVisible: leave the radar up until its rows time out naturally
function T.Reset(keepVisible)
    if not keepVisible then
        enemies, lastCast = {}, {}
        lastDKName, T.testUntil = nil, 0
        corrosive.active, corrosive.window = false, {}
    else
        -- carry the DKs over with fresh counters so the radar doesn't blink
        local carry = {}
        local now, timeout = ADK.Now(), ADK.Get("radarTimeout") * 1000
        for name, e in pairs(enemies) do
            if now - e.lastSeen <= timeout and not e.test then
                carry[name] = {
                    name = name, firstSeen = now, lastSeen = e.lastSeen, damage = 0, hits = 0,
                    abilityDamage = {}, lastAbility = e.lastAbility,
                    whip = e.whip, whipAt = e.whipAt, whipsEmpowered = 0,
                    lash = e.lash, lashAt = e.lashAt, lashes = 0, wings = 0, wingsAt = e.wingsAt,
                    rocks = 0, fossilize = 0, petrify = 0, standard = 0, corrosiveMs = 0, killedMe = false,
                }
            end
        end
        enemies = carry
    end
    incoming = {}
    if Radar() then Radar().MarkDirty() end
end

-- ── Test data ────────────────────────────────────────────────────────────────
function T.InjectTestData()
    local now = ADK.Now()
    local function fake(name, dmg, hits, whip, lash, wings, last)
        enemies[name] = {
            test = true,          -- never saved to history, dropped when a fight starts
            name = name, firstSeen = now, lastSeen = now, damage = dmg, hits = hits,
            abilityDamage = { [last] = dmg * 0.6 }, lastAbility = last,
            whip = whip, whipAt = now, whipsEmpowered = 1, lash = lash, lashAt = now, lashes = 2,
            wings = wings, wingsAt = wings > 0 and now or 0,
            rocks = 1, fossilize = 0, petrify = 0, standard = 0, corrosiveMs = 0, killedMe = false,
        }
    end
    fake("Scalebreaker Vex", 48210, 31, 3, 2, 2, IDS.MOLTEN_ATTACK)
    fake("Ash-in-the-Wind",  21877, 18, 1, 5, 0, IDS.POWER_LASH)
    fake("Dovah Doe",         6420,  7, 0, 0, 1, IDS.SHATTERING_ROCKS)
    T.testUntil = now + 15000
    if Radar() then Radar().MarkDirty() end
end

--- sample death recap: enemy entry, recap rows
function T.TestRecap()
    T.InjectTestData()
    local e = enemies["Scalebreaker Vex"]
    return e, {
        { abilityId = IDS.SHATTERING_ROCKS, hit = 6120,  source = e.name },
        { abilityId = IDS.POWER_LASH,       hit = 8333,  source = "Ash-in-the-Wind" },
        { abilityId = IDS.MOLTEN_ATTACK,    hit = 12940, source = e.name, result = ACTION_RESULT_CRITICAL_DAMAGE },
    }
end

--- take the sample DKs off the radar
function T.DropTestData()
    if T.testUntil == 0 then return end
    T.testUntil = 0
    for name, e in pairs(enemies) do
        if e.test then enemies[name] = nil end
    end
    if Radar() then Radar().MarkDirty() end
end
