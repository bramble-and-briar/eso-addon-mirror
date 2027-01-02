-----------------------------------------------------------
-- Resources
-- Magicka, Stamina and Fury over a fight: whether the bar holds, where it comes from and which skills spend it.
--
-- How fast a bar falls is read from the bar itself, never from income minus costs. On 54 fights from ESO Logs, income
-- minus skill costs missed the bar's real movement by 300 to 500 per second: dodges, blocks, sprinting and cheaper
-- casts are in the bar but in no event. Two things hide from the bar, and both are handled here:
--   * A full bar throws away what it gains. That amount counts as if the bar had kept it.
--   * An empty bar cannot fall. Time from a cast the player could not pay for until the bar is back to DRY_UNTIL is
--     left out.
--
-- Recovery sends no event. It is the live stat over time, a tick every 2 s. The server reports the stat as 0 while
-- blocking or sprinting stops it, for whichever bar that is, so those need no rules here.
--
-- Skill spending is presses times the slot cost. Matching presses to drops of the bar was tried on the same fights
-- and gave worse shares: EVENT_POWER_UPDATE carries the sum of a server message, so costs and gains arrive merged.
--
-- Interface:
--   resources:Initialize()   -- Register events + state observer
--   resources.newState()     -- Factory for ResourcesState subtable
--   resources.finalize(r)    -- Encounter-ready ResourcesData
-----------------------------------------------------------

if not BattleScrollsEnvironment.enabled then
    return
end

BattleScrolls = BattleScrolls or {}

---What a source gave or a skill took over the fight
---@class ResourceAmount
---@field total number
---@field count number Gains seen, or presses

---Sums that stop at the last hit of the fight
---@class ResourceSums
---@field change number Movement of the bar outside dry time
---@field wasted number Gains a full bar had no room for
---@field recovered number Recovery the stat promised, wasted part included
---@field activeMs number Time alive and not dry
---@field fullMs number
---@field dryMs number

---@class ResourcePoolState
---@field value number
---@field max number
---@field regen number Recovery per tick right now
---@field valueBefore number Lowest value just before the latest updates
---@field updatedMs number
---@field energizedMs number
---@field cutTick number Part of a possible recovery tick the top of the bar cut off; 0 = none waiting
---@field isDry boolean
---@field dryCount number
---@field firstDryMs number|nil Time offset from the fight's start
---@field biggestCost number
---@field open ResourceSums Since the last hit
---@field settled ResourceSums Up to the last hit
---@field gains table<number, ResourceAmount> By source ability id
---@field spending table<number, ResourceAmount> By skill

---@class FuryState
---@field value number
---@field max number
---@field gained number
---@field fullMs number
---@field rampages number
---@field gains table<number, ResourceAmount> By source ability id

---@class ResourceChannel
---@field abilityId number
---@field startMs number
---@field durationMs number
---@field frequencyMs number
---@field costs table<number, number> Mechanic -> cost of one tick

---@class ResourcesState
---@field pools table<number, ResourcePoolState> By combat mechanic
---@field fury FuryState
---@field channel ResourceChannel|nil A skill paid per tick that is still going
---@field isDead boolean Seen dead; the bars are taken up again at the first tick alive
---@field lastTickMs number
---@field lastHitMs number

---@class BattleScrollsResources : StateObserver, TickListener
local resources = {}

BattleScrolls.resources = resources

---@type table<number, number> Combat mechanic -> its recovery stat
local REGEN_STATS = {
    [COMBAT_MECHANIC_FLAGS_MAGICKA] = STAT_MAGICKA_REGEN_COMBAT,
    [COMBAT_MECHANIC_FLAGS_STAMINA] = STAT_STAMINA_REGEN_COMBAT,
}

local REGEN_TICK_MS = 2000
-- An energize and the bar update that contains it can arrive in either order, this far apart
local PAIR_MS = 100
-- Dry time ends once the bar is back to this share
local DRY_UNTIL = 0.25
local FIRST_SKILL_SLOT = 3
local LAST_SKILL_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

---@return ResourceSums
local function newSums()
    return { change = 0, wasted = 0, recovered = 0, activeMs = 0, fullMs = 0, dryMs = 0 }
end

---@return ResourcePoolState
local function newPool()
    return {
        value = 0,
        max = 0,
        regen = 0,
        valueBefore = 0,
        updatedMs = 0,
        energizedMs = 0,
        cutTick = 0,
        isDry = false,
        dryCount = 0,
        firstDryMs = nil,
        biggestCost = 0,
        open = newSums(),
        settled = newSums(),
        gains = {},
        spending = {},
    }
end

---Creates a fresh ResourcesState for a new combat encounter
---@return ResourcesState
function resources.newState()
    return {
        pools = {
            [COMBAT_MECHANIC_FLAGS_MAGICKA] = newPool(),
            [COMBAT_MECHANIC_FLAGS_STAMINA] = newPool(),
        },
        fury = { value = 0, max = 0, gained = 0, fullMs = 0, rampages = 0, gains = {} },
        channel = nil,
        isDead = false,
        lastTickMs = 0,
        lastHitMs = 0,
    }
end

---@return ResourcesState|nil
local function activeState()
    local state = BattleScrolls.state
    return state and state.initialized and state.resources or nil
end

---@param map table<number, ResourceAmount>
---@param abilityId number
---@param amount number
---@param count number
local function addAmount(map, abilityId, amount, count)
    local entry = map[abilityId]
    if not entry then
        entry = { total = 0, count = 0 }
        map[abilityId] = entry
    end
    entry.total = entry.total + amount
    entry.count = entry.count + count
end

---@param power number Combat mechanic
---@return number
local function readRegen(power)
    return GetPlayerStat(REGEN_STATS[power], STAT_BONUS_OPTION_APPLY_BONUS) or 0
end

---Takes the bars as they are, without counting the difference
---@param r ResourcesState
local function resync(r)
    for power, pool in pairs(r.pools) do
        local value, max = GetUnitPower("player", power)
        pool.value, pool.max = value or 0, max or 0
        pool.valueBefore = pool.value
        pool.regen = readRegen(power)
        pool.cutTick = 0
        pool.isDry = pool.isDry and pool.value < pool.max * DRY_UNTIL
    end
    local fury, furyMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_WEREWOLF)
    r.fury.value, r.fury.max = fury or 0, furyMax or 0
end

function resources:OnStateInitialized()
    local r = BattleScrolls.state.resources
    resync(r)
    r.lastTickMs = GetGameTimeMilliseconds()
end

---@param pool ResourcePoolState
---@param value number
---@param max number
local function onPoolUpdate(pool, value, max)
    -- The bar reads above its maximum for a moment when a gain overshoots it
    value = math.min(value, max)
    local now = GetGameTimeMilliseconds()
    local previous = pool.value
    pool.valueBefore = now - pool.updatedMs <= PAIR_MS and math.min(pool.valueBefore, previous) or previous
    pool.updatedMs = now
    pool.value = value
    -- A new maximum rescales the bar, which is neither a gain nor a cost
    if max ~= pool.max then
        pool.max = max
        pool.valueBefore = value
        return
    end
    local change = value - previous
    if not pool.isDry then
        pool.open.change = pool.open.change + change
        if value >= max and change > 0 and change < pool.regen then
            pool.cutTick = pool.regen - change
        end
    elseif value >= max * DRY_UNTIL then
        pool.isDry = false
    end
end

---@param fury FuryState
---@param value number
---@param max number
local function onFuryUpdate(fury, value, max)
    local change = value - fury.value
    fury.value, fury.max = value, max
    if not IsPlayerInWerewolfForm() then
        return
    end
    if change > 0 then
        fury.gained = fury.gained + change
    elseif change < 0 then
        -- Only Rampage takes Fury, and it takes all of it
        fury.rampages = fury.rampages + 1
    end
end

---@param power number Combat mechanic
---@param abilityId number
---@param amount number
local function onEnergize(power, abilityId, amount)
    local r = activeState()
    if not r or amount <= 0 then
        return
    end
    if power == COMBAT_MECHANIC_FLAGS_WEREWOLF then
        addAmount(r.fury.gains, abilityId, amount, 1)
        return
    end
    local pool = r.pools[power]
    if not pool then
        return
    end
    addAmount(pool.gains, abilityId, amount, 1)
    local now = GetGameTimeMilliseconds()
    pool.energizedMs = now
    if not pool.isDry then
        -- The event reports the whole amount even at a full bar, so the room there was has to come from the bar
        local value = now - pool.updatedMs <= PAIR_MS and math.min(pool.value, pool.valueBefore) or pool.value
        pool.open.wasted = pool.open.wasted + math.max(0, amount - (pool.max - value))
    end
end

---@param power number Combat mechanic
local function onCannotPay(power)
    local r = activeState()
    local pool = r and r.pools[power]
    if not r or not pool or pool.isDry then
        return
    end
    pool.isDry = true
    pool.cutTick = 0
    pool.dryCount = pool.dryCount + 1
    pool.firstDryMs = pool.firstDryMs or GetGameTimeMilliseconds() - BattleScrolls.state.fightStartTimeMs
end

---Adds what a channel cost until now and forgets it
---@param r ResourcesState
---@param now number
local function closeChannel(r, now)
    local channel = r.channel
    if not channel then
        return
    end
    r.channel = nil
    local ticks = math.floor(math.min(now - channel.startMs, channel.durationMs) / channel.frequencyMs)
    for power, cost in pairs(channel.costs) do
        addAmount(r.pools[power].spending, channel.abilityId, cost * ticks, 0)
    end
end

---@param slot number
---@return number|nil
local function getSlotAbilityId(slot)
    -- A scribed skill's slot holds the id of its grimoire
    local id = GetSlotBoundId(slot)
    if GetSlotType(slot) == ACTION_TYPE_CRAFTED_ABILITY then
        id = GetAbilityIdForCraftedAbilityId(id)
    end
    return id and id > 0 and id or nil
end

---@param slot number
local function onSlotUsed(slot)
    local r = activeState()
    if not r or slot < FIRST_SKILL_SLOT or slot > LAST_SKILL_SLOT then
        return
    end
    local now = GetGameTimeMilliseconds()
    closeChannel(r, now)
    local abilityId = getSlotAbilityId(slot)
    if not abilityId then
        return
    end
    local tickCosts = nil
    for power, pool in pairs(r.pools) do
        local perTick = GetAbilityCostPerTick(abilityId, power) or 0
        local cost = perTick > 0 and 0 or GetSlotAbilityCost(slot, power) or 0
        if perTick > 0 then
            tickCosts = tickCosts or {}
            tickCosts[power] = perTick
        end
        if cost > 0 or perTick > 0 then
            addAmount(pool.spending, abilityId, cost, 1)
            pool.biggestCost = math.max(pool.biggestCost, cost)
        end
    end
    if tickCosts then
        local _, durationMs = GetAbilityCastInfo(abilityId, nil, "player")
        local frequencyMs = GetAbilityFrequencyMS(abilityId, "player") or 0
        if durationMs and durationMs > 0 and frequencyMs > 0 then
            r.channel = { abilityId = abilityId, startMs = now, durationMs = durationMs, frequencyMs = frequencyMs, costs = tickCosts }
        end
    end
end

---@param pool ResourcePoolState
---@param deltaMs number
---@param now number
local function advancePool(pool, deltaMs, now)
    local sums = pool.open
    local recovered = pool.regen * deltaMs / REGEN_TICK_MS
    sums.recovered = sums.recovered + recovered
    if pool.isDry then
        sums.dryMs = sums.dryMs + deltaMs
        return
    end
    sums.activeMs = sums.activeMs + deltaMs
    if pool.value >= pool.max then
        sums.fullMs = sums.fullMs + deltaMs
        sums.wasted = sums.wasted + recovered
    end
    -- A small rise to the top is a cut recovery tick unless an energize explains it, before or after
    if pool.cutTick > 0 and now - pool.updatedMs > PAIR_MS then
        if pool.updatedMs - pool.energizedMs > PAIR_MS then
            sums.wasted = sums.wasted + pool.cutTick
        end
        pool.cutTick = 0
    end
end

---@param pool ResourcePoolState
local function settle(pool)
    for key, amount in pairs(pool.open) do
        pool.settled[key] = pool.settled[key] + amount
        pool.open[key] = 0
    end
end

function resources:OnCombatTick(_calc, _bossCalc)
    local r = activeState()
    if not r then
        return
    end
    local now = GetGameTimeMilliseconds()
    local deltaMs = now - r.lastTickMs
    r.lastTickMs = now
    local isDead = IsUnitDead("player")
    if isDead or r.isDead then
        -- Death empties the bars and a resurrection fills them, which is neither a cost nor a gain
        r.isDead = isDead
        r.channel = nil
        resync(r)
        return
    end
    for power, pool in pairs(r.pools) do
        advancePool(pool, deltaMs, now)
        pool.regen = readRegen(power)
    end
    if r.fury.max > 0 and r.fury.value >= r.fury.max and IsPlayerInWerewolfForm() then
        r.fury.fullMs = r.fury.fullMs + deltaMs
    end
    -- Combat lasts a few seconds past the last hit, with the bars filling up; the fight does not
    local lastHitMs = BattleScrolls.state.lastDamageDoneMs or 0
    if lastHitMs ~= r.lastHitMs then
        r.lastHitMs = lastHitMs
        for _, pool in pairs(r.pools) do
            settle(pool)
        end
    end
end

---One bar over the fight, as stored
---@class ResourcePoolData
---@field max number
---@field change number Movement of the bar outside dry time; negative when it fell
---@field wasted number
---@field recovered number
---@field activeMs number
---@field fullMs number
---@field dryMs number
---@field dryCount number
---@field firstDryMs number|nil
---@field biggestCost number
---@field gains table<number, ResourceAmount>
---@field spending table<number, ResourceAmount>

---@class FuryData
---@field max number
---@field gained number
---@field fullMs number
---@field rampages number
---@field gains table<number, ResourceAmount>

---@class ResourcesData
---@field magicka ResourcePoolData
---@field stamina ResourcePoolData
---@field fury FuryData|nil

---@param pool ResourcePoolState
---@return ResourcePoolData
local function poolData(pool)
    local sums = pool.settled
    return {
        max = pool.max,
        change = math.floor(sums.change + 0.5),
        wasted = math.floor(sums.wasted + 0.5),
        recovered = math.floor(sums.recovered + 0.5),
        activeMs = sums.activeMs,
        fullMs = sums.fullMs,
        dryMs = sums.dryMs,
        dryCount = pool.dryCount,
        firstDryMs = pool.firstDryMs,
        biggestCost = pool.biggestCost,
        gains = pool.gains,
        spending = pool.spending,
    }
end

---@param r ResourcesState
---@return ResourcesData|nil data Nil when the fight was over before the first tick
function resources.finalize(r)
    local magicka = r.pools[COMBAT_MECHANIC_FLAGS_MAGICKA]
    if magicka.settled.activeMs + magicka.settled.dryMs == 0 then
        return nil
    end
    closeChannel(r, r.lastTickMs)
    local fury = r.fury
    return {
        magicka = poolData(magicka),
        stamina = poolData(r.pools[COMBAT_MECHANIC_FLAGS_STAMINA]),
        fury = (fury.gained > 0 or fury.rampages > 0)
            and { max = fury.max, gained = fury.gained, fullMs = fury.fullMs, rampages = fury.rampages, gains = fury.gains }
            or nil,
    }
end

-- A net over less time than this is mostly the last cast or two
local MIN_NET_MS = 60000

---@class ResourceNet
---@field perSecond number Negative when the bar falls
---@field isEven boolean The bar moved by less than one cast over the whole fight
---@field lastsMs number|nil How long a full bar lasts at this rate; nil unless it falls

---@param pool ResourcePoolData
---@return ResourceNet|nil net Nil when the fight was too short to tell
function resources.getNet(pool)
    if pool.activeMs < MIN_NET_MS then
        return nil
    end
    local total = pool.change + pool.wasted
    local perSecond = total / pool.activeMs * 1000
    local isEven = math.abs(total) < pool.biggestCost
    return {
        perSecond = perSecond,
        isEven = isEven,
        lastsMs = not isEven and perSecond < 0 and pool.max / -perSecond * 1000 or nil,
    }
end

---Registers all resource tracking event handlers
function resources:Initialize()
    BattleScrolls.state:RegisterObserver(self)
    BattleScrolls.combatTicker:registerListener(self)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Resources_Slot", EVENT_ACTION_SLOT_ABILITY_USED,
        function(_, slot) onSlotUsed(slot) end)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Resources_Energize", EVENT_COMBAT_EVENT,
        function(_, _, _, _, _, _, _, _, _, _, hitValue, powerType, _, _, _, _, abilityId)
            onEnergize(powerType, abilityId, hitValue)
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Resources_Energize", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_POWER_ENERGIZE,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)

    -- The client refuses these casts itself, before anything is sent
    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Resources_CannotPay", EVENT_COMBAT_EVENT,
        function(_, _, _, _, _, _, _, _, _, _, _, powerType)
            onCannotPay(powerType)
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Resources_CannotPay", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_INSUFFICIENT_RESOURCE,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Resources_Power", EVENT_POWER_UPDATE,
        function(_, _, _, powerType, value, max)
            local r = activeState()
            if not r or r.isDead or IsUnitDead("player") then
                return
            end
            if powerType == COMBAT_MECHANIC_FLAGS_WEREWOLF then
                onFuryUpdate(r.fury, value, max)
            elseif r.pools[powerType] then
                onPoolUpdate(r.pools[powerType], value, max)
            end
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Resources_Power", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, "player")
end
