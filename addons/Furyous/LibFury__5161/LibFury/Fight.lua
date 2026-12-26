-- LibFury - shared fight reader (more feeds). Fury's toolsets ask the game for the same fight facts.
-- This reader asks once and hands the answer to every addon that wants it, so two toolsets turned on
-- cost about the same as one. It only listens while some addon is subscribed to a feed: when every
-- feature that needs a feed is off, the game event is unregistered and nothing runs.

local LF = LibFury
local FR = {}
LF.Fight = FR

local NAME = "LibFury_Fight"
local OUT_GRACE = 3000      -- out of combat this long ends a fight
local READ_MS = 100         -- Buffs(): a unit's list is read again only after this long

-- name: { event, filters (a list of filter-id, value pairs), more: extra registrations of the same
-- event with other filters (each its own name) }
local DAMAGE_RESULTS = {
    ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_DAMAGE_SHIELDED,
}
local HEAL_RESULTS = {
    ACTION_RESULT_HEAL, ACTION_RESULT_CRITICAL_HEAL, ACTION_RESULT_HOT_TICK, ACTION_RESULT_HOT_TICK_CRITICAL,
}

-- One filter set per result: the game then sends only these results, and nothing else reaches Lua.
local function PerResult(unitFilter, unitType, ...)
    local filters = {}
    for _, results in ipairs({ ... }) do
        for _, result in ipairs(results) do
            filters[#filters + 1] = { REGISTER_FILTER_COMBAT_RESULT, result, unitFilter, unitType }
        end
    end
    return filters
end

-- The eight status effects: the ids the game gives their effect on an enemy.
FR.STATUS = {
    [18084] = true, [21929] = true, [95134] = true, [95136] = true,         -- Burning, Poisoned, Concussion, Chill
    [148801] = true, [178118] = true, [178123] = true, [178127] = true,     -- Hemorrhaging, Overcharged, Sundered, Diseased
}
local function PerStatus()
    local filters = {}
    for id in pairs(FR.STATUS) do
        filters[#filters + 1] = { REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_EFFECT_GAINED_DURATION,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER }
    end
    return filters
end

local FEEDS = {
    statusGiven = { event = EVENT_COMBAT_EVENT, filters = PerStatus() },
    stamina = { event = EVENT_POWER_UPDATE,
        filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_STAMINA } } },
    magicka = { event = EVENT_POWER_UPDATE,
        filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_MAGICKA } } },
    stunned = { event = EVENT_PLAYER_STUNNED_STATE_CHANGED },
    reticle = { event = EVENT_RETICLE_TARGET_CHANGED },
    hitOnPlayer = { event = EVENT_COMBAT_EVENT,
        filters = PerResult(REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, DAMAGE_RESULTS, HEAL_RESULTS) },
    playerDamage = { event = EVENT_COMBAT_EVENT,
        filters = PerResult(REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, DAMAGE_RESULTS) },
    petDamage = { event = EVENT_COMBAT_EVENT,
        filters = PerResult(REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET, DAMAGE_RESULTS) },
    combat = { event = EVENT_PLAYER_COMBAT_STATE },
    slotUsed = { event = EVENT_ACTION_SLOT_ABILITY_USED },
    death = { event = EVENT_UNIT_DEATH_STATE_CHANGED },
    bars = { event = EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED },
    worn = { event = EVENT_INVENTORY_SINGLE_SLOT_UPDATE, filters = { { REGISTER_FILTER_BAG_ID, BAG_WORN } } },
    playerHeal = { event = EVENT_COMBAT_EVENT, filters = {
        { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_HEAL, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
        { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_CRITICAL_HEAL, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
        { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_HOT_TICK, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
        { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_HOT_TICK_CRITICAL, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,
            COMBAT_UNIT_TYPE_PLAYER },
    } },
    playerHit = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER } } },
    castBegin = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN } } },
    playerEffect = { event = EVENT_EFFECT_CHANGED, filters = { { REGISTER_FILTER_UNIT_TAG, "player" } } },
    groupEffect = { event = EVENT_EFFECT_CHANGED, filters = { { REGISTER_FILTER_UNIT_TAG_PREFIX, "group" } } },
    ownEffect = { event = EVENT_EFFECT_CHANGED, filters = {
        { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
        { REGISTER_FILTER_UNIT_TAG_PREFIX, "group", REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
    } },
    absorbed = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DAMAGE_SHIELDED } } },
    ultimate = { event = EVENT_POWER_UPDATE,
        filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE } } },
}

local subs = {}       -- feed -> { owner -> fn }
local order = {}      -- feed -> list of owners in subscribe order (calls go in this order)
local live = {}       -- feed -> true while its game event is registered

local NOBODY = {}

local function Dispatch(feed, ...)
    local list = order[feed] or NOBODY
    local fns = subs[feed]
    -- A reader may unsubscribe (or subscribe) inside its own callback. FR.On and FR.Off now put a NEW
    -- list in order[feed] instead of changing this one, so the list fetched above never shifts under
    -- the loop and no copy is needed per event.
    for i = 1, #list do
        local fn = fns[list[i]]
        if fn then fn(...) end
    end
end

local function Register(feed)
    local def = FEEDS[feed]
    local handler = function(_, ...) Dispatch(feed, ...) end
    local filters = def.filters or { {} }
    for i, f in ipairs(filters) do
        local name = NAME .. feed .. i
        EVENT_MANAGER:RegisterForEvent(name, def.event, handler)
        if #f > 0 then EVENT_MANAGER:AddFilterForEvent(name, def.event, unpack(f)) end
    end
    live[feed] = true
end

local function Unregister(feed)
    local def = FEEDS[feed]
    for i in ipairs(def.filters or { {} }) do EVENT_MANAGER:UnregisterForEvent(NAME .. feed .. i, def.event) end
    live[feed] = nil
end

-- Fight bounds (the "fight" feed): from the first combat until 3 s out of combat. The "fightBreak"
-- feed says when you leave combat (true, ms) and when the same fight goes on (false, ms).
local OWN_FEEDS = { fight = true, fightBreak = true, shieldGiven = true }
local fightStart, outToken = nil, 0

function FR.InFight() return fightStart ~= nil end
function FR.StartMs() return fightStart end

local function OnCombat(inCombat)
    outToken = outToken + 1
    local now = GetFrameTimeMilliseconds()
    if inCombat and not fightStart then
        fightStart = now
        Dispatch("fight", "start", now)
        return
    end
    if fightStart then Dispatch("fightBreak", not inCombat, now) end
    if inCombat then return end
    local token, leftAt = outToken, now
    zo_callLater(function()
        if token ~= outToken or IsUnitInCombat("player") or not fightStart then return end
        local start = fightStart
        fightStart = nil
        Dispatch("fight", "end", start, leftAt)
    end, OUT_GRACE)
end

-- The "shieldGiven" feed: damage a shield of yours absorbed, on you or a group member. The game names the attacker
-- as its source, so whose shield it was comes from the effects you put on that player.
local LATE = 0.5            -- seconds: the last hit on a shield can come just after its effect ended
local given = {}            -- skill id -> { unit id -> when your effect ends (seconds) }

local function OnOwnEffect(change, _, _, _, begins, ends, _, _, _, _, _, _, _, unitId, id)
    local units = given[id]
    if not units then
        units = {}
        given[id] = units
    end
    if change == EFFECT_RESULT_FADED then
        units[unitId] = GetFrameTimeSeconds() + LATE
    else
        units[unitId] = ends > begins and ends + LATE or math.huge
    end
end

local function OnAbsorbed(_, isError, _, _, _, _, _, targetName, _, amount, _, _, _, _, unitId, id)
    local units = given[id]
    if isError or not units or (units[unitId] or 0) < GetFrameTimeSeconds() then return end
    Dispatch("shieldGiven", amount, id, targetName)
end

-- Ended effects are dropped once a fight is over, so the list stays small.
local function DropEnded(what)
    if what ~= "end" then return end
    local now = GetFrameTimeSeconds()
    for _, units in pairs(given) do
        for unitId, ends in pairs(units) do
            if ends < now then units[unitId] = nil end
        end
    end
end

local SHIELD_FEEDS = { ownEffect = OnOwnEffect, absorbed = OnAbsorbed, fight = DropEnded }
local SHIELDS = NAME .. "Shields"

-- Subscribe and unsubscribe
function FR.On(owner, feed, fn)
    if not OWN_FEEDS[feed] and not FEEDS[feed] then return false end
    if type(fn) ~= "function" then return false end
    subs[feed] = subs[feed] or {}
    order[feed] = order[feed] or {}
    local new = not subs[feed][owner]
    if new then
        -- a new list, never a change to the one a running Dispatch walks (see Dispatch)
        local old, list = order[feed], {}
        for i = 1, #old do list[i] = old[i] end
        list[#list + 1] = owner
        order[feed] = list
    end
    subs[feed][owner] = fn
    if feed == "fight" then
        FR.On(NAME, "combat", OnCombat)
        -- Subscribed mid-fight: the fight starts now for this reader.
        if not fightStart and IsUnitInCombat("player") then
            OnCombat(true)
        elseif new and fightStart then
            -- A fight another reader already started: this reader gets its "start" now, with the
            -- fight's own start time (it missed the first one)
            fn("start", fightStart)
        end
    elseif feed == "shieldGiven" and new then
        for name, handler in pairs(SHIELD_FEEDS) do FR.On(SHIELDS, name, handler) end
    elseif FEEDS[feed] and not live[feed] then
        Register(feed)
    end
    return true
end

function FR.Off(owner, feed)
    local fns = subs[feed]
    if not fns or not fns[owner] then return end
    fns[owner] = nil
    local old, list = order[feed], {}
    for i = 1, #old do
        if old[i] ~= owner then list[#list + 1] = old[i] end
    end
    order[feed] = list
    if #list > 0 then return end
    if feed == "fight" then
        FR.Off(NAME, "combat")
        fightStart = nil
        outToken = outToken + 1
    elseif feed == "shieldGiven" then
        for name in pairs(SHIELD_FEEDS) do FR.Off(SHIELDS, name) end
        given = {}
    elseif live[feed] then
        Unregister(feed)
    end
end

-- Buffs(tag): one read of a unit's effects shared by every addon in the same 100 ms.
local cache = {}      -- tag -> { at = ms, list = {...} }
local names = {}      -- raw name -> formatted name

function FR.Buffs(tag)
    local now = GetFrameTimeMilliseconds()
    local c = cache[tag]
    if not c then
        c = { at = -READ_MS, list = {} }
        cache[tag] = c
    end
    -- "reticleover" is whoever you look at now: its list is good for this frame only.
    if now - c.at < (tag == "reticleover" and 1 or READ_MS) then return c.list end
    c.at, c.names, c.plain = now, nil, nil
    local list = c.list
    local count = GetNumBuffs(tag)
    for index = 1, count do
        local raw, started, ending, slot, stacks, icon, buffType, effectType, abilityType, statusType, id, canClickOff, byMe =
            GetUnitBuffInfo(tag, index)
        local name = names[raw]
        if not name then
            name = zo_strformat(SI_ABILITY_NAME, raw)
            names[raw] = name
        end
        local e = list[index]
        if not e then
            e = {}
            list[index] = e
        end
        e.name, e.raw, e.started, e.ending, e.slot, e.stacks, e.icon = name, raw, started, ending, slot, stacks, icon
        e.buffType, e.effectType, e.abilityType, e.statusType = buffType, effectType, abilityType, statusType
        e.id, e.canClickOff, e.byMe = id, canClickOff, byMe
    end
    for index = #list, count + 1, -1 do list[index] = nil end
    return list
end

-- The names of a unit's effects: { [name] = true }, a new table with every read, so it may be kept.
-- plain = written as set names are (the same names in most languages).
local ONE_FORMAT = GetString(SI_ABILITY_NAME) == "<<1>>"
function FR.Names(tag, plain)
    local list, c = FR.Buffs(tag), cache[tag]
    local key = plain and not ONE_FORMAT and "plain" or "names"
    if not c[key] then
        c[key] = {}
        for _, e in ipairs(list) do c[key][key == "plain" and LF.Text.Clean(e.raw) or e.name] = true end
    end
    return c[key]
end

-- The newest effect on a unit with an id in `ids` ({ [id] = true }), or nil. mine = only your own.
function FR.Find(tag, ids, mine)
    local newest
    for _, e in ipairs(FR.Buffs(tag)) do
        local fits = ids[e.id] and (e.byMe or not mine)
        if fits and (not newest or e.started > newest.started) then newest = e end
    end
    return newest
end

-- The unit tags of your group, or only "player" when you are alone.
local SOLO = { "player" }
function FR.GroupTags()
    local n = GetGroupSize()
    if n == 0 then return SOLO end
    local tags = {}
    for i = 1, n do tags[i] = GetGroupUnitTagByIndex(i) end
    return tags
end

-- The boss units, and the one enemy every toolset reads.
local BOSSES = {}
for i = 1, BOSS_RANK_ITERATION_END do BOSSES[i] = "boss" .. i end
FR.BOSSES = BOSSES

-- The first living boss, or else a living enemy under the crosshair that you can attack.
function FR.Target()
    for i = 1, #BOSSES do
        local tag = BOSSES[i]
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return tag end
    end
    local tag = "reticleover"
    local fair = DoesUnitExist(tag) and IsUnitAttackable(tag) and not IsUnitPlayer(tag) and not IsUnitDead(tag)
    return fair and tag or nil
end

-- The boss unit with this name (Text.Clean), or nil.
function FR.BossNamed(name)
    for i = 1, #BOSSES do
        local tag = BOSSES[i]
        if DoesUnitExist(tag) and LF.Text.Clean(GetUnitName(tag)) == name then return tag end
    end
end

-- The name of the boss in front of you (the first boss unit), or nil.
function FR.BossName()
    for i = 1, #BOSSES do
        if DoesUnitExist(BOSSES[i]) then return LF.Text.Clean(GetUnitName(BOSSES[i])) end
    end
end

-- Fights that are kept: what each one starts with, the same in every toolset. Fills and returns rec.
function FR.Record(rec, ms, zone, boss)
    rec.ended, rec.ms, rec.zone, rec.boss = GetTimeStamp(), ms, zone, boss
    rec.build = LF.Roles.Build()
    return rec
end

-- Drops the oldest fights past `most`. One with pinned(rec) true is never dropped and not counted.
function FR.Trim(list, most, pinned)
    local at, loose = 1, 0
    while at <= #list do
        if not (pinned and pinned(list[at])) then loose = loose + 1 end
        if loose > most then
            table.remove(list, at)
            loose = most
        else
            at = at + 1
        end
    end
end

-- Puts a fight on top of a list, then Trim.
function FR.Keep(list, rec, most, pinned)
    table.insert(list, 1, rec)
    FR.Trim(list, most, pinned)
end

-- Loops: one game timer runs every loop that is on, and stops when none is. A frame ends its turn once a
-- millisecond is used up, so two heavy boxes are not drawn in the same frame.
local TIMER = NAME .. "Loops"
local running = {}         -- the loops that are on: a new list with every change
local turn = 0             -- the place in that list of the loop that ran last

local function Step()
    local now, start, list = GetFrameTimeMilliseconds(), GetGameTimeMilliseconds(), running
    for _ = 1, #list do
        turn = turn % #list + 1
        local loop = list[turn]
        if loop.on and now >= loop.due then
            loop.due = math.max(loop.due + loop.ms, now)
            loop.fn()
            if GetGameTimeMilliseconds() > start then return end
        end
    end
end

-- A switch for a loop: switch(true) runs fn every ms milliseconds from now on, switch(false) stops it.
function FR.Every(ms, fn)
    local loop = { ms = ms, fn = fn, on = false }
    return function(on)
        on = on and true or false
        if on == loop.on then return end
        loop.on, loop.due = on, GetFrameTimeMilliseconds() + ms
        local list = {}
        for _, other in ipairs(running) do
            if other ~= loop then list[#list + 1] = other end
        end
        if on then list[#list + 1] = loop end
        if #running == 0 then EVENT_MANAGER:RegisterForUpdate(TIMER, 0, Step) end
        if #list == 0 then EVENT_MANAGER:UnregisterForUpdate(TIMER) end
        running = list
    end
end

-- How many feeds are live now (for tests and /script checks).
function FR.LiveCount()
    local n = 0
    for _ in pairs(live) do n = n + 1 end
    return n
end
