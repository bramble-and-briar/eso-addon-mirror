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

local FEEDS = {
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
        { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_HOT_TICK_CRITICAL, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
    } },
    playerHit = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER } } },
    castBegin = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN } } },
    playerEffect = { event = EVENT_EFFECT_CHANGED, filters = { { REGISTER_FILTER_UNIT_TAG, "player" } } },
    groupEffect = { event = EVENT_EFFECT_CHANGED, filters = { { REGISTER_FILTER_UNIT_TAG_PREFIX, "group" } } },
    ultimate = { event = EVENT_POWER_UPDATE,
        filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE } } },
}

local subs = {}       -- feed -> { owner -> fn }
local order = {}      -- feed -> list of owners in subscribe order (calls go in this order)
local live = {}       -- feed -> true while its game event is registered

local function Dispatch(feed, ...)
    local list = order[feed]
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

-- Fight bounds (the "fight" feed): from the first combat until 3 s out of combat.
local fightStart, outToken = nil, 0

function FR.InFight() return fightStart ~= nil end
function FR.StartMs() return fightStart end

local function OnCombat(inCombat)
    outToken = outToken + 1
    if inCombat then
        if not fightStart then
            fightStart = GetFrameTimeMilliseconds()
            Dispatch("fight", "start", fightStart)
        end
        return
    end
    local token, leftAt = outToken, GetFrameTimeMilliseconds()
    zo_callLater(function()
        if token ~= outToken or IsUnitInCombat("player") or not fightStart then return end
        local start = fightStart
        fightStart = nil
        Dispatch("fight", "end", start, leftAt)
    end, OUT_GRACE)
end

-- Subscribe and unsubscribe
function FR.On(owner, feed, fn)
    if feed ~= "fight" and not FEEDS[feed] then return false end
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
    elseif not live[feed] then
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
    -- "reticleover" is whoever you look at now: never hand out the last target's list.
    if tag ~= "reticleover" and now - c.at < READ_MS then return c.list end
    c.at = now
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

-- How many feeds are live now (for tests and /script checks).
function FR.LiveCount()
    local n = 0
    for _ in pairs(live) do n = n + 1 end
    return n
end
