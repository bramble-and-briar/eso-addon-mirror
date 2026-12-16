-- Tracker.lua
-- The "brain". It remembers who holds the current, who is locked out, and
-- works out who should take it next. Nothing in here draws on the screen.

FluctuatingCurrent = {}
local FC = FluctuatingCurrent

FC.name    = "FluctuatingCurrent"
FC.version = "1.0.2"
FC.SLOTS   = 12 -- how many people fit in the swap order

------------------------------------------------------------
-- Facts about the fight. If a patch changes the mechanic,
-- these are the numbers to update. Times are in seconds.
------------------------------------------------------------
FC.ZONE_ID         = 1478      -- Lucent Citadel
FC.CURRENT_ID      = 214597    -- "Fluctuating Current": you are holding it
FC.OVERLOADED_ID   = 214745    -- "Overloaded Current": you can't take it again yet
FC.MAX_HOLD        = 15        -- hard mode: holding this long kills you
FC.OVERLOADED_TIME = 90        -- hard mode: how long the lockout lasts
FC.FIRST_CAST      = 16        -- first current, after the pull
FC.CAST_EVERY      = 61        -- from the start of one current to the next
FC.HM_LENGTH       = 60        -- how long one current lasts on hard mode
FC.NORMAL_LENGTH   = 29        -- ...and on normal / veteran
FC.HM_BOSS_HEALTH  = 100000000 -- Xoryn has more health than this on hard mode

------------------------------------------------------------
-- Names. "@Cody" and "@cody" must count as the same person, so
-- everything is stored under a lower-case "key" without the @.
------------------------------------------------------------
function FC.Key(name)
    return (string.lower(name or ""):gsub("^@", ""))
end

function FC.Short(name)
    return (string.gsub(name or "", "^@", ""))
end

function FC.Now()
    return GetGameTimeSeconds()
end

function FC.MyKey()
    return FC.Key(GetUnitDisplayName("player"))
end

------------------------------------------------------------
-- What is happening right now
------------------------------------------------------------
function FC.Reset()
    FC.state = {
        holder      = nil, -- key of the person holding the current
        holderName  = nil,
        heldSince   = 0,
        windowStart = nil, -- when this current first appeared
        windowEnd   = 0,   -- when it goes away by itself
        hardMode    = false,
        nextCast    = nil, -- when we expect the next current
        lastEnd     = 0,   -- when somebody last stopped holding it
        lastSlot    = 0,   -- position in the swap order of the latest holder
        locked      = {},  -- key -> { since, ends } for Overloaded Current
    }
end
FC.Reset()

function FC.BossIsHardMode()
    local _, maxHealth = GetUnitPower("boss1", COMBAT_MECHANIC_FLAGS_HEALTH)
    return (maxHealth or 0) > FC.HM_BOSS_HEALTH
end

-- The swap order from settings, without the empty slots.
function FC.GetOrder()
    if FC.practice then return FC.practice.order end
    local list = {}
    for i = 1, FC.SLOTS do
        local name = FC.sv.order[i]
        if name and name ~= "" then list[#list + 1] = name end
    end
    return list
end

local function SlotOf(key)
    for i, name in ipairs(FC.GetOrder()) do
        if FC.Key(name) == key then return i end
    end
end

-- Everyone in the group: key -> unit tag ("group3"). Refreshed every tick.
FC.units = {}
function FC.RefreshUnits()
    local units = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then units[FC.Key(GetUnitDisplayName(tag))] = tag end
    end
    units[FC.MyKey()] = units[FC.MyKey()] or "player"
    FC.units = units
end

------------------------------------------------------------
-- Things that happen
------------------------------------------------------------

-- Somebody now holds the current. `length` is how long the game says is left.
-- The game can report the same thing twice, so repeats are ignored.
function FC.CurrentGained(name, length)
    local s, now, key = FC.state, FC.Now(), FC.Key(name)
    if key == "" then return end
    if s.holder == key and now < s.windowEnd then return end

    if not length or length <= 0 then
        length = FC.BossIsHardMode() and FC.HM_LENGTH or FC.NORMAL_LENGTH
    end

    -- A pass continues the same current. Anything else is a brand new one.
    local isPass = s.windowStart and now < s.windowEnd
        and (s.holder ~= nil or now - s.lastEnd < 3)

    if isPass then
        s.windowEnd = math.min(s.windowEnd, now + length)
        -- Safety net in case the game doesn't report the old holder's lockout.
        local old = s.holder
        if old and s.hardMode and not FC.IsLocked(old, now) then
            s.locked[old] = { since = now, ends = now + FC.OVERLOADED_TIME }
        end
    else
        s.windowStart = now
        s.windowEnd   = now + length
        s.nextCast    = now + FC.CAST_EVERY
        s.hardMode    = length > 45 or FC.BossIsHardMode()
    end

    s.holder     = key
    s.holderName = name
    s.heldSince  = now
    s.lastSlot   = SlotOf(key) or s.lastSlot
end

function FC.CurrentLost(name)
    local s = FC.state
    -- Only counts if it's the current holder; after a pass it's old news.
    if s.holder and s.holder == FC.Key(name) then
        s.holder, s.holderName = nil, nil
        s.lastEnd = FC.Now()
    end
end

function FC.LockGained(name, length)
    local now, key = FC.Now(), FC.Key(name)
    if key == "" then return end
    if not length or length <= 0 then length = FC.OVERLOADED_TIME end
    local lock = FC.state.locked[key]
    local since = (lock and lock.ends > now) and lock.since or now
    FC.state.locked[key] = { since = since, ends = now + length }
end

function FC.LockLost(name)
    FC.state.locked[FC.Key(name)] = nil
end

------------------------------------------------------------
-- Questions the display asks
------------------------------------------------------------
function FC.IsLocked(key, atTime)
    local lock = FC.state.locked[key]
    return lock ~= nil and lock.ends > atTime
end

-- nil if this person can take the current at that time, otherwise why not.
function FC.WhyNot(key, atTime)
    if not FC.practice then
        local tag = FC.units[key]
        if not tag then return "not here" end
        if not IsUnitOnline(tag) then return "offline" end
        if IsUnitDead(tag) then return "dead" end
    end
    if FC.IsLocked(key, atTime) then return "locked" end
end

-- Do we need to pass it on before it runs out by itself?
function FC.NeedsSwap()
    local s = FC.state
    if not s.holder then return false end
    if not s.hardMode and not FC.sv.callOnAllModes then return false end
    return s.windowEnd > s.heldSince + FC.MAX_HOLD - 1
end

-- When the next person has to take it: the next swap, or the next cast.
function FC.SwapTime()
    local s, now = FC.state, FC.Now()
    if FC.NeedsSwap() then return math.max(now, s.heldSince + FC.sv.swapAfter) end
    return math.max(now, s.nextCast or now)
end

-- The first person after the latest holder who is able to take it.
-- Goes around the list, skipping anyone dead, missing or locked out.
function FC.NextUp()
    local order, s = FC.GetOrder(), FC.state
    local when = FC.SwapTime()
    for step = 1, #order do
        local name = order[(s.lastSlot + step - 1) % #order + 1]
        local key = FC.Key(name)
        -- Between currents the last holder is allowed to go again.
        if key ~= s.holder and not FC.WhyNot(key, when) then
            return name, key
        end
    end
end

-- Distance in metres between you and the holder, or nil if unknown.
local function DistanceToHolder()
    local tag = FC.units[FC.state.holder]
    if not tag or FC.practice then return nil end
    local zoneA, ax, _, az = GetUnitWorldPosition("player")
    local zoneB, bx, _, bz = GetUnitWorldPosition(tag)
    if zoneA ~= zoneB then return nil end
    return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) / 100
end

-- The big call in the middle of the screen.
-- Returns a kind (used to pick colour and sound) and the text, or nil.
function FC.GetCall()
    local s, now, me = FC.state, FC.Now(), FC.MyKey()
    if not FC.practice and IsUnitDead("player") then return nil end

    local nextName, nextKey = FC.NextUp()

    if not s.holder then
        local wait = s.nextCast and s.nextCast - now
        if nextKey == me and wait and wait > 0 and wait <= 5 then
            return "ready", string.format("STAND FURTHEST FROM XORYN: %d", math.ceil(wait))
        end
        return nil
    end

    local held   = now - s.heldSince
    local swap   = FC.NeedsSwap()
    local swapIn = FC.sv.swapAfter - held

    if s.holder == me then
        if swap and swapIn <= 3 then
            local target = nextName and ("TO " .. FC.Short(nextName)) or "THE CURRENT"
            if swapIn > 0 then
                return "countdown", string.format("PASS %s IN %d", target, math.ceil(swapIn))
            end
            return "pass", "PASS " .. target .. " NOW"
        end
        if held < 2.5 then return "gained", "YOU HAVE THE CURRENT" end
        return nil
    end

    if swap and nextKey == me then
        if swapIn <= 0 then
            return "take", "TAKE IT FROM " .. FC.Short(s.holderName)
        elseif swapIn <= 3 then
            return "countdown", string.format("TAKE THE CURRENT IN %d", math.ceil(swapIn))
        elseif held < 2.5 then
            return "next", "YOU'RE NEXT"
        end
        return nil
    end

    -- Locked out and standing too close: touching it again would kill you.
    local lock = s.locked[me]
    if FC.sv.warnDistance > 0 and s.hardMode and lock
        and lock.ends > now and now - lock.since > 2 then
        local distance = DistanceToHolder()
        if distance and distance < FC.sv.warnDistance then
            return "danger", "BACK OFF, YOU'RE OVERLOADED"
        end
    end
end

-- Forget a holder if the game never told us the current ended.
function FC.Expire()
    local s = FC.state
    if s.holder and FC.Now() > s.windowEnd + 1.5 then
        s.holder, s.holderName = nil, nil
        s.lastEnd = s.windowEnd
    end
end
