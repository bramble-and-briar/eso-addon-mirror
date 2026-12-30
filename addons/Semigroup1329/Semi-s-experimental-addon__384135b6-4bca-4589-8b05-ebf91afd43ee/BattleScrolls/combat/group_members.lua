if not BattleScrollsEnvironment.enabled then
    return
end

-- What the player's own client sees of group members, for those without the add-on
--
-- effect_sources.lua passes every effect combat event on. Between two other units the game leaves out names,
-- types and the source, but keeps the target's unitId, so effects are kept by unitId and get their owner at the
-- end of the fight. On the player an event names its caster.
--
-- Nothing here is interpreted: the record keeps effect IDs, and group_sources.lua says what they stand for when
-- the journal shows them. Visible effects on a member are not kept twice, encounter.effectsOnGroup has them.

BattleScrolls = BattleScrolls or {}

---@class GroupMembers
local groupMembers = {}
BattleScrolls.groupMembers = groupMembers

local effectSources = BattleScrolls.effectSources
local groupSources = BattleScrolls.groupSources
local PLAYER_KEY = effectSources.PLAYER_KEY
local AFFIXES, AFFIXES_ON_CASTER = groupSources.AFFIXES, groupSources.AFFIXES_ON_CASTER

-- An affix and its Major or Minor change within one frame at 30 fps
local AFFIX_WINDOW_MS = 35

---@class SeenBuff
---@field abilityId number
---@field activeTimeMs number

---@class SeenAffix
---@field craftedAbilityId number
---@field scriptId number

---What was seen of one group member in one fight
---@class SeenMember
---@field displayName string
---@field classId number
---@field raceId number
---@field role number LFG_ROLE_*
---@field deathCount number
---@field marks number[] Hidden effects on him that tell something about his build
---@field castMarks number[] Effects the player got from him that do
---@field buffs SeenBuff[] Buffs the player got from him, longest first
---@field affixes SeenAffix[]

---A buff from one member on the player. All sources of one Major or Minor count as one
---@class GivenBuff
---@field sources table<number, number|boolean> By ability ID: when it was last applied, false once ended
---@field sinceMs number|nil When it started, nil while it is off
---@field totalMs number Time of this fight before that

---@class PendingAffix
---@field timeMs number
---@field targetKey number
---@field casterKey number
---@field abilityId number

-- Effects that tell something about the unit they are on: on now, and ended during this fight
---@type table<number, table<number, boolean>>
local marks, endedMarks = {}, {}

-- [caster's unitId, or PLAYER_KEY][ability ID, or -buff type for a Major or Minor]
---@type table<number, table<number, GivenBuff>>
local given = {}

-- When a Major or Minor last changed: [unitKey][buff type]. Only those an affix can cause
---@type table<number, table<number, number>>
local mergedChanges = {}
---@type PendingAffix[]
local pendingAffixes = {}
-- [caster's unitId][crafted ability ID][script ID] = how often it fitted
---@type table<number, table<number, table<number, number>>>
local affixVotes = {}

-- unitIds a member had earlier in this fight, and his deaths, by display name
---@type table<string, table<number, boolean>>
local formerUnitIds = {}
---@type table<string, number>
local deathCounts = {}

---@type table<number, boolean>
local affixBuffTypes = {}
for _, scriptByBuffType in pairs(AFFIXES) do
    for buffType in pairs(scriptByBuffType) do affixBuffTypes[buffType] = true end
end

---@param map table<any, table>
---@param key any
---@return table
local function getOrCreate(map, key)
    local value = map[key]
    if not value then
        value = {}
        map[key] = value
    end
    return value
end

---@param buff GivenBuff
---@return boolean
local function isOn(buff)
    for _, sourceIsOn in pairs(buff.sources) do
        if sourceIsOn then return true end
    end
    return false
end

---The key of an ability's buff in `given`
---@param abilityId number
---@return number
local function givenKey(abilityId)
    local buffType = effectSources.GetBuffType(abilityId)
    return buffType ~= 0 and -buffType or abilityId
end

---@param casterKey number unitId, or PLAYER_KEY
---@param abilityId number
local function startGiven(casterKey, abilityId)
    local buffs, key = getOrCreate(given, casterKey), givenKey(abilityId)
    local buff = buffs[key]
    if not buff then
        buff = { sources = {}, totalMs = 0 }
        buffs[key] = buff
    end
    local nowMs = GetGameTimeMilliseconds()
    buff.sources[abilityId] = nowMs
    buff.sinceMs = buff.sinceMs or nowMs
end

---Ends an ability on the player. The game does not say whose it was. The same ability lasts equally long for
---everybody, so of several casters it is the one who applied it first
---@param abilityId number
local function endGiven(abilityId)
    local key = givenKey(abilityId)
    local ended, appliedMs
    for _, buffs in pairs(given) do
        local buff = buffs[key]
        local sourceMs = buff and buff.sources[abilityId]
        if sourceMs and (not ended or sourceMs < appliedMs) then ended, appliedMs = buff, sourceMs end
    end
    if not ended then return end
    ended.sources[abilityId] = false
    if ended.sinceMs and not isOn(ended) then
        ended.totalMs = ended.totalMs + GetGameTimeMilliseconds() - ended.sinceMs
        ended.sinceMs = nil
    end
end

---Finds the affix behind a grimoire's hidden effect. When several fit, none is taken
---@param pending PendingAffix
local function settleAffix(pending)
    local changes = mergedChanges[pending.targetKey]
    if not changes then return end
    local found
    for buffType, scriptId in pairs(AFFIXES[pending.abilityId]) do
        local changeMs = changes[buffType]
        if changeMs and math.abs(changeMs - pending.timeMs) <= AFFIX_WINDOW_MS then
            if found and found ~= scriptId then return end
            found = scriptId
        end
    end
    if not found then return end
    local votes = getOrCreate(getOrCreate(affixVotes, pending.casterKey), GetAbilityCraftedAbilityId(pending.abilityId))
    votes[found] = (votes[found] or 0) + 1
end

---@param beforeMs number Settles those that started before this
local function settleAffixes(beforeMs)
    while pendingAffixes[1] and pendingAffixes[1].timeMs < beforeMs do
        settleAffix(table.remove(pendingAffixes, 1))
    end
end

---Handles a visible Major or Minor that was gained or refreshed on the player or a group member
---@param unitKey number unitId, or PLAYER_KEY
---@param abilityId number
function groupMembers.OnVisibleEffect(unitKey, abilityId)
    local buffType = effectSources.GetBuffType(abilityId)
    if not affixBuffTypes[buffType] then return end
    local nowMs = GetGameTimeMilliseconds()
    settleAffixes(nowMs - AFFIX_WINDOW_MS)
    getOrCreate(mergedChanges, unitKey)[buffType] = nowMs
end

---Handles the combat event of an effect that started or ended
---@param gained boolean
---@param unitKey number unitId of the one who has it, or PLAYER_KEY
---@param sourceType number Filled for a start on the player only
---@param sourceUnitId number The same
---@param abilityId number
function groupMembers.OnEffect(gained, unitKey, sourceType, sourceUnitId, abilityId)
    local casterKey
    if unitKey == PLAYER_KEY then
        if not gained then
            endGiven(abilityId)
        elseif sourceType == COMBAT_UNIT_TYPE_GROUP then
            startGiven(sourceUnitId, abilityId)
            casterKey = sourceUnitId
        elseif sourceType == COMBAT_UNIT_TYPE_PLAYER and IsUnitGrouped("player") then
            startGiven(PLAYER_KEY, abilityId) -- only to tell the end of his own from that of a member's
        end
    elseif groupSources.IsMark(abilityId) then
        if not IsUnitGrouped("player") then return end
        if gained then
            getOrCreate(marks, unitKey)[abilityId] = true
        elseif marks[unitKey] and marks[unitKey][abilityId] then
            marks[unitKey][abilityId] = nil
            getOrCreate(endedMarks, unitKey)[abilityId] = true
        end
    elseif AFFIXES_ON_CASTER[abilityId] then
        casterKey = unitKey
    end

    if casterKey and gained and AFFIXES[abilityId] then
        local nowMs = GetGameTimeMilliseconds()
        settleAffixes(nowMs - AFFIX_WINDOW_MS)
        pendingAffixes[#pendingAffixes + 1] = { timeMs = nowMs, targetKey = unitKey, casterKey = casterKey, abilityId = abilityId }
    end
end

---Handles a member who came back into view. What is on him is reported as gained again, what ended meanwhile
---never as ended
---@param unitId number
function groupMembers.OnReturn(unitId)
    for abilityId in pairs(marks[unitId] or {}) do
        getOrCreate(endedMarks, unitId)[abilityId] = true
    end
    marks[unitId] = nil
end

---Handles a member who got another unitId. What ran on or from the old one is not reported as ended
---@param displayName string
---@param previousId number
function groupMembers.OnUnitReplaced(displayName, previousId)
    getOrCreate(formerUnitIds, displayName)[previousId] = true
    groupMembers.OnReturn(previousId)
    for _, buff in pairs(given[previousId] or {}) do
        for abilityId in pairs(buff.sources) do buff.sources[abilityId] = false end
        if buff.sinceMs then
            buff.totalMs = buff.totalMs + GetGameTimeMilliseconds() - buff.sinceMs
            buff.sinceMs = nil
        end
    end
end

---@param displayName string
function groupMembers.OnDeath(displayName)
    deathCounts[displayName] = (deathCounts[displayName] or 0) + 1
end

---The script that fitted most often for each grimoire, none on a tie
---@param unitIds table<number, boolean>
---@return SeenAffix[]
local function countAffixes(unitIds)
    local affixes = {}
    local seen = {}
    for unitId in pairs(unitIds) do
        for craftedAbilityId, votes in pairs(affixVotes[unitId] or {}) do
            local total = getOrCreate(seen, craftedAbilityId)
            for scriptId, count in pairs(votes) do total[scriptId] = (total[scriptId] or 0) + count end
        end
    end
    for craftedAbilityId, votes in pairs(seen) do
        local best, bestCount, isTie
        for scriptId, count in pairs(votes) do
            if not bestCount or count > bestCount then
                best, bestCount, isTie = scriptId, count, false
            elseif count == bestCount then
                isTie = true
            end
        end
        if not isTie then affixes[#affixes + 1] = { craftedAbilityId = craftedAbilityId, scriptId = best } end
    end
    table.sort(affixes, function(a, b) return a.craftedAbilityId < b.craftedAbilityId end)
    return affixes
end

---@param set table<number, any>
---@return number[]
local function sortedKeys(set)
    local keys = {}
    for key in pairs(set) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

---What was seen of one member, before Finalize
---@class CapturedMember : SeenMember
---@field buffTimes table<number, number> By key of `given`

---Collects what was seen of the group. Call at the end of a fight, before the state is reset
---@param state BattleScrollsState
---@return CapturedMember[]|nil members nil when effects on group members are not tracked
function groupMembers.Capture(state)
    if not BattleScrolls.effects.isTracked("group", BUFF_EFFECT_TYPE_BUFF) then return nil end
    settleAffixes(math.huge)

    local members = {}
    for i = 1, GetGroupSize() do
        local unitTag = GetGroupUnitTagByIndex(i)
        local displayName = unitTag and BattleScrolls.effects.getGroupDisplayName(unitTag)
        -- Somebody in another zone has no effects
        if displayName and state.effectsOnGroup[displayName] and next(state.effectsOnGroup[displayName]) then
            local unitIds = {}
            for unitId in pairs(formerUnitIds[displayName] or {}) do unitIds[unitId] = true end
            local currentId = effectSources.GetUnitKey(displayName)
            if currentId then unitIds[currentId] = true end

            local onMember, fromMember, buffTimes = {}, {}, {}
            for unitId in pairs(unitIds) do
                for abilityId in pairs(marks[unitId] or {}) do onMember[abilityId] = true end
                for abilityId in pairs(endedMarks[unitId] or {}) do onMember[abilityId] = true end
                for key, buff in pairs(given[unitId] or {}) do
                    local runningMs = buff.sinceMs and zo_max(0, state.lastDamageDoneMs - buff.sinceMs) or 0
                    buffTimes[key] = (buffTimes[key] or 0) + buff.totalMs + runningMs
                    for abilityId in pairs(buff.sources) do
                        if groupSources.IsCastMark(abilityId) then fromMember[abilityId] = true end
                    end
                end
            end
            members[#members + 1] = {
                displayName = displayName,
                classId = GetUnitClassId(unitTag),
                raceId = GetUnitRaceId(unitTag),
                role = BattleScrolls.utils.getUnitRole(unitTag),
                deathCount = deathCounts[displayName] or 0,
                marks = sortedKeys(onMember),
                castMarks = sortedKeys(fromMember),
                buffs = {},
                affixes = countAffixes(unitIds),
                buffTimes = buffTimes,
            }
        end
    end
    return members
end

---Compares what was captured with the finished effect times, and leaves out members who sent their own data. A
---build that uploads debug blocks keeps them: their real builds show whether the guesses are right
---@param members CapturedMember[]
---@param encounter Encounter
---@param sharedData SharedDataEntry[]|nil
---@return SeenMember[]
function groupMembers.Finalize(members, encounter, sharedData)
    local hasShared = {}
    for _, entry in ipairs(sharedData or {}) do hasShared[entry.displayName] = true end

    -- The player's buffs under the keys of `given`, the longest one for a Major or Minor
    ---@type table<number, EffectStatsStorage>
    local visibleBuffs = {}
    for abilityId, stats in pairs(encounter.effectsOnPlayer or {}) do
        if stats.effectType == BUFF_EFFECT_TYPE_BUFF then
            local buffType = effectSources.GetBuffType(abilityId)
            local key = buffType ~= 0 and -buffType or abilityId
            if not visibleBuffs[key] or stats.totalActiveTimeMs > visibleBuffs[key].totalActiveTimeMs then
                visibleBuffs[key] = stats
            end
        end
    end

    local result = {}
    for _, member in ipairs(members) do
        if not hasShared[member.displayName] or BattleScrollsEnvironment.debugUploads then
            -- An end can go unreported, so a buff from him cannot last longer than the buff itself
            for key, timeMs in pairs(member.buffTimes) do
                local visible = visibleBuffs[key]
                local activeTimeMs = visible and zo_min(timeMs, visible.totalActiveTimeMs) or 0
                if activeTimeMs > 0 then
                    member.buffs[#member.buffs + 1] = { abilityId = visible.abilityId, activeTimeMs = activeTimeMs }
                end
            end
            table.sort(member.buffs, function(a, b)
                if a.activeTimeMs ~= b.activeTimeMs then return a.activeTimeMs > b.activeTimeMs end
                return a.abilityId < b.abilityId
            end)
            member.buffTimes = nil

            local visibleEffects = encounter.effectsOnGroup and encounter.effectsOnGroup[member.displayName] or {}
            local hiddenMarks = {}
            for _, abilityId in ipairs(member.marks) do
                if not visibleEffects[abilityId] then hiddenMarks[#hiddenMarks + 1] = abilityId end
            end
            member.marks = hiddenMarks
            result[#result + 1] = member
        end
    end
    return result
end

---Starts counting anew. Auras and prebuffs that are already on count from now
function groupMembers:OnStateInitialized()
    endedMarks, mergedChanges, pendingAffixes, affixVotes, formerUnitIds, deathCounts = {}, {}, {}, {}, {}, {}
    local nowMs = GetGameTimeMilliseconds()
    for casterId, buffs in pairs(given) do
        for key, buff in pairs(buffs) do
            if buff.sinceMs then
                buff.sinceMs, buff.totalMs = nowMs, 0
                for abilityId, sourceIsOn in pairs(buff.sources) do
                    if not sourceIsOn then buff.sources[abilityId] = nil end
                end
            else
                buffs[key] = nil
            end
        end
        if not next(buffs) then given[casterId] = nil end
    end
end

---Forgets strangers after a fight in the open world, where there can be many of them
function groupMembers:OnStatePreReset()
    if IsUnitInDungeon("player") then return end
    for unitId in pairs(marks) do
        if not effectSources.GetMember(unitId) then marks[unitId] = nil end
    end
end

---Every unit gets a new unitId in the next zone
local function onPlayerDeactivated()
    marks, given = {}, {}
end

function groupMembers:Initialize()
    BattleScrolls.state:RegisterObserver(self)
    EVENT_MANAGER:RegisterForEvent("BattleScrolls_GroupMembers", EVENT_PLAYER_DEACTIVATED, onPlayerDeactivated)
end
