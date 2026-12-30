local L = RaidTools.L
-- Turns effect events into rows. Knows nothing about the interface.
local ST = RaidTools.SkillTimers
local T = { rows = {}, onChange = function() end }
ST.Tracker = T

local function watched(unitTag)
    if IsUnitGrouped("player") then
        return string.sub(unitTag, 1, 5) == "group"
    end
    return unitTag == "player"
end

local function put(rowKey, skill, unitTag, abilityId, start, finish)
    local row = T.rows[rowKey]
    if not row then
        row = { id = rowKey, skill = skill, account = GetUnitDisplayName(unitTag) }
        T.rows[rowKey] = row
    end
    row.effectId, row.start, row.finish = abilityId, start, finish
    return row
end

local function remove(rowKey)
    if T.rows[rowKey] then
        T.rows[rowKey] = nil
        T.onChange()
    end
end

function T.Apply(changeType, unitTag, beginTime, endTime, abilityId)
    local skill = ST.byId[abilityId]
    if not skill and ST.IsContingency(abilityId) then
        -- only the long "armed" buff counts, not the short effects left after it triggers
        if changeType ~= EFFECT_RESULT_FADED and endTime - beginTime < 15 then return end
        skill = ST.byKey.contingency
    end
    if not skill or not ST.sv.enabled[skill.key] or not watched(unitTag) then return end

    local rowKey = unitTag .. skill.key
    local row = T.rows[rowKey]
    local phase = skill.effects[abilityId]

    if changeType == EFFECT_RESULT_FADED then
        if not row or row.effectId ~= abilityId then return end
        -- waiting for the second hit: the first phase ending on time is expected
        if skill.kind == "phases" and phase == 1 and ST.sv.deepFissureTick == 2
            and GetGameTimeSeconds() > row.start + 2.5 then
            return
        end
        remove(rowKey)
        return
    end

    local start, finish = beginTime, endTime
    local repeatUntil

    if skill.kind == "phases" then
        local mode = ST.sv.deepFissureTick
        if phase == 1 and mode == 2 then
            finish = beginTime + skill.secondAt
        elseif phase == 2 then
            if mode == 1 then return end
            if mode == 2 and row then start = row.start end
        end
    elseif skill.kind == "waves" then
        local wave = ST.sv.incinerateWave
        if wave == 0 then
            finish = beginTime + skill.period
            repeatUntil = beginTime + skill.period * skill.waves
        else
            finish = beginTime + skill.period * wave
        end
    end

    if finish <= GetGameTimeSeconds() then return end
    put(rowKey, skill, unitTag, abilityId, start, finish).repeatUntil = repeatUntil
    T.onChange()
end

-- Seconds left, with the per skill correction. Advances repeating waves.
function T.Remaining(row, now)
    local offset = (ST.sv.offset[row.skill.key] or 0) / 1000
    local left = row.finish + offset - now
    if left <= 0 and row.repeatUntil and row.finish + row.skill.period <= row.repeatUntil + 0.1 then
        row.start = row.finish
        row.finish = row.finish + row.skill.period
        left = row.finish + offset - now
    end
    return left
end

function T.Clear()
    T.rows = {}
    T.onChange()
end

-- Picks up effects that were already running (after a loading screen or group change)
function T.Rescan()
    T.rows = {}
    local function scan(tag)
        for i = 1, GetNumBuffs(tag) do
            local _, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, i)
            T.Apply(EFFECT_RESULT_GAINED, tag, started, ending, abilityId)
        end
    end
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag then scan(tag) end
        end
    else
        scan("player")
    end
    T.onChange()
end

local function onEffect(_, changeType, _, _, unitTag, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
    T.Apply(changeType, unitTag, beginTime, endTime, abilityId)
end

-- /skt scan: prints long effects with their ids, to check what the game really sends
function T.ToggleScan()
    T.scanning = not T.scanning
    local group, own = ST.name .. "ScanGroup", ST.name .. "ScanPlayer"
    if T.scanning then
        local function print(_, changeType, _, _, unitTag, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
            if changeType ~= EFFECT_RESULT_GAINED or endTime - beginTime < 15 then return end
            d(string.format(L("%s: %d %s (%.0f с)"), unitTag, abilityId,
                zo_strformat("<<1>>", GetAbilityName(abilityId)), endTime - beginTime))
        end
        EVENT_MANAGER:RegisterForEvent(group, EVENT_EFFECT_CHANGED, print)
        EVENT_MANAGER:AddFilterForEvent(group, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        EVENT_MANAGER:RegisterForEvent(own, EVENT_EFFECT_CHANGED, print)
        EVENT_MANAGER:AddFilterForEvent(own, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    else
        EVENT_MANAGER:UnregisterForEvent(group, EVENT_EFFECT_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(own, EVENT_EFFECT_CHANGED)
    end
    d("Skill Timers: scan " .. (T.scanning and L("включён") or L("выключен")))
end

-- One filtered registration per id: the game drops everything else before it reaches Lua
function T.Register()
    for id in pairs(ST.byId) do
        local namespace = ST.name .. id
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_EFFECT_CHANGED, onEffect)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id)
    end
    -- unknown Contingency variants: all effects of the group and the player are checked
    local any, own = ST.name .. "AnyGroup", ST.name .. "AnyPlayer"
    local function onUnknown(...)
        local abilityId = select(16, ...)
        if not ST.byId[abilityId] and ST.IsContingency(abilityId) then onEffect(...) end
    end
    EVENT_MANAGER:RegisterForEvent(any, EVENT_EFFECT_CHANGED, onUnknown)
    EVENT_MANAGER:AddFilterForEvent(any, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EVENT_MANAGER:RegisterForEvent(own, EVENT_EFFECT_CHANGED, onUnknown)
    EVENT_MANAGER:AddFilterForEvent(own, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

    EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_PLAYER_ACTIVATED, T.Rescan)
    EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_GROUP_MEMBER_JOINED, T.Rescan)
    EVENT_MANAGER:RegisterForEvent(ST.name, EVENT_GROUP_MEMBER_LEFT, T.Rescan)
end
