-- LibFury - shared fight reader (2026.12.21.01; more feeds 2026.12.21.06)
-- Fury's toolsets ask the game for the same fight facts. This reader asks once and hands the
-- answer to every addon that wants it, so two toolsets turned on cost about the same as one.
-- It only listens while some addon is subscribed to a feed: when every feature that needs a feed
-- is off, the game event is unregistered and nothing runs.
--
--   LibFury.Fight.On(owner, feed, fn)    subscribe; fn gets the game event's own arguments
--   LibFury.Fight.Off(owner, feed)       unsubscribe (the last one out unregisters the event)
--   LibFury.Fight.Buffs(tag)             the unit's buffs and debuffs, read at most once per
--                                        100 ms for all addons together (see READ_MS)
--   LibFury.Fight.InFight()              true from your first combat until 3 s out of combat
--
-- Feeds (a feed's arguments are the game event's, after the event code):
--   combat        EVENT_PLAYER_COMBAT_STATE (inCombat)
--   fight         Fury's fight bounds: fn("start", startMs) and fn("end", startMs, endMs); the end
--                 comes 3 s after you leave combat (endMs is when you left). A reader that subscribes
--                 while a fight is running gets its "start" right away (2026.12.21.07)
--   slotUsed      EVENT_ACTION_SLOT_ABILITY_USED (slot)
--   death         EVENT_UNIT_DEATH_STATE_CHANGED (unitTag, isDead)
--   bars          EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED
--   worn          EVENT_INVENTORY_SINGLE_SLOT_UPDATE, worn gear only
--   playerHeal    EVENT_COMBAT_EVENT: your heals (heal, critical heal, heal over time ticks)
--   playerHit     EVENT_COMBAT_EVENT: every result you are the source of
--   castBegin     EVENT_COMBAT_EVENT: ACTION_RESULT_BEGIN (anyone starting a cast)
--   playerEffect  EVENT_EFFECT_CHANGED on you
--   groupEffect   EVENT_EFFECT_CHANGED on group members (group1 to group12)
--   ultimate      EVENT_POWER_UPDATE: your ultimate
--   stamina       EVENT_POWER_UPDATE: your stamina          (2026.12.21.06, with all below)
--   magicka       EVENT_POWER_UPDATE: your magicka
--   stunned       EVENT_PLAYER_STUNNED_STATE_CHANGED (stunned)
--   reticle       EVENT_RETICLE_TARGET_CHANGED
--   hitOnPlayer   EVENT_COMBAT_EVENT: what lands on you: damage (normal, critical, blocked, over
--                 time, shielded) and heals (normal, critical, over time)
--   playerDamage  EVENT_COMBAT_EVENT: the damage you deal (normal, critical, blocked, over time,
--                 shielded)
--   petDamage     EVENT_COMBAT_EVENT: the same, dealt by your pets
--
-- Rule for this file: only add. Feeds and fields that an addon uses are never changed or removed.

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
    stamina = { event = EVENT_POWER_UPDATE, filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_STAMINA } } },
    magicka = { event = EVENT_POWER_UPDATE, filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_MAGICKA } } },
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
    ultimate = { event = EVENT_POWER_UPDATE, filters = { { REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE } } },
}

local subs = {}       -- feed -> { owner -> fn }
local order = {}      -- feed -> list of owners in subscribe order (calls go in this order)
local live = {}       -- feed -> true while its game event is registered

local function Dispatch(feed, ...)
    local list = order[feed]
    local fns = subs[feed]
    local n = #list
    if n == 1 then
        local fn = fns[list[1]]
        if fn then fn(...) end
        return
    end
    -- Walk a copy: a reader may unsubscribe inside its own callback, which shifts the live list
    -- and would make the next reader miss this event.
    local snap = {}
    for i = 1, n do snap[i] = list[i] end
    for i = 1, n do
        local fn = fns[snap[i]]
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

------------------------------------------------------------------------------
-- Fight bounds (the "fight" feed): from the first combat until 3 s out of combat.
------------------------------------------------------------------------------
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

------------------------------------------------------------------------------
-- Subscribe and unsubscribe
------------------------------------------------------------------------------
function FR.On(owner, feed, fn)
    if feed ~= "fight" and not FEEDS[feed] then return false end
    if type(fn) ~= "function" then return false end
    subs[feed] = subs[feed] or {}
    order[feed] = order[feed] or {}
    local new = not subs[feed][owner]
    if new then table.insert(order[feed], owner) end
    subs[feed][owner] = fn
    if feed == "fight" then
        FR.On(NAME, "combat", OnCombat)
        -- Subscribed mid-fight: the fight starts now for this reader.
        if not fightStart and IsUnitInCombat("player") then
            OnCombat(true)
        elseif new and fightStart then
            -- 2026.12.21.07: a fight another reader already started: this reader gets its "start"
            -- now, with the fight's own start time (it missed the first one)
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
    local list = order[feed]
    for i = #list, 1, -1 do
        if list[i] == owner then table.remove(list, i) end
    end
    if #list > 0 then return end
    if feed == "fight" then
        FR.Off(NAME, "combat")
        fightStart = nil
        outToken = outToken + 1
    elseif live[feed] then
        Unregister(feed)
    end
end

------------------------------------------------------------------------------
-- Buffs(tag): one read of a unit's effects shared by every addon in the same 100 ms.
-- Each entry: name (as the game shows it), raw (the game's own string), started, ending (seconds,
-- GetGameTimeSeconds clock), slot, stacks, icon, buffType, effectType, abilityType, statusType,
-- id (ability id), canClickOff, byMe (you cast it). The tables are reused on the next read:
-- read what you need now, don't keep them.
------------------------------------------------------------------------------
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
