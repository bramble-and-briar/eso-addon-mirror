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

local MISS_RESULTS = { ACTION_RESULT_MISS, ACTION_RESULT_DODGED, ACTION_RESULT_PARRIED, ACTION_RESULT_IMMUNE, ACTION_RESULT_REFLECTED }
local BASH = 21970          -- the ability of a bash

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

-- What the game answers, as a failure that names your skill, when something stops a cast before it goes off.
-- Only what was seen in the game is in here: staggered. A charge skill gets the same kind of answer with "knocked back"
-- while it moves you and goes off all the same (seen with Stampede), so an answer nobody has seen stop a cast stays out.
local STOP_RESULTS = { [ACTION_RESULT_STAGGERED] = true }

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
    playerMiss = { event = EVENT_COMBAT_EVENT,
        filters = PerResult(REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, MISS_RESULTS) },
    bash = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_ABILITY_ID, BASH,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER } } },
    petDamage = { event = EVENT_COMBAT_EVENT,
        filters = PerResult(REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET, DAMAGE_RESULTS) },
    combat = { event = EVENT_PLAYER_COMBAT_STATE },
    slotUsed = { event = EVENT_ACTION_SLOT_ABILITY_USED },
    cooldowns = { event = EVENT_ACTION_UPDATE_COOLDOWNS },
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
    ownBegin = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER } } },
    -- all you did that the game did not refuse. Read only outside a fight, to see an opener land.
    ownDone = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_IS_ERROR, false,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER } } },
    -- what the game refused you: a handful an action at most, so one registration reads them all
    ownFailed = { event = EVENT_COMBAT_EVENT, filters = { { REGISTER_FILTER_IS_ERROR, true,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER } } },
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
-- feed says when you leave combat (true, ms) and when the same fight goes on (false, ms). With a third true it is
-- the last boss that died, or a boss that came back.
local OWN_FEEDS = { fight = true, fightBreak = true, shieldGiven = true, cast = true, castStopped = true, pressOut = true, heavy = true }
local fightStart, outToken = nil, 0

-- A boss that joins trash you still fight starts a fight of its own. Once a boss is in, nothing cuts the fight again:
-- not a phase, a boss that leaves and returns, or a second boss.
local BOSS_MS = 200         -- how often a fight without a boss looks for one
local TRASH_MS = 5000       -- a boss that joins sooner than this was in the fight from its start
local boss                  -- the first boss in this fight, by name
local whole = false
local Watch                 -- set below

-- The bosses of this fight by name: true = lives, false = died. While every one is dead the fight's numbers wait:
-- what is left are adds. One that only went away for a phase still counts as living.
local foes = {}
local downAt                -- when the last boss died, or nil

-- A boss that only stands there has all its health and is not in combat.
local function Fights(tag)
    if not DoesUnitExist(tag) or IsUnitDead(tag) then return false end
    local health, max = GetUnitPower(tag, POWERTYPE_HEALTH)
    return health > 0 and (health < max or IsUnitInCombat(tag))
end

local function BossIn()
    for _, tag in ipairs(FR.BOSSES) do
        if Fights(tag) then return LF.Text.Clean(GetUnitName(tag)) end
    end
end

-- Two bosses can share a name: one that lives is enough.
local function LookAtFoes()
    local seen = {}
    for _, tag in ipairs(FR.BOSSES) do
        if DoesUnitExist(tag) then
            local name = LF.Text.Clean(GetUnitName(tag))
            if Fights(tag) then
                seen[name] = true
            elseif IsUnitDead(tag) and foes[name] ~= nil and seen[name] == nil then
                seen[name] = false
            end
        end
    end
    for name, lives in pairs(seen) do foes[name] = lives end
end

local function AllDown()
    for _, lives in pairs(foes) do
        if lives then return false end
    end
    return next(foes) ~= nil
end

local function WatchFoes()
    if whole or not IsUnitInCombat("player") then return end
    LookAtFoes()
    local down = AllDown()
    if down == (downAt ~= nil) then return end
    local now = GetFrameTimeMilliseconds()
    downAt = down and now or nil
    Dispatch("fightBreak", down, now, true)
end

-- on = the fights from now on are never cut (a test runs).
function FR.KeepWhole(on) whole = on end

function FR.InFight() return fightStart ~= nil end
function FR.StartMs() return fightStart end

local Opener        -- set below: tells the cast that started this fight
local OpenerWatch   -- set below: on = look for the next opener (outside a fight only)

local function Begin(startMs, name)
    fightStart, boss, foes, downAt = startMs, name, {}, nil
    Watch(true)
    Dispatch("fight", "start", startMs)
    Opener(startMs)
    OpenerWatch(false)
end

-- The trash ends now. The boss's fight begins two frames later, because a toolset may finish its record one frame on.
local function BeginAtBoss(name, now)
    Watch(false)
    local start = fightStart
    fightStart, outToken = nil, outToken + 1
    Dispatch("fight", "end", start, now, true)
    local function Go()
        if not fightStart and next(subs.fight) and IsUnitInCombat("player") then Begin(now, name) end
    end
    zo_callLater(function() zo_callLater(Go, 0) end, 0)
end

local function LookForBoss()
    if boss then return WatchFoes() end
    local name = IsUnitInCombat("player") and BossIn()
    if not name then return end
    local now = GetFrameTimeMilliseconds()
    if whole or now - fightStart < TRASH_MS then
        boss = name
    else
        BeginAtBoss(name, now)
    end
end

local function OnCombat(inCombat)
    outToken = outToken + 1
    local now = GetFrameTimeMilliseconds()
    if inCombat and not fightStart then return Begin(now, BossIn()) end
    if fightStart and not downAt then Dispatch("fightBreak", not inCombat, now) end
    if inCombat then return end
    local token, leftAt = outToken, now
    zo_callLater(function()
        if token ~= outToken or IsUnitInCombat("player") or not fightStart then return end
        local start = fightStart
        fightStart = nil
        Watch(false)
        OpenerWatch(true)
        Dispatch("fight", "end", start, downAt or leftAt, nil, leftAt)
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

-- The "cast" feed: a skill of yours that went off. The game's own event comes with every press, also of a skill that
-- then waits for the one before it. A skill that goes off starts the short pause all skills share.
local PRESS_MS = 2000       -- a press older than this did nothing
local SAME_PAUSE_MS = 300   -- two readings of one pause can end this far apart
local STOP_MS = 500         -- the game says this soon after the pause begins that the cast was stopped
local press                 -- the last press that has not gone off yet
local went                  -- the last cast told, while it can still turn out stopped
local pauseEnds = 0

local function OnPause()
    if not press then return end
    local now = GetFrameTimeMilliseconds()
    if now - press.at > PRESS_MS then
        press = nil
        return
    end
    local remain, _, shared = GetSlotCooldownInfo(press.slot, press.bar)
    if not shared or remain <= 0 or now + remain - pauseEnds < SAME_PAUSE_MS then return end
    pauseEnds = now + remain
    local cast = press
    press = nil
    cast.at, went = now, cast
    Dispatch("cast", cast.slot, cast.bar, cast.id, cast.name)
end

-- The "castStopped" feed: the cast just told did not go off after all (a stagger, a stun, an interrupt). The game
-- starts the shared pause first and then answers with a failure that names the skill. A skill that began is past
-- that point: what stops it later cuts it short, and it stays a cast. Comes only to readers of "cast".
local function OnBegin(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
    if went and abilityId == went.id then went = nil end
end

local function OnFailed(result, isError, _, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
    local cast = went
    if not cast or not isError or not STOP_RESULTS[result] or abilityId ~= cast.id then return end
    went = nil
    if GetFrameTimeMilliseconds() - cast.at > STOP_MS then return end
    Dispatch("castStopped", cast.slot, cast.bar, cast.id, cast.name)
end

local function OnPress(slot)
    if slot < LF.FIRST_SKILL_SLOT or slot > LF.ULT_SLOT then return end
    local bar = GetActiveHotbarCategory()
    local id = LF.Loadout.Slot(slot, bar)
    if id == 0 then return end
    press = { slot = slot, bar = bar, id = id, name = GetSlotName(slot, bar), at = GetFrameTimeMilliseconds() }
    OnPause()
end

local CAST_FEEDS = { slotUsed = OnPress, cooldowns = OnPause, ownBegin = OnBegin, ownFailed = OnFailed }
local CASTS = NAME .. "Casts"

-- The "heavy" feed: a heavy attack of yours. The game reports the heavy attack's slot for a bash and for a press that
-- did nothing, too, so that press counts only when a heavy attack began before it. One that hits or misses counts always.
local HEAVY_SLOT = 2
local SAME_HEAVY_MS = 1000  -- the press and every hit of one heavy attack come closer together than this
local heavyBegun, heavyAt = false, 0

local function TellHeavy()
    local now = GetFrameTimeMilliseconds()
    local new = now - heavyAt > SAME_HEAVY_MS
    heavyBegun, heavyAt = false, now
    if new then Dispatch("heavy") end
end

local function OnHeavyAnswer(_, _, _, _, slotType)
    if slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK then TellHeavy() end
end

local HEAVY_FEEDS = {
    ownBegin = function(_, _, _, _, slotType)
        if slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK then heavyBegun = true end
    end,
    slotUsed = function(slot)
        if heavyBegun and slot == HEAVY_SLOT then TellHeavy() end
        heavyBegun = false
    end,
    bash = function() heavyBegun = false end,
    playerDamage = OnHeavyAnswer, playerMiss = OnHeavyAnswer,
}
local HEAVIES = NAME .. "Heavies"

-- The opener: a skill that starts a fight is over before a fight's readers listen, because the game tells the hit
-- first. So the last press outside a fight is kept ("pressOut"), and a fight that starts within OPENER_MS of one
-- whose damage landed gets it as a "cast" right after its "start", with the time of the press as fifth value.
local OPENER_MS = 1500
local OPENER = NAME .. "Opener"
local IS_DAMAGE = {}
for _, result in ipairs(DAMAGE_RESULTS) do IS_DAMAGE[result] = true end
local opener                -- the last press outside a fight: { slot, bar, id, name, at, hit }

local function OnPressOut(slot)
    if fightStart or slot < LF.FIRST_SKILL_SLOT or slot > LF.ULT_SLOT then return end
    local bar = GetActiveHotbarCategory()
    local id = LF.Loadout.Slot(slot, bar)
    if id == 0 then return end
    opener = { slot = slot, bar = bar, id = id, name = GetSlotName(slot, bar), at = GetFrameTimeMilliseconds() }
    Dispatch("pressOut", slot, bar, id, opener.name)
end

local function OnDoneOut(result, _, abilityName, _, _, _, _, _, targetType)
    local cast = opener
    if not cast or cast.hit or fightStart then return end
    if not IS_DAMAGE[result] or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    cast.hit = abilityName == cast.name
        or zo_strformat(SI_ABILITY_NAME, abilityName) == zo_strformat(SI_ABILITY_NAME, cast.name)
end

Opener = function(startMs)
    local cast = opener
    opener = nil
    if not cast or not cast.hit or startMs - cast.at > OPENER_MS then return end
    Dispatch("cast", cast.slot, cast.bar, cast.id, cast.name, cast.at)
end

OpenerWatch = function(on)
    if on then
        FR.On(OPENER, "slotUsed", OnPressOut)
        FR.On(OPENER, "ownDone", OnDoneOut)
    else
        FR.Off(OPENER, "ownDone")
    end
end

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
        if new and #order.fight == 1 and not fightStart then OpenerWatch(true) end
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
    elseif feed == "cast" and new then
        for name, handler in pairs(CAST_FEEDS) do FR.On(CASTS, name, handler) end
    elseif feed == "heavy" and new then
        for name, handler in pairs(HEAVY_FEEDS) do FR.On(HEAVIES, name, handler) end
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
        FR.Off(OPENER, "slotUsed")
        FR.Off(OPENER, "ownDone")
        fightStart, opener = nil, nil
        outToken = outToken + 1
        Watch(false)
    elseif feed == "shieldGiven" then
        for name in pairs(SHIELD_FEEDS) do FR.Off(SHIELDS, name) end
        given = {}
    elseif feed == "cast" then
        for name in pairs(CAST_FEEDS) do FR.Off(CASTS, name) end
        press, went = nil, nil
    elseif feed == "heavy" then
        for name in pairs(HEAVY_FEEDS) do FR.Off(HEAVIES, name) end
        heavyBegun = false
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

-- The name of the boss you fight, or nil. Out of a fight: the first boss unit in front of you.
function FR.BossName()
    if fightStart then return boss end
    for i = 1, #BOSSES do
        if DoesUnitExist(BOSSES[i]) then return LF.Text.Clean(GetUnitName(BOSSES[i])) end
    end
end

-- Fights that are kept: what each one starts with, the same in every toolset. Fills and returns rec.
function FR.Record(rec, ms, zone, boss)
    rec.ended, rec.ms, rec.zone, rec.boss = GetTimeStamp(), ms, zone, boss
    rec.build = LF.Roles.Build()
    rec.charges = LF.Roles.Charges.Report()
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
local soonest = 0          -- no loop has anything to do before this time

local function Step()
    local now = GetFrameTimeMilliseconds()
    if now < soonest then return end
    local start, list = GetGameTimeMilliseconds(), running
    soonest = math.huge
    for _ = 1, #list do
        turn = turn % #list + 1
        local loop = list[turn]
        if loop.on and now >= loop.due then
            loop.due = math.max(loop.due + loop.ms, now)
            loop.fn()
            if GetGameTimeMilliseconds() > start then
                soonest = now   -- the rest go on in the next frame
                return
            end
        end
        if loop.on then soonest = math.min(soonest, loop.due) end
    end
end

-- A switch for a loop: switch(true) runs fn every ms milliseconds from now on, switch(false) stops it.
function FR.Every(ms, fn)
    local loop = { ms = ms, fn = fn, on = false }
    return function(on)
        on = on and true or false
        if on == loop.on then return end
        loop.on, loop.due = on, GetFrameTimeMilliseconds() + ms
        if on then soonest = math.min(soonest, loop.due) end
        local list = {}
        for _, other in ipairs(running) do
            if other ~= loop then list[#list + 1] = other end
        end
        if on then list[#list + 1] = loop end
        -- check-ok timer-every-frame: one shared clock for every loop of a fight; it is taken off when no loop runs
        if #running == 0 then EVENT_MANAGER:RegisterForUpdate(TIMER, 0, Step) end
        if #list == 0 then EVENT_MANAGER:UnregisterForUpdate(TIMER) end
        running = list
    end
end

Watch = FR.Every(BOSS_MS, LookForBoss)

-- How many feeds are live now (for tests and /script checks).
function FR.LiveCount()
    local n = 0
    for _ in pairs(live) do n = n + 1 end
    return n
end
