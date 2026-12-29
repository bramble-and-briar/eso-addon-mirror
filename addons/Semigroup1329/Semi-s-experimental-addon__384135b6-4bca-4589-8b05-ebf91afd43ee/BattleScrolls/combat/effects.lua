if not BattleScrollsEnvironment.enabled then
    return
end

-- Effect tracking module for BattleScrolls
-- Self-sufficient module that handles buff/debuff tracking
-- Does NOT extend BattleScrolls.state - receives context as parameter

BattleScrolls = BattleScrolls or {}

---Tracks alive/dead state and alive time for a unit
---@class UnitAliveState
---@field aliveTimeMs number Total time unit was alive during combat
---@field lastAliveStartMs number|nil When unit became alive (nil if dead)
---@field isDead boolean Whether unit is currently dead

---@class EffectContext
---@field initialized boolean
---@field fightStartTimeMs number When combat started (for alive time calculations)
---@field effectsOnPlayer table<number, EffectStats>
---@field effectsOnBosses table<string, table<number, EffectStats>> Keyed by unitTag ("boss1", etc.)
---@field effectsOnGroup table<string, table<number, EffectStats>> Keyed by displayName ("PlayerName")
---@field activeEffects table<string, table<number, EffectInstance>> Nested: [storageKey][effectSlot] = instance
---@field lastDamageDoneMs number
---@field playerAliveState UnitAliveState|nil Tracks player alive/dead state
---@field unitAliveState table<string, UnitAliveState> Keyed by unitTag (bosses) or displayName (group)
---@field bossNames table<string, string> Maps unitTag to boss name (captured proactively)
---@field bossesByTag table<string, BossData>
---@field bossesByUnitId table<number, BossData>
---@field enemies table<number, TrackedEnemy|boolean> Enemies without a boss tag, by unitId; false once known to be a plain one or dead
---@field enemyStats table<string, table<number, EffectStats>> Their effects while they live, keyed by TrackedEnemy.key
---@field plainEnemyNames table<string, boolean> Names seen on a plain enemy

---An enemy without a boss tag. Its effects are kept from the first debuff on, and dropped unless it turns
---out to be an elite or a target dummy
---@class TrackedEnemy
---@field key string Key in activeEffects and enemyStats
---@field name string
---@field sinceMs number When it was first seen
---@field isShown boolean Whether it is an elite or a target dummy

---@class BattleScrollsEffects
local effects = {}

BattleScrolls.effects = effects

-- ============================================================================
-- Instance Recycling Pool
-- ============================================================================

---@type EffectInstance[]
local recyclingInstances = {}
local RECYCLING_POOL_LIMIT = 100

---Recycles an EffectInstance back to the pool
---@param instance EffectInstance
local function recycleInstance(instance)
    if #recyclingInstances < RECYCLING_POOL_LIMIT then
        table.insert(recyclingInstances, instance)
    end
end

---Gets a recycled instance or creates a new hstructure
---@return EffectInstance
local function getRecycledInstance()
    return table.remove(recyclingInstances) or BattleScrolls.structures.newEffectInstance(0, 0, 0, false, "", nil, nil)
end

-- ============================================================================
-- Pre-computed Constants (avoid string allocations in hot paths)
-- ============================================================================

-- Pattern strings for unit tag matching
---@type string
local PATTERN_BOSS = "^boss"
---@type string
local PATTERN_GROUP = "^group"

-- Local alias to constants (performance)
local BOSS_TAGS = BattleScrolls.constants.BOSS_TAGS

local effectSources = BattleScrolls.effectSources
local PLAYER_KEY = effectSources.PLAYER_KEY

-- The client keeps the merged Major/Minor entries in these slots. Hidden effects have no slot in the
-- client; here they get their negated ability ID
local FIRST_MERGED_SLOT, LAST_MERGED_SLOT = 9, 73

-- In place of a unitTag for enemies that have none
local NO_TAG = ""

-- Copies that overlap for less than this are one replacing the other
local COPY_OVERLAP_MS = 50

-- ============================================================================
-- Reconciliation Table Pooling (avoid allocations in periodic reconciliation)
-- ============================================================================

---@class BuffInfo
---@field abilityId number
---@field slot number
---@field beginTime number
---@field stackCount number
---@field effectType number
---@field appliedByPlayer boolean

-- Pooled tables for reconcileEffects - reused across calls
---@type table<number, BuffInfo>
local reconCurrentEffects = {}       -- Map effectSlot -> buffInfo
---@type table<number, boolean>
local reconTrackedKeys = {}          -- Set of tracked effectSlots
---@type BuffInfo[]
local reconBuffInfoPool = {}         -- Pool of reusable buff info tables
---@type number
local reconBuffInfoCount = 0         -- Current number of buff info tables in use

---Gets a buff info table from pool or creates new one
---@return BuffInfo
local function acquireBuffInfo()
    reconBuffInfoCount = reconBuffInfoCount + 1
    local info = reconBuffInfoPool[reconBuffInfoCount]
    if not info then
        info = {}
        reconBuffInfoPool[reconBuffInfoCount] = info
    end
    return info
end

---Clears all pooled reconciliation tables for reuse
local function clearReconTables()
    -- Clear the currentEffects map
    for k in pairs(reconCurrentEffects) do
        reconCurrentEffects[k] = nil
    end
    -- Clear the tracked keys set
    for k in pairs(reconTrackedKeys) do
        reconTrackedKeys[k] = nil
    end
    BattleScrolls.gc:RequestGC()
    -- Reset buff info counter (tables stay in pool for reuse)
    reconBuffInfoCount = 0
end

-- ============================================================================
-- Factory Functions
-- ============================================================================

---Creates a new EffectInstance for tracking active effects
---@param abilityId number
---@param effectType number
---@param stackCount number
---@param appliedByPlayer boolean
---@param unitTag string
---@param storageKey string|nil Key in storage table (unitTag for bosses, displayName for group, nil for player)
---@param beginTime number|nil ESO effect begin time (used to detect reapplications on UPDATED)
---@return EffectInstance
function effects.newInstance(abilityId, effectType, stackCount, appliedByPlayer, unitTag, storageKey, beginTime)
    local instance = getRecycledInstance()
    instance.abilityId = abilityId
    instance.effectType = effectType
    instance.startTimeMs = GetGameTimeMilliseconds()
    instance.stackCount = stackCount
    instance.maxStacksStartMs = nil  -- Will be set if stackCount > 1
    instance.currentMaxStacks = stackCount
    instance.appliedByPlayer = appliedByPlayer
    instance.unitTag = unitTag
    instance.storageKey = storageKey  -- Key for storage lookup (unitTag for bosses, displayName for group)
    instance.beginTime = beginTime  -- ESO's begin time, used to detect reapplications on UPDATED
    instance.resumed = false  -- Read from the list on FADED, before any event of its own arrived
    return instance
end


-- ============================================================================
-- Helper Functions
-- ============================================================================

---Gets or creates the slot table for a storage key in activeEffects
---@param activeEffects table<string, table<number, EffectInstance>>
---@param storageKey string
---@return table<number, EffectInstance>
local function getOrCreateSlots(activeEffects, storageKey)
    local slots = activeEffects[storageKey]
    if not slots then
        slots = {}
        activeEffects[storageKey] = slots
    end
    return slots
end

---Gets displayName for a group unit tag
---@param unitTag string
---@return string displayName
local function getGroupDisplayName(unitTag)
    local displayName = BattleScrolls.utils.GetUndecoratedDisplayName(unitTag)
    if not displayName or displayName == "" then
        displayName = zo_strformat(SI_UNIT_NAME, GetRawUnitName(unitTag))
    end
    return displayName
end

effects.getGroupDisplayName = getGroupDisplayName

---Gets the storage key for a unit and captures boss name if needed
---@param ctx EffectContext
---@param unitTag string
---@return string storageKey
---@return boolean isBoss
local function getUnitStorageKey(ctx, unitTag)
    if unitTag:find(PATTERN_BOSS) then
        if not ctx.bossNames[unitTag] then
            local name = GetRawUnitName(unitTag)
            if name ~= "" and not IsUnitDead(unitTag) then
                ctx.bossNames[unitTag] = name
            end
        end
        return unitTag, true
    else
        return getGroupDisplayName(unitTag), false
    end
end

---Finalizes effect stats when an effect duration ends (FADED, death, or combat end)
---Updates total and player-attributed active time, max stacks time, and retroactive correction timestamps.
---@param stats EffectStats
---@param instance EffectInstance
---@param endTimeMs number
local function finalizeStatsWithAttribution(stats, instance, endTimeMs)
    local duration = endTimeMs - instance.startTimeMs
    if duration <= 0 then return end

    stats.totalActiveTimeMs = stats.totalActiveTimeMs + duration
    if endTimeMs > stats.lastFinalizedMs then
        stats.lastFinalizedMs = endTimeMs
    end

    local isAtMaxStacks = instance.maxStacksStartMs and instance.currentMaxStacks > 1 and instance.currentMaxStacks >= stats.maxStacks
    if isAtMaxStacks then
        local maxStacksDuration = endTimeMs - instance.maxStacksStartMs
        if maxStacksDuration > 0 then
            stats.timeAtMaxStacksMs = stats.timeAtMaxStacksMs + maxStacksDuration
            if endTimeMs > stats.lastFinalizedMaxStacksMs then
                stats.lastFinalizedMaxStacksMs = endTimeMs
            end
        end
    end

    if instance.appliedByPlayer then
        stats.playerActiveTimeMs = stats.playerActiveTimeMs + duration
        if endTimeMs > stats.lastFinalizedPlayerMs then
            stats.lastFinalizedPlayerMs = endTimeMs
        end

        if isAtMaxStacks then
            local maxStacksDuration = endTimeMs - instance.maxStacksStartMs
            if maxStacksDuration > 0 then
                stats.playerTimeAtMaxStacksMs = stats.playerTimeAtMaxStacksMs + maxStacksDuration
                if endTimeMs > stats.lastFinalizedPlayerMaxStacksMs then
                    stats.lastFinalizedPlayerMaxStacksMs = endTimeMs
                end
            end
        end
    end
end

---Takes back time booked after the fight's end: a stat may have been finalized mid-combat with a timestamp
---after it (e.g., an effect faded after the last damage event). This is an approximation - if an effect was
---both gained and faded entirely after the end, we may slightly over-correct.
---@param stats EffectStats
---@param endTimeMs number
local function trimToEnd(stats, endTimeMs)
    local excess = stats.lastFinalizedMs - endTimeMs
    if excess > 0 then
        stats.totalActiveTimeMs = zo_max(0, stats.totalActiveTimeMs - excess)
        stats.lastFinalizedMs = endTimeMs
    end
    local playerExcess = stats.lastFinalizedPlayerMs - endTimeMs
    if playerExcess > 0 then
        stats.playerActiveTimeMs = zo_max(0, stats.playerActiveTimeMs - playerExcess)
        stats.lastFinalizedPlayerMs = endTimeMs
    end
    local maxStacksExcess = stats.lastFinalizedMaxStacksMs - endTimeMs
    if maxStacksExcess > 0 then
        stats.timeAtMaxStacksMs = zo_max(0, stats.timeAtMaxStacksMs - maxStacksExcess)
        stats.lastFinalizedMaxStacksMs = endTimeMs
    end
    local playerMaxStacksExcess = stats.lastFinalizedPlayerMaxStacksMs - endTimeMs
    if playerMaxStacksExcess > 0 then
        stats.playerTimeAtMaxStacksMs = zo_max(0, stats.playerTimeAtMaxStacksMs - playerMaxStacksExcess)
        stats.lastFinalizedPlayerMaxStacksMs = endTimeMs
    end
end

---Counts current active instances of an ability for a storage key
---@param ctx EffectContext
---@param storageKey string "player" for player effects, unitTag for bosses, displayName for group
---@param abilityId number
---@return number count Number of active instances
local function countActiveInstances(ctx, storageKey, abilityId)
    local slots = ctx.activeEffects[storageKey]
    if not slots then return 0 end

    local count = 0
    for _, instance in pairs(slots) do
        if instance.abilityId == abilityId then
            count = count + 1
        end
    end
    return count
end

---Counts how many copies of an ability the game lists on a unit right now
---@param unitTag string
---@param abilityId number
---@return number count
local function countListedInstances(unitTag, abilityId)
    local count = 0
    for i = 1, GetNumBuffs(unitTag) do
        local _, _, _, _, _, _, _, _, _, _, listedId = GetUnitBuffInfo(unitTag, i)
        if listedId == abilityId then
            count = count + 1
        end
    end
    return count
end

---@type table<number, number>
local copiesByAbility = {}

---Updates peak concurrent instances where the game has no list to ask: enemies without a tag. Call BEFORE
---instances are closed. A copy that has only just started is replacing the one that ends.
---@param stats table<number, EffectStats>
---@param slots table<number, EffectInstance>
---@param nowMs number
local function settlePeaks(stats, slots, nowMs)
    ZO_ClearTable(copiesByAbility)
    for _, instance in pairs(slots) do
        if nowMs - instance.startTimeMs >= COPY_OVERLAP_MS then
            local count = (copiesByAbility[instance.abilityId] or 0) + 1
            copiesByAbility[instance.abilityId] = count
            local abilityStats = stats[instance.abilityId]
            if abilityStats and count > abilityStats.peakConcurrentInstances then
                abilityStats.peakConcurrentInstances = count
            end
        end
    end
end

---Updates peak concurrent instances if current count is higher
---Call AFTER adding the new instance to activeEffects
---@param ctx EffectContext
---@param stats EffectStats
---@param storageKey string
---@param abilityId number
---@param unitTag string Unit tag to read the game's list from (e.g., "player", "boss1", "group3"), NO_TAG for none
local function updatePeakConcurrentInstances(ctx, stats, storageKey, abilityId, unitTag)
    if unitTag == NO_TAG then return end -- settlePeaks does it
    local currentCount = countActiveInstances(ctx, storageKey, abilityId)
    if currentCount <= stats.peakConcurrentInstances then return end

    -- A GAINED can arrive before the FADED of the copy it replaces, so above 1 the game's list has the last word
    if currentCount > 1 then
        currentCount = zo_min(currentCount, countListedInstances(unitTag, abilityId))
    end

    if currentCount > stats.peakConcurrentInstances then
        stats.peakConcurrentInstances = currentCount
    end
end

---Updates stats on GAINED: increments applications and updates maxStacks
---@param stats EffectStats
---@param stackCount number
---@param appliedByPlayer boolean
local function updateStatsOnGained(stats, stackCount, appliedByPlayer)
    stats.applications = stats.applications + 1
    if stackCount > stats.maxStacks then
        stats.maxStacks = stackCount
        stats.timeAtMaxStacksMs = 0
    end
    if appliedByPlayer then
        stats.playerApplications = stats.playerApplications + 1
    end
end

---Handles reapplication detection and max stacks updates on UPDATED
---@param stats EffectStats
---@param instance EffectInstance
---@param stackCount number
---@param appliedByPlayer boolean
---@param beginTime number
---@param nowMs number
local function updateStatsOnUpdated(stats, instance, stackCount, appliedByPlayer, beginTime, nowMs)
    -- Check if this is a reapplication (beginTime changed)
    if instance.beginTime < beginTime then
        stats.applications = stats.applications + 1
        -- A merged Major/Minor keeps naming the player as its source after the player's own one has ended
        if appliedByPlayer and instance.appliedByPlayer then
            stats.playerApplications = stats.playerApplications + 1
        end
        instance.beginTime = beginTime
    end

    -- Update max stacks tracking
    if stackCount > instance.currentMaxStacks then
        -- Reached new max stacks
        instance.currentMaxStacks = stackCount
        if stackCount > stats.maxStacks then
            stats.maxStacks = stackCount
            stats.timeAtMaxStacksMs = 0
        end
        instance.maxStacksStartMs = nowMs
    elseif stackCount < instance.currentMaxStacks and instance.maxStacksStartMs then
        -- Dropped below max stacks, finalize max stacks time
        local maxStacksDuration = nowMs - instance.maxStacksStartMs
        if instance.currentMaxStacks >= stats.maxStacks then
            stats.timeAtMaxStacksMs = stats.timeAtMaxStacksMs + maxStacksDuration
            if nowMs > stats.lastFinalizedMaxStacksMs then
                stats.lastFinalizedMaxStacksMs = nowMs
            end
            if instance.appliedByPlayer then
                stats.playerTimeAtMaxStacksMs = stats.playerTimeAtMaxStacksMs + maxStacksDuration
                if nowMs > stats.lastFinalizedPlayerMaxStacksMs then
                    stats.lastFinalizedPlayerMaxStacksMs = nowMs
                end
            end
        end
        instance.maxStacksStartMs = nil
    elseif stackCount == instance.currentMaxStacks and not instance.maxStacksStartMs then
        -- Returned to max stacks, resume tracking
        instance.maxStacksStartMs = nowMs
    end

    instance.stackCount = stackCount
end

---Ensures a unit has alive state initialized, starting from now (when we first discover the unit)
---@param ctx EffectContext
---@param key string unitTag for bosses, displayName for group members
---@param startAlive boolean|nil Whether to start alive (default true)
local function ensureUnitAliveState(ctx, key, startAlive)
    if not ctx.unitAliveState[key] then
        ctx.unitAliveState[key] = BattleScrolls.structures.newUnitAliveState(startAlive ~= false, GetGameTimeMilliseconds())
    end
end

---Finalizes alive time for a unit (call when unit dies or combat ends)
---@param aliveState UnitAliveState
---@param endTimeMs number
local function finalizeUnitAliveTime(aliveState, endTimeMs)
    if aliveState.lastAliveStartMs then
        local elapsed = endTimeMs - aliveState.lastAliveStartMs
        if elapsed > 0 then
            aliveState.aliveTimeMs = aliveState.aliveTimeMs + elapsed
        end
        aliveState.lastAliveStartMs = nil
    end
end

---Finalizes all active effects for a specific unit (used when unit dies)
---@param ctx EffectContext
---@param storageKey string The key in storage (unitTag for bosses, displayName for group)
---@param storage table<string, table<number, EffectStats>> The storage table (effectsOnBosses or effectsOnGroup)
---@param endTimeMs number
local function finalizeEffectsForUnit(ctx, storageKey, storage, endTimeMs)
    local slots = ctx.activeEffects[storageKey]
    if not slots then return end

    if storage == ctx.enemyStats then settlePeaks(storage[storageKey], slots, endTimeMs) end
    for effectSlot, instance in pairs(slots) do
        if storage[storageKey] and storage[storageKey][instance.abilityId] then
            finalizeStatsWithAttribution(storage[storageKey][instance.abilityId], instance, endTimeMs)
        end
        recycleInstance(instance)
        slots[effectSlot] = nil
    end
end

---Whether a listed effect is the player's. For a merged Major/Minor the client can be wrong once two players
---have had a source of it, so what the combat events said about his own sources goes first
---@param storageKey string "player", unitTag for bosses, displayName for group
---@param effectSlot number
---@param abilityId number
---@param castByPlayer boolean
---@return boolean
local function isPlayersOwn(storageKey, effectSlot, abilityId, castByPlayer)
    if effectSlot > LAST_MERGED_SLOT then return castByPlayer end
    local unitKey = effectSources.GetUnitKey(storageKey)
    local isOwn = unitKey and effectSources.HasOwnSource(unitKey, effectSources.GetBuffType(abilityId))
    if isOwn == nil then return castByPlayer end
    return isOwn
end

---Backfills effects for a unit tag (used when unit becomes alive or combat starts)
---@param ctx EffectContext
---@param unitTag string
---@param storage table<number, EffectStats> Storage table for stats (effectsOnPlayer or storage[storageKey])
---@param effectTypeFilter number|nil Filter by effect type (nil = track all)
---@param storageKey string|nil Storage key for instance (unitTag for bosses, displayName for group, nil for player)
local function backfillEffectsForUnitTag(ctx, unitTag, storage, effectTypeFilter, storageKey)
    local nowMs = GetGameTimeMilliseconds()
    local slotsKey = storageKey or "player"

    for i = 1, GetNumBuffs(unitTag) do
        local _, beginTime, _, buffSlot, stackCount, _,
              _, effectType, _, _,
              abilityId, _, castByPlayer = GetUnitBuffInfo(unitTag, i)

        if abilityId and abilityId > 0 and (not effectTypeFilter or effectType == effectTypeFilter) then
            castByPlayer = isPlayersOwn(slotsKey, buffSlot, abilityId, castByPlayer)

            -- Initialize stats if first time seeing this effect
            if not storage[abilityId] then
                storage[abilityId] = BattleScrolls.structures.newEffectStats(abilityId, effectType)
            end

            local stats = storage[abilityId]
            stats.applications = stats.applications + 1
            if (stackCount or 0) > stats.maxStacks then
                stats.maxStacks = stackCount or 0
            end
            if castByPlayer then
                stats.playerApplications = stats.playerApplications + 1
            end

            -- Track as active (use beginTime from GetUnitBuffInfo for reapplication detection)
            -- Use storageKey for the active effect key to ensure stability across unitTag changes
            local instance = effects.newInstance(abilityId, effectType, stackCount or 0, castByPlayer, unitTag, storageKey, beginTime)
            if (stackCount or 0) > 1 then
                instance.maxStacksStartMs = nowMs
            end
            getOrCreateSlots(ctx.activeEffects, slotsKey)[buffSlot] = instance

            -- Update peak concurrent instances (after adding to activeEffects)
            updatePeakConcurrentInstances(ctx, stats, slotsKey, abilityId, unitTag)
        end
    end
end

---The client reports FADED for a merged Major/Minor when the player's own source ends, even while somebody
---else's keeps the effect up. The unit's list then still has it. An enemy without a tag has no list, so there
---the effect stays closed until its next UPDATED.
local function resumeIfStillListed(ctx, unitTag, slotsKey, storageKey, effectSlot, abilityId, countedBeginTime)
    if effectSlot > LAST_MERGED_SLOT then return end
    for i = 1, GetNumBuffs(unitTag) do
        local _, beginTime, _, buffSlot, stackCount, _, _, effectType, _, _, id, _, castByPlayer = GetUnitBuffInfo(unitTag, i)
        if buffSlot == effectSlot and id == abilityId then
            local instance = effects.newInstance(id, effectType, stackCount or 0,
                isPlayersOwn(slotsKey, effectSlot, id, castByPlayer), unitTag, storageKey, beginTime)
            -- Same begin time as the instance just closed: a refresh has already counted it
            instance.resumed = beginTime ~= countedBeginTime
            getOrCreateSlots(ctx.activeEffects, slotsKey)[effectSlot] = instance
            return
        end
    end
    local unitKey = effectSources.GetUnitKey(slotsKey)
    if unitKey then effectSources.ForgetSources(unitKey, effectSources.GetBuffType(abilityId)) end
end

---Books the time so far under the old owner and goes on under the new one
---@param stats EffectStats
---@param instance EffectInstance
---@param appliedByPlayer boolean
local function setAppliedByPlayer(stats, instance, appliedByPlayer)
    if instance.appliedByPlayer == appliedByPlayer then return end
    local nowMs = GetGameTimeMilliseconds()
    finalizeStatsWithAttribution(stats, instance, nowMs)
    instance.startTimeMs = nowMs
    if instance.maxStacksStartMs then instance.maxStacksStartMs = nowMs end
    instance.appliedByPlayer = appliedByPlayer
    if appliedByPlayer then stats.playerApplications = stats.playerApplications + 1 end
end

---Handles GAINED/FADED/UPDATED for unit effects (boss or group)
---@param ctx EffectContext
---@param storage table<string, table<number, EffectStats>> The storage table (effectsOnBosses, effectsOnGroup or enemyStats)
---@param storageKey string Key in storage (unitTag for bosses, displayName for group, TrackedEnemy.key)
---@param effectSlot number The effect slot number
---@param unitTag string NO_TAG for an enemy without one
---@param changeType number
---@param abilityId number
---@param effectType number
---@param stackCount number
---@param appliedByPlayer boolean
---@param beginTime number
local function handleUnitEffectChange(ctx, storage, storageKey, effectSlot, unitTag, changeType, abilityId, effectType, stackCount, appliedByPlayer, beginTime)
    local slots = ctx.activeEffects[storageKey]

    if changeType == EFFECT_RESULT_GAINED then
        -- Ensure nested table exists
        if not storage[storageKey] then
            storage[storageKey] = {}
        end

        -- Initialize stats if first time seeing this effect
        if not storage[storageKey][abilityId] then
            storage[storageKey][abilityId] = BattleScrolls.structures.newEffectStats(abilityId, effectType)
        end

        -- Finalize old instance if exists (rapid reapplication case)
        local existingInstance = slots and slots[effectSlot]

        if existingInstance and existingInstance.beginTime >= beginTime then
            -- Ignore duplicate GAINED with same or older beginTime
            if existingInstance.resumed then
                existingInstance.resumed = false
                existingInstance.appliedByPlayer = appliedByPlayer
                updateStatsOnGained(storage[storageKey][abilityId], stackCount, appliedByPlayer)
            else
                -- The client sends a second GAINED when the player's own source joins somebody else's
                setAppliedByPlayer(storage[storageKey][abilityId], existingInstance, appliedByPlayer or existingInstance.appliedByPlayer)
            end
            return
        end

        updateStatsOnGained(storage[storageKey][abilityId], stackCount, appliedByPlayer)

        if existingInstance then
            local existingKey = existingInstance.storageKey or storageKey
            if storage[existingKey] and storage[existingKey][existingInstance.abilityId] then
                finalizeStatsWithAttribution(storage[existingKey][existingInstance.abilityId], existingInstance, GetGameTimeMilliseconds())
            end
            recycleInstance(existingInstance)
        end

        -- Track active instance
        local instance = effects.newInstance(abilityId, effectType, stackCount, appliedByPlayer, unitTag, storageKey, beginTime)
        if stackCount > 1 then
            instance.maxStacksStartMs = instance.startTimeMs
        end
        getOrCreateSlots(ctx.activeEffects, storageKey)[effectSlot] = instance

        -- Update peak concurrent instances (after adding to activeEffects)
        updatePeakConcurrentInstances(ctx, storage[storageKey][abilityId], storageKey, abilityId, unitTag)

    elseif changeType == EFFECT_RESULT_FADED then
        local instance = slots and slots[effectSlot]
        local countedBeginTime = instance and instance.beginTime
        if instance then
            if unitTag == NO_TAG then settlePeaks(storage[storageKey], slots, GetGameTimeMilliseconds()) end
            local instanceKey = instance.storageKey or storageKey
            if storage[instanceKey] and storage[instanceKey][instance.abilityId] then
                finalizeStatsWithAttribution(storage[instanceKey][instance.abilityId], instance, GetGameTimeMilliseconds())
            end
            recycleInstance(instance)
        end
        if slots then slots[effectSlot] = nil end
        if instance then resumeIfStillListed(ctx, unitTag, storageKey, storageKey, effectSlot, abilityId, countedBeginTime) end

    elseif changeType == EFFECT_RESULT_UPDATED then
        local instance = slots and slots[effectSlot]
        if instance then
            instance.resumed = false
            local instanceKey = instance.storageKey or storageKey
            if storage[instanceKey] and storage[instanceKey][instance.abilityId] then
                updateStatsOnUpdated(storage[instanceKey][instance.abilityId], instance, stackCount, appliedByPlayer, beginTime, GetGameTimeMilliseconds())
            end
        elseif unitTag == NO_TAG then
            -- An effect from before the enemy was tracked, or a merged one that outlived the player's source
            if not storage[storageKey][abilityId] then
                storage[storageKey][abilityId] = BattleScrolls.structures.newEffectStats(abilityId, effectType)
            end
            local stats = storage[storageKey][abilityId]
            stats.maxStacks = zo_max(stats.maxStacks, stackCount)
            instance = effects.newInstance(abilityId, effectType, stackCount,
                isPlayersOwn(storageKey, effectSlot, abilityId, appliedByPlayer and effectSlot > LAST_MERGED_SLOT), unitTag, storageKey, beginTime)
            if stackCount > 1 then
                instance.maxStacksStartMs = instance.startTimeMs
            end
            getOrCreateSlots(ctx.activeEffects, storageKey)[effectSlot] = instance
        end
    end
end

-- ============================================================================
-- Hidden Effects And The Player's Own Sources (from effect_sources.lua)
-- ============================================================================

---@param ctx EffectContext
---@param storageKey string
---@return UnitAliveState|nil
local function getAliveState(ctx, storageKey)
    if storageKey == "player" then return ctx.playerAliveState end
    return ctx.unitAliveState[storageKey]
end

---@param storage table<string, table<number, EffectStats>>
---@param storageKey string
---@return table<number, EffectStats>
local function getOrCreateStats(storage, storageKey)
    local stats = storage[storageKey]
    if not stats then
        stats = {}
        storage[storageKey] = stats
    end
    return stats
end

---Finds where the effects of a unit from a combat event are kept
---@param ctx EffectContext
---@param unitKey number unitId, or PLAYER_KEY
---@return string|nil storageKey nil if the unit is not tracked, or not known yet
---@return table<number, EffectStats>|nil stats nil too while nothing was recorded on the unit
---@return string|nil kind "player", "boss", "group" or "enemy", as effects.isTracked takes it
local function findTrackedUnit(ctx, unitKey)
    if unitKey == PLAYER_KEY then return "player", ctx.effectsOnPlayer, "player" end

    local bossData = ctx.bossesByUnitId[unitKey]
    if bossData and ctx.bossesByTag[bossData.unitTag] == bossData then
        return bossData.unitTag, ctx.effectsOnBosses[bossData.unitTag], "boss"
    end

    local member = effectSources.GetMember(unitKey)
    if member then return member, ctx.effectsOnGroup[member], "group" end

    local enemy = ctx.enemies[unitKey]
    if enemy then return enemy.key, ctx.enemyStats[enemy.key], "enemy" end
end

---Brings the instance of a hidden effect in line with what the combat events said
---@param ctx EffectContext
---@param unitKey number
---@param abilityId number
---@param isRunning boolean|nil Whether it may have started earlier: the unit has only just been found or revived
function effects.syncHidden(ctx, unitKey, abilityId, isRunning)
    if not ctx.initialized then return end
    local storageKey, stats, kind = findTrackedUnit(ctx, unitKey)
    if not storageKey then return end
    local effectType = effectSources.HIDDEN_EFFECTS[abilityId]
    if not effects.isTracked(kind, effectType) then return end
    local aliveState = getAliveState(ctx, storageKey)
    if aliveState and aliveState.isDead then return end

    local nowMs = GetGameTimeMilliseconds()
    local hidden = effectSources.GetHidden(abilityId, unitKey)
    local slots = getOrCreateSlots(ctx.activeEffects, storageKey)
    local instance = slots[-abilityId]

    if instance and hidden then
        local wasOwn = instance.appliedByPlayer
        setAppliedByPlayer(stats[abilityId], instance, hidden.isOwn)
        updateStatsOnUpdated(stats[abilityId], instance, 1, wasOwn, hidden.appliedMs, nowMs)
    elseif instance then
        finalizeStatsWithAttribution(stats[abilityId], instance, nowMs)
        recycleInstance(instance)
        slots[-abilityId] = nil
    elseif hidden then
        stats = stats or getOrCreateStats(kind == "boss" and ctx.effectsOnBosses or ctx.effectsOnGroup, storageKey)
        if not stats[abilityId] then
            stats[abilityId] = BattleScrolls.structures.newEffectStats(abilityId, effectType)
        end
        updateStatsOnGained(stats[abilityId], 1, hidden.isOwn)
        instance = effects.newInstance(abilityId, effectType, 1, hidden.isOwn, NO_TAG, storageKey, hidden.appliedMs)
        if isRunning then
            instance.startTimeMs = zo_max(hidden.sinceMs, aliveState and aliveState.lastAliveStartMs or nowMs)
        end
        slots[-abilityId] = instance
    end
end

---@param ctx EffectContext
---@param storageKey string
local function syncAllHidden(ctx, storageKey)
    local unitKey = effectSources.GetUnitKey(storageKey)
    if not unitKey then return end
    for abilityId in pairs(effectSources.HIDDEN_EFFECTS) do
        effects.syncHidden(ctx, unitKey, abilityId, true)
    end
end

---Moves a visible Major/Minor to or from the player when his own source of it starts or ends
---@param ctx EffectContext
---@param unitKey number
---@param buffType number
function effects.syncOwnSource(ctx, unitKey, buffType)
    if not ctx.initialized then return end
    local storageKey, stats = findTrackedUnit(ctx, unitKey)
    local slots = storageKey and ctx.activeEffects[storageKey]
    if not slots then return end
    for effectSlot = FIRST_MERGED_SLOT, LAST_MERGED_SLOT do
        local instance = slots[effectSlot]
        if instance and effectSources.GetBuffType(instance.abilityId) == buffType then
            setAppliedByPlayer(stats[instance.abilityId], instance, effectSources.HasOwnSource(unitKey, buffType) == true)
            return
        end
    end
end

---Ends the hidden effects of a unit whose effects will not be reported as ended
---@param ctx EffectContext
---@param unitKey number
function effects.forgetSources(ctx, unitKey)
    effectSources.ForgetUnit(unitKey)
    for abilityId in pairs(effectSources.HIDDEN_EFFECTS) do
        effects.syncHidden(ctx, unitKey, abilityId)
    end
end

---Connects a boss tag or group member to the unitId in its effect events, which combat events use as well
---@param ctx EffectContext
---@param storageKey string unitTag for bosses, displayName for group
---@param unitId number
---@param isMember boolean
function effects.linkUnit(ctx, storageKey, unitId, isMember)
    local previousId = effectSources.GetUnitKey(storageKey)
    if previousId == unitId then return end
    -- A boss that had the tag before can still be alive
    if previousId and isMember then
        -- The unit was created anew. What ran on the old one will not be reported as ended
        BattleScrolls.groupMembers.OnUnitReplaced(storageKey, previousId)
        effects.forgetSources(ctx, previousId)
    end
    effectSources.LinkUnit(storageKey, unitId, isMember)
    if not ctx.initialized then return end

    -- It got its tag only now; from here on its effects are kept under the tag
    effects.dropEnemy(ctx, unitId)
    ctx.enemies[unitId] = nil

    -- What it already had was credited without knowing the player's own sources
    local _, stats = findTrackedUnit(ctx, unitId)
    local slots = ctx.activeEffects[storageKey]
    for effectSlot = FIRST_MERGED_SLOT, LAST_MERGED_SLOT do
        local instance = slots and slots[effectSlot]
        if instance and not instance.appliedByPlayer and isPlayersOwn(storageKey, effectSlot, instance.abilityId, false) then
            stats[instance.abilityId].playerApplications = stats[instance.abilityId].playerApplications + 1
            instance.appliedByPlayer = true
        end
    end
    syncAllHidden(ctx, storageKey)
end

-- ============================================================================
-- Boss Tag Reuse
-- ============================================================================

---Retires effect data for a boss tag that is being reused by a different boss.
---Moves effectsOnBosses, unitAliveState, and bossNames entries from unitTag
---to a retired key so the new boss starts with a clean slate.
---@param ctx EffectContext
---@param unitTag string The boss tag being reused (e.g., "boss1")
---@param retiredUnitId number|nil The old boss's unitId (if known)
function effects.retireBossTag(ctx, unitTag, retiredUnitId)
    -- Short-circuit: nothing to retire if we never captured data for this tag
    if not ctx.bossNames[unitTag] then return end

    -- Compute retired key: prefer unitId, fall back to boss name
    local retiredKey
    if retiredUnitId then
        retiredKey = unitTag .. "#" .. tostring(retiredUnitId)
    else
        retiredKey = unitTag .. "#" .. ctx.bossNames[unitTag]
    end

    -- Move effect stats
    if ctx.effectsOnBosses[unitTag] then
        ctx.effectsOnBosses[retiredKey] = ctx.effectsOnBosses[unitTag]
        ctx.effectsOnBosses[unitTag] = nil
    end

    -- Move alive state
    if ctx.unitAliveState[unitTag] then
        ctx.unitAliveState[retiredKey] = ctx.unitAliveState[unitTag]
        ctx.unitAliveState[unitTag] = nil
    end

    -- Move boss name
    ctx.bossNames[retiredKey] = ctx.bossNames[unitTag]
    ctx.bossNames[unitTag] = nil

    -- Finalize any remaining active effects under this unitTag (safety: should be empty
    -- since the old boss died, but handles edge cases)
    ctx.activeEffects[retiredKey] = ctx.activeEffects[unitTag]
    ctx.activeEffects[unitTag] = nil
    finalizeEffectsForUnit(ctx, retiredKey, ctx.effectsOnBosses, GetGameTimeMilliseconds())
    ctx.activeEffects[retiredKey] = nil
end

-- ============================================================================
-- Settings Check
-- ============================================================================

---Check if effect tracking is enabled in settings (master switch)
---@return boolean
function effects.isEnabled()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    return not (settings and settings.effectTrackingEnabled == false)
end

---Check if player buff tracking is enabled
---@return boolean
local function isPlayerBuffsEnabled()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    return not (settings and settings.trackPlayerBuffs == false)
end

---Check if player debuff tracking is enabled
---@return boolean
local function isPlayerDebuffsEnabled()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    return not (settings and settings.trackPlayerDebuffs == false)
end

---Check if tracking effects on group members is enabled (the setting is older than debuff tracking)
---@return boolean
local function isGroupEffectsEnabled()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    return not (settings and settings.trackGroupBuffs == false)
end

---Check if tracking effects on bosses is enabled (the setting is older than buff tracking)
---@return boolean
local function isBossEffectsEnabled()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    return not (settings and settings.trackBossDebuffs == false)
end

---Check if tracking effects on elites and target dummies is enabled
---@return boolean
local function isEliteEffectsEnabled()
    local settings = BattleScrolls.storage and BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    return not (settings and settings.trackEliteEffects == false)
end

---Check if a player effect should be tracked based on its type
---@param effectType number BUFF_EFFECT_TYPE_BUFF or BUFF_EFFECT_TYPE_DEBUFF
---@return boolean
local function shouldTrackPlayerEffect(effectType)
    if effectType == BUFF_EFFECT_TYPE_BUFF then
        return isPlayerBuffsEnabled()
    elseif effectType == BUFF_EFFECT_TYPE_DEBUFF then
        return isPlayerDebuffsEnabled()
    end
    return true -- Track unknown types by default
end

---Whether effects of this type are tracked on this unit under the current settings
---@param unitTag string "enemy" for one without a boss tag
---@param effectType number BUFF_EFFECT_TYPE_BUFF or BUFF_EFFECT_TYPE_DEBUFF
---@return boolean
function effects.isTracked(unitTag, effectType)
    if not effects.isEnabled() then return false end
    if unitTag == "player" then return shouldTrackPlayerEffect(effectType) end
    if unitTag:find(PATTERN_BOSS) then return isBossEffectsEnabled() end
    if unitTag == "enemy" then return isEliteEffectsEnabled() end
    return isGroupEffectsEnabled()
end

-- ============================================================================
-- Effect Handlers
-- ============================================================================

---Handles effect changes on the player
---@param ctx EffectContext
---@param changeType number EFFECT_RESULT_GAINED, EFFECT_RESULT_FADED, or EFFECT_RESULT_UPDATED
---@param effectSlot number
---@param effectType number
---@param stackCount number
---@param abilityId number
---@param sourceType number
---@param beginTime number ESO effect begin time
function effects.handlePlayerEffect(ctx, changeType, effectSlot, effectType, stackCount, abilityId, sourceType, beginTime)
    if not ctx.initialized then return end
    if not effects.isEnabled() then return end
    if not shouldTrackPlayerEffect(effectType) then return end

    -- Initialize player alive state if we haven't yet
    if not ctx.playerAliveState then
        local isDead = IsUnitDead("player")
        ctx.playerAliveState = BattleScrolls.structures.newUnitAliveState(not isDead, ctx.fightStartTimeMs)
    end

    -- If player is dead, ignore ALL effect events (effects were finalized on death)
    if ctx.playerAliveState and ctx.playerAliveState.isDead then
        return
    end

    local appliedByPlayer = (sourceType == COMBAT_UNIT_TYPE_PLAYER)
    local playerSlots = ctx.activeEffects["player"]

    if changeType == EFFECT_RESULT_GAINED then
        -- Initialize stats if first time seeing this effect
        if not ctx.effectsOnPlayer[abilityId] then
            ctx.effectsOnPlayer[abilityId] = BattleScrolls.structures.newEffectStats(abilityId, effectType)
        end

        local stats = ctx.effectsOnPlayer[abilityId]
        local existingInstance = playerSlots and playerSlots[effectSlot]
        if existingInstance and existingInstance.abilityId == abilityId and existingInstance.beginTime >= beginTime then
            if existingInstance.resumed then
                existingInstance.resumed = false
                existingInstance.appliedByPlayer = appliedByPlayer
                updateStatsOnGained(stats, stackCount, appliedByPlayer)
            else
                -- The client sends a second GAINED when the player's own source joins somebody else's
                setAppliedByPlayer(stats, existingInstance, appliedByPlayer or existingInstance.appliedByPlayer)
            end
            return
        end
        updateStatsOnGained(stats, stackCount, appliedByPlayer)

        -- Finalize old instance if exists (rapid reapplication case)
        if existingInstance then
            if ctx.effectsOnPlayer[existingInstance.abilityId] then
                finalizeStatsWithAttribution(ctx.effectsOnPlayer[existingInstance.abilityId], existingInstance, GetGameTimeMilliseconds())
            end
            recycleInstance(existingInstance)
        end

        -- Track active instance (nil storageKey for player - not nested)
        local instance = effects.newInstance(abilityId, effectType, stackCount, appliedByPlayer, "player", nil, beginTime)
        if stackCount > 1 then
            instance.maxStacksStartMs = instance.startTimeMs
        end
        getOrCreateSlots(ctx.activeEffects, "player")[effectSlot] = instance

        -- Update peak concurrent instances (after adding to activeEffects)
        updatePeakConcurrentInstances(ctx, stats, "player", abilityId, "player")

    elseif changeType == EFFECT_RESULT_FADED then
        local instance = playerSlots and playerSlots[effectSlot]
        local countedBeginTime = instance and instance.beginTime
        if instance then
            if ctx.effectsOnPlayer[instance.abilityId] then
                finalizeStatsWithAttribution(ctx.effectsOnPlayer[instance.abilityId], instance, GetGameTimeMilliseconds())
            end
            recycleInstance(instance)
        end
        if playerSlots then playerSlots[effectSlot] = nil end
        if instance then resumeIfStillListed(ctx, "player", "player", nil, effectSlot, abilityId, countedBeginTime) end

    elseif changeType == EFFECT_RESULT_UPDATED then
        local instance = playerSlots and playerSlots[effectSlot]
        if instance and ctx.effectsOnPlayer[instance.abilityId] then
            instance.resumed = false
            updateStatsOnUpdated(ctx.effectsOnPlayer[instance.abilityId], instance, stackCount, appliedByPlayer, beginTime, GetGameTimeMilliseconds())
        end
    else
        -- Unexpected change type (e.g., EFFECT_RESULT_FULL_REFRESH) → do a full refresh
        -- BattleScrolls.log.Info(function()
        --     return string.format("[REFRESH] Player unexpected changeType=%d, triggering full refresh", changeType)
        -- end)
        effects.handlePlayerFullRefresh(ctx)
    end
end

---Handles effect changes on bosses
---@param ctx EffectContext
---@param changeType number EFFECT_RESULT_GAINED, EFFECT_RESULT_FADED, or EFFECT_RESULT_UPDATED
---@param effectSlot number
---@param unitTag string
---@param effectType number
---@param stackCount number
---@param abilityId number
---@param unitId number
---@param sourceType number
---@param beginTime number ESO effect begin time
function effects.handleBossEffect(ctx, changeType, effectSlot, unitTag, effectType, stackCount, abilityId, unitId, sourceType, beginTime)
    if not ctx.initialized then return end
    if not effects.isEnabled() then return end
    if not isBossEffectsEnabled() then return end

    -- Capture boss name and initialize alive state
    if not ctx.bossNames[unitTag] then
        ctx.bossNames[unitTag] = GetRawUnitName(unitTag)
    end
    if not ctx.unitAliveState[unitTag] then
        ensureUnitAliveState(ctx, unitTag, not IsUnitDead(unitTag))
    end

    -- If unit is dead, ignore ALL effect events (effects were finalized on death)
    if ctx.unitAliveState[unitTag] and ctx.unitAliveState[unitTag].isDead then
        return
    end

    -- Handle unexpected change types with full refresh
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_FADED and changeType ~= EFFECT_RESULT_UPDATED then
        -- BattleScrolls.log.Info(function()
        --     return string.format("[REFRESH] Boss %s unexpected changeType=%d, triggering full refresh", unitTag, changeType)
        -- end)
        effects.handleBossFullRefresh(ctx, unitTag)
        return
    end

    if changeType ~= EFFECT_RESULT_FADED then effects.linkUnit(ctx, unitTag, unitId, false) end

    local appliedByPlayer = (sourceType == COMBAT_UNIT_TYPE_PLAYER)

    -- Store by unitTag (e.g., "boss1")
    handleUnitEffectChange(ctx, ctx.effectsOnBosses, unitTag, effectSlot, unitTag, changeType, abilityId, effectType, stackCount, appliedByPlayer, beginTime)
end

---Handles effect changes on group members
---@param ctx EffectContext
---@param changeType number EFFECT_RESULT_GAINED, EFFECT_RESULT_FADED, or EFFECT_RESULT_UPDATED
---@param effectSlot number
---@param unitTag string
---@param effectType number
---@param stackCount number
---@param abilityId number
---@param unitId number
---@param sourceType number
---@param beginTime number
---@param _endTime number (unused)
function effects.handleGroupEffect(ctx, changeType, effectSlot, unitTag, effectType, stackCount, abilityId, unitId, sourceType, beginTime, _endTime)
    if not ctx.initialized then return end
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end
    if not effects.isEnabled() then return end
    if not isGroupEffectsEnabled() then return end

    local displayName = getGroupDisplayName(unitTag)

    -- Initialize alive state if we haven't seen this member yet
    if not ctx.unitAliveState[displayName] then
        ensureUnitAliveState(ctx, displayName, not IsUnitDead(unitTag))
    end

    -- If unit is dead, ignore ALL effect events (effects were finalized on death)
    if ctx.unitAliveState[displayName] and ctx.unitAliveState[displayName].isDead then
        return
    end

    -- Handle unexpected change types with full refresh
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_FADED and changeType ~= EFFECT_RESULT_UPDATED then
        -- BattleScrolls.log.Info(function()
        --     return string.format("[REFRESH] Group %s unexpected changeType=%d, triggering full refresh", displayName, changeType)
        -- end)
        effects.handleGroupFullRefresh(ctx, unitTag)
        return
    end

    if changeType ~= EFFECT_RESULT_FADED then effects.linkUnit(ctx, displayName, unitId, true) end

    -- Use displayName as storageKey to ensure stability across unitTag changes
    local appliedByPlayer = (sourceType == COMBAT_UNIT_TYPE_PLAYER)

    -- Store by displayName (e.g., "PlayerName")
    handleUnitEffectChange(ctx, ctx.effectsOnGroup, displayName, effectSlot, unitTag, changeType, abilityId, effectType, stackCount, appliedByPlayer, beginTime)
end

-- ============================================================================
-- Enemies Without A Boss Tag
-- ============================================================================
-- Their effect events come with an empty tag, or with "reticleover" for the one under the crosshair, and
-- with a unitId either way. Which of them are elites is known only for the one under the crosshair, so
-- everything on an unknown enemy is kept until it dies or gets looked at.

local RETICLE_TAG = "reticleover"

---@param ctx EffectContext
---@param unitId number
---@param name string
---@return TrackedEnemy
local function trackEnemy(ctx, unitId, name)
    ---@type TrackedEnemy
    local enemy = { key = "enemy#" .. unitId, name = name, sinceMs = GetGameTimeMilliseconds(), isShown = false }
    ctx.enemies[unitId] = enemy
    ctx.enemyStats[enemy.key] = {}
    effectSources.LinkUnit(enemy.key, unitId, false)
    syncAllHidden(ctx, enemy.key)
    return enemy
end

---Forgets an enemy without keeping its effects
---@param ctx EffectContext
---@param unitId number
function effects.dropEnemy(ctx, unitId)
    local enemy = ctx.enemies[unitId]
    if not enemy then return end
    finalizeEffectsForUnit(ctx, enemy.key, ctx.enemyStats, enemy.sinceMs)
    ctx.activeEffects[enemy.key] = nil
    ctx.enemyStats[enemy.key] = nil
    ctx.enemies[unitId] = false
    effectSources.UnlinkUnit(enemy.key)
end

---Adds up the same effect on two enemies of one name
---@param target EffectStats
---@param stats EffectStats
local function addStats(target, stats)
    if stats.maxStacks > target.maxStacks then
        target.maxStacks = stats.maxStacks
        target.timeAtMaxStacksMs = 0
        target.playerTimeAtMaxStacksMs = 0
    end
    if stats.maxStacks == target.maxStacks then
        target.timeAtMaxStacksMs = target.timeAtMaxStacksMs + stats.timeAtMaxStacksMs
        target.playerTimeAtMaxStacksMs = target.playerTimeAtMaxStacksMs + stats.playerTimeAtMaxStacksMs
    end
    target.totalActiveTimeMs = target.totalActiveTimeMs + stats.totalActiveTimeMs
    target.playerActiveTimeMs = target.playerActiveTimeMs + stats.playerActiveTimeMs
    target.applications = target.applications + stats.applications
    target.playerApplications = target.playerApplications + stats.playerApplications
    target.peakConcurrentInstances = zo_max(target.peakConcurrentInstances, stats.peakConcurrentInstances)
end

---Moves an enemy that is to be shown into effectsOnBosses, at its death or the end of the fight. Enemies of
---one name are kept as one: effects and alive time both add up, so the uptime is their average
---@param ctx EffectContext
---@param unitId number
---@param endTimeMs number
local function closeEnemy(ctx, unitId, endTimeMs)
    local enemy = ctx.enemies[unitId]
    if not enemy or not enemy.isShown then return end
    local stats = ctx.enemyStats[enemy.key]
    if not next(stats) then return end

    finalizeEffectsForUnit(ctx, enemy.key, ctx.enemyStats, endTimeMs)
    local key = "enemy#" .. enemy.name
    local shown = getOrCreateStats(ctx.effectsOnBosses, key)
    for abilityId, abilityStats in pairs(stats) do
        trimToEnd(abilityStats, endTimeMs)
        if shown[abilityId] then
            addStats(shown[abilityId], abilityStats)
        else
            shown[abilityId] = abilityStats
        end
    end
    ctx.bossNames[key] = enemy.name
    local aliveState = ctx.unitAliveState[key]
    if not aliveState then
        aliveState = BattleScrolls.structures.newUnitAliveState(false)
        ctx.unitAliveState[key] = aliveState
    end
    aliveState.aliveTimeMs = aliveState.aliveTimeMs + zo_max(0, endTimeMs - enemy.sinceMs)
end

---Keeps an enemy if it has the ornate health bar, drops it if it is a plain one
---@param ctx EffectContext
---@param unitId number
---@param enemy TrackedEnemy
local function applyReticleDifficulty(ctx, unitId, enemy)
    local difficulty = GetUnitDifficulty(RETICLE_TAG)
    if difficulty >= MONSTER_DIFFICULTY_NORMAL then
        enemy.isShown = true
    elseif difficulty == MONSTER_DIFFICULTY_EASY then
        ctx.plainEnemyNames[enemy.name] = true
        effects.dropEnemy(ctx, unitId)
    end
    -- MONSTER_DIFFICULTY_NONE also stands for target dummies and players, so it settles nothing
end

---Whether the enemy under the crosshair has this very effect. The event about it is a frame older than the
---crosshair, which may have moved on.
---@param effectSlot number
---@param abilityId number
---@param beginTime number
---@return boolean
local function isOnReticleUnit(effectSlot, abilityId, beginTime)
    for i = 1, GetNumBuffs(RETICLE_TAG) do
        local _, listedBegin, _, buffSlot, _, _, _, _, _, _, listedId = GetUnitBuffInfo(RETICLE_TAG, i)
        if buffSlot == effectSlot then
            return listedId == abilityId and listedBegin == beginTime
        end
    end
    return false
end

---Handles effect changes on enemies without a boss tag
---@param ctx EffectContext
---@param changeType number
---@param effectSlot number
---@param unitTag string "" or "reticleover"
---@param effectType number
---@param stackCount number
---@param abilityId number
---@param unitName string
---@param unitId number
---@param sourceType number
---@param beginTime number
function effects.handleEnemyEffect(ctx, changeType, effectSlot, unitTag, effectType, stackCount, abilityId, unitName, unitId, sourceType, beginTime)
    if not ctx.initialized then return end
    local enemy = ctx.enemies[unitId]
    if enemy == false then return end

    if not enemy then
        -- Friendly players and NPCs send these events too, but few of them ever get a debuff
        if effectType ~= BUFF_EFFECT_TYPE_DEBUFF or changeType == EFFECT_RESULT_FADED then return end
        -- Nearly every name stands for enemies of one difficulty. The one under the crosshair is judged anyway
        if ctx.plainEnemyNames[unitName] and unitTag ~= RETICLE_TAG then return end
        -- Bosses and group members have events under their own tag as well
        if findTrackedUnit(ctx, unitId) then return end
        enemy = trackEnemy(ctx, unitId, unitName)
    end

    if not enemy.isShown and unitTag == RETICLE_TAG and changeType ~= EFFECT_RESULT_FADED
        and isOnReticleUnit(effectSlot, abilityId, beginTime) then
        applyReticleDifficulty(ctx, unitId, enemy)
        if not ctx.enemies[unitId] then return end
    end

    handleUnitEffectChange(ctx, ctx.enemyStats, enemy.key, effectSlot, NO_TAG, changeType, abilityId, effectType, stackCount,
        sourceType == COMBAT_UNIT_TYPE_PLAYER, beginTime)
end

---Whether everything tracked on an enemy is on the one under the crosshair too
---@param ctx EffectContext
---@param enemy TrackedEnemy
---@return boolean
local function matchesReticleUnit(ctx, enemy)
    local slots = ctx.activeEffects[enemy.key]
    if not slots then return false end
    local tracked = 0
    for effectSlot, instance in pairs(slots) do
        if effectSlot > 0 then
            if not isOnReticleUnit(effectSlot, instance.abilityId, instance.beginTime) then return false end
            tracked = tracked + 1
        end
    end
    return tracked > 0
end

---Looks at a newly targeted enemy: if its effects fit exactly one tracked enemy of that name, that is the one
---@param ctx EffectContext
function effects.handleReticleTarget(ctx)
    if not ctx.initialized or GetNumBuffs(RETICLE_TAG) == 0 then return end
    local name = GetRawUnitName(RETICLE_TAG)
    if ctx.plainEnemyNames[name] then return end

    local matchedId
    for unitId, enemy in pairs(ctx.enemies) do
        if enemy and enemy.name == name and matchesReticleUnit(ctx, enemy) then
            if matchedId then return end
            matchedId = unitId
        end
    end
    if matchedId and not ctx.enemies[matchedId].isShown then
        applyReticleDifficulty(ctx, matchedId, ctx.enemies[matchedId])
    end
end

---Handles damage on a target dummy: it is always shown
---@param ctx EffectContext
---@param unitId number
---@param name string
function effects.handleDummy(ctx, unitId, name)
    local enemy = ctx.enemies[unitId]
    if enemy and enemy.isShown then return end
    if not effects.isEnabled() or not isEliteEffectsEnabled() then return end
    if not enemy then
        if findTrackedUnit(ctx, unitId) then return end
        enemy = trackEnemy(ctx, unitId, name)
    end
    enemy.isShown = true
end

---Handles the death of a unit from a combat event
---@param ctx EffectContext
---@param unitId number
function effects.handleEnemyDeath(ctx, unitId)
    if not ctx.initialized or ctx.enemies[unitId] == nil then return end
    closeEnemy(ctx, unitId, GetGameTimeMilliseconds())
    effects.dropEnemy(ctx, unitId)
    effectSources.ForgetUnit(unitId)
end

-- ============================================================================
-- Unit Death State Handlers
-- ============================================================================

---Handles a unit dying - finalizes all effects on that unit and stops alive tracking
---@param ctx EffectContext
---@param unitTag string
function effects.handleUnitDeath(ctx, unitTag)
    if not ctx.initialized then return end

    local storageKey, isBoss = getUnitStorageKey(ctx, unitTag)
    local nowMs = GetGameTimeMilliseconds()

    -- Finalize alive time for this unit (always, regardless of effect tracking)
    if ctx.unitAliveState[storageKey] then
        finalizeUnitAliveTime(ctx.unitAliveState[storageKey], nowMs)
        ctx.unitAliveState[storageKey].isDead = true
    else
        -- First time seeing this unit and it's already dead — initialize as dead
        ensureUnitAliveState(ctx, storageKey, false)
    end
    local unitKey = effectSources.GetUnitKey(storageKey)
    if unitKey then effectSources.ForgetHiddenDebuffs(unitKey) end

    -- Finalize all active effects for this unit (only if effect tracking enabled)
    if not effects.isEnabled() then return end

    local storage = isBoss and ctx.effectsOnBosses or ctx.effectsOnGroup
    finalizeEffectsForUnit(ctx, storageKey, storage, nowMs)

    -- BattleScrolls.log.Debug(function()
    --     local aliveMs = ctx.unitAliveState[storageKey] and ctx.unitAliveState[storageKey].aliveTimeMs or 0
    --     return string.format("[DEATH] %s died: key=%s tag=%s aliveTimeMs=%d",
    --         isBoss and "Boss" or "Group member", storageKey, unitTag, aliveMs)
    -- end)
end

---Handles a unit becoming alive - resumes alive time tracking and backfills effects
---Does nothing for a unit already tracked as alive: a refresh can notice the revive before its event
---arrives, and a second backfill would count every effect again
---@param ctx EffectContext
---@param unitTag string
function effects.handleUnitAlive(ctx, unitTag)
    if not ctx.initialized then return end

    local storageKey, isBoss = getUnitStorageKey(ctx, unitTag)

    -- Resume alive time tracking (always, regardless of effect tracking)
    local aliveState = ctx.unitAliveState[storageKey]
    if aliveState then
        if not aliveState.isDead then return end
        aliveState.isDead = false
        aliveState.lastAliveStartMs = GetGameTimeMilliseconds()
    else
        ensureUnitAliveState(ctx, storageKey, true)
    end

    -- Backfill effects (only if effect tracking + granular setting enabled)
    if not effects.isEnabled() then return end
    if isBoss and not isBossEffectsEnabled() then return end
    if not isBoss and not isGroupEffectsEnabled() then return end

    local storage = isBoss and ctx.effectsOnBosses or ctx.effectsOnGroup
    backfillEffectsForUnitTag(ctx, unitTag, getOrCreateStats(storage, storageKey), nil, storageKey)
    syncAllHidden(ctx, storageKey)

    -- BattleScrolls.log.Debug(function()
    --     return string.format("[ALIVE] Unit alive: key=%s tag=%s (backfilled effects)", storageKey, unitTag)
    -- end)
end

---Handles player death - finalizes all effects on player and stops alive tracking
---@param ctx EffectContext
function effects.handlePlayerDeath(ctx)
    if not ctx.initialized then return end

    local nowMs = GetGameTimeMilliseconds()

    -- Finalize alive time for player (always, regardless of effect tracking)
    if ctx.playerAliveState then
        finalizeUnitAliveTime(ctx.playerAliveState, nowMs)
        ctx.playerAliveState.isDead = true
    end

    local healthRecovery = BattleScrolls.healthRecovery
    if healthRecovery and healthRecovery.OnPlayerDeathState then
        healthRecovery:OnPlayerDeathState(true)
    end
    effectSources.ForgetHiddenDebuffs(PLAYER_KEY)

    -- Finalize all active player effects (only if effect tracking enabled)
    if not effects.isEnabled() then return end

    local playerSlots = ctx.activeEffects["player"]
    if playerSlots then
        for effectSlot, instance in pairs(playerSlots) do
            if ctx.effectsOnPlayer[instance.abilityId] then
                finalizeStatsWithAttribution(ctx.effectsOnPlayer[instance.abilityId], instance, nowMs)
            end
            recycleInstance(instance)
            playerSlots[effectSlot] = nil
        end
    end

    -- BattleScrolls.log.Debug(function()
    --     local aliveMs = ctx.playerAliveState and ctx.playerAliveState.aliveTimeMs or 0
    --     return string.format("[DEATH] Player died: aliveTimeMs=%d", aliveMs)
    -- end)
end

---Handles player becoming alive - resumes alive time tracking and backfills effects
---Does nothing while already tracked as alive, for the same reason as handleUnitAlive
---@param ctx EffectContext
function effects.handlePlayerAlive(ctx)
    if not ctx.initialized then return end
    if ctx.playerAliveState and not ctx.playerAliveState.isDead then return end

    -- Resume alive time tracking (always, regardless of effect tracking)
    if ctx.playerAliveState then
        ctx.playerAliveState.isDead = false
        ctx.playerAliveState.lastAliveStartMs = GetGameTimeMilliseconds()
    end

    local healthRecovery = BattleScrolls.healthRecovery
    if healthRecovery and healthRecovery.OnPlayerDeathState then
        healthRecovery:OnPlayerDeathState(false)
    end

    -- Backfill player effects (only if effect tracking enabled)
    if not effects.isEnabled() then return end

    local playerBuffsEnabled = isPlayerBuffsEnabled()
    local playerDebuffsEnabled = isPlayerDebuffsEnabled()

    if playerBuffsEnabled and playerDebuffsEnabled then
        -- Both enabled - track all
        backfillEffectsForUnitTag(ctx, "player", ctx.effectsOnPlayer, nil, nil)
    elseif playerBuffsEnabled then
        -- Only buffs enabled
        backfillEffectsForUnitTag(ctx, "player", ctx.effectsOnPlayer, BUFF_EFFECT_TYPE_BUFF, nil)
    elseif playerDebuffsEnabled then
        -- Only debuffs enabled
        backfillEffectsForUnitTag(ctx, "player", ctx.effectsOnPlayer, BUFF_EFFECT_TYPE_DEBUFF, nil)
    end
    -- If neither enabled, skip backfill entirely
    syncAllHidden(ctx, "player")

    -- BattleScrolls.log.Debug(function()
    --     return "[ALIVE] Player alive (backfilled effects)"
    -- end)
end

---Gets the player's alive time
---@param ctx EffectContext|BattleScrollsState
---@param fightDurationMs number Fallback if not tracked
---@return number aliveTimeMs
function effects.getPlayerAliveTime(ctx, fightDurationMs)
    if not ctx.playerAliveState then
        return fightDurationMs
    end
    return ctx.playerAliveState.aliveTimeMs
end

---Gets the final alive times for all tracked units (for export to encounter)
---@param ctx EffectContext|BattleScrollsState
---@return table<string, number> storageKey -> aliveTimeMs (unitTag for bosses, displayName for group)
function effects.getUnitAliveTimes(ctx)
    local result = {}
    for unitId, aliveState in pairs(ctx.unitAliveState) do
        result[unitId] = aliveState.aliveTimeMs
    end
    return result
end

-- ============================================================================
-- Full Effect Refresh
-- ============================================================================

---Reconciles player alive state before effect reconciliation
---@param ctx EffectContext
---@return boolean shouldContinue Whether to continue with effect reconciliation (false if dead)
local function reconcilePlayerAliveState(ctx)
    local isActuallyDead = IsUnitDead("player")

    if not ctx.playerAliveState then
        ctx.playerAliveState = BattleScrolls.structures.newUnitAliveState(not isActuallyDead, ctx.fightStartTimeMs)
        return not isActuallyDead
    end

    if isActuallyDead ~= ctx.playerAliveState.isDead then
        -- BattleScrolls.log.Debug(function()
        --     return string.format("[RECONCILE] Player alive state mismatch: tracked=%s actual=%s",
        --         ctx.playerAliveState.isDead and "dead" or "alive",
        --         isActuallyDead and "dead" or "alive")
        -- end)

        if isActuallyDead then
            effects.handlePlayerDeath(ctx)
        else
            effects.handlePlayerAlive(ctx)
        end
        return not isActuallyDead
    end

    return not isActuallyDead
end

---Reconciles unit alive state before effect reconciliation (for bosses and group members)
---Uses different logic per unit type:
---  - Bosses: dead if IsUnitDead or doesn't exist (despawn = death)
---  - Group: dead if IsUnitDead or offline (portal = alive, continue reconciliation)
---@param ctx EffectContext
---@param storageKey string The storage key (unitTag for bosses, displayName for group)
---@param unitTag string The unit tag to check
---@return boolean shouldContinue Whether to continue with effect reconciliation (false if dead)
local function reconcileUnitAliveState(ctx, storageKey, unitTag)
    local isBoss = unitTag:find(PATTERN_BOSS)
    local isActuallyDead

    if isBoss then
        -- Boss: dead if no unit name (truly gone) OR IsUnitDead
        isActuallyDead = GetRawUnitName(unitTag) == "" or IsUnitDead(unitTag)
    else
        -- Group member: dead if IsUnitDead OR offline
        -- Note: DoesUnitExist is intentionally NOT checked here
        -- Portal entry = unit doesn't exist but IsUnitOnline returns true = still alive
        isActuallyDead = IsUnitDead(unitTag) or not IsUnitOnline(unitTag)
    end

    local aliveState = ctx.unitAliveState[storageKey]

    if not aliveState then
        -- No tracking yet - initialize
        ensureUnitAliveState(ctx, storageKey, not isActuallyDead)
        return not isActuallyDead
    end

    if isActuallyDead ~= aliveState.isDead then
        -- BattleScrolls.log.Debug(function()
        --     return string.format("[RECONCILE] Unit %s alive state mismatch: tracked=%s actual=%s",
        --         storageKey,
        --         aliveState.isDead and "dead" or "alive",
        --         isActuallyDead and "dead" or "alive")
        -- end)

        if isActuallyDead then
            effects.handleUnitDeath(ctx, unitTag)
        else
            effects.handleUnitAlive(ctx, unitTag)
        end
    end

    return not isActuallyDead
end

---Core reconciliation logic for full effect refresh
---Compares current game state with tracked effects and reconciles differences
---Uses slot-based keys to correctly handle multiple instances of the same ability
---(e.g., two players applying Relequen to the same boss get different slots)
---@param ctx EffectContext
---@param unitTag string The unit tag to read effects from
---@param storage table<number, EffectStats> The storage table for stats (effectsOnPlayer or effectsOnBosses[key] or effectsOnGroup[key])
---@param storageKey string|nil The storage key for new instances (nil for player)
---@param effectTypeFilter number|nil Filter by effect type (nil = all)
local function reconcileEffects(ctx, unitTag, storage, storageKey, effectTypeFilter)
    local nowMs = GetGameTimeMilliseconds()
    local effectiveStorageKey = storageKey or "player"

    -- Clear pooled tables from previous call
    clearReconTables()

    -- Build map of current effects from game state, keyed by buffSlot
    -- This correctly handles multiple instances of the same ability in different slots
    -- Uses pooled tables to avoid allocations
    for i = 1, GetNumBuffs(unitTag) do
        local _, beginTime, _, buffSlot, stackCount, _,
              _, effectType, _, _,
              abilityId, _, castByPlayer = GetUnitBuffInfo(unitTag, i)

        if abilityId and abilityId > 0 and (not effectTypeFilter or effectType == effectTypeFilter) then
            local info = acquireBuffInfo()
            info.abilityId = abilityId
            info.slot = buffSlot
            info.beginTime = beginTime
            info.stackCount = stackCount or 0
            info.effectType = effectType
            info.appliedByPlayer = isPlayersOwn(effectiveStorageKey, buffSlot, abilityId, castByPlayer)
            reconCurrentEffects[buffSlot] = info
        end
    end

    -- Build set of tracked effectSlots for this storage key
    local slots = ctx.activeEffects[effectiveStorageKey]
    if slots then
        for effectSlot in pairs(slots) do
            if effectSlot > 0 then reconTrackedKeys[effectSlot] = true end
        end
    end

    -- Reconcile: check tracked effects against current game state
    for effectSlot in pairs(reconTrackedKeys) do
        local instance = slots[effectSlot]
        local current = reconCurrentEffects[effectSlot]

        if not current then
            -- Effect no longer present in this slot → treat as faded
            if storage[instance.abilityId] then
                finalizeStatsWithAttribution(storage[instance.abilityId], instance, nowMs)
            end
            recycleInstance(instance)
            slots[effectSlot] = nil
        elseif current.abilityId ~= instance.abilityId then
            -- Different ability now occupies this slot → old effect faded, new one gained
            -- Finalize old instance
            if storage[instance.abilityId] then
                finalizeStatsWithAttribution(storage[instance.abilityId], instance, nowMs)
            end
            recycleInstance(instance)

            -- Track new effect in this slot
            local newAbilityId = current.abilityId
            if not storage[newAbilityId] then
                storage[newAbilityId] = BattleScrolls.structures.newEffectStats(newAbilityId, current.effectType)
            end
            updateStatsOnGained(storage[newAbilityId], current.stackCount, current.appliedByPlayer)

            local newInstance = effects.newInstance(newAbilityId, current.effectType, current.stackCount,
                current.appliedByPlayer, unitTag, storageKey, current.beginTime)
            if current.stackCount > 1 then
                newInstance.maxStacksStartMs = nowMs
            end
            slots[effectSlot] = newInstance

            -- Update peak concurrent instances (after adding to activeEffects)
            updatePeakConcurrentInstances(ctx, storage[newAbilityId], effectiveStorageKey, newAbilityId, unitTag)
        elseif current.beginTime > instance.beginTime then
            -- Same ability but different beginTime → reapplication
            if storage[instance.abilityId] then
                finalizeStatsWithAttribution(storage[instance.abilityId], instance, nowMs)
            end
            recycleInstance(instance)

            local abilityId = current.abilityId
            if not storage[abilityId] then
                storage[abilityId] = BattleScrolls.structures.newEffectStats(abilityId, current.effectType)
            end
            updateStatsOnGained(storage[abilityId], current.stackCount, current.appliedByPlayer)

            local newInstance = effects.newInstance(abilityId, current.effectType, current.stackCount,
                current.appliedByPlayer, unitTag, storageKey, current.beginTime)
            if current.stackCount > 1 then
                newInstance.maxStacksStartMs = nowMs
            end
            slots[effectSlot] = newInstance

            -- Update peak concurrent instances (after adding to activeEffects)
            updatePeakConcurrentInstances(ctx, storage[abilityId], effectiveStorageKey, abilityId, unitTag)
        else
            -- Same ability, same beginTime - just update unitTag in case it changed
            instance.unitTag = unitTag
        end
    end

    -- Check for new effects not previously tracked
    for effectSlot, current in pairs(reconCurrentEffects) do
        if not reconTrackedKeys[effectSlot] then
            local abilityId = current.abilityId
            if not storage[abilityId] then
                storage[abilityId] = BattleScrolls.structures.newEffectStats(abilityId, current.effectType)
            end
            updateStatsOnGained(storage[abilityId], current.stackCount, current.appliedByPlayer)

            local instance = effects.newInstance(abilityId, current.effectType, current.stackCount,
                current.appliedByPlayer, unitTag, storageKey, current.beginTime)
            if current.stackCount > 1 then
                instance.maxStacksStartMs = nowMs
            end
            getOrCreateSlots(ctx.activeEffects, effectiveStorageKey)[effectSlot] = instance

            -- Update peak concurrent instances (after adding to activeEffects)
            updatePeakConcurrentInstances(ctx, storage[abilityId], effectiveStorageKey, abilityId, unitTag)
        end
    end
end

---Handles full effect refresh for the player
---@param ctx EffectContext
function effects.handlePlayerFullRefresh(ctx)
    if not ctx.initialized then return end

    -- Reconcile alive state (always, regardless of effect tracking)
    local isAlive = reconcilePlayerAliveState(ctx)

    -- Effect reconciliation (only if enabled and player is alive)
    if not isAlive then return end
    if not effects.isEnabled() then return end

    local playerBuffsEnabled = isPlayerBuffsEnabled()
    local playerDebuffsEnabled = isPlayerDebuffsEnabled()

    if not playerBuffsEnabled and not playerDebuffsEnabled then return end

    -- Determine effect type filter based on granular settings
    local effectTypeFilter = nil
    if playerBuffsEnabled and not playerDebuffsEnabled then
        effectTypeFilter = BUFF_EFFECT_TYPE_BUFF
    elseif playerDebuffsEnabled and not playerBuffsEnabled then
        effectTypeFilter = BUFF_EFFECT_TYPE_DEBUFF
    end
    -- If both enabled, effectTypeFilter stays nil (track all)

    reconcileEffects(ctx, "player", ctx.effectsOnPlayer, nil, effectTypeFilter)
end

---Handles full effect refresh for a boss unit
---@param ctx EffectContext
---@param unitTag string Boss unit tag (e.g., "boss1")
function effects.handleBossFullRefresh(ctx, unitTag)
    if not ctx.initialized then return end

    local currentName = GetRawUnitName(unitTag)

    -- Detect tag reuse: if current boss name differs from tracked name, retire old data
    -- (only meaningful when a boss actually exists in the slot)
    if currentName ~= "" then
        if ctx.bossNames[unitTag] and ctx.bossNames[unitTag] ~= currentName then
            effects.retireBossTag(ctx, unitTag, nil)
        end
        if not ctx.bossNames[unitTag] then
            ctx.bossNames[unitTag] = currentName
        end
    end

    -- Reconcile alive state (always, regardless of effect tracking)
    local isAlive = reconcileUnitAliveState(ctx, unitTag, unitTag)

    -- Effect reconciliation (only if enabled and boss is alive)
    if not isAlive then return end
    if not effects.isEnabled() then return end
    if not isBossEffectsEnabled() then return end

    reconcileEffects(ctx, unitTag, getOrCreateStats(ctx.effectsOnBosses, unitTag), unitTag, nil)
end

---Handles full effect refresh for a group member
---@param ctx EffectContext
---@param unitTag string Group unit tag (e.g., "group1")
function effects.handleGroupFullRefresh(ctx, unitTag)
    if not ctx.initialized then return end
    if AreUnitsEqual("player", unitTag) then return end
    if IsGroupCompanionUnitTag(unitTag) then return end

    local displayName = getGroupDisplayName(unitTag)

    -- Reconcile alive state (always, regardless of effect tracking)
    local isAlive = reconcileUnitAliveState(ctx, displayName, unitTag)

    -- Effect reconciliation (only if enabled and member is alive)
    if not isAlive then return end
    if not effects.isEnabled() then return end
    if not isGroupEffectsEnabled() then return end

    reconcileEffects(ctx, unitTag, getOrCreateStats(ctx.effectsOnGroup, displayName), displayName, nil)
end

---Handles full effect refresh for a specific unit tag (dispatches to appropriate handler)
---@param ctx EffectContext
---@param unitTag string
function effects.handleUnitFullRefresh(ctx, unitTag)
    if unitTag == "player" then
        effects.handlePlayerFullRefresh(ctx)
    elseif unitTag:find(PATTERN_BOSS) then
        effects.handleBossFullRefresh(ctx, unitTag)
    elseif unitTag:find(PATTERN_GROUP) then
        effects.handleGroupFullRefresh(ctx, unitTag)
    end
end

---Refreshes every boss tag: a boss that got a tag is picked up with the effects already on it, and one
---that lost its tag without dying is closed like a death
---@param ctx EffectContext
function effects.handleBossListRefresh(ctx)
    if not ctx.initialized then return end

    for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local bossTag = BOSS_TAGS[i]
        if GetRawUnitName(bossTag) ~= "" then
            effects.handleBossFullRefresh(ctx, bossTag)
        elseif ctx.unitAliveState[bossTag] then
            effects.handleUnitDeath(ctx, bossTag)
            -- If the same unit comes back, everything on it is reported as gained again
            local unitKey = effectSources.GetUnitKey(bossTag)
            if unitKey then effects.forgetSources(ctx, unitKey) end
        end
    end
end

---Handles full effect refresh for all tracked units
---Called on EVENT_EFFECTS_FULL_UPDATE and after a loading screen
---@param ctx EffectContext
function effects.handleFullRefreshAll(ctx)
    if not ctx.initialized then return end

    effects.handlePlayerFullRefresh(ctx)
    effects.handleBossListRefresh(ctx)

    for i = 1, GetGroupSize() do
        local groupTag = GetGroupUnitTagByIndex(i)
        if groupTag then
            effects.handleGroupFullRefresh(ctx, groupTag)
        end
    end
end

-- ============================================================================
-- Effect Lifecycle
-- ============================================================================

---Finalizes all active effects before state reset (closes any still-active effects)
---Also finalizes alive times for all tracked units
---@param ctx EffectContext|BattleScrollsState
---@param endTimeMs number|nil End time for finalization (defaults to GetGameTimeMilliseconds()). Pass lastDamageDoneMs to keep effect uptimes consistent with fight duration.
function effects.finalize(ctx, endTimeMs)
    local nowMs = endTimeMs or GetGameTimeMilliseconds()

    -- Finalize player alive time if still being tracked
    if ctx.playerAliveState and not ctx.playerAliveState.isDead then
        finalizeUnitAliveTime(ctx.playerAliveState, nowMs)
    end

    -- Finalize alive times for all units still being tracked (bosses, group)
    for _unitId, aliveState in pairs(ctx.unitAliveState) do
        if not aliveState.isDead then
            finalizeUnitAliveTime(aliveState, nowMs)
        end
    end

    for unitId in pairs(ctx.enemies) do
        closeEnemy(ctx, unitId, nowMs)
    end

    for storageKey, slots in pairs(ctx.activeEffects) do
        local stats
        if storageKey == "player" then
            stats = ctx.effectsOnPlayer
        else
            stats = ctx.effectsOnBosses[storageKey] or ctx.effectsOnGroup[storageKey]
        end
        for _, instance in pairs(slots) do
            if stats and stats[instance.abilityId] then
                finalizeStatsWithAttribution(stats[instance.abilityId], instance, nowMs)
            end
            recycleInstance(instance)
        end
    end

    ctx.activeEffects = {}

    if endTimeMs then
        for _, stats in pairs(ctx.effectsOnPlayer) do
            trimToEnd(stats, nowMs)
        end
        for _, bossEffects in pairs(ctx.effectsOnBosses) do
            for _, stats in pairs(bossEffects) do
                trimToEnd(stats, nowMs)
            end
        end
        for _, memberEffects in pairs(ctx.effectsOnGroup) do
            for _, stats in pairs(memberEffects) do
                trimToEnd(stats, nowMs)
            end
        end
    end

    -- Request GC after finalizing effects (lots of data potentially freed)
    BattleScrolls.gc:RequestGC()
end

---Backfills active effects when combat starts (captures effects already active)
---Also initializes alive state for all known units (always, regardless of effect tracking)
---@param ctx EffectContext
function effects.backfill(ctx)
    -- Initialize alive state for player (always, regardless of effect tracking)
    ctx.playerAliveState = BattleScrolls.structures.newUnitAliveState(not IsUnitDead("player"), ctx.fightStartTimeMs)

    -- Initialize alive state for existing bosses
    for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local bossTag = BOSS_TAGS[i]
        local bossName = GetRawUnitName(bossTag)
        if bossName ~= "" then
            if not ctx.bossNames[bossTag] then
                ctx.bossNames[bossTag] = bossName
            end
            ensureUnitAliveState(ctx, bossTag, not IsUnitDead(bossTag))
        end
    end

    -- Initialize alive state for existing group members
    local members = {}
    for i = 1, GetGroupSize() do
        local groupTag = GetGroupUnitTagByIndex(i)
        if groupTag and not AreUnitsEqual("player", groupTag) and not IsGroupCompanionUnitTag(groupTag) then
            local displayName = getGroupDisplayName(groupTag)
            local isAlive = not IsUnitDead(groupTag) and IsUnitOnline(groupTag)
            ensureUnitAliveState(ctx, displayName, isAlive)
            members[displayName] = true
        end
    end
    effectSources.KeepMembers(members)

    -- Effect backfill (only if effect tracking enabled)
    if not effects.isEnabled() then return end

    -- Backfill player effects based on granular settings
    local playerBuffsEnabled = isPlayerBuffsEnabled()
    local playerDebuffsEnabled = isPlayerDebuffsEnabled()

    if playerBuffsEnabled and playerDebuffsEnabled then
        backfillEffectsForUnitTag(ctx, "player", ctx.effectsOnPlayer, nil, nil)
    elseif playerBuffsEnabled then
        backfillEffectsForUnitTag(ctx, "player", ctx.effectsOnPlayer, BUFF_EFFECT_TYPE_BUFF, nil)
    elseif playerDebuffsEnabled then
        backfillEffectsForUnitTag(ctx, "player", ctx.effectsOnPlayer, BUFF_EFFECT_TYPE_DEBUFF, nil)
    end
    syncAllHidden(ctx, "player")

    -- Backfill boss effects directly (keyed by unitTag)
    if isBossEffectsEnabled() then
        for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
            local bossTag = BOSS_TAGS[i]
            if ctx.bossNames[bossTag] and not IsUnitDead(bossTag) then
                backfillEffectsForUnitTag(ctx, bossTag, getOrCreateStats(ctx.effectsOnBosses, bossTag), nil, bossTag)
            end
        end
    end

    -- Backfill group member effects directly (keyed by displayName)
    if isGroupEffectsEnabled() then
        for i = 1, GetGroupSize() do
            local groupTag = GetGroupUnitTagByIndex(i)
            if groupTag and not AreUnitsEqual("player", groupTag) and not IsGroupCompanionUnitTag(groupTag) then
                if not IsUnitDead(groupTag) then
                    local displayName = getGroupDisplayName(groupTag)
                    backfillEffectsForUnitTag(ctx, groupTag, getOrCreateStats(ctx.effectsOnGroup, displayName), nil, displayName)
                    syncAllHidden(ctx, displayName)
                end
            end
        end
    end
end

---Clears effect tracking state (called after finalize, when state is reset)
---@param ctx EffectContext
function effects.clear(ctx)
    ctx.effectsOnPlayer = {}
    ctx.effectsOnBosses = {}
    ctx.effectsOnGroup = {}
    ctx.activeEffects = {}
    ctx.playerAliveState = nil
    ctx.unitAliveState = {}
    ctx.bossNames = {}
    ctx.enemies = {}
    ctx.enemyStats = {}
    ctx.plainEnemyNames = {}

    -- Request GC after clearing (old tables now garbage)
    BattleScrolls.gc:RequestGC()
end
