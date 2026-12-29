if not BattleScrollsEnvironment.enabled then
    return
end

-- Effect Reconciliation Check for BattleScrolls
-- Compares effect tracking with the game's own effect lists and logs what differs. It never corrects
-- anything: the log decides whether reconciliation is needed at all (SavedVariables.effectChecks, /bsrecon).

BattleScrolls = BattleScrolls or {}

---@class EffectsReconciler
local reconciler = {}
BattleScrolls.effectsReconciler = reconciler

local effects = BattleScrolls.effects

local LOG_LIMIT = 200  -- Lines kept in SavedVariables, oldest first; nothing is added after that
local FIGHT_LIMIT = 20 -- Different findings logged per fight

---Gets the current reconciliation preset settings
---@return { checkIntervalMs: number, cooldownPerUnitMs: number }
local function getPresetSettings()
    local settings = BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.settings
    local presetKey = settings and settings.effectReconciliationPreset or "normal"
    local preset = BattleScrolls.storage.reconciliationPresets[presetKey]
    return preset or BattleScrolls.storage.reconciliationPresets.normal
end

---@type table<string, number>
local lastReconMs = {}             -- storageKey -> timestamp of last check
---@type number
local roundRobinIndex = 0

---@class ReconUnit
---@field key string Storage key (e.g., "player", "boss1", "@DisplayName")
---@field tag string Unit tag (e.g., "player", "boss1", "group3")

---@type ReconUnit[]
local existingUnits = {}           -- Reused table for unit list
---@type number
local existingUnitsCount = 0

-- Local alias to constants (performance)
local BOSS_TAGS = BattleScrolls.constants.BOSS_TAGS

-- =============================================================================
-- UNIT ENUMERATION
-- =============================================================================

---Gets list of units that can be checked in round-robin order
---Returns: player, then existing bosses, then existing group members
---Reuses the same table across calls to avoid allocations
---@return ReconUnit[] units Array of {key, tag} pairs
---@return number count Number of valid entries
local function getUnitsForRecon()
    local idx = 0

    local function addUnit(storageKey, unitTag)
        idx = idx + 1
        local entry = existingUnits[idx]
        if entry then
            entry.key = storageKey
            entry.tag = unitTag
        else
            existingUnits[idx] = { key = storageKey, tag = unitTag }
        end
    end

    -- Player is always first
    addUnit("player", "player")

    -- Bosses that exist
    for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local bossTag = BOSS_TAGS[i]
        if GetRawUnitName(bossTag) ~= "" then
            addUnit(bossTag, bossTag)
        end
    end

    -- Group members (only existing, not player, not companion)
    for i = 1, GetGroupSize() do
        local groupTag = GetGroupUnitTagByIndex(i)
        if groupTag
            and not AreUnitsEqual("player", groupTag)
            and not IsGroupCompanionUnitTag(groupTag) then
            local displayName = BattleScrolls.utils.GetUndecoratedDisplayName(groupTag)
            if displayName and displayName ~= "" then
                addUnit(displayName, groupTag)
            end
        end
    end

    -- Clear stale entries from previous calls
    for i = idx + 1, existingUnitsCount do
        existingUnits[i] = nil
    end
    if idx < existingUnitsCount then
        BattleScrolls.gc:RequestGC()
    end
    existingUnitsCount = idx

    return existingUnits, idx
end

-- =============================================================================
-- COMPARISON
-- =============================================================================

---@class EffectCheckFinding
---@field kind string
---@field tag string
---@field name string Boss name, empty for the player and for group members
---@field abilityId number
---@field slot number
---@field detail number Tracked ability for "wrong effect", seconds of difference for "missed refresh", otherwise 0
---@field firstMs number
---@field lastMs number
---@field times number Checks that saw it
---@field inPortal boolean

-- What the game says about one unit at the time of the check
local seen = { key = "", tag = "", name = "", dead = false }
---@type table<number, number>
local seenAbility = {}             -- effectSlot -> abilityId
---@type table<number, number>
local seenBegin = {}               -- effectSlot -> beginTime
local comparePending = false
local fightId = 0

-- Unit kinds whose effects were tracked from the start of this fight
---@type table<string, boolean>
local trackedKinds = {}

---@type table<string, EffectCheckFinding>
local findings = {}
local findingCount, checkCount, effectCount = 0, 0, 0

---@param unitTag string
---@return string kind "player", "boss" or "group"
local function unitKind(unitTag)
    return unitTag:match("^%a+")
end

---@param unit ReconUnit
local function readUnit(unit)
    local tag = unit.tag
    seen.key, seen.tag, seen.name = unit.key, tag, GetRawUnitName(tag)
    seen.dead = IsUnitDead(tag) or (unitKind(tag) == "group" and not IsUnitOnline(tag))
    ZO_ClearTable(seenAbility)
    ZO_ClearTable(seenBegin)
    if not trackedKinds[unitKind(tag)] then return end
    for i = 1, GetNumBuffs(tag) do
        local _, beginTime, _, buffSlot, _, _, _, effectType, _, _, abilityId = GetUnitBuffInfo(tag, i)
        if abilityId and abilityId > 0 and effects.isTracked(tag, effectType) then
            seenAbility[buffSlot] = abilityId
            seenBegin[buffSlot] = beginTime
        end
    end
end

---@param state BattleScrollsState
---@param kind string
---@param abilityId number
---@param slot number
---@param detail number|nil
local function record(state, kind, abilityId, slot, detail)
    local nowMs = GetGameTimeMilliseconds()
    local id = kind .. ";" .. seen.key .. ";" .. abilityId .. ";" .. slot
    local finding = findings[id]
    if finding then
        finding.lastMs = nowMs
        finding.times = finding.times + 1
        return
    end
    if findingCount >= FIGHT_LIMIT then return end
    findingCount = findingCount + 1
    findings[id] = {
        kind = kind,
        tag = seen.tag,
        name = unitKind(seen.tag) == "boss" and seen.name or "",
        abilityId = abilityId,
        slot = slot,
        detail = detail or 0,
        firstMs = nowMs,
        lastMs = nowMs,
        times = 1,
        inPortal = state.isInPortal == true,
    }
end

---Compares the unit read in the previous frame with what is tracked now, after that frame's events
---@param state BattleScrollsState
local function compare(state)
    checkCount = checkCount + 1
    local key, tag = seen.key, seen.tag

    if unitKind(tag) == "boss" and state.bossNames[tag] ~= seen.name then
        record(state, "wrong boss", 0, 0)
        return
    end

    local aliveState = tag == "player" and state.playerAliveState or state.unitAliveState[key]
    if not aliveState then
        record(state, "unknown unit", 0, 0)
    elseif aliveState.isDead ~= seen.dead then
        record(state, seen.dead and "missed death" or "missed revive", 0, 0)
        return
    end
    if seen.dead then return end

    local tracked = state.activeEffects[key]
    for slot, abilityId in pairs(seenAbility) do
        effectCount = effectCount + 1
        local instance = tracked and tracked[slot]
        if not instance then
            record(state, "missed gain", abilityId, slot)
        elseif instance.abilityId ~= abilityId then
            record(state, "wrong effect", abilityId, slot, instance.abilityId)
        elseif instance.beginTime < seenBegin[slot] then
            record(state, "missed refresh", abilityId, slot, seenBegin[slot] - instance.beginTime)
        end
    end
    if not tracked or not trackedKinds[unitKind(tag)] then return end
    for slot, instance in pairs(tracked) do
        -- Negative slots are hidden effects, which the list never has
        if slot > 0 and not seenAbility[slot] and effects.isTracked(tag, instance.effectType) then
            effectCount = effectCount + 1
            record(state, "missed end", instance.abilityId, slot)
        end
    end
end

---Checks the next unit that's due
---Called periodically by the update handler
local function tryCheckNext()
    local state = BattleScrolls.state
    if not state or not state.inCombat or comparePending then return end

    local cooldownMs = getPresetSettings().cooldownPerUnitMs
    local nowMs = GetGameTimeMilliseconds()
    local units, numUnits = getUnitsForRecon()

    for _ = 1, numUnits do
        roundRobinIndex = (roundRobinIndex % numUnits) + 1
        local unit = units[roundRobinIndex]
        if (nowMs - (lastReconMs[unit.key] or 0)) >= cooldownMs then
            lastReconMs[unit.key] = nowMs
            readUnit(unit)

            -- The client changes its lists first, then runs update callbacks, then delivers the frame's
            -- events. Tracking has caught up with what was read here by the next frame, not before.
            comparePending = true
            local id = fightId
            zo_callLater(function()
                if id ~= fightId then return end
                comparePending = false
                compare(state)
            end, 0)
            BattleScrolls.gc:RequestGC()
            return
        end
    end
end

-- =============================================================================
-- LOG
-- =============================================================================

---Adds this fight's findings to SavedVariables
---@param state BattleScrollsState
local function saveFindings(state)
    if checkCount == 0 then return end
    local log = BattleScrolls.storage.savedVariables.effectChecks
    log.fights = log.fights + 1
    log.checks = log.checks + checkCount
    log.effects = log.effects + effectCount

    ---@type EffectCheckFinding[]
    local ordered = {}
    for _, finding in pairs(findings) do
        ordered[#ordered + 1] = finding
    end
    table.sort(ordered, function(a, b) return a.firstMs < b.firstMs end)
    for _, f in ipairs(ordered) do
        log.found[f.kind] = (log.found[f.kind] or 0) + 1
        if #log.lines < LOG_LIMIT then
            log.lines[#log.lines + 1] = string.format("%d;%d;%s;%s;%s;%d;%d;%.3f;%d;%d;%d;%d",
                state.fightStartRealTimeS, state.currentZoneId, f.kind, f.tag, f.name, f.abilityId, f.slot, f.detail,
                f.firstMs - state.fightStartTimeMs, f.lastMs - f.firstMs, f.times, f.inPortal and 1 or 0)
        end
    end
end

local LINES_PER_PAGE = 5

---/bsrecon: totals and the newest findings; /bsrecon 2 and up: older ones
---@param argument string
SLASH_COMMANDS["/bsrecon"] = function(argument)
    local log = BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.effectChecks
    if not log then return end

    local kinds = {}
    for kind, count in pairs(log.found) do
        kinds[#kinds + 1] = count .. " " .. kind
    end
    table.sort(kinds)
    d(string.format("%d fights, %d checks, %d effects: %s%s", log.fights, log.checks, log.effects,
        #kinds > 0 and table.concat(kinds, ", ") or "no differences",
        getPresetSettings().checkIntervalMs == 0 and " (Reconciliation is off in settings)" or ""))

    local newest = #log.lines - (zo_max(tonumber(argument) or 1, 1) - 1) * LINES_PER_PAGE
    for i = newest, zo_max(newest - LINES_PER_PAGE + 1, 1), -1 do
        local time, zoneId, kind, tag, name, abilityId, _, _, _, heldMs =
            log.lines[i]:match("^(%d+);(%d+);([^;]*);([^;]*);([^;]*);(%d+);(%d+);([^;]*);(%-?%d+);(%d+)")
        d(string.format("%d. %s %s, %s%s, %.1f s, %s", i, os.date("%d %b %H:%M", tonumber(time)),
            GetZoneNameById(tonumber(zoneId)), kind,
            abilityId ~= "0" and string.format(" %s (%s)", GetAbilityName(tonumber(abilityId)), abilityId) or "",
            tonumber(heldMs) / 1000, name ~= "" and name or tag))
    end
end

-- =============================================================================
-- STATE OBSERVER
-- =============================================================================

local function resetFight()
    fightId = fightId + 1
    comparePending = false
    lastReconMs = {}
    roundRobinIndex = 0
    findings = {}
    findingCount, checkCount, effectCount = 0, 0, 0
end

function reconciler:OnStateInitialized()
    resetFight()
    for _, kind in ipairs({ "player", "boss", "group" }) do
        trackedKinds[kind] = effects.isTracked(kind, BUFF_EFFECT_TYPE_BUFF) or effects.isTracked(kind, BUFF_EFFECT_TYPE_DEBUFF)
    end
    local preset = getPresetSettings()
    if preset.checkIntervalMs > 0 then
        EVENT_MANAGER:RegisterForUpdate("BS_EffectsReconcile", preset.checkIntervalMs, tryCheckNext)
    end
end

function reconciler:OnStatePreReset()
    EVENT_MANAGER:UnregisterForUpdate("BS_EffectsReconcile")
    saveFindings(BattleScrolls.state)
    resetFight()
    BattleScrolls.gc:RequestGC()
end

-- =============================================================================
-- INITIALIZATION
-- =============================================================================

function reconciler:Initialize()
    BattleScrolls.state:RegisterObserver(self)
end

function reconciler:Cleanup()
    EVENT_MANAGER:UnregisterForUpdate("BS_EffectsReconcile")
    resetFight()
end
