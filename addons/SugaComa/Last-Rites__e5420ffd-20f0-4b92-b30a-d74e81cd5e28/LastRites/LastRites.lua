-- Last Rites 1.2.2
local NAME, TITLE, VERSION = "LastRites", "Last Rites", "1.2.2"
local HISTORY_LIMIT = 10
local SHIELD_MATCH_MS, DEBUG_SHIELD_MATCH_MS, ZERO_HIT_LIMIT = 5, 100, 32
local TRACE_LIMIT, TRACE_NAMESPACE = 120, NAME .. "ShieldTrace"
local EVENT_LIMITS = {["30 events"] = 30, ["60 events"] = 60, ["90 events"] = 90, ["120 events"] = 120}
local capacity = 30
local CAPTURE_WINDOWS = {["5 seconds"] = 5000, ["10 seconds"] = 10000,
    ["15 seconds"] = 15000, ["20 seconds"] = 20000, ["30 seconds"] = 30000,
    ["60 seconds"] = 60000, ["90 seconds"] = 90000, ["120 seconds"] = 120000}
local DIAGNOSTIC_LIMITS = {["256 events"] = 256, ["512 events"] = 512, ["1024 events"] = 1024}
local SAVED_DIAGNOSTIC_LIMIT = 2048
local DATE_FORMATS = {"Automatic by server", "UK (DD/MM/YY)", "US (MM/DD/YY)"}
local SERVER_DATE_FORMATS = {["EU Megaserver"] = DATE_FORMATS[2], ["NA Megaserver"] = DATE_FORMATS[3]}
local PAGE_SIZE, SCENE_NAME = 7, "LastRitesHistory"
local JOURNAL_ICON = "EsoUI/Art/TreeIcons/Gamepad/gp_tutorial_idexIcon_combat.dds"
local saved, scene, recap, rowPool, liveKeys, journalKeys, livePrompt
local latestDeath, latestSaved, refreshLive
local latestDiagnosticSkipped
local view, nativeWasHidden, reviewLatest
local journalSortIndex = 1
local JOURNAL_SORTS = {
    {sources = "One timeline", order = "Chronological", label = "Timeline / Time"},
    {sources = "One timeline", order = "By skill", label = "Timeline / Skill"},
    {sources = "By attacker", order = "Chronological", label = "Attacker / Time"},
    {sources = "By attacker", order = "By skill", label = "Attacker / Skill"},
}
local journalEntryInstalled = false
local deathIndex, pageIndex = 1, 1
local ring, first, count = {}, 1, 0
local zeroHits, zeroFirst, zeroCount, shieldSequence = {}, 1, 0, 0
local lastZeroDropTime
local shieldTrace, traceNext, traceCount = {}, 1, 0
local lastTraceDropTime, debugHealth, debugMaxHealth
local lastDroppedTime
local observedPlayers, siegeAbilities = {}, {}
local pending
local diagnosticEvents, diagnosticFirst, diagnosticCount = {}, 1, 0
local diagnosticSequence, lastDiagnosticDrop, diagnosticSample = 0, nil, {}
local effectSamples, effectSampleNext, activeEffectSamples = {}, 1, {}
local filters = {
    {"Direct", "Direct damage"}, {"DoT", "Damage over time"},
    {"Blocked", "Blocked damage"}, {"Shielded", "Shielded damage"},
    {"Heal", "Healing received"}, {"Absorbed", "Absorbed damage"}, {"Environment", "Environmental damage"},
    {"Physical", "Physical"}, {"Magic", "Magic"}, {"Fire", "Fire"},
    {"Cold", "Frost"}, {"Shock", "Shock"}, {"Poison", "Poison"},
    {"Disease", "Disease"}, {"Bleed", "Bleed"}, {"Oblivion", "Oblivion"},
    {"Earth", "Earth"}, {"Drown", "Drowning"}, {"Generic", "Generic"},
    {"Unknown", "Unknown element"},
}
local defaults = {mode = "Both", captureWindow = "30 seconds", eventLimit = "30 events", reopenRecap = true, debugShieldMatching = false,
    advancedDiagnostics = false, diagnosticWindow = "30 seconds", diagnosticLimit = "512 events",
    diagnosticEffectEvents = false, dateFormat = DATE_FORMATS[1],
    sources = "One timeline", order = "Chronological", filters = {}, deaths = {}}
for _, filter in ipairs(filters) do defaults.filters[filter[1]] = true end

local results, elements = {}, {}
local function Map(target, value, ...)
    for index = 1, select("#", ...) do
        local key = select(index, ...)
        if key ~= nil then target[key] = value end
    end
end

Map(results, "Direct", ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE,
    ACTION_RESULT_PRECISE_DAMAGE, ACTION_RESULT_WRECKING_DAMAGE)
Map(results, "DoT", ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL)
Map(results, "Heal", ACTION_RESULT_HEAL, ACTION_RESULT_CRITICAL_HEAL,
    ACTION_RESULT_HOT_TICK, ACTION_RESULT_HOT_TICK_CRITICAL)
Map(results, "Blocked", ACTION_RESULT_BLOCKED_DAMAGE)
Map(results, "Shielded", ACTION_RESULT_DAMAGE_SHIELDED)
Map(results, "Absorbed", ACTION_RESULT_ABSORBED)
Map(results, "Environment", ACTION_RESULT_FALL_DAMAGE, ACTION_RESULT_KILLED_BY_SUBZONE)
local effectResults = {}
Map(effectResults, "Effect gained", ACTION_RESULT_EFFECT_GAINED)
Map(effectResults, "Effect gained (duration)", ACTION_RESULT_EFFECT_GAINED_DURATION)
Map(effectResults, "Effect faded", ACTION_RESULT_EFFECT_FADED)
Map(elements, "Physical", DAMAGE_TYPE_PHYSICAL)
Map(elements, "Magic", DAMAGE_TYPE_MAGIC)
Map(elements, "Fire", DAMAGE_TYPE_FIRE)
Map(elements, "Cold", DAMAGE_TYPE_COLD)
Map(elements, "Shock", DAMAGE_TYPE_SHOCK)
Map(elements, "Poison", DAMAGE_TYPE_POISON)
Map(elements, "Disease", DAMAGE_TYPE_DISEASE)
Map(elements, "Bleed", DAMAGE_TYPE_BLEED)
Map(elements, "Oblivion", DAMAGE_TYPE_OBLIVION)
Map(elements, "Earth", DAMAGE_TYPE_EARTH)
Map(elements, "Drown", DAMAGE_TYPE_DROWN)
Map(elements, "Generic", DAMAGE_TYPE_GENERIC)

local function CleanName(name)
    return (name or ""):gsub("%^.*$", "")
end

local function ReadNumericDate(text)
    local first, second, year = text:match("^%s*(%d%d?)/(%d%d?)/(%d+)%s*$")
    if not year or (#year ~= 2 and #year ~= 4) then return end
    return tonumber(first), tonumber(second), tonumber(year)
end

local function FormatJournalDate(death)
    local display = saved.dateFormat
    if display == DATE_FORMATS[1] or not display then display = SERVER_DATE_FORMATS[GetWorldName()] end
    local original = death.date or ""
    if display ~= DATE_FORMATS[2] and display ~= DATE_FORMATS[3] then return original end

    local year, month, day
    if death.timestamp and GetDateElementsFromTimestamp then
        year, month, day = GetDateElementsFromTimestamp(death.timestamp)
    end
    if not year or not month or not day then
        local first, second
        first, second, year = ReadNumericDate(original)
        if not year then return original end
        if first > 12 then
            day, month = first, second
        elseif second > 12 then
            month, day = first, second
        else
            -- 21 December 2020 at noon UTC exposes the game's legacy slash-date order.
            local probeFirst, probeSecond = ReadNumericDate(GetDateStringFromTimestamp(1608552000))
            if probeFirst == 12 and probeSecond and probeSecond > 12 then month, day = first, second
            elseif probeFirst and probeFirst > 12 and probeSecond == 12 then day, month = first, second
            else return original end
        end
    end
    if month < 1 or month > 12 or day < 1 or day > 31 then return original end
    if display == DATE_FORMATS[2] then return string.format("%02d/%02d/%02d", day, month, year % 100) end
    return string.format("%02d/%02d/%02d", month, day, year % 100)
end

local function IsPvP()
    return IsInAvAZone() or IsInImperialCity() or IsActiveWorldBattleground()
        or GetCurrentBattlegroundId() > 0 or GetDuelInfo() == DUEL_STATE_DUELING
end

local function CaptureEnabled(pvp)
    return saved.mode == "Both" or saved.mode == (pvp and "PvP" or "PvE")
end

local function ReopenDeathRecap(pvp)
    if saved.reopenRecap and CaptureEnabled(pvp) and DEATH_RECAP and not DEATH_RECAP:IsWindowOpen() then
        DEATH_RECAP:SetWindowOpen(true)
    end
end

local function SyncDeathRecap()
    ReopenDeathRecap(IsPvP())
end

local function MarkSettingsDirty()
    if ZO_IsConsoleOrGameCoreUI() and AUTO_SAVING then AUTO_SAVING:MarkDirty() end
end

local function ResetCapture()
    ring, first, count = {}, 1, 0
    zeroHits, zeroFirst, zeroCount = {}, 1, 0
    lastZeroDropTime = nil
    shieldTrace, traceNext, traceCount = {}, 1, 0
    lastTraceDropTime = nil
    lastDroppedTime = nil
end

local function TrimCapture(now)
    local cutoff = now - (CAPTURE_WINDOWS[saved.captureWindow] or 30000)
    while count > 0 and ring[first].time < cutoff do
        ring[first] = nil
        first = first % capacity + 1
        count = count - 1
    end
    while zeroCount > 0 and zeroHits[zeroFirst].time < cutoff do
        zeroHits[zeroFirst] = nil
        zeroFirst = zeroFirst % ZERO_HIT_LIMIT + 1
        zeroCount = zeroCount - 1
    end
    return cutoff
end

local function ApplyEventLimit(value)
    local newCapacity = EVENT_LIMITS[value]
    if not newCapacity or newCapacity == capacity then return end
    TrimCapture(GetGameTimeMilliseconds())
    local rebuilt = {}
    local drop = math.max(0, count - newCapacity)
    if drop > 0 then lastDroppedTime = ring[(first + drop - 2) % capacity + 1].time end
    for offset = drop, count - 1 do
        rebuilt[#rebuilt + 1] = ring[(first + offset - 1) % capacity + 1]
    end
    ring, first, count, capacity = rebuilt, 1, #rebuilt, newCapacity
    saved.eventLimit = value
    MarkSettingsDirty()
end

local function RememberPlayer(unitTag)
    if not IsUnitPlayer(unitTag) then return end
    local name = CleanName(GetUnitName(unitTag))
    local display = CleanName(GetUnitDisplayName(unitTag))
    local now = GetGameTimeMilliseconds()
    local identity = {time = now, raw = name, display = display}
    if name ~= "" then observedPlayers[name] = identity end
    if display ~= "" then observedPlayers[display] = identity end
end

local function IsSiege(abilityId, ability)
    if not abilityId or abilityId == 0 then return false end
    if siegeAbilities[abilityId] == nil then
        local art = string.lower(GetAbilityIcon(abilityId) or "")
        local name = string.lower(ability)
        siegeAbilities[abilityId] = art:find("siege", 1, true) ~= nil
            or name:find("ballista", 1, true) ~= nil
            or name:find("trebuchet", 1, true) ~= nil
            or name:find("catapult", 1, true) ~= nil
            or name:find("oil pot", 1, true) ~= nil
            or name:find("boiling oil", 1, true) ~= nil
            or name:find("burning oil", 1, true) ~= nil
    end
    return siegeAbilities[abilityId]
end

local function IsAttack(kind)
    return kind == "Direct" or kind == "DoT" or kind == "Blocked"
end

local function IsCritical(result)
    return result == ACTION_RESULT_CRITICAL_DAMAGE or result == ACTION_RESULT_DOT_TICK_CRITICAL
        or result == ACTION_RESULT_CRITICAL_HEAL or result == ACTION_RESULT_HOT_TICK_CRITICAL
end

local function AddShieldTrace(kind, ability, abilityId, source, value, maxValue, oldValue, oldMaxValue)
    if not saved.debugShieldMatching or saved.mode == "Off" then return end
    local healthChange = kind == "HP changed"
    -- The lethal HP notification can follow EVENT_PLAYER_DEAD.
    if pending and not (healthChange and value == 0 and oldValue and oldValue > 0) then return end
    if not healthChange and IsUnitDead("player") then return end
    local pvp
    if pending then pvp = pending.pvp else pvp = IsPvP() end
    if not CaptureEnabled(pvp) then return end
    local now = GetGameTimeMilliseconds()
    shieldSequence = shieldSequence + 1
    local entry = (not pending and shieldTrace[traceNext]) or {}
    entry.kind, entry.ability, entry.abilityId, entry.source = kind, ability, abilityId, source
    entry.value, entry.maxValue, entry.oldValue, entry.oldMaxValue = value, maxValue, oldValue, oldMaxValue
    if pending then
        local trace = pending.shieldTrace or {}
        pending.shieldTrace = trace
        if #trace == TRACE_LIMIT then
            table.remove(trace, 1)
            pending.debugTraceFull = true
        end
        entry.age, entry.shieldSequence = pending.time - now, shieldSequence
        trace[#trace + 1] = entry
        return
    end
    if traceCount == TRACE_LIMIT then lastTraceDropTime = shieldTrace[traceNext].time end
    entry.time, entry.pvp, entry.shieldSequence = now, pvp, shieldSequence
    shieldTrace[traceNext] = entry
    traceNext = traceNext % TRACE_LIMIT + 1
    traceCount = math.min(traceCount + 1, TRACE_LIMIT)
end

local function OnShieldVisualUpdated(_, unitTag, visual, _, attribute, _, oldValue, newValue, oldMaxValue, newMaxValue)
    if unitTag ~= "player" or visual ~= ATTRIBUTE_VISUAL_POWER_SHIELDING or attribute ~= ATTRIBUTE_HEALTH then return end
    if oldValue == newValue and oldMaxValue == newMaxValue then return end
    AddShieldTrace("Shield bar changed", nil, nil, nil, newValue, newMaxValue, oldValue, oldMaxValue)
end

local function OnHealthUpdate(_, unitTag, _, powerType, value, maxValue)
    if unitTag ~= "player" or powerType ~= COMBAT_MECHANIC_FLAGS_HEALTH then return end
    local oldValue, oldMaxValue = debugHealth, debugMaxHealth
    debugHealth, debugMaxHealth = value, maxValue
    if oldValue == nil or (oldValue == value and oldMaxValue == maxValue) then return end
    if value > 0 and IsUnitDead("player") then return end
    AddShieldTrace("HP changed", nil, nil, nil, value, maxValue, oldValue, oldMaxValue)
end

local function OnShieldVisual(event, unitTag, visual, _, attribute, _, value, maxValue)
    if unitTag ~= "player" or visual ~= ATTRIBUTE_VISUAL_POWER_SHIELDING or attribute ~= ATTRIBUTE_HEALTH then return end
    local kind = event == EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED and "Shield bar gained" or "Shield bar removed"
    AddShieldTrace(kind, nil, nil, nil, value, maxValue)
end

local function OnShieldEffect(_, change, _, name, unitTag, _, _, _, _, _, _, abilityType, _, _, _, abilityId)
    if unitTag ~= "player" or change ~= EFFECT_RESULT_GAINED then return end
    name = CleanName(name)
    -- Some proc effects use a generic ability type. Keep the English name as a fallback.
    if abilityType == ABILITY_TYPE_DAMAGESHIELD or name == "Nibenay Bay Battlereeve" then
        AddShieldTrace("Shield effect gained", name, abilityId)
    elseif abilityType == ABILITY_TYPE_KNOCKBACK or abilityType == ABILITY_TYPE_AREATELEPORT then
        AddShieldTrace("Movement-type effect", name, abilityId)
    end
end

local function ConfigureShieldTrace(enabled)
    if enabled then
        debugHealth, debugMaxHealth = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH)
        EVENT_MANAGER:RegisterForEvent(TRACE_NAMESPACE, EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, OnShieldVisual)
        EVENT_MANAGER:RegisterForEvent(TRACE_NAMESPACE, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, OnShieldVisual)
        EVENT_MANAGER:RegisterForEvent(TRACE_NAMESPACE, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, OnShieldVisualUpdated)
        EVENT_MANAGER:RegisterForEvent(TRACE_NAMESPACE, EVENT_POWER_UPDATE, OnHealthUpdate)
        EVENT_MANAGER:AddFilterForEvent(TRACE_NAMESPACE, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
        EVENT_MANAGER:RegisterForEvent(TRACE_NAMESPACE, EVENT_EFFECT_CHANGED, OnShieldEffect)
        EVENT_MANAGER:RegisterForEvent(TRACE_NAMESPACE, EVENT_PLAYER_TELEPORTED_LOCALLY, function()
            if IsUnitInCombat("player") then AddShieldTrace("Local teleport notice") end
        end)
        for _, event in ipairs({EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,
            EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, EVENT_EFFECT_CHANGED}) do
            EVENT_MANAGER:AddFilterForEvent(TRACE_NAMESPACE, event, REGISTER_FILTER_UNIT_TAG, "player")
        end
    else
        debugHealth, debugMaxHealth = nil, nil
        for _, event in ipairs({EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,
            EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, EVENT_POWER_UPDATE, EVENT_EFFECT_CHANGED, EVENT_PLAYER_TELEPORTED_LOCALLY}) do
            EVENT_MANAGER:UnregisterForEvent(TRACE_NAMESPACE, event)
        end
    end
end

local function ResetDiagnostics()
    diagnosticEvents, diagnosticFirst, diagnosticCount = {}, 1, 0
    lastDiagnosticDrop, diagnosticSample = nil, {}
    effectSamples, effectSampleNext, activeEffectSamples = {}, 1, {}
end

local function SampleDiagnosticEffect(_, change, slot, _, unitTag, _, _, _, _, _, effectType,
    abilityType, statusType, _, targetId, abilityId, sourceType)
    if pending or unitTag ~= "player" or not slot or not abilityId or abilityId <= 0 or not targetId or targetId <= 0 then return end
    local faded = change == EFFECT_RESULT_FADED
    local refresh = change == EFFECT_RESULT_FULL_REFRESH or change == EFFECT_RESULT_UPDATED
    if not faded and not refresh and change ~= EFFECT_RESULT_GAINED then return end
    local previous = activeEffectSamples[slot]
    local description
    if faded then
        if previous and previous.abilityId == abilityId and previous.targetId == targetId
            and previous.sourceType == sourceType then description = previous.description end
        activeEffectSamples[slot] = nil
    end
    local snare = statusType == STATUS_EFFECT_TYPE_SNARE or abilityType == ABILITY_TYPE_SNARE
    if not faded and slot >= 0 and GetAbilityEffectDescription then
        local tooltip = GetAbilityEffectDescription(slot)
        if tooltip and tooltip:find("%S") then description = tooltip end
    end
    if snare and not description then description = "Reduced movement speed" end
    local sample = {abilityId = abilityId, targetId = targetId, sourceType = sourceType,
        frame = GetFrameTimeMilliseconds(), faded = faded, description = description,
        change = refresh and (change == EFFECT_RESULT_FULL_REFRESH and "Effect refreshed" or "Effect updated") or nil,
        harmful = snare or effectType == BUFF_EFFECT_TYPE_DEBUFF,
        beneficial = not snare and effectType == BUFF_EFFECT_TYPE_BUFF}
    if not faded then activeEffectSamples[slot] = sample end
    effectSamples[effectSampleNext] = sample
    effectSampleNext = effectSampleNext % DIAGNOSTIC_LIMITS[saved.diagnosticLimit] + 1
end

local function ConfigureDiagnosticEffects()
    local namespace = NAME .. "DiagnosticEffects"
    EVENT_MANAGER:UnregisterForEvent(namespace, EVENT_EFFECT_CHANGED)
    if saved.advancedDiagnostics and saved.diagnosticEffectEvents and saved.mode ~= "Off" then
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_EFFECT_CHANGED, SampleDiagnosticEffect)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    end
end

local function AttachEffectDescriptions(events)
    if #effectSamples == 0 then return end
    local function Key(frame, ability, target, sourceType, faded)
        return table.concat({frame, ability, target, sourceType, faded and 1 or 0}, "/")
    end
    local samples, callbacks = {}, {}
    for _, sample in ipairs(effectSamples) do
        if sample.sourceType then
            local key = Key(sample.frame, sample.abilityId, sample.targetId, sample.sourceType, sample.faded)
            if samples[key] == nil then samples[key] = sample else samples[key] = false end
        end
    end
    -- EFFECT_CHANGED has no source unit ID. Use its metadata only for a unique
    -- callback on the same target, ability, source type, lifecycle and frame.
    for _, event in ipairs(events) do
        if effectResults[event.result] and event.frame and event.abilityId and event.targetId and event.sourceType then
            local key = Key(event.frame, event.abilityId, event.targetId, event.sourceType,
                event.result == ACTION_RESULT_EFFECT_FADED)
            if callbacks[key] == nil then callbacks[key] = event else callbacks[key] = false end
        end
    end
    for key, event in pairs(callbacks) do
        local sample = samples[key]
        if event and not event.isError and sample then
            event.effectDescription, event.effectChange = sample.description, sample.change
            event.effectHarmful, event.effectBeneficial = sample.harmful or nil, sample.beneficial or nil
        end
    end
end

local function RecordDiagnostic(result, isError, ability, graphic, slot, source, sourceType,
    target, targetType, damage, powerType, damageType, shouldLog, sourceId, targetId, abilityId, overflow)
    if not saved.advancedDiagnostics or pending or targetType ~= COMBAT_UNIT_TYPE_PLAYER then return end
    if effectResults[result] and not saved.diagnosticEffectEvents then return end
    local pvp = IsPvP()
    if not CaptureEnabled(pvp) then return end
    local now = GetGameTimeMilliseconds()
    local frame = GetFrameTimeMilliseconds()
    local capacity = DIAGNOSTIC_LIMITS[saved.diagnosticLimit]
    local cutoff = now - CAPTURE_WINDOWS[saved.diagnosticWindow]
    while diagnosticCount > 0 and diagnosticEvents[diagnosticFirst].time < cutoff do
        diagnosticFirst = diagnosticFirst % capacity + 1
        diagnosticCount = diagnosticCount - 1
    end
    local position = (diagnosticFirst + diagnosticCount - 1) % capacity + 1
    if diagnosticCount == capacity then
        lastDiagnosticDrop = diagnosticEvents[position].time
        diagnosticFirst = diagnosticFirst % capacity + 1
    else
        diagnosticCount = diagnosticCount + 1
    end
    if diagnosticSample.frame ~= frame then
        diagnosticSample.frame = frame
        diagnosticSample.physicalResist = GetPlayerStat(STAT_PHYSICAL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS)
        diagnosticSample.spellResist = GetPlayerStat(STAT_SPELL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS)
    end
    if not diagnosticSample.latencyTime or now - diagnosticSample.latencyTime >= 1000 then
        diagnosticSample.latency = GetLatency and GetLatency() or nil
        diagnosticSample.latencyTime = now
    end
    local event = diagnosticEvents[position] or {}
    diagnosticEvents[position] = event
    diagnosticSequence = diagnosticSequence + 1
    event.sequence, event.time, event.frame, event.pvp = diagnosticSequence, now, frame, pvp
    event.result, event.isError, event.ability, event.graphic, event.slot = result, isError, ability, graphic, slot
    event.source, event.sourceType, event.sourceId = source, sourceType, sourceId
    event.target, event.targetType, event.targetId = target, targetType, targetId
    event.amount, event.powerType, event.damageType, event.shouldLog = damage, powerType, damageType, shouldLog
    event.abilityId, event.overflow = abilityId, overflow
    event.health, event.maxHealth = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH)
    event.physicalResist, event.spellResist = diagnosticSample.physicalResist, diagnosticSample.spellResist
    event.latency, event.latencyTime = diagnosticSample.latency, diagnosticSample.latencyTime
    return event.sequence
end

local function SnapshotDiagnostics(death)
    if diagnosticCount == 0 then return end
    local cutoff = death.time - CAPTURE_WINDOWS[saved.diagnosticWindow]
    local capacity = DIAGNOSTIC_LIMITS[saved.diagnosticLimit]
    local events, previousTime = {}, nil
    for offset = 0, diagnosticCount - 1 do
        local event = diagnosticEvents[(diagnosticFirst + offset - 1) % capacity + 1]
        if event.pvp == death.pvp and event.time >= cutoff then
            event.age = death.time - event.time
            event.delta = previousTime and event.time - previousTime
            previousTime, event.pvp = event.time, nil
            events[#events + 1] = event
        end
    end
    if #events > 0 then
        AttachEffectDescriptions(events)
        death.diagnostics = {events = events, full = lastDiagnosticDrop ~= nil and lastDiagnosticDrop >= cutoff}
    end
end

local function OnCombat(_, result, isError, ability, graphic, slot, source, sourceType,
    target, targetType, damage, powerType, damageType, shouldLog, sourceId, targetId, abilityId, overflow)
    local diagnosticId
    if saved.advancedDiagnostics then
        diagnosticId = RecordDiagnostic(result, isError, ability, graphic, slot, source, sourceType,
            target, targetType, damage, powerType, damageType, shouldLog, sourceId, targetId, abilityId, overflow)
    end
    if result == ACTION_RESULT_KNOCKBACK then
        if saved.debugShieldMatching and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER then
            AddShieldTrace("Knockback", ability, abilityId, CleanName(source))
        end
        return
    end
    local kind = results[result]
    local trackPair = (IsAttack(kind) or kind == "Shielded")
        and sourceId and sourceId > 0 and targetId and targetId > 0
    local fullyShieldedCandidate = trackPair and IsAttack(kind) and damage == 0
    if isError or not kind or targetType ~= COMBAT_UNIT_TYPE_PLAYER
        or saved.mode == "Off" or pending or (damage <= 0 and kind ~= "Environment" and not fullyShieldedCandidate) then return end
    -- Fall and lethal terrain can be reported as damage from the player to itself.
    local ownSource = sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        or sourceType == COMBAT_UNIT_TYPE_PLAYER_COMPANION
        or (sourceId and sourceId > 0 and sourceId == targetId)
    if ownSource and kind ~= "Environment" and kind ~= "Heal" then return end
    local now = GetGameTimeMilliseconds()
    local pvp = IsPvP()
    if not CaptureEnabled(pvp) then return end
    source = CleanName(source)
    ability = ability or ""
    if ability == "" and abilityId and abilityId > 0 then ability = GetAbilityName(abilityId) end
    if trackPair or saved.debugShieldMatching then shieldSequence = shieldSequence + 1 end
    if fullyShieldedCandidate then
        TrimCapture(now)
        local position = (zeroFirst + zeroCount - 1) % ZERO_HIT_LIMIT + 1
        local candidate = zeroHits[position] or {}
        if zeroCount == ZERO_HIT_LIMIT then lastZeroDropTime = candidate.time end
        candidate.time, candidate.pvp, candidate.sourceId, candidate.shieldTarget = now, pvp, sourceId, targetId
        candidate.shieldSequence, candidate.ability, candidate.abilityId = shieldSequence, ability, abilityId
        candidate.kind, candidate.element = kind, elements[damageType] or "Unknown"
        candidate.critical = IsCritical(result)
        candidate.diagnosticId = diagnosticId
        zeroHits[position] = candidate
        if zeroCount == ZERO_HIT_LIMIT then zeroFirst = zeroFirst % ZERO_HIT_LIMIT + 1
        else zeroCount = zeroCount + 1 end
        return
    end
    if not ability or ability == "" then ability = kind == "Environment" and "Environment" or "Unknown ability" end
    local duel, opponent, opponentDisplay
    if pvp then duel, opponent, opponentDisplay = GetDuelInfo() end
    local selfCast = sourceType == COMBAT_UNIT_TYPE_PLAYER or (sourceId and sourceId > 0 and sourceId == targetId)
    local player = selfCast or sourceType == COMBAT_UNIT_TYPE_GROUP
        or (sourceType == COMBAT_UNIT_TYPE_OTHER and IsDecoratedDisplayName(source))
        or (duel == DUEL_STATE_DUELING and source ~= ""
            and (source == CleanName(opponent) or source == CleanName(opponentDisplay)))
    local health, maxHealth = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH)
    local physicalResist = GetPlayerStat(STAT_PHYSICAL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS)
    local spellResist = GetPlayerStat(STAT_SPELL_RESIST, STAT_BONUS_OPTION_APPLY_BONUS)
    TrimCapture(now)
    local position = (first + count - 1) % capacity + 1
    if count == capacity then lastDroppedTime = ring[position].time end
    ring[position] = {
        time = now, pvp = pvp, name = source, sourceId = sourceId, ability = ability,
        kind = kind, element = elements[damageType] or "Unknown", amount = damage,
        player = player, displayName = selfCast and CleanName(GetUnitDisplayName("player")) or nil,
        siege = pvp and (IsInAvAZone() or IsInImperialCity()) and IsSiege(abilityId, ability),
        critical = IsCritical(result),
        shieldTarget = trackPair and targetId or nil, shieldSequence = (trackPair or saved.debugShieldMatching) and shieldSequence or nil,
        slot = slot, abilityId = abilityId, diagnosticId = diagnosticId,
        health = health, maxHealth = maxHealth, physicalResist = physicalResist, spellResist = spellResist,
        eligible = not ownSource,
    }
    if count == capacity then
        first = first % capacity + 1
    else
        count = count + 1
    end
end

local function SourceLabel(hit)
    local name = hit.displayName or hit.name
    if name ~= "" then return hit.siege and name .. " [Siege]" or name end
    if hit.siege then return "Siege" end
    return hit.unknownPlayer and "Unknown player" or "Unknown source"
end

local function DiagnosticSource(event)
    if event.accountName then return event.accountName end
    local legacy = event.displayName
    if legacy and legacy ~= "" and legacy ~= "Unknown source" and legacy ~= "Unknown player" and legacy ~= "Siege" then
        return (legacy:gsub(" %[Siege%]$", ""))
    end
    return CleanName(event.source)
end

local function IsRemotePlayerSource(event)
    return event.sourceType == COMBAT_UNIT_TYPE_OTHER or event.sourceType == COMBAT_UNIT_TYPE_GROUP
end

local function AddLinkedAccountAnchors(events, hits, anchors)
    local linked, characters = {}, {}
    for _, hit in ipairs(hits) do
        if hit.diagnosticId then linked[hit.diagnosticId] = hit end
    end
    for _, event in ipairs(events) do
        if event.sourceId and event.sourceId > 0 and IsRemotePlayerSource(event) then
            local raw = CleanName(event.source)
            if raw ~= "" and not IsDecoratedDisplayName(raw) then
                local previous = characters[event.sourceId]
                if previous == nil then characters[event.sourceId] = raw
                elseif previous ~= raw then characters[event.sourceId] = false end
            end
        end
    end
    for _, event in ipairs(events) do
        local hit = linked[event.sequence]
        local character = characters[event.sourceId]
        if hit and character and hit.sourceId == event.sourceId and event.time and not event.isError
            and IsRemotePlayerSource(event) and not anchors[event.sequence] then
            local display = hit.displayName or DiagnosticSource(event)
            if IsDecoratedDisplayName(display or "") then
                anchors[event.sequence] = {character = character, account = display}
            end
        end
    end
end

local function AssociateDiagnosticSources(events, anchors, localAccount)
    local units = {}
    for _, event in ipairs(events) do
        local name = CleanName(event.source)
        if not event.accountName and IsDecoratedDisplayName(name) then event.accountName = name end
        if event.sourceType == COMBAT_UNIT_TYPE_PLAYER and localAccount ~= "" then
            event.accountName = localAccount
        end
        if event.targetType == COMBAT_UNIT_TYPE_PLAYER and localAccount ~= "" then
            event.targetAccountName = localAccount
        end
        local anchor = anchors[event.sequence]
        if anchor and event.time and event.sourceId and event.sourceId > 0 then
            local unit = units[event.sourceId]
            if not unit then
                unit = {account = anchor.account, character = anchor.character, times = {}}
                units[event.sourceId] = unit
            end
            if unit.account ~= anchor.account or unit.character ~= anchor.character then unit.conflict = true end
            unit.times[#unit.times + 1] = event.time
        end
    end
    -- A recycled ID or contradictory observation invalidates the association for this recording.
    for _, event in ipairs(events) do
        local unit = units[event.sourceId]
        if unit then
            local name = CleanName(event.source)
            if (name ~= "" and name ~= unit.character and name ~= unit.account)
                or (event.accountName and event.accountName ~= unit.account) then
                unit.conflict = true
            end
        end
    end
    for _, event in ipairs(events) do
        local unit = units[event.sourceId]
        if unit and not unit.conflict and not event.accountName and not event.isError and event.time
            and IsRemotePlayerSource(event)
            and CleanName(event.source) == unit.character then
            for _, time in ipairs(unit.times) do
                if math.abs(event.time - time) <= 2000 then
                    event.accountName = unit.account
                    break
                end
            end
        end
    end
end

local function FinishDeath()
    local death = pending
    if not death then return end
    pending = nil
    local players = {}
    for index = 1, GetNumKillingAttacks() do
        local raw, _, _, _, player, _, _, minion, display, platform = GetKillingAttackerInfo(index)
        if player and (not minion or minion == "") then
            raw, display, platform = CleanName(raw), CleanName(display), CleanName(platform)
            local identity = {raw = raw, display = platform ~= "" and platform or display}
            for _, name in ipairs({raw, display, platform}) do
                if name ~= "" then
                    local previous = players[name]
                    if previous and (previous.conflict or previous.raw ~= raw or previous.display ~= identity.display) then
                        players[name] = {conflict = true}
                    else
                        players[name] = identity
                    end
                end
            end
        end
    end
    local accepted = {}
    local diagnosticById, anchors
    if death.diagnostics then
        diagnosticById, anchors = {}, {}
        for _, event in ipairs(death.diagnostics.events) do diagnosticById[event.sequence] = event end
    end
    for _, hit in ipairs(death.hits) do
        local observed = observedPlayers[hit.name]
        if observed and (observed.time > hit.time or hit.time - observed.time > 30000) then observed = nil end
        local known = players[hit.name] or observed
        if hit.kind == "Heal" or not death.pvp or (hit.eligible and (hit.siege or hit.player or known)) then
            local native = players[hit.name]
            local display = hit.displayName
            if (not display or display == "") and native then display = native.display end
            if (not display or display == "") and observed then display = observed.display end
            if display and display ~= "" then
                hit.displayName = display
            elseif IsDecoratedDisplayName(hit.name) then
                hit.displayName = hit.name
            elseif hit.name == "" and (hit.player or known) then
                hit.displayName = nil
                hit.unknownPlayer = true
            end
            hit.age = death.time - hit.time
            local event = diagnosticById and hit.diagnosticId and diagnosticById[hit.diagnosticId]
            if event and hit.displayName then
                event.accountName = hit.displayName
                local identity = native and native.raw and native
                    or observed and hit.time - observed.time <= 2000 and observed
                if identity and identity.raw ~= "" and identity.display == hit.displayName
                    and (event.sourceType == COMBAT_UNIT_TYPE_OTHER or event.sourceType == COMBAT_UNIT_TYPE_GROUP) then
                    anchors[event.sequence] = {character = identity.raw, account = hit.displayName}
                end
            end
            if not event then hit.diagnosticId = nil end
            hit.time, hit.pvp, hit.eligible, hit.player = nil, nil, nil, nil
            accepted[#accepted + 1] = hit
        else
            death.excluded = death.excluded + 1
        end
    end
    if death.diagnostics then
        AddLinkedAccountAnchors(death.diagnostics.events, accepted, anchors)
        AssociateDiagnosticSources(death.diagnostics.events, anchors, CleanName(GetUnitDisplayName("player")))
        death.diagnostics.hasResolvedAccounts = true
    end
    death.hits, death.time = accepted, nil
    latestDeath, latestSaved, latestDiagnosticSkipped = death, false, false
    if refreshLive then refreshLive() end
end

local function OnDeath()
    if pending then return end
    latestDeath, latestSaved = nil, false
    if saved.mode == "Off" then return end
    local now = GetGameTimeMilliseconds()
    local pvp = IsPvP() or IsDuelingDeath()
    if not CaptureEnabled(pvp) then
        ResetCapture()
        ResetDiagnostics()
        return
    end
    ReopenDeathRecap(pvp)
    local cutoff = TrimCapture(now)
    local timestamp = GetTimeStamp()
    pending = {
        time = now, timestamp = timestamp, date = GetDateStringFromTimestamp(timestamp), clock = GetTimeString(),
        zone = GetUnitZone("player"), character = CleanName(GetUnitName("player")), pvp = pvp, hits = {}, excluded = 0, full = lastDroppedTime ~= nil and lastDroppedTime >= cutoff,
    }
    if saved.advancedDiagnostics then SnapshotDiagnostics(pending) end
    ResetDiagnostics()
    local coverageStart = math.max(cutoff, lastDroppedTime and lastDroppedTime + 1 or cutoff,
        lastZeroDropTime and lastZeroDropTime + 1 or cutoff)
    pending.shieldMatchCoverageAge = now - coverageStart
    if saved.debugShieldMatching then
        pending.debugTraceFull = lastTraceDropTime and lastTraceDropTime >= cutoff
        if traceCount > 0 then
            pending.shieldTrace = {}
            for offset = 0, traceCount - 1 do
                local entry = shieldTrace[(traceNext - traceCount + offset - 1) % TRACE_LIMIT + 1]
                if entry.pvp == pvp and entry.time >= cutoff then
                    entry.age, entry.time, entry.pvp = now - entry.time, nil, nil
                    pending.shieldTrace[#pending.shieldTrace + 1] = entry
                end
            end
        end
    end
    for offset = 0, count - 1 do
        local hit = ring[(first + offset - 1) % capacity + 1]
        if hit.pvp == pvp then
            pending.hits[#pending.hits + 1] = hit
        end
    end
    if zeroCount > 0 then
        pending.zeroHits = {}
        for offset = 0, zeroCount - 1 do
            local candidate = zeroHits[(zeroFirst + offset - 1) % ZERO_HIT_LIMIT + 1]
            if candidate.pvp == pvp then
                candidate.age = now - candidate.time
                candidate.time, candidate.pvp = nil, nil
                pending.zeroHits[#pending.zeroHits + 1] = candidate
            end
        end
    end
    ResetCapture()
    local thisDeath = pending
    zo_callLater(function()
        if pending == thisDeath then FinishDeath() end
    end, 2000)
end

local function Bucket(list, index, key, name)
    if not index[key] then
        local group = {heading = name}
        index[key] = group
        list[#list + 1] = group
    end
    return index[key]
end

-- Project records saved by the grouped-card test builds into the original view.
local function ReadJournalHit(hit, death)
    if hit.kind then return hit end
    local kind = results[hit.result]
    if not kind then return nil end
    local sample = hit.statIndex and death.stats and death.stats[hit.statIndex]
    local ability = hit.ability
    if (not ability or ability == "") and hit.abilityId and hit.abilityId > 0 then
        ability = GetAbilityName(hit.abilityId)
    end
    if not ability or ability == "" then ability = kind == "Environment" and "Environment" or "Unknown ability" end
    return {
        age = hit.age, kind = kind, element = elements[hit.damageType] or "Unknown",
        amount = hit.amount, abilityId = hit.abilityId, ability = ability, slot = hit.slot,
        name = (hit.sourceIndex and death.sourceNames and death.sourceNames[hit.sourceIndex]) or "",
        sourceId = hit.sourceId, unknownPlayer = hit.unknownPlayer, siege = hit.siege,
        critical = hit.result == ACTION_RESULT_CRITICAL_DAMAGE or hit.result == ACTION_RESULT_DOT_TICK_CRITICAL
            or hit.result == ACTION_RESULT_CRITICAL_HEAL or hit.result == ACTION_RESULT_HOT_TICK_CRITICAL,
        health = hit.health, maxHealth = sample and sample[1],
        physicalResist = sample and sample[2], spellResist = sample and sample[3],
    }
end

local function IsVisibleHit(hit)
    return saved.filters[hit.kind] and (hit.kind == "Heal" or saved.filters[hit.element])
end

local function FindShieldPairs(death)
    local window = saved.debugShieldMatching and DEBUG_SHIELD_MATCH_MS or SHIELD_MATCH_MS
    local attacks, shields, paired, hidden = {}, {}, {}, {}
    for _, hit in ipairs(death.hits) do
        if hit.shieldTarget and hit.shieldSequence then
            if hit.kind == "Shielded" then shields[#shields + 1] = hit
            elseif IsAttack(hit.kind) then attacks[#attacks + 1] = hit end
        end
    end
    for _, hit in ipairs(death.zeroHits or {}) do attacks[#attacks + 1] = hit end

    local candidates, candidateCounts = {}, {}
    for _, shield in ipairs(shields) do
        local choice, count = nil, 0
        for _, attack in ipairs(attacks) do
            if attack.sourceId == shield.sourceId and attack.shieldTarget == shield.shieldTarget
                and math.abs(shield.age - attack.age) < window then
                count = count + 1
                choice = attack
                candidateCounts[attack] = (candidateCounts[attack] or 0) + 1
            end
        end
        if count == 1 and shield.age + window <= (death.shieldMatchCoverageAge or math.huge)
            and (not saved.debugShieldMatching or choice.shieldSequence > shield.shieldSequence)
            and choice.ability and choice.ability ~= ""
            and choice.ability ~= "Unknown ability" then
            candidates[shield] = choice
        end
    end

    for shield, attack in pairs(candidates) do
        if candidateCounts[attack] == 1 and IsVisibleHit(shield) then
            if attack.amount == nil then
                local display = {}
                for key, value in pairs(shield) do display[key] = value end
                display.ability, display.abilityId = attack.ability, attack.abilityId
                display.diagnosticId = attack.diagnosticId or shield.diagnosticId
                display.shieldDiagnosticId = shield.diagnosticId
                display.shieldMatch = {kind = attack.kind, element = attack.element, critical = attack.critical,
                    amount = shield.amount, ability = shield.ability}
                paired[shield] = display
            elseif IsVisibleHit(attack) then
                local display = {}
                for key, value in pairs(attack) do display[key] = value end
                display.shieldDiagnosticId = shield.diagnosticId
                display.shieldMatch = {amount = shield.amount, ability = shield.ability}
                paired[attack], hidden[shield] = display, true
            end
        end
    end
    return paired, hidden
end

local function BuildShieldTrace(trace)
    local candidates, displayed = {}, {}
    for index, entry in ipairs(trace) do
        if entry.kind == "Shield bar gained" or entry.kind == "Shield effect gained" then
            for following = index + 1, #trace do
                local other = trace[following]
                -- The bar and effect callbacks can land a few milliseconds apart.
                if entry.age - other.age > 5 or other.kind == "Shield bar removed" then break end
                local bar, effect = entry, other
                if entry.kind == "Shield effect gained" then bar, effect = other, entry end
                if bar.kind == "Shield bar gained" and bar.value and bar.value > 0
                    and effect.kind == "Shield effect gained" and effect.ability and effect.ability ~= "" then
                    candidates[bar] = candidates[bar] == nil and effect or false
                    candidates[effect] = candidates[effect] == nil and bar or false
                end
            end
        end
    end
    for _, entry in ipairs(trace) do
        local other = candidates[entry]
        if not other or candidates[other] ~= entry then
            displayed[#displayed + 1] = entry
        elseif entry.kind == "Shield bar gained" then
            displayed[#displayed + 1] = {
                kind = entry.kind, ability = other.ability, value = entry.value,
                age = entry.age, shieldSequence = entry.shieldSequence,
            }
        end
    end
    return displayed
end

local function BuildRows(death, sourceMode, order)
    local rows, sources, sourceKeys = {}, {}, {}
    local paired, hidden = FindShieldPairs(death)
    if sourceMode ~= "By attacker" then sources[1] = {} end
    for _, record in ipairs(death.hits) do
        local hit
        if not hidden[record] then
            hit = paired[record] or ReadJournalHit(record, death)
        end
        if hit and IsVisibleHit(hit) then
            local key = hit.displayName or hit.name
            if key == "" then key = hit.sourceId and hit.sourceId > 0 and hit.sourceId or SourceLabel(hit) end
            local group = sources[1]
            if sourceMode == "By attacker" then
                local heading = SourceLabel(hit)
                group = Bucket(sources, sourceKeys, key, heading)
            end
            group[#group + 1] = hit
        end
    end
    for _, group in ipairs(sources) do
        if group.heading then rows[#rows + 1] = {heading = group.heading} end
        if order == "By skill" then
            local skills, skillKeys = {}, {}
            for _, hit in ipairs(group) do
                local key, name = hit.ability, hit.ability
                if hit.slot == ACTION_SLOT_TYPE_LIGHT_ATTACK then key, name = "light", "Light attacks"
                elseif hit.slot == ACTION_SLOT_TYPE_HEAVY_ATTACK then key, name = "heavy", "Heavy attacks" end
                local skill = Bucket(skills, skillKeys, key, name)
                skill[#skill + 1] = hit
            end
            for _, skill in ipairs(skills) do
                rows[#rows + 1] = {heading = "  " .. skill.heading}
                for _, hit in ipairs(skill) do rows[#rows + 1] = hit end
            end
        else
            for _, hit in ipairs(group) do rows[#rows + 1] = hit end
        end
    end
    if saved.debugShieldMatching and death.shieldTrace and #death.shieldTrace > 0 then
        local trace = BuildShieldTrace(death.shieldTrace)
        if sourceMode == "By attacker" or order == "By skill" then
            rows[#rows + 1] = {heading = "Debug trace"}
            for _, entry in ipairs(trace) do rows[#rows + 1] = {trace = entry} end
        else
            local merged, index = {}, 1
            for _, hit in ipairs(rows) do
                while trace[index] and (trace[index].age > hit.age
                    or (trace[index].age == hit.age and trace[index].shieldSequence < (hit.shieldSequence or math.huge))) do
                    merged[#merged + 1] = {trace = trace[index]}
                    index = index + 1
                end
                merged[#merged + 1] = hit
            end
            for remaining = index, #trace do merged[#merged + 1] = {trace = trace[remaining]} end
            rows = merged
        end
    end
    return rows
end

local pageCount = 1
local liveLayer = GetString(SI_KEYBINDINGS_LAYER_USER_INTERFACE_SHORTCUTS)
local liveLayerOwned = false
local liveStripScene, comparePrompt, liveActive, nativeDeath
local FALLBACK_ICON = "EsoUI/Art/Icons/icon_missing.dds"

-- ESO owns its attack rows, anchors, animations and scroll extents. Keep
-- our timeline in a sibling scroller, including when viewing the journal.
local renderGeneration = 0
local function RestoreRecap()
    if not view then return end
    renderGeneration = renderGeneration + 1
    view = nil
    recap.scrollContainer:SetHidden(true)
    rowPool:ReleaseAllObjects()
    recap.native:SetHidden(nativeWasHidden)
    nativeWasHidden = nil
end

local function StartRecap(mode)
    RestoreRecap()
    -- IsHidden also reflects hidden parents during a scene transition.
    nativeWasHidden = recap.native:IsControlHidden()
    recap.native:SetHidden(true)
    view = mode
    recap.scrollContainer:SetHidden(false)
end

local function CreateTimelinePanel(native)
    local container = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Timeline", native.control, "ZO_ScrollContainer_Gamepad")
    container:SetHidden(true)
    container:SetAnchorFill(native.scrollContainer)
    ZO_Scroll_Gamepad_SetScrollIndicatorSide(container.scrollIndicator, native.control, RIGHT, 793, 366, true)
    local child = container.scroll:GetNamedChild("Child")
    child:SetResizeToFitDescendents(false)
    child:SetDimensions(740, 112)

    local function Header(suffix, y, font, align)
        local label = WINDOW_MANAGER:CreateControl(NAME .. suffix, child, CT_LABEL)
        label:SetAnchor(TOPLEFT, child, TOPLEFT, 18, y)
        label:SetWidth(704)
        label:SetFont(font)
        label:SetHorizontalAlignment(align)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        return label
    end
    local title = Header("TimelineTitle", 0, "ZoFontGamepadBold48", TEXT_ALIGN_CENTER)
    local status = Header("TimelineStatus", 72, "ZoFontGamepad27", TEXT_ALIGN_RIGHT)
    local line = WINDOW_MANAGER:CreateControl(NAME .. "TimelineDivider", child, CT_TEXTURE)
    line:SetAnchor(TOPLEFT, child, TOPLEFT, 18, 63)
    line:SetDimensions(704, 2)
    line:SetColor(0.88, 0.81, 0.63, 1)
    local attacks = WINDOW_MANAGER:CreateControl(NAME .. "TimelineCards", child, CT_CONTROL)
    attacks:SetAnchor(TOPLEFT, child, TOPLEFT, 18, 112)
    attacks:SetDimensions(704, 1)
    return {control = native.control, native = native.scrollContainer, scrollContainer = container,
        child = child, title = title, status = status, attacks = attacks}
end

local function RecapAmountColor(kind)
    if kind == "Heal" then return 0.55, 1, 0.56 end
    if kind == "Shielded" or kind == "Absorbed" then return 0.65, 0.87, 1 end
    return 1, 0.44, 0.44
end

local function RecapAmountLabel(kind)
    if kind == "Heal" then return "HEAL" end
    if kind == "Shielded" then return "SHLD" end
    if kind == "Absorbed" then return "ABS" end
    return GetString(SI_DEATH_RECAP_DAMAGE_LABEL)
end

local function FormatHitSnapshot(hit)
    if hit.maxHealth == nil or hit.health == nil
        or hit.physicalResist == nil or hit.spellResist == nil then return "" end
    local healthColor = "FFD700"
    if hit.health < hit.maxHealth then
        if hit.kind == "Heal" then
            healthColor = "8CFF8F"
        elseif hit.kind == "Shielded" or hit.kind == "Absorbed" then
            healthColor = "A6DEFF"
        else
            healthColor = "FF7070"
        end
    end
    local function Number(value)
        return zo_strformat(SI_NUMBER_FORMAT, value)
    end
    return string.format("HP: |c%s%s|r / |cFFD700%s|r  |  Resistances: Physical %s  Spell %s",
        healthColor, Number(hit.health), Number(hit.maxHealth), Number(hit.physicalResist), Number(hit.spellResist))
end

local function FormatHitAmount(hit)
    local prefix = "-"
    if hit.kind == "Heal" then
        prefix = "+"
    elseif hit.kind == "Shielded" or hit.kind == "Absorbed" then
        prefix = ""
    end
    return prefix .. zo_strformat(SI_NUMBER_FORMAT, hit.amount)
end

local function FormatShieldTrace(entry)
    local title = entry.kind
    local details = entry.ability
    if (not details or details == "") and entry.abilityId and entry.abilityId > 0 then
        details = GetAbilityName(entry.abilityId)
    end
    if entry.kind == "Shield bar gained" and details and details ~= "" and entry.value then
        return "|cA6DEFF" .. details .. " · " .. zo_strformat(SI_NUMBER_FORMAT, entry.value) .. " shield gained|r"
    end
    if details and details ~= "" then title = title .. " · " .. details end
    if entry.source and entry.source ~= "" then title = title .. " · " .. entry.source end
    if entry.oldValue ~= nil then
        title = title .. " · " .. zo_strformat(SI_NUMBER_FORMAT, entry.oldValue)
        if entry.oldMaxValue and entry.oldMaxValue ~= entry.maxValue then
            title = title .. " / " .. zo_strformat(SI_NUMBER_FORMAT, entry.oldMaxValue)
        end
        title = title .. " → " .. zo_strformat(SI_NUMBER_FORMAT, entry.value)
        if entry.maxValue then title = title .. " / " .. zo_strformat(SI_NUMBER_FORMAT, entry.maxValue) end
    elseif entry.value ~= nil then
        title = title .. " · " .. zo_strformat(SI_NUMBER_FORMAT, entry.value)
        if entry.kind == "Shield bar removed" then
            if entry.maxValue and entry.maxValue > 0 then
                title = title .. " of " .. zo_strformat(SI_NUMBER_FORMAT, entry.maxValue)
            end
            title = title .. " reported at removal"
        elseif entry.maxValue and entry.maxValue ~= entry.value then
            title = title .. " / " .. zo_strformat(SI_NUMBER_FORMAT, entry.maxValue)
        end
    end
    return "|cA6DEFF" .. title .. "|r"
end

local inspection, inspectorPanel, inspectorKeys
local DELETE_DIAGNOSTICS_DIALOG = "LAST_RITES_DELETE_DIAGNOSTICS"
local INSPECTOR_ROW_HEIGHT, INSPECTOR_HEADING_HEIGHT = 134, 44
local INSPECTOR_MATCH_MS = 5
local diagnosticResults = {}
Map(diagnosticResults, {"Stunned", "ESO reported a stun-related result for this action."}, ACTION_RESULT_STUNNED)
Map(diagnosticResults, {"Queued", "ESO queued this action. This callback reports its queue status."}, ACTION_RESULT_QUEUED)
Map(diagnosticResults, {"Death notification", "ESO reported the target's death. The damage is recorded on a separate callback if available."}, ACTION_RESULT_DIED)
Map(diagnosticResults, {"Resource restored"}, ACTION_RESULT_POWER_ENERGIZE)
Map(diagnosticResults, {"Insufficient resource"}, ACTION_RESULT_INSUFFICIENT_RESOURCE)
Map(diagnosticResults, {"Immune"}, ACTION_RESULT_IMMUNE)
Map(diagnosticResults, {"Dodged"}, ACTION_RESULT_DODGED)
Map(diagnosticResults, {"Missed"}, ACTION_RESULT_MISS)
Map(diagnosticResults, {"Resisted"}, ACTION_RESULT_RESIST)
Map(diagnosticResults, {"Interrupted"}, ACTION_RESULT_INTERRUPT)
Map(diagnosticResults, {"Knocked back"}, ACTION_RESULT_KNOCKBACK)
Map(diagnosticResults, {"Rooted"}, ACTION_RESULT_ROOTED)
Map(diagnosticResults, {"Snared"}, ACTION_RESULT_SNARED)
Map(diagnosticResults, {"Silenced"}, ACTION_RESULT_SILENCED)
Map(diagnosticResults, {"Killing blow"}, ACTION_RESULT_KILLING_BLOW)

local diagnosticResources = {}
Map(diagnosticResources, "Magicka", COMBAT_MECHANIC_FLAGS_MAGICKA)
Map(diagnosticResources, "Stamina", COMBAT_MECHANIC_FLAGS_STAMINA)
Map(diagnosticResources, "Health", COMBAT_MECHANIC_FLAGS_HEALTH)
Map(diagnosticResources, "Ultimate", COMBAT_MECHANIC_FLAGS_ULTIMATE)
Map(diagnosticResources, "Mount stamina", COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA)
Map(diagnosticResources, "Werewolf", COMBAT_MECHANIC_FLAGS_WEREWOLF)
Map(diagnosticResources, "Daedric", COMBAT_MECHANIC_FLAGS_DAEDRIC)
Map(diagnosticResources, "Unspecified", COMBAT_MECHANIC_FLAGS_INVALID)

local diagnosticUnitTypes = {}
Map(diagnosticUnitTypes, "None", COMBAT_UNIT_TYPE_NONE)
Map(diagnosticUnitTypes, "Local player", COMBAT_UNIT_TYPE_PLAYER)
Map(diagnosticUnitTypes, "Player pet", COMBAT_UNIT_TYPE_PLAYER_PET)
Map(diagnosticUnitTypes, "Group member", COMBAT_UNIT_TYPE_GROUP)
Map(diagnosticUnitTypes, "Target dummy", COMBAT_UNIT_TYPE_TARGET_DUMMY)
Map(diagnosticUnitTypes, "Other unit", COMBAT_UNIT_TYPE_OTHER)
Map(diagnosticUnitTypes, "Player companion", COMBAT_UNIT_TYPE_PLAYER_COMPANION)

local diagnosticSlotTypes = {}
Map(diagnosticSlotTypes, "Normal ability", ACTION_SLOT_TYPE_NORMAL_ABILITY)
Map(diagnosticSlotTypes, "Weapon attack", ACTION_SLOT_TYPE_WEAPON_ATTACK)
Map(diagnosticSlotTypes, "Ultimate", ACTION_SLOT_TYPE_ULTIMATE)
Map(diagnosticSlotTypes, "Other", ACTION_SLOT_TYPE_OTHER)
Map(diagnosticSlotTypes, "Block", ACTION_SLOT_TYPE_BLOCK)
Map(diagnosticSlotTypes, "Light attack", ACTION_SLOT_TYPE_LIGHT_ATTACK)
Map(diagnosticSlotTypes, "Heavy attack", ACTION_SLOT_TYPE_HEAVY_ATTACK)

local diagnosticAmounts = {
    Direct = {"Direct damage", "FF8585"},
    DoT = {"Damage over time", "FF8585"},
    Blocked = {"Blocked damage", "FF8585"},
    Environment = {"Environmental damage", "FF8585"},
    Heal = {"Healing", "8CFF8F"},
    Shielded = {"Shielded damage", "A6DEFF"},
    Absorbed = {"Absorbed damage", "A6DEFF"},
}

local function DiagnosticStatus(event)
    local status = diagnosticResults[event.result]
    local resource = event.powerType ~= COMBAT_MECHANIC_FLAGS_INVALID and diagnosticResources[event.powerType]
    if event.result == ACTION_RESULT_INSUFFICIENT_RESOURCE and resource then
        return "Not enough " .. resource
    end
    if event.result == ACTION_RESULT_POWER_ENERGIZE and resource then
        return resource .. " restored"
    end
    if status then return status[1], status[2] end
end

local function DiagnosticEffect(event)
    local lifecycle = effectResults[event.result]
    if not lifecycle then return end
    local colour = event.effectHarmful and "FF8585" or event.effectBeneficial and "8CFF8F" or "FFD78A"
    return event.effectChange or lifecycle, event.effectDescription, colour
end

local function FindHircineCompanion(events, index)
    local event = events[index]
    local function Role(candidate)
        if candidate.isError or not candidate.amount or candidate.amount <= 0 then return end
        if candidate.abilityId == 58325 and results[candidate.result] == "Heal" then return "heal" end
        if candidate.abilityId == 137209 and candidate.result == ACTION_RESULT_POWER_ENERGIZE
            and candidate.powerType == COMBAT_MECHANIC_FLAGS_STAMINA then return "stamina" end
    end
    local role = Role(event)
    if not role or not event.time or not event.sourceId or event.sourceId == 0
        or not event.targetId or event.targetId == 0 then return end
    local first = index
    while first > 1 and events[first - 1].time == event.time do first = first - 1 end
    local matches, companion = 0, nil
    for position = first, #events do
        local candidate = events[position]
        if candidate.time ~= event.time then break end
        if candidate.sourceId == event.sourceId and candidate.targetId == event.targetId then
            local candidateRole = Role(candidate)
            if candidateRole then
                matches = matches + 1
                if candidateRole ~= role then companion = candidate end
            end
        end
    end
    if matches == 2 then return companion end
end

local function FormatDiagnosticSummary(events, index)
    local event = events[index]
    local ability = event.ability and event.ability ~= "" and event.ability or "Unknown ability"
    local source = DiagnosticSource(event)
    local resource = event.powerType ~= COMBAT_MECHANIC_FLAGS_INVALID and diagnosticResources[event.powerType]
    local status, explanation = DiagnosticStatus(event)
    local kind = results[event.result]
    local style = diagnosticAmounts[kind]
    local lifecycle, description, effectColour = DiagnosticEffect(event)
    local headline, colour = status or lifecycle or "Combat notification", effectColour or "FFD78A"
    local function Number(value)
        return value and zo_strformat(SI_NUMBER_FORMAT, value) or "Unavailable"
    end
    if event.result == ACTION_RESULT_INSUFFICIENT_RESOURCE or event.isError then
        headline = ability .. " failed  |  " .. (status or "Action error")
        explanation = nil
    elseif event.result == ACTION_RESULT_POWER_ENERGIZE and event.amount then
        headline = ability .. "  |  +" .. Number(event.amount) .. " " .. (resource or "resource")
        colour = "A6DEFF"
    elseif style then
        if kind == "Shielded" or kind == "Absorbed" then
            headline = ability .. "  |  " .. Number(event.amount) .. " absorbed"
        else
            headline = ability .. "  |  " .. style[1] .. " " .. Number(event.amount)
            local element = elements[event.damageType]
            if kind ~= "Heal" and element then headline = headline .. "  |  " .. element end
            if IsCritical(event.result) then headline = headline .. "  |  Critical" end
        end
        colour = style[2]
    elseif description then
        local short = description:gsub("%s+", " ")
        headline = ability .. "  |  " .. lifecycle .. "  |  " .. short
    else
        headline = ability .. "  |  " .. headline
    end
    local companion = FindHircineCompanion(events, index)
    if companion then
        local label = kind == "Heal" and "Stamina restored" or "Healing"
        explanation = "Paired callback  |  " .. label .. " +" .. Number(companion.amount)
    end
    local previous = events[index - 1]
    local sameHP = previous and event.health ~= nil and event.maxHealth ~= nil
        and event.health == previous.health and event.maxHealth == previous.maxHealth
    local lines = {
        string.format("|c%s%s|r", colour, headline),
        string.format("%+.3f s relative to death  |  Sampled HP %s / %s%s", -event.age / 1000,
            Number(event.health), Number(event.maxHealth), sameHP and "  |  Same HP reading" or ""),
    }
    if source ~= "" then lines[#lines + 1] = "Source  " .. source end
    if explanation then lines[#lines + 1] = explanation end
    return table.concat(lines, "\n")
end

local function JournalInspection(death, rows)
    local recording = death and death.diagnostics
    if not saved.advancedDiagnostics or not recording or #recording.events == 0 then return end
    local events = recording.events
    local bySequence, selectable, chronological, linked = {}, {}, {}, false
    for index, event in ipairs(events) do bySequence[event.sequence] = index end
    for rowIndex, row in ipairs(rows) do
        if not row.heading and not row.trace then
            local index = row.diagnosticId and bySequence[row.diagnosticId]
            local shieldIndex = row.shieldDiagnosticId and bySequence[row.shieldDiagnosticId]
            local start = index
            if shieldIndex and index and math.abs(events[shieldIndex].age - events[index].age) <= INSPECTOR_MATCH_MS then
                start = math.min(start, shieldIndex)
            end
            local card = {rowIndex = rowIndex, eventIndex = index, start = start,
                age = index and events[index].age or row.age, ability = row.ability}
            selectable[#selectable + 1], chronological[#chronological + 1] = card, card
            if index then linked = true end
        end
    end
    table.sort(chronological, function(a, b)
        if a.age ~= b.age then return a.age > b.age end
        if a.eventIndex ~= b.eventIndex then return (a.eventIndex or math.huge) < (b.eventIndex or math.huge) end
        return a.rowIndex < b.rowIndex
    end)
    local cursor, firstUnused = 1, 1
    for position, card in ipairs(chronological) do
        while events[cursor] and events[cursor].age > card.age do cursor = cursor + 1 end
        card.start = math.max(firstUnused, card.start or cursor)
        firstUnused = math.max(card.start, card.eventIndex and (card.eventIndex + 1) or 1)
        local previous = chronological[position - 1]
        if previous then previous.nextCard = card end
    end
    return {death = death, recording = recording, selectable = selectable, linked = linked, controls = {}, selection = 1}
end

local function InspectorWindow(state, card)
    local events = state.recording.events
    local first, stop = 1, #events + 1
    local previewStop = stop
    if card and card.eventIndex then
        local nextCard = card.nextCard
        first, stop = card.start, nextCard and nextCard.start or stop
        if nextCard and nextCard.nextCard then previewStop = nextCard.nextCard.start end
    end
    local entries, height = {}, 0
    for index = first, #events do
        if index >= previewStop then break end
        if index == stop then
            -- Preview only the first timestamp of the next recap window.
            height = height + INSPECTOR_HEADING_HEIGHT
        elseif index > stop and events[index].age ~= events[stop].age then
            break
        end
        entries[#entries + 1] = {index = index, top = height, preview = index >= stop}
        height = height + INSPECTOR_ROW_HEIGHT
    end
    return entries, height, stop, previewStop > stop
end

local function FormatDiagnostic(event)
    local function Value(value)
        if value == nil then return "Unavailable" end
        if value == "" then return "(empty)" end
        return tostring(value)
    end
    local function Enum(value, label)
        return value == nil and "Unavailable" or string.format("%s (%s)", label or "Unknown", Value(value))
    end
    local function Identity(name, id, unitType, account)
        local label = diagnosticUnitTypes[unitType]
        if unitType == COMBAT_UNIT_TYPE_OTHER and account then label = "Other player" end
        local display = name and name ~= "" and name or "No name supplied by ESO"
        return string.format("%s  |  Unit ID %s  |  %s", display, Value(id), Enum(unitType, label))
    end
    local function Heading(label)
        return "|cFFD78A" .. label .. "|r"
    end
    local function Secondary(label)
        return "|cB8C3CC" .. label .. "|r"
    end
    local kind = results[event.result]
    local amountStyle = diagnosticAmounts[kind]
    local status, statusExplanation = DiagnosticStatus(event)
    local effect, description, effectColour = DiagnosticEffect(event)
    local resultLabel = status or effectResults[event.result] or (amountStyle and amountStyle[1])
    local headline, colour, explanation = resultLabel, effectColour or "FFD78A"
    if status then
        explanation = statusExplanation or "ESO reported this result for the action."
        if event.result == ACTION_RESULT_POWER_ENERGIZE then colour = "A6DEFF" end
    elseif effect then
        headline = effect
        explanation = description or "ESO reported a change to an effect on the target."
    elseif amountStyle and not event.isError then
        headline = amountStyle[1] .. "  " .. Value(event.amount)
        colour = amountStyle[2]
        explanation = "Amount is the value reported for this combat result."
    else
        headline = "Combat notification"
        explanation = "The result code and callback value below are supplied by ESO."
    end
    if event.isError then
        headline = "Action error  |  " .. (resultLabel or "Unknown result")
        colour = "FF8585"
    end
    local critical = IsCritical(event.result) and "Critical"
        or (kind == "Direct" or kind == "DoT" or kind == "Heal") and "Non-critical" or "Unspecified"
    local element = elements[event.damageType] or (event.damageType == DAMAGE_TYPE_NONE and "None")
    local gap = event.delta and (event.delta .. " ms since previous callback") or "Previous callback unavailable"
    if event.delta == 0 then gap = "Same millisecond as previous callback" end
    local source = DiagnosticSource(event)
    local account = event.accountName or IsDecoratedDisplayName(source)
    local offset = event.time and event.frame and string.format("%+d ms", event.time - event.frame) or "Unavailable"
    local network = "Latency sample  Unavailable"
    if event.latency then
        network = string.format("Latency sample  %s ms", Value(event.latency))
        if event.time and event.latencyTime then
            network = network .. string.format("  |  %d ms before callback", event.time - event.latencyTime)
        end
    end
    local summary = table.concat({
        Heading("Event summary"),
        string.format("|c%s%s|r  |  %s", colour, headline, Value(event.ability)),
        explanation,
        "", Heading("Source and target"),
        "Source  " .. Identity(source, event.sourceId, event.sourceType, account),
        "Target  " .. Identity(event.targetAccountName or CleanName(event.target), event.targetId, event.targetType,
            IsDecoratedDisplayName(CleanName(event.target))),
        Secondary("Raw source  " .. Value(event.source) .. "  |  Raw target  " .. Value(event.target)),
        "", Heading("Defensive state"),
        string.format("|cA6DEFFHP sampled at callback  %s / %s|r", Value(event.health), Value(event.maxHealth)),
        string.format("|cA6DEFFFrame resistances  Physical %s  |  Spell %s|r", Value(event.physicalResist), Value(event.spellResist)),
    }, "\n")
    return summary .. "\n\n" .. table.concat({
        Heading("Timing and network"),
        string.format("%+.3f s relative to death  |  %s", -event.age / 1000, gap),
        string.format("Local callback  %s ms  |  Frame  %s ms", Value(event.time), Value(event.frame)),
        "Callback minus frame timestamp  " .. offset,
        network,
        Secondary("Times show local arrival. The same HP reading can appear on multiple callbacks."),
        "", Heading("Raw API information"),
        Secondary(string.format("Ability ID  %s  |  Result  %s  |  %s", Value(event.abilityId), Enum(event.result, resultLabel), critical)),
        Secondary(string.format("%s  %s  |  Overflow %s", amountStyle and not event.isError and "Amount" or "Callback value",
            Value(event.amount), Value(event.overflow))),
        Secondary(string.format("Damage type  %s  |  Power type  %s", Enum(event.damageType, element),
            Enum(event.powerType, diagnosticResources[event.powerType]))),
        Secondary(string.format("Graphic ID  %s  |  Action slot type  %s", Value(event.graphic),
            Enum(event.slot, diagnosticSlotTypes[event.slot]))),
        Secondary(string.format("Log flag  %s  |  Error flag  %s", Value(event.shouldLog), Value(event.isError))),
        Secondary("Callback value and overflow depend on the result. Power type identifies the resource when supplied."),
        Secondary("Graphic ID identifies the visual. The slot describes the action type. ESO supplies the log and error flags."),
    }, "\n")
end

local function HighlightInspectionRow(state, selection, highlight)
    local selected = state.selectable[selection]
    local control = selected and state.controls[selected.rowIndex]
    if control then
        control.lastRitesSelected = highlight
        if highlight then control:SetEdgeColor(1, 0.82, 0.35, 1)
        else control:SetEdgeColor(0.58, 0.62, 0.66, 0.85) end
    end
    return control
end

local function SetJournalScroll(container, offset)
    local scroll = container.scroll
    local _, extents = scroll:GetScrollExtents()
    if extents <= 0 then return end
    offset = math.max(0, math.min(extents, offset))
    if container.scrollbar then
        ZO_Scroll_ScrollAbsoluteInstantly(container, offset)
    else
        -- The gamepad death recap has a scroll indicator and no scrollbar.
        container.timeline:Stop()
        container.scrollValue = offset / extents * 100
        scroll:SetVerticalScroll(offset)
        ZO_UpdateScrollFade(container.useFadeGradient, scroll, ZO_SCROLL_DIRECTION_VERTICAL, ZO_GetScrollMaxFadeGradientSize(container))
    end
end

local function FollowJournalScroll()
    local state = inspection
    if not state or state.eventIndex or state.movingSelection then return end
    local scroll = recap.scrollContainer.scroll
    local top, bottom = scroll:GetTop(), scroll:GetBottom()
    if not top or not bottom then return end
    local candidate, distance
    for index, selected in ipairs(state.selectable) do
        local control = state.controls[selected.rowIndex]
        local rowTop, rowBottom
        if control then rowTop, rowBottom = control:GetTop(), control:GetBottom() end
        if rowTop and rowBottom then
            local center = (rowTop + rowBottom) / 2
            if center >= top and center <= bottom then
                if index == state.selection then return end
                local rowDistance = math.abs(index - state.selection)
                if not distance or rowDistance < distance then candidate, distance = index, rowDistance end
            end
        end
    end
    if candidate then
        HighlightInspectionRow(state, state.selection, false)
        state.selection = candidate
        HighlightInspectionRow(state, candidate, true)
        KEYBIND_STRIP:UpdateKeybindButtonGroup(journalKeys)
    end
end

local function SelectJournalEvent(offset)
    local state = inspection
    if not state or #state.selectable == 0 then return end
    HighlightInspectionRow(state, state.selection, false)
    state.selection = math.max(1, math.min(#state.selectable, state.selection + offset))
    local control = HighlightInspectionRow(state, state.selection, true)
    local container = recap.scrollContainer
    if control then
        local top, bottom = control:GetTop(), control:GetBottom()
        local scrollTop, scrollBottom = container.scroll:GetTop(), container.scroll:GetBottom()
        if top and bottom and scrollTop and scrollBottom then
            local _, scrollOffset = container.scroll:GetScrollOffsets()
            state.movingSelection = true
            if top < scrollTop then SetJournalScroll(container, scrollOffset + top - scrollTop)
            elseif bottom > scrollBottom then SetJournalScroll(container, scrollOffset + bottom - scrollBottom) end
            state.movingSelection = nil
        end
    end
    KEYBIND_STRIP:UpdateKeybindButtonGroup(journalKeys)
end

local function RenderInspectorCards()
    local state = inspection
    local events = state.recording.events
    local list = inspectorPanel.list
    local _, offset = list.scroll:GetScrollOffsets()
    local height = list.scroll:GetHeight()
    local visible, nearest = 0, nil
    for position, entry in ipairs(state.entries) do
        if entry.top + INSPECTOR_ROW_HEIGHT > offset and entry.top < offset + height then
            if not nearest or math.abs(position - state.callbackSelection) < math.abs(nearest - state.callbackSelection) then
                nearest = position
            end
            visible = visible + 1
            local row = inspectorPanel.cards[visible]
            if not row then
                row = inspectorPanel.createCard(visible)
                inspectorPanel.cards[visible] = row
            end
            local event = events[entry.index]
            local card = row.lastRitesCard
            local diagnostic = FormatDiagnosticSummary(events, entry.index)
            local summary, snapshot = diagnostic:match("^([^\n]+)\n([^\n]+)")
            local companion = diagnostic:match("\n(Paired callback[^\n]+)$")
            local texture = event.abilityId and event.abilityId > 0 and GetAbilityIcon(event.abilityId)
            local source = DiagnosticSource(event)
            card.source:SetText(string.format("%d/%d  %s", entry.index, #events, source))
            card.time:SetText(string.format("%+.3fs", -event.age / 1000))
            card.skill:SetText(companion and (summary .. "\n" .. companion) or summary)
            card.snapshot:SetText(snapshot:match("Sampled HP.*") or snapshot)
            card.icon:SetTexture(texture and texture ~= "" and texture or FALLBACK_ICON)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, list.scrollChild, TOPLEFT, 0, entry.top)
            row:SetHeight(124)
            row:SetAlpha(entry.preview and 0.8 or 1)
            row.lastRitesCallback = position
            row:SetHidden(false)
        end
    end
    if not state.movingCallback and nearest then state.callbackSelection = nearest end
    for index, row in ipairs(inspectorPanel.cards) do
        if index > visible then row:SetHidden(true)
        elseif row.lastRitesCallback == state.callbackSelection then row:SetEdgeColor(1, 0.82, 0.35, 1)
        else row:SetEdgeColor(0.58, 0.62, 0.66, 0.85) end
    end
    KEYBIND_STRIP:UpdateKeybindButtonGroup(inspectorKeys)
end

local function ShowDiagnosticEvent(offset)
    local state = inspection
    local list = inspectorPanel.list
    state.callbackSelection = math.max(1, math.min(#state.entries, state.callbackSelection + offset))
    local entry = state.entries[state.callbackSelection]
    local _, scrollOffset = list.scroll:GetScrollOffsets()
    local height = list.scroll:GetHeight()
    state.movingCallback = true
    if entry.top < scrollOffset then SetJournalScroll(list, entry.top)
    elseif entry.top + INSPECTOR_ROW_HEIGHT > scrollOffset + height then
        SetJournalScroll(list, entry.top + INSPECTOR_ROW_HEIGHT - height)
    end
    RenderInspectorCards()
    state.movingCallback = nil
end

local function ToggleDiagnosticDetails()
    local state = inspection
    local list = inspectorPanel.list
    local details = inspectorPanel.details
    state.showRaw = not state.showRaw
    list:SetDisabled(state.showRaw)
    list:SetScrollIndicatorEnabled(not state.showRaw)
    list:SetAlpha(state.showRaw and 0 or 1)
    details:SetDisabled(not state.showRaw)
    details:SetHidden(not state.showRaw)
    if state.showRaw then
        local index = state.entries[state.callbackSelection].index
        local events = state.recording.events
        inspectorPanel.title:SetText(string.format("Event Inspector  |  Callback %d/%d", index, #events))
        inspectorPanel.body:SetText(FormatDiagnostic(events[index]))
        details.timeline:Stop()
        details:ResetToTop()
    else
        inspectorPanel.title:SetText(state.windowTitle)
    end
    KEYBIND_STRIP:UpdateKeybindButtonGroup(inspectorKeys)
end

local function LoadInspectorWindow(state, selected)
    local events = state.recording.events
    local entries, height, stop, showPreview = InspectorWindow(state, selected)
    state.entries, state.callbackSelection = entries, 1
    if selected and selected.eventIndex then
        state.windowTitle = string.format("%s  |  %+.3fs to %s", selected.ability, -selected.age / 1000,
            events[stop] and string.format("before %+.3fs", -events[stop].age / 1000) or "death")
    else
        state.windowTitle = "Recorded callbacks"
        if state.recording.full then state.windowTitle = state.windowTitle .. "  |  Earlier events dropped" end
    end
    local list = inspectorPanel.list
    list.scrollChild:SetHeight(height)
    list:SetAlpha(1)
    list:SetScrollIndicatorEnabled(true)
    inspectorPanel.title:SetText(state.windowTitle)
    inspectorPanel.details:SetDisabled(true)
    inspectorPanel.details:SetHidden(true)
    inspectorPanel.nextWindow:SetHidden(not showPreview)
    if showPreview then
        local firstPreview = 1
        while not entries[firstPreview].preview do firstPreview = firstPreview + 1 end
        inspectorPanel.nextWindow:ClearAnchors()
        inspectorPanel.nextWindow:SetAnchor(TOPLEFT, list.scrollChild, TOPLEFT, 12, entries[firstPreview].top - INSPECTOR_HEADING_HEIGHT + 5)
        inspectorPanel.nextWindow:SetText(string.format("Next recap card  |  %+.3fs", -events[stop].age / 1000))
    end
    list.timeline:Stop()
    list:ResetToTop()
end

local function OpenInspector()
    local state = inspection
    if not state or state.eventIndex then return end
    FollowJournalScroll()
    local selected = state.selectable[state.selection]
    if state.linked and not selected.eventIndex then return end
    if not state.recording.hasResolvedAccounts then
        -- Project legacy data for display without rewriting existing SavedVariables.
        local events, anchors = {}, {}
        for index, event in ipairs(state.recording.events) do
            local copy = {}
            for key, value in pairs(event) do copy[key] = value end
            events[index] = copy
        end
        AddLinkedAccountAnchors(events, state.death.hits or {}, anchors)
        AssociateDiagnosticSources(events, anchors, CleanName(GetUnitDisplayName("player")))
        state.recording = {events = events, full = state.recording.full, hasResolvedAccounts = true}
    end
    state.showRaw, state.fullRecording = false, not state.linked
    state.eventIndex = selected and selected.eventIndex or 1
    LoadInspectorWindow(state, selected)
    local container = recap.scrollContainer
    local _, offset = container.scroll:GetScrollOffsets()
    state.scrollOffset = offset
    container.timeline:Stop()
    container:DisableUpdateHandler()
    container:SetDisabled(true)
    state.recapScrollIndicator = container.scrollIndicatorEnabled
    container:SetScrollIndicatorEnabled(false)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(journalKeys)
    KEYBIND_STRIP:AddKeybindButtonGroup(inspectorKeys)
    inspectorPanel:SetHidden(false)
    inspectorPanel.list:SetDisabled(false)
    RenderInspectorCards()
end

local function CloseInspector(returnToJournal)
    if not inspection or not inspection.eventIndex then return end
    KEYBIND_STRIP:RemoveKeybindButtonGroup(inspectorKeys)
    inspectorPanel.list:SetDisabled(true)
    inspectorPanel.details:SetDisabled(true)
    inspectorPanel:SetHidden(true)
    local container = recap.scrollContainer
    container:EnableUpdateHandler()
    container:SetDisabled(false)
    container:SetScrollIndicatorEnabled(inspection.recapScrollIndicator)
    SetJournalScroll(container, inspection.scrollOffset)
    inspection.eventIndex, inspection.scrollOffset, inspection.entries = nil, nil, nil
    if returnToJournal then KEYBIND_STRIP:AddKeybindButtonGroup(journalKeys) end
end

local function CreateInspectorKeys()
    local keys = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {name = function() return inspection.showRaw and "Callback list" or "Full details" end,
            keybind = "UI_SHORTCUT_PRIMARY", callback = ToggleDiagnosticDetails},
        {name = "Previous callback", keybind = "UI_SHORTCUT_LEFT_TRIGGER",
            visible = function() return not inspection.showRaw end,
            enabled = function() return inspection.callbackSelection > 1 end, callback = function() ShowDiagnosticEvent(-1) end},
        {name = "Next callback", keybind = "UI_SHORTCUT_RIGHT_TRIGGER",
            visible = function() return not inspection.showRaw end,
            enabled = function() return inspection.callbackSelection < #inspection.entries end, callback = function() ShowDiagnosticEvent(1) end},
        {name = function() return inspection.fullRecording and "Card window" or "All callbacks" end,
            keybind = "UI_SHORTCUT_QUATERNARY",
            visible = function() return inspection.linked and not inspection.showRaw end, callback = function()
                local state = inspection
                state.fullRecording = not state.fullRecording
                local selected
                if not state.fullRecording then selected = state.selectable[state.selection] end
                LoadInspectorWindow(state, selected)
                RenderInspectorCards()
            end},
        {name = "Delete recording", keybind = "UI_SHORTCUT_TERTIARY", callback = function()
            ZO_Dialogs_ShowPlatformDialog(DELETE_DIAGNOSTICS_DIALOG, inspection.death)
        end},
    }
    ZO_Gamepad_AddBackNavigationKeybindDescriptors(keys, GAME_NAVIGATION_TYPE_BUTTON, function()
        if inspection.showRaw then ToggleDiagnosticDetails() else CloseInspector(true) end
    end)
    return keys
end

local function Refresh()
    if not view then return end
    local death
    if view == "journal" then death = saved.deaths[deathIndex]
    else death = latestDeath end
    local sorting = view == "journal" and JOURNAL_SORTS[journalSortIndex] or saved
    local rows = death and BuildRows(death, sorting.sources, sorting.order) or {}
    inspection = view == "journal" and JournalInspection(death, rows) or nil
    local pageSize = view == "latest" and PAGE_SIZE or math.max(1, #rows)
    pageCount = math.max(1, math.ceil(#rows / pageSize))
    pageIndex = math.min(pageIndex, pageCount)

    recap.title:SetText(TITLE)
    local status = view == "journal" and "No deaths saved yet" or "No captured death"
    if death then
        local context
        if view == "journal" then
            context = string.format("%d/%d  |  %s %s", deathIndex, #saved.deaths, FormatJournalDate(death), death.clock)
        elseif view == "live" then
            context = latestSaved and "Saved to Journal" or "Current death"
        else
            context = latestSaved and "Saved to Journal" or "Last death  |  " .. death.clock
        end
        status = string.format("%s  |  %s", context, death.pvp and "PvP" or "PvE")
        if view == "latest" then status = status .. string.format("  |  Page %d/%d", pageIndex, pageCount) end
        if death.full then status = status .. "  |  Buffer full" end
        if saved.debugShieldMatching and death.debugTraceFull then status = status .. "  |  Debug trace full" end
        if view ~= "journal" and latestDiagnosticSkipped then status = status .. "  |  Diagnostic storage full" end
        if #rows == 0 then status = status .. "  |  No matching hits" end
    end
    recap.status:SetText(status)

    rowPool:ReleaseAllObjects()
    local parent, contentHeight = recap.attacks, 0
    local previous
    local function RenderRow(index)
        local hit = rows[(pageIndex - 1) * pageSize + index]
        if not hit then return end
        local row = rowPool:AcquireObject()
        row:SetHidden(false)
        if inspection then
            inspection.controls[index] = row
            local selected = inspection.selectable[inspection.selection]
            if selected and selected.rowIndex == index then HighlightInspectionRow(inspection, inspection.selection, true) end
        end
        local card = row.lastRitesCard
        local heading = hit.heading ~= nil
        local trace = hit.trace
        local snapshot = (heading or trace) and "" or FormatHitSnapshot(hit)
        local height = heading and 42 or (snapshot == "" and 96 or 124)
        contentHeight = contentHeight + (previous and 10 or 0) + height
        row:SetHeight(height)
        card.source:SetText(heading and hit.heading or trace and "Debug trace" or SourceLabel(hit))
        card.time:SetHidden(heading)
        card.amount:SetHidden(heading or trace ~= nil)
        card.skill:SetHidden(heading)
        card.icon:SetHidden(heading or trace ~= nil)
        card.snapshot:SetHidden(snapshot == "")
        card.snapshot:SetText(snapshot)
        if trace then
            local sign = trace.age < 0 and "+" or "-"
            card.time:SetText(string.format("%s%.3fs", sign, math.abs(trace.age) / 1000))
            card.skill:SetText(FormatShieldTrace(trace))
        elseif not heading then
            local texture = hit.abilityId and hit.abilityId > 0 and GetAbilityIcon(hit.abilityId)
            card.icon:SetTexture(texture and texture ~= "" and texture or FALLBACK_ICON)
            card.time:SetText(string.format("-%.3fs", hit.age / 1000))
            local match = hit.shieldMatch
            local outcome = match and match.kind and match or hit
            local category = outcome.kind == "Heal" and "Heal" or (outcome.kind .. " / " .. outcome.element)
            local ability = hit.ability
            if hit.kind == "Shielded" and not match then ability = "Attack not identified" end
            local skill = string.format("%s |cCACDD0(%s%s)|r",
                string.upper(ability), outcome.critical and "Critical " or "", category)
            if match then
                skill = skill .. "\n|cA6DEFF" .. zo_strformat(SI_NUMBER_FORMAT, match.amount)
                    .. " absorbed by " .. match.ability .. " (likely match)|r"
            elseif hit.kind == "Shielded" then
                skill = skill .. "\n|cA6DEFFShield: " .. hit.ability .. "|r"
            end
            card.skill:SetText(skill)
            local fullyShielded = match and hit.kind == "Shielded"
            card.amount:SetText(fullyShielded and ("0 " .. RecapAmountLabel("Direct"))
                or (FormatHitAmount(hit) .. " " .. RecapAmountLabel(hit.kind)))
            local red, green, blue = RecapAmountColor(fullyShielded and "Direct" or hit.kind)
            card.amount:SetColor(red, green, blue, 1)
        end
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, previous or parent, previous and BOTTOMLEFT or TOPLEFT, 0, previous and 10 or 0)
        previous = row
    end
    renderGeneration = renderGeneration + 1
    local generation = renderGeneration
    local function RenderBatch(firstRow)
        if generation ~= renderGeneration or not view then return end
        local lastRow = math.min(pageSize, firstRow + 15)
        for index = firstRow, lastRow do RenderRow(index) end
        parent:SetHeight(math.max(1, contentHeight))
        recap.child:SetHeight(112 + contentHeight + 16)
        if lastRow < pageSize then
            zo_callLater(function() RenderBatch(lastRow + 1) end, 0)
        end
    end
    RenderBatch(1)
    recap.scrollContainer:ResetToTop()
end

local function NavigateDeath(offset)
    if view ~= "journal" then return end
    deathIndex = math.max(1, math.min(#saved.deaths, deathIndex + offset))
    pageIndex = 1
    Refresh()
    KEYBIND_STRIP:UpdateKeybindButtonGroup(journalKeys)
end

local function NavigatePage(offset)
    pageIndex = math.max(1, math.min(pageCount, pageIndex + offset))
    Refresh()
end

local function CycleJournalSort()
    if view ~= "journal" or #saved.deaths == 0 then return end
    journalSortIndex = journalSortIndex % #JOURNAL_SORTS + 1
    pageIndex = 1
    Refresh()
    KEYBIND_STRIP:UpdateKeybindButtonGroup(journalKeys)
end

local function CanSaveDeath()
    return latestDeath ~= nil and not latestSaved
        and (view == "latest" or (view == "live" and IsUnitDead("player")))
end

local function SaveDeath()
    if not CanSaveDeath() then return end
    local journalDeath = latestDeath
    if journalDeath.diagnostics then
        local total = #journalDeath.diagnostics.events
        for index = 1, math.min(#saved.deaths, HISTORY_LIMIT - 1) do
            local recording = saved.deaths[index].diagnostics
            if recording then total = total + #recording.events end
        end
        if total > SAVED_DIAGNOSTIC_LIMIT then
            journalDeath = {}
            for key, value in pairs(latestDeath) do journalDeath[key] = value end
            journalDeath.diagnostics = nil
            latestDiagnosticSkipped = true
        end
    end
    latestSaved = true
    table.insert(saved.deaths, 1, journalDeath)
    if #saved.deaths > HISTORY_LIMIT then table.remove(saved.deaths) end
    MarkSettingsDirty()
    Refresh()
    livePrompt:SetHidden(true)
    KEYBIND_STRIP:UpdateKeybindButtonGroup(view == "live" and liveKeys or journalKeys)
end

local function StopLive()
    nativeDeath = nil
    if not liveActive then return end
    liveActive = false
    comparePrompt:SetHidden(true)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(liveKeys)
    livePrompt:SetHidden(true)
    if liveStripScene then
        liveStripScene:RemoveTemporaryFragment(KEYBIND_STRIP_GAMEPAD_FRAGMENT)
        liveStripScene = nil
    end
    if liveLayerOwned then
        RemoveActionLayerByName(liveLayer)
        liveLayerOwned = false
    end
    RestoreRecap()
end

local function CreateViewer()
    recap = CreateTimelinePanel(DEATH_RECAP)
    ZO_PostHookHandler(recap.scrollContainer.scroll, "OnScrollOffsetChanged", FollowJournalScroll)
    local parent = recap.attacks
    local function CreateCard(prefix, parent)
        local row = WINDOW_MANAGER:CreateControl(prefix, parent, CT_BACKDROP)
        row:SetWidth(704)
        row:SetCenterColor(0.045, 0.055, 0.065, 0.94)
        row:SetEdgeTexture("EsoUI/Art/Miscellaneous/Gamepad/gp_toolTip_edge_semiTrans_16.dds", 128, 16, 8, 0)
        row:SetEdgeColor(0.58, 0.62, 0.66, 0.85)

        local function Label(suffix, x, y, width, font, alignment, lines)
            local label = WINDOW_MANAGER:CreateControl(prefix .. suffix, row, CT_LABEL)
            label:SetAnchor(TOPLEFT, row, TOPLEFT, x, y)
            label:SetWidth(width)
            label:SetFont(font)
            label:SetHorizontalAlignment(alignment)
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            label:SetMaxLineCount(lines or 1)
            return label
        end

        local icon = WINDOW_MANAGER:CreateControl(prefix .. "Icon", row, CT_TEXTURE)
        icon:SetDimensions(46, 46)
        icon:SetAnchor(TOPLEFT, row, TOPLEFT, 16, 39)
        row.lastRitesCard = {
            icon = icon,
            source = Label("Source", 72, 7, 242, "ZoFontGamepad27", TEXT_ALIGN_LEFT),
            time = Label("Time", 319, 6, 144, "ZoFontGamepad27", TEXT_ALIGN_CENTER),
            amount = Label("Amount", 470, 3, 217, "ZoFontGamepad34", TEXT_ALIGN_RIGHT),
            skill = Label("Skill", 72, 38, 615, "ZoFontGamepad27", TEXT_ALIGN_LEFT, 2),
            snapshot = Label("Snapshot", 72, 95, 615, "ZoFontGamepad22", TEXT_ALIGN_LEFT),
        }
        return row
    end
    local cardId = 0
    rowPool = ZO_ObjectPool:New(function()
        cardId = cardId + 1
        return CreateCard(NAME .. "Card" .. cardId, parent)
    end, function(row)
        row:SetHidden(true)
        row:ClearAnchors()
        if row.lastRitesSelected then
            row:SetEdgeColor(0.58, 0.62, 0.66, 0.85)
            row.lastRitesSelected = nil
        end
    end)

    local saveBinding = "UI_SHORTCUT_QUATERNARY"
    livePrompt = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "SavePrompt", recap.control, "ZO_KeybindButton")
    ApplyTemplateToControl(livePrompt, ZO_GetPlatformTemplate("ZO_KeybindButton"))
    livePrompt:SetAnchor(TOPRIGHT, recap.control, TOPRIGHT, -20, -46)
    livePrompt:SetKeybind(saveBinding)
    livePrompt:SetText("Save to Journal")
    livePrompt:SetCallback(SaveDeath)
    livePrompt:SetHidden(true)

    -- This binding belongs to the live recap, independent of which rows
    -- are visible. Never call SetupDeathRecap or start a new capture here.
    local compareBinding = "UI_SHORTCUT_LEFT_SHOULDER"
    local function CompareLabel()
        return nativeDeath and "Last Rites" or "ESO Recap"
    end
    local function ToggleRecap()
        if not liveActive or not latestDeath or not IsUnitDead("player")
            or not DEATH_RECAP_FRAGMENT:IsShowing() then return end
        if view == "live" then
            nativeDeath = latestDeath
            RestoreRecap()
        else
            nativeDeath = nil
        end
        refreshLive()
    end
    comparePrompt = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "ComparePrompt", recap.control, "ZO_KeybindButton")
    ApplyTemplateToControl(comparePrompt, ZO_GetPlatformTemplate("ZO_KeybindButton"))
    comparePrompt:SetAnchor(TOPLEFT, recap.control, TOPLEFT, 20, -46)
    comparePrompt:SetKeybind(compareBinding)
    comparePrompt:SetCallback(ToggleRecap)
    comparePrompt:SetHidden(true)
    liveKeys = {
        {name = "Save to Journal", keybind = saveBinding, ethereal = true,
            visible = CanSaveDeath, callback = SaveDeath},
        {name = CompareLabel, keybind = compareBinding, ethereal = true, callback = ToggleRecap},
    }

    refreshLive = function()
        if not latestDeath or not IsUnitDead("player") or not DEATH_RECAP_FRAGMENT:IsShowing()
            or view == "journal" or view == "latest" then return end
        if nativeDeath ~= latestDeath then
            nativeDeath = nil
            if view ~= "live" then
                pageIndex = 1
                StartRecap("live")
            end
            Refresh()
        end
        if not liveActive then
            liveActive = true
            if not IsActionLayerActiveByName(liveLayer) then
                PushActionLayerByName(liveLayer)
                liveLayerOwned = true
            end
            -- Even ethereal bindings require the native strip control to be visible.
            local hud = SCENE_MANAGER:GetCurrentScene()
            if hud and not hud:HasFragment(KEYBIND_STRIP_GAMEPAD_FRAGMENT) then
                liveStripScene = hud
                hud:AddTemporaryFragment(KEYBIND_STRIP_GAMEPAD_FRAGMENT)
            end
            KEYBIND_STRIP:AddKeybindButtonGroup(liveKeys)
        else
            KEYBIND_STRIP:UpdateKeybindButtonGroup(liveKeys)
        end
        comparePrompt:SetText(CompareLabel())
        comparePrompt:SetHidden(false)
        livePrompt:SetHidden(not CanSaveDeath())
    end

    -- ESO can populate its own list at any time, even while ours is shown.
    SecurePostHook(DEATH_RECAP, "SetupDeathRecap", function()
        refreshLive()
    end)

    DEATH_RECAP_FRAGMENT:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_FRAGMENT_SHOWING then
            refreshLive()
        elseif state == SCENE_FRAGMENT_HIDING then
            StopLive()
        end
    end)

    local function NavigationBinding(offset, bind, prefix)
        return {
            name = function() return prefix .. (view == "journal" and " event" or " page") end,
            keybind = bind,
            visible = function() return view == "latest" or (inspection and #inspection.selectable > 1) end,
            enabled = function()
                if view == "latest" then return true end
                if not inspection then return false end
                local nextSelection = inspection.selection + offset
                return nextSelection >= 1 and nextSelection <= #inspection.selectable
            end,
            callback = function()
                if view == "journal" then SelectJournalEvent(offset) else NavigatePage(offset) end
            end,
        }
    end
    local function CreateInspectorPanel()
        inspectorPanel = WINDOW_MANAGER:CreateControl(NAME .. "Inspector", recap.control, CT_BACKDROP)
        inspectorPanel:SetHidden(true)
        inspectorPanel:SetAnchorFill(recap.scrollContainer)
        inspectorPanel:SetDrawTier(DT_HIGH)
        inspectorPanel:SetCenterColor(0.045, 0.055, 0.065, 1)
        inspectorPanel:SetEdgeTexture("EsoUI/Art/Miscellaneous/Gamepad/gp_toolTip_edge_semiTrans_16.dds", 128, 16, 8, 0)
        inspectorPanel:SetEdgeColor(0.58, 0.62, 0.66, 0.85)
        inspectorPanel:SetMouseEnabled(true)
        local title = WINDOW_MANAGER:CreateControl(NAME .. "InspectorTitle", inspectorPanel, CT_LABEL)
        title:SetAnchor(TOPLEFT, inspectorPanel, TOPLEFT, 32, 28)
        title:SetAnchor(TOPRIGHT, inspectorPanel, TOPRIGHT, -32, 28)
        title:SetFont("ZoFontGamepad36")
        title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        title:SetMaxLineCount(1)
        inspectorPanel.title = title
        local details = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "InspectorDetails", inspectorPanel, "ZO_ScrollContainer_Gamepad")
        details:SetAnchor(TOPLEFT, inspectorPanel, TOPLEFT, 24, 82)
        details:SetAnchor(BOTTOMRIGHT, inspectorPanel, BOTTOMRIGHT, -32, -20)
        details:SetHidden(true)
        details:SetDisabled(true)
        local detailsChild = details.scroll:GetNamedChild("Child")
        local body = WINDOW_MANAGER:CreateControl(NAME .. "InspectorBody", detailsChild, CT_LABEL)
        body:SetAnchor(TOPLEFT, detailsChild, TOPLEFT, 8, 0)
        body:SetWidth(664)
        body:SetFont("ZoFontGamepad27")
        inspectorPanel.body = body
        inspectorPanel.details = details
        local list = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "InspectorList", inspectorPanel, "ZO_ScrollContainer_Gamepad")
        list:SetAnchor(TOPLEFT, inspectorPanel, TOPLEFT, 20, 82)
        list:SetAnchor(BOTTOMRIGHT, inspectorPanel, BOTTOMRIGHT, -20, -16)
        list.scrollChild = list.scroll:GetNamedChild("Child")
        list.scrollChild:SetResizeToFitDescendents(false)
        list.scrollChild:SetWidth(704)
        list:SetDisabled(true)
        inspectorPanel.list, inspectorPanel.cards = list, {}
        inspectorPanel.createCard = function(index)
            local row = CreateCard(NAME .. "CallbackCard" .. index, list.scrollChild)
            row.lastRitesCard.amount:SetHidden(true)
            return row
        end
        local nextWindow = WINDOW_MANAGER:CreateControl(NAME .. "InspectorNextWindow", list.scrollChild, CT_LABEL)
        nextWindow:SetFont("ZoFontGamepad22")
        inspectorPanel.nextWindow = nextWindow
        ZO_PostHookHandler(list.scroll, "OnScrollOffsetChanged", function()
            if inspection and inspection.entries and not inspection.showRaw and not inspectorPanel:IsHidden() then
                RenderInspectorCards()
            end
        end)
    end
    ZO_Dialogs_RegisterCustomDialog(DELETE_DIAGNOSTICS_DIALOG, {
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.BASIC},
        title = {text = "Delete diagnostic recording?"},
        mainText = {text = "The death recap will stay in your Journal."},
        buttons = {
            {text = SI_DIALOG_CONFIRM, keybind = "DIALOG_PRIMARY", callback = function(dialog)
                local death = dialog.data
                death.diagnostics = nil
                MarkSettingsDirty()
                if inspection and inspection.death == death then
                    CloseInspector(true)
                    Refresh()
                    KEYBIND_STRIP:UpdateKeybindButtonGroup(journalKeys)
                end
            end},
            {text = SI_DIALOG_CANCEL, keybind = "DIALOG_NEGATIVE"},
        },
    })
    inspectorKeys = CreateInspectorKeys()
    journalKeys = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {name = "Newer death", keybind = "UI_SHORTCUT_LEFT_SHOULDER", visible = function() return view == "journal" end, callback = function() NavigateDeath(-1) end},
        {name = "Older death", keybind = "UI_SHORTCUT_RIGHT_SHOULDER", visible = function() return view == "journal" end, callback = function() NavigateDeath(1) end},
        NavigationBinding(-1, "UI_SHORTCUT_LEFT_TRIGGER", "Previous"),
        NavigationBinding(1, "UI_SHORTCUT_RIGHT_TRIGGER", "Next"),
        {name = function()
            if not inspection or not inspection.linked then return "Inspect recording" end
            return inspection.selectable[inspection.selection].eventIndex and "Inspect event" or "No recording for card"
        end,
            keybind = "UI_SHORTCUT_PRIMARY", visible = function() return inspection ~= nil end,
            enabled = function()
                return inspection ~= nil and (not inspection.linked or inspection.selectable[inspection.selection].eventIndex ~= nil)
            end, callback = function()
                if not inspectorPanel then CreateInspectorPanel() end
                OpenInspector()
            end},
        {name = function() return "Sort: " .. JOURNAL_SORTS[journalSortIndex].label end,
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = function() return view == "journal" and #saved.deaths > 0 end,
            callback = CycleJournalSort},
        {name = "Save to Journal", keybind = saveBinding, visible = CanSaveDeath, callback = SaveDeath},
    }
    ZO_Gamepad_AddBackNavigationKeybindDescriptors(journalKeys, GAME_NAVIGATION_TYPE_BUTTON)
    scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    scene:AddFragment(ZO_SimpleSceneFragment:New(recap.control))
    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            StopLive()
            deathIndex, pageIndex = 1, 1
            for index, sorting in ipairs(JOURNAL_SORTS) do
                if sorting.sources == saved.sources and sorting.order == saved.order then
                    journalSortIndex = index
                    break
                end
            end
            StartRecap(reviewLatest and "latest" or "journal")
            reviewLatest = false
            Refresh()
            KEYBIND_STRIP:AddKeybindButtonGroup(journalKeys)
        elseif state == SCENE_HIDING then
            if inspection and inspection.eventIndex then CloseInspector(false)
            else KEYBIND_STRIP:RemoveKeybindButtonGroup(journalKeys) end
        elseif state == SCENE_HIDDEN then
            inspection = nil
            RestoreRecap()
            refreshLive()
        end
    end)
end

local function OpenHistory()
    if not scene or SCENE_MANAGER:GetCurrentSceneName() == SCENE_NAME then return end
    SCENE_MANAGER:Push(SCENE_NAME)
end

local function ReviewLatest()
    if not scene or SCENE_MANAGER:GetCurrentSceneName() == SCENE_NAME then return end
    if not latestDeath then
        d("[Last Rites] No death has been captured in this session.")
        return
    end
    reviewLatest = true
    OpenHistory()
end

local function InstallJournalEntry()
    if not scene and DEATH_RECAP and DEATH_RECAP_FRAGMENT then CreateViewer() end
    if journalEntryInstalled or not scene or not ZO_MENU_ENTRIES or not ZO_MENU_MAIN_ENTRIES
        or not MAIN_MENU_GAMEPAD then return end

    for _, journal in ipairs(ZO_MENU_ENTRIES) do
        if journal.id == ZO_MENU_MAIN_ENTRIES.JOURNAL and journal.subMenu then
            local entry = ZO_GamepadEntryData:New(TITLE, JOURNAL_ICON)
            entry:SetIconTintOnSelection(true)
            entry.data = {name = TITLE, icon = JOURNAL_ICON, scene = SCENE_NAME}
            entry.id = NAME
            table.insert(journal.subMenu, entry)
            journalEntryInstalled = true
            MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates()
            return
        end
    end
end

local function ApplyMode(mode)
    if saved.mode == mode then return end
    ResetCapture()
    ResetDiagnostics()
    if mode == "Off" then
        pending, latestDeath, latestSaved = nil, nil, false
        StopLive()
    end
    saved.mode = mode
    ConfigureDiagnosticEffects()
    MarkSettingsDirty()
    SyncDeathRecap()
end

local function RegisterSettings()
    local library = LibHarvensAddonSettings
    if not library then return end
    local panel = library:AddAddon(TITLE, {allowDefaults = true, allowRefresh = true})
    if not panel then return end
    local function Dropdown(label, key, choices, onChange)
        local items = {}
        for index, choice in ipairs(choices) do items[index] = {name = choice, data = choice} end
        panel:AddSetting({
            type = library.ST_DROPDOWN, label = label, items = items, default = defaults[key],
            getFunction = function()
                for _, item in ipairs(items) do
                    if item.data == saved[key] then
                        if ZO_IsConsoleOrGameCoreUI() then return item end
                        return item.name
                    end
                end
                if ZO_IsConsoleOrGameCoreUI() then return items[1] end
                return items[1].name
            end,
            setFunction = function(controlOrValue, itemName, itemData)
                local function Choice(value)
                    if type(value) == "table" then value = value.data or value.name end
                    for _, item in ipairs(items) do
                        if value == item.data then return value end
                    end
                end
                local value = Choice(itemData) or Choice(itemName) or Choice(controlOrValue)
                if value then onChange(value) end
            end,
        })
    end
    panel:AddSetting({type = library.ST_LABEL, label = "Version " .. VERSION .. " | Account-wide"})
    panel:AddSetting({type = library.ST_BUTTON, label = "Open death history", buttonText = "Open", clickHandler = OpenHistory})
    Dropdown("Journal date format", "dateFormat", DATE_FORMATS, function(value)
        saved.dateFormat = value
        MarkSettingsDirty()
    end)
    Dropdown("Capture mode", "mode", {"Off", "PvP", "PvE", "Both"}, ApplyMode)
    panel:AddSetting({
        type = library.ST_CHECKBOX,
        label = "Reopen Death Recap automatically",
        tooltip = "Reopen ESO's Death Recap in content allowed by your capture mode. Turn off to use ESO's own visibility setting.",
        default = defaults.reopenRecap,
        getFunction = function() return saved.reopenRecap end,
        setFunction = function(value)
            saved.reopenRecap = value
            MarkSettingsDirty()
            SyncDeathRecap()
        end,
    })
    Dropdown("Recap time window", "captureWindow",
        {"5 seconds", "10 seconds", "15 seconds", "20 seconds", "30 seconds", "60 seconds", "90 seconds", "120 seconds"}, function(value)
            saved.captureWindow = value
            TrimCapture(GetGameTimeMilliseconds())
            MarkSettingsDirty()
        end)
    Dropdown("Maximum combat events", "eventLimit",
        {"30 events", "60 events", "90 events", "120 events"}, ApplyEventLimit)
    Dropdown("Group incoming damage", "sources", {"One timeline", "By attacker"}, function(value) saved.sources = value end)
    Dropdown("Order within each list", "order", {"Chronological", "By skill"}, function(value) saved.order = value end)
    panel:AddSetting({type = library.ST_SECTION, subMenu = false, label = "Damage filters"})
    for _, filter in ipairs(filters) do
        local key = filter[1]
        panel:AddSetting({
            type = library.ST_CHECKBOX, label = filter[2], default = true,
            getFunction = function() return saved.filters[key] end,
            setFunction = function(value) saved.filters[key] = value end,
        })
    end
    panel:AddSetting({type = library.ST_LABEL, label = "Inspired by AlternateDeathRecap by Shienar"})
    panel:AddSetting({type = library.ST_SECTION, subMenu = false, label = "Advanced Diagnostics"})
    panel:AddSetting({
        type = library.ST_CHECKBOX, label = "Record combat for Event Inspector",
        tooltip = "Record raw incoming combat events. Save the death to Journal to inspect its events.",
        default = defaults.advancedDiagnostics,
        getFunction = function() return saved.advancedDiagnostics end,
        setFunction = function(value)
            if saved.advancedDiagnostics == value then return end
            saved.advancedDiagnostics = value
            ResetDiagnostics()
            ConfigureDiagnosticEffects()
            MarkSettingsDirty()
        end,
    })
    local function DiagnosticSetting(key, value)
        if saved[key] == value then return end
        saved[key] = value
        ResetDiagnostics()
        if key == "diagnosticEffectEvents" then ConfigureDiagnosticEffects() end
        MarkSettingsDirty()
    end
    panel:AddSetting({
        type = library.ST_CHECKBOX, label = "Include effect gain and fade callbacks",
        tooltip = "Include buff and debuff lifecycle callbacks in new diagnostic recordings. These callbacks can fill the recording sooner.",
        default = defaults.diagnosticEffectEvents,
        getFunction = function() return saved.diagnosticEffectEvents end,
        setFunction = function(value) DiagnosticSetting("diagnosticEffectEvents", value) end,
    })
    Dropdown("Diagnostic recording window", "diagnosticWindow",
        {"15 seconds", "30 seconds", "60 seconds", "120 seconds"}, function(value) DiagnosticSetting("diagnosticWindow", value) end)
    Dropdown("Maximum diagnostic events", "diagnosticLimit", {"256 events", "512 events", "1024 events"},
        function(value) DiagnosticSetting("diagnosticLimit", value) end)
    panel:AddSetting({type = library.ST_SECTION, subMenu = false, label = "Debug"})
    panel:AddSetting({
        type = library.ST_CHECKBOX, label = "Test shield hit matching",
        tooltip = "Experimental. Pairs shield entries with nearby attacks and traces HP, shield and movement events. Changing this setting restarts live capture. No chat output.",
        default = defaults.debugShieldMatching,
        getFunction = function() return saved.debugShieldMatching end,
        setFunction = function(value)
            if saved.debugShieldMatching == value then return end
            saved.debugShieldMatching = value
            ResetCapture()
            ConfigureShieldTrace(value)
            MarkSettingsDirty()
        end,
    })
    panel:AddSetting({
        type = library.ST_SECTION, subMenu = false,
        label = "|cFFD700Built on tea, toast and ADHD – tested live on PS5.|r\n|cB427D3Su|c546D6Aga|c889764Co|cDA34CDma|r",
    })
    panel:AddSetting({
        type = library.ST_LABEL, label = "Contact",
        tooltip = "Found an error or need to contact me about Last Rites?\n\nPlayStation User / PSN: SugaComa\nEmail: eso.addons@rik-sprint.co.uk or use the contact form at www.rik-sprint.co.uk/contact",
    })
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    saved = ZO_SavedVars:NewAccountWide("LastRites_SV", 1, nil, defaults)
    if not EVENT_LIMITS[saved.eventLimit] then saved.eventLimit = defaults.eventLimit end
    if not CAPTURE_WINDOWS[saved.captureWindow] then saved.captureWindow = defaults.captureWindow end
    if not CAPTURE_WINDOWS[saved.diagnosticWindow] then saved.diagnosticWindow = defaults.diagnosticWindow end
    if not DIAGNOSTIC_LIMITS[saved.diagnosticLimit] then saved.diagnosticLimit = defaults.diagnosticLimit end
    capacity = EVENT_LIMITS[saved.eventLimit]
    RegisterSettings()
    SLASH_COMMANDS["/lastrites"] = ReviewLatest
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, OnCombat)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    ConfigureDiagnosticEffects()
    if saved.debugShieldMatching then ConfigureShieldTrace(true) end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, OnDeath)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, function()
        FinishDeath()
        StopLive()
        ResetCapture()
        ResetDiagnostics()
        if saved.debugShieldMatching then debugHealth, debugMaxHealth = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH) end
        observedPlayers = {}
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        FinishDeath()
        StopLive()
        ResetCapture()
        ResetDiagnostics()
        debugHealth, debugMaxHealth = nil, nil
        observedPlayers = {}
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        if saved.debugShieldMatching then debugHealth, debugMaxHealth = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH) end
        InstallJournalEntry()
        SyncDeathRecap()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ZONE_CHANGED, function(_, _, _, newSubzone)
        if not newSubzone then SyncDeathRecap() end
    end)
    InstallJournalEntry()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, function()
        if CaptureEnabled(IsPvP()) then RememberPlayer("reticleover") end
    end)
end)
