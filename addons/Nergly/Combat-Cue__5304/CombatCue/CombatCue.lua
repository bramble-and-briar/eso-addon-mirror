CombatCue = CombatCue or {}
local NAME = "CombatCue"
local VERSION, GAME_VERSION, API_VERSION, AUTHOR = "3.2.6", "12.1.6 / 12.1.7", 101051, "Nergly"
local Rules, Display = CombatCue.Rules, CombatCue.Display
local Live, Sim, Optimizer = CombatCue.Live, CombatCue.Simulator, CombatCue.Optimizer
local Calibration = CombatCue.Calibration
local defaults = {
    enabled = true, profile = "solo", ultimate = true, text = true, swap = true, advanced = false,
    style = "gold", color = "gold", opacity = 85, indicatorSize = 36, resistance = 0, targetPhysicalArmor = -1, targetSpellArmor = -1, encounterArmor = {}, targetCritResistance = -1, enemyScalingPower = 10000,
    unlocked = false, overrides = {}, priorities = {},
    durations = {}, refresh = {}, thresholds = {}, effectIds = {}, healthGates = {}, targetModes = {},
    windows = {}, windowThresholds = {},
    predictive = true, horizon = 5, reserve = 15, swapTime = 0.8, calibrate = false,
    inputDelay = 0.1, weave = true, weavePercent = 80, weaveProfile = "auto", heavyForecast = false, heavySeconds = 1.8, validate = false, validationArchives = {},
    models = {}, modelRevision = 0, stabilityPercent = 1.5, procConfidence = 0.8, landingPercent = 90,
    azureWearers = 1, azureMonsters = 1, rallyingMembers = 0, chargeDistance = 0, assumeDiveRange = false, corpseForecast = false, areaDamagePercent = 0, projectileDamagePercent = 0,
    groupUltimateValue = 0, groupSlayerValue = 0, bashPerMinute = 0, bashCost = 0, blockSharePercent = 0, blockBasePercent = 50, includePassiveBlock = true, siegeSharePercent = 0, zaanTether = false, sweepInPath = false, javelinDistance = 0, soulTether = false, focusMelee = false,
    assumeWebsTarget = false, assumeHealingOrbPath = false, assumeBloodAltar = false, assumeFlanking = false, assumeWeaponMelee = false, assumeWardSelf = false, assumeReverberatingStun = false, circleInside = false, pounceMelee = false, assumeRuneCageStun = false, assumeFireRuneTrigger = false, assumeFrozenTrigger = false, graspPatch = 0, assumeEncaseInFront = false, assumeMineTriggers = false, assumeRefugeTriggers = false, assumeUnpullable = false, totemSelfInside = false, totemTargetInside = false,
    assumeIcyAuraMelee = false, sacredGroundInside = false, runeFocusInside = false, shroudInPath = false, streakInPath = false, fearTrap = false, seedEnemyInside = false, forestLinger = false, assumePetHealing = false, assumeFamiliar = false, assumeTormentor = false, assumeGuardian = false, directionalSets = false,
}
local settings, ready
local clientCompatible, compatibilityReason = false, "Client version has not been checked."
local abilityCache, lastUse, targetUse = {}, {}, {}
local lastUseBar = { fateCruxSpent = {}, chakram = {}, captures = {} }
local playerEffects, targetEffects = {}, {}
local recentTargets, sessionStats = {}, {}
local nextUpdate, nextSample, testUntil, lastSwap = 0, 0, 0, -10000
local selected, selectedSince, previousCategory = nil, 0, nil
local modelCache, observedModels = {}, {}
local calibration = Calibration.New()
local weaving, weaveSnapshot = CombatCue.Weaving.New(), nil
local pets = CombatCue.Pets.New()
local observedEnchantProcs = {}
local validation, validationModels, validationTime = CombatCue.Validation.New(), {}, 0
local combatCounters = {}
local focusSlotted, focusCounts, lastFocusLight = {}, {}, -10000
local nextPrediction, lastPrediction, lastActions, lastTargetId = 0, nil, nil, nil
local lastForecastInput
local forecastRuntime = {}
local lastPredictionAt = -10000
local targetHistory = {}
CombatCue.State.PlayerResourceHistory = {}
local ownTargetDamage = 0
local targetHistoryStore = CombatCue.Lifetime.NewTargets()
local targetTimers, currentTargetId, offBalanceUntil = {}, nil, 0
local controlImmuneTarget, controlImmuneValue
local targetEpoch, useEpoch = 0, {}
local function selectTarget(id)
    if currentTargetId == id then return end
    local entry = CombatCue.Lifetime.Target(targetHistoryStore, id, GetGameTimeMilliseconds() / 1000)
    if not entry then return end
    if currentTargetId and CombatCue.State.InvalidateForecast then CombatCue.State.InvalidateForecast() end
    CombatCue.State.TargetShieldObservation = nil
    lastTargetId = nil
    currentTargetId, targetHistory, ownTargetDamage = id, entry.history, entry.damage
    targetUse = targetTimers[id] or {}
end
local incoming = CombatCue.Mitigation.New()
local areaObservations = CombatCue.Targets.New()
local settingKeys = { "overrides", "priorities", "durations", "refresh", "thresholds", "effectIds",
    "healthGates", "targetModes", "windows", "windowThresholds" }
local UPDATE_MS, SAMPLE_MS = 200, 2000
local TARGET_WINDOW_MS = 4000
local damageResults = {
    [ACTION_RESULT_DAMAGE] = true, [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK] = true, [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
}

local function chat(message)
    d("|cE6B85CCombat Cue|r " .. tostring(message))
end
local function chatPage(lines, page, command)
    local size = 12
    page = math.max(1, math.floor(tonumber(page) or 1))
    local pages = math.max(1, math.ceil(#lines / size))
    page = math.min(page, pages)
    for i = (page - 1) * size + 1, math.min(page * size, #lines) do chat(lines[i]) end
    if pages > 1 then chat(string.format("Page %d/%d · %s %d", page, pages, command, math.min(pages, page + 1))) end
end
local function firstSlot() return ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1 end
local function lastSlot() return ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 end
local function slotNumber(slot) return slot - firstSlot() + 1 end
local function otherBar(category)
    if category == HOTBAR_CATEGORY_PRIMARY then return HOTBAR_CATEGORY_BACKUP end
    if category == HOTBAR_CATEGORY_BACKUP then return HOTBAR_CATEGORY_PRIMARY end
end
local function abilityAt(slot, category)
    local slotType = GetSlotType(slot, category)
    if slotType ~= ACTION_TYPE_ABILITY and slotType ~= ACTION_TYPE_CRAFTED_ABILITY then return nil end
    local id = GetSlotBoundId(slot, category)
    if not id or id <= 0 then return nil end
    if slotType == ACTION_TYPE_CRAFTED_ABILITY then
        local abilityId = GetAbilityIdForCraftedAbilityId(id)
        if not abilityId or abilityId <= 0 then return nil end
        id = abilityId
    end
    return id
end
local function refreshFocusSlots()
    local found = {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = firstSlot(), lastSlot() do
            local rule = CombatCue.Patch51.WeaveStackRule(abilityAt(slot, bar))
            if rule then
                rule.expires = focusSlotted[rule.key] and focusSlotted[rule.key].expires
                found[rule.key] = rule
            end
        end
    end
    for key in pairs(focusCounts) do
        if not found[key] then focusCounts[key] = nil end
    end
    focusSlotted = found
end
local function skillRank(id)
    do
        local skillType, line, index = GetSpecificSkillAbilityKeysByAbilityId(id)
        if skillType and line and index then local _, _, _, _, _, _, _, rank = GetSkillAbilityInfo(skillType, line, index); return rank end
    end
end
local function abilityInfo(id, slot, category)
    category = category or GetActiveHotbarCategory()
    local identity, scripts = Live.Identity(slot, category, id)
    local key = tostring(identity or id) .. ":" .. tostring(slot == lastSlot())
    if CombatCue.Patch51.IsClench(id) then key = key .. ":" .. tostring(category) end
    if abilityCache[key] then return abilityCache[key] end
    local ultimate = slot == lastSlot() or IsAbilityUltimate(id)
    local known = Rules.known and Rules.known[id]
    local info
    if known and not ultimate and not scripts then
        info = {}
        for field, value in pairs(known) do info[field] = value end
        info.catalogue = true
    else
        local tank, healer, damage = GetAbilityRoles(id)
        local english = string.lower(GetCVar("language.2")) == "en"
        local description = english and Live.Description(id, scripts) or ""
        info = Rules.Inspect(description, tank, healer, damage, ultimate, english)
    end
    if not ultimate and not scripts and CombatCue.Patch51.IsClench(id) then
        local english = string.lower(GetCVar("language.2")) == "en"
        local description = english and Live.Description(id, scripts) or ""
        info.kind = CombatCue.Patch51.ClenchKind(id, CombatCue.Bonuses.FrostWeapon(category), description)
    end
    if not ultimate and not scripts and CombatCue.Patch51.Family(id) == "mist-form" then info.kind = "defensive" end
    if not ultimate and not scripts and CombatCue.Patch51.Family(id) == "blood-frenzy" then info.kind = "buff" end
    if not ultimate and not scripts and CombatCue.Patch51.Family(id) == "meditate" then info.kind = "heal" end
    if not ultimate and not scripts and CombatCue.Patch51.Family(id) == "mend-wounds" then info.kind = "groupheal" end
    if not ultimate and not scripts and CombatCue.Patch51.IsBoundArmor(id) then info.kind = "defensive" end
    if not ultimate and not scripts and CombatCue.Patch51.Family(id) == "pet-healing" then
        info.kind, info.resource = "heal", "magicka"
    elseif not ultimate and not scripts and CombatCue.Patch51.Family(id) == "pet-pulse" then
        info.kind, info.resource = "dot", "magicka"
    elseif not ultimate and not scripts and CombatCue.Patch51.Family(id) == "pet-tormentor" then
        info.kind, info.resource = "buff", "magicka"
    end
    if not ultimate and not scripts and string.lower(GetCVar("language.2")) == "en" then
        info.cleanse = CombatCue.Cleanse.Rule(GetAbilityDescription(id, nil, "player"))
        if info.cleanse then info.kind = "defensive" end
    end
    if not info.duration then
        local duration = GetAbilityDuration(id, nil, "player")
        if duration then info.duration = duration / 1000 end
    end
    if not scripts then
        local _, range = GetAbilityRange(id, nil, "player")
        info.maxRange = range
    end
    local family = CombatCue.Patch51.Family(id)
    if not scripts and (family == "barrier" or family == "obsidian-shield") then
        local radius = GetAbilityRadius(id, nil, "player")
        if CombatCue.State.Finite(radius) and radius > 0 and radius <= 10000 then info.radiusMeters = radius / 100 end
    end
    info.name = GetAbilityName(id, "player")
    abilityCache[key] = info
    return info
end
local function kindFor(id, slot, category)
    if CombatCue.Patch51.Family(id) == "meditate" and ((IsSlotToggled(slot, category))
        or CombatCue.Patch51.MeditationActive(GetGameTimeMilliseconds() / 1000)) then return "ignore" end
    local override = settings.overrides[id]
    if override and Rules.kinds[override] and override ~= "auto" then return override end
    return abilityInfo(id, slot, category).kind
end
local function percent(unit, flag)
    local current, maximum, effective = GetUnitPower(unit, flag)
    maximum = effective and effective > 0 and effective or maximum
    if not maximum or maximum <= 0 then return 100 end
    return math.max(0, math.min(100, 100 * (current or 0) / maximum))
end
local function scanEffects(unit, limit)
    local result = { ids = {}, names = {}, offBalance = false }
    local count = GetNumBuffs(unit)
    local now = GetFrameTimeSeconds()
    for index = 1, math.min(count, limit or count) do
        local name, started, ending, _, stacks, _, _, effectType, abilityType, _, id, _, castByPlayer = GetUnitBuffInfo(unit, index)
        local remaining = ending and started and ending > started and math.max(0, ending - now) or 3600
        local effect = { remaining = remaining, duration = ending and started and ending - started or nil, expires = now + remaining, mine = castByPlayer,
            indefinite = not (ending and started and ending > started),
            stacks = stacks and stacks > 0 and stacks or 1, reportedStacks = stacks,
            debuff = BUFF_EFFECT_TYPE_DEBUFF and effectType == BUFF_EFFECT_TYPE_DEBUFF or false,
            buff = BUFF_EFFECT_TYPE_BUFF and effectType == BUFF_EFFECT_TYPE_BUFF or false }
        if id and CombatCue.TargetEffects.Prefer(result.ids[id], effect, unit == "reticleover") then
            result.ids[id] = effect
        end
        if name and name ~= "" then
            local key = string.lower(name)
            if key == "crux" and result.names[key] then effect.stacks = effect.stacks + result.names[key].stacks end
            if key == "crux" or CombatCue.TargetEffects.Prefer(result.names[key], effect, unit == "reticleover") then
                result.names[key] = effect
            end
        end
        if (ABILITY_TYPE_OFFBALANCE and abilityType == ABILITY_TYPE_OFFBALANCE)
            or (name and (string.lower(name) == "off balance" or string.lower(name) == "off-balance")) then
            result.offBalance = true
            result.offBalanceUntil = math.max(result.offBalanceUntil or 0, effect.expires)
        end
    end
    return result
end
local function refreshEffects(effects, now)
    for _, list in ipairs({ effects.ids or {}, effects.names or {} }) do
        for key, effect in pairs(list) do
            if effect.expires then
                effect.remaining = math.max(0, effect.expires - now)
                if effect.remaining <= 0 then list[key] = nil end
            end
        end
    end
    if effects.offBalanceUntil then effects.offBalance = now < effects.offBalanceUntil end
end
local function sample(hostile, ms)
    refreshEffects(playerEffects, GetFrameTimeSeconds())
    refreshEffects(targetEffects, GetFrameTimeSeconds())
    if ms < nextSample then return end
    nextSample = ms + SAMPLE_MS
    if CombatCue.Equipment.SuppressionChanged() and CombatCue.State.InvalidateBuild then
        CombatCue.State.InvalidateBuild()
    end
    playerEffects = scanEffects("player")
    targetEffects = hostile and scanEffects("reticleover") or {}
end
local function otherGroupMember(unit)
    return unit and unit ~= "player" and (not AreUnitsEqual or not AreUnitsEqual(unit, "player"))
end
local function groupHealth(playerHealth)
    local lowest = playerHealth
    local size = GetGroupSize()
    for index = 1, math.min(size, 12) do
        local unit = GetGroupUnitTagByIndex(index)
        if otherGroupMember(unit) and IsUnitOnline(unit) and not IsUnitDead(unit)
            and IsUnitInGroupSupportRange(unit) then
            lowest = math.min(lowest, percent(unit, COMBAT_MECHANIC_FLAGS_HEALTH))
        end
    end
    return lowest
end
local function groupPools()
    local pools, observations, visibleNames = {}, {}, {}
    CombatCue.State.GroupHealthHistory = CombatCue.State.GroupHealthHistory or {}
    local history = CombatCue.State.GroupHealthHistory
    local size = math.min(GetGroupSize(), 12)
    local playerPosition = size > 0 and CombatCue.Live.UnitWorldPosition("player") or nil
    for index in pairs(history) do if index > size then history[index] = nil end end
    for index = 1, size do
        local unit = GetGroupUnitTagByIndex(index)
        if otherGroupMember(unit) and IsUnitOnline(unit) and not IsUnitDead(unit)
            and IsUnitInGroupSupportRange(unit) then
            -- Remote effects may be unavailable or incomplete. Keep only recognized names.
            local now = GetFrameTimeSeconds()
            local cached = CombatCue.Effects.GroupBuffCache[unit]
            if not cached or now - cached.time >= 1 then
                cached = { time = now, effects = scanEffects(unit, 64) }
                CombatCue.Effects.GroupBuffCache[unit] = cached
            end
            refreshEffects(cached.effects, now)
            local effects = CombatCue.Effects.ObservedBuffs(cached.effects.names)
            observations[#observations + 1] = { index = index, effects = effects }
            local current, maximum, effective = GetUnitPower(unit, COMBAT_MECHANIC_FLAGS_HEALTH)
            maximum = effective and effective > 0 and effective or maximum
            -- Some remote units expose a percentage scale instead of actual health.
            if current and maximum and maximum > 100 then
                local identity = GetUnitName(unit)
                local rate = CombatCue.State.ObserveGroupHealth(history, index, identity, now, current, maximum)
                pools[#pools + 1] = { current = math.max(0, math.min(current, maximum)), max = maximum,
                    index = index, effects = effects, damageRate = rate,
                    distanceMeters = CombatCue.State.WorldDistance(playerPosition, CombatCue.Live.UnitWorldPosition(unit)) }
                visibleNames[index] = cached.effects.names
            else history[index] = nil end
        else history[index] = nil end
    end
    return pools, observations, visibleNames
end
local function defenseInfo(effects)
    local physical = GetPlayerStat(STAT_OFFENSIVE_PENETRATION, STAT_BONUS_OPTION_APPLY_BONUS)
    local spell = physical
    local names = effects.names or {}
    local major, minor = names["major breach"] ~= nil, names["minor breach"] ~= nil
    local assumed = CombatCue.State.ApplyTargetArmor({}, Live.TargetArmor(settings, "reticleover"))
    local physicalArmor, spellArmor = assumed.armorPhysical or assumed.armor, assumed.armorSpell or assumed.armor
    local leftPhysical = physicalArmor and Rules.EstimateResistance(physicalArmor, physical, physical, major, minor)
    local leftSpell = spellArmor and Rules.EstimateResistance(spellArmor, spell, spell, major, minor)
    local left = leftPhysical and leftSpell and math.max(leftPhysical, leftSpell) or nil
    return physical, spell, major, minor, left, leftPhysical, leftSpell
end
local function recentTargetCount(ms)
    local count = 0
    for id, seen in pairs(recentTargets) do
        if ms - seen > TARGET_WINDOW_MS then recentTargets[id] = nil else count = count + 1 end
    end
    return count
end
local function observeBlocked(targetName, hitValue, damageType, targetId, abilityId)
    if not settings.validate or GetGameTimeMilliseconds() - validationTime >= 1500
        or not targetId or targetId <= 0 or not damageType or (currentTargetId and currentTargetId ~= targetId) then return end
    local name = GetUnitName("reticleover")
    if not name or name == "" or string.lower(name) ~= string.lower(targetName or "") then return end
    local model = validationModels[abilityId]
    if not model then return end
    local kind, typeName, count = nil, nil, 0
    for _, component in ipairs(model.components or {}) do
        if Live.DamageTypeId(component.damageType) == damageType then
            kind, typeName, count = component.kind, component.damageType, count + 1
        end
    end
    if count == 0 then return end
    CombatCue.Validation.RecordBlocked(validation, abilityId, model.name, count == 1 and kind or "ambiguous", typeName,
        hitValue, tostring(model.fingerprint) .. "/" .. tostring(targetId))
end
local function observeDamage(result, targetName, hitValue, damageType, targetId, abilityId)
    if not (settings.calibrate or settings.validate) or not targetId or targetId <= 0 then return end
    local name = GetUnitName("reticleover")
    if not name or name == "" or string.lower(name) ~= string.lower(targetName or "") then return end
    if currentTargetId and currentTargetId ~= targetId then return end
    local kind, critical
    if result == ACTION_RESULT_DAMAGE then kind = "direct"
    elseif result == ACTION_RESULT_CRITICAL_DAMAGE then kind, critical = "direct", true
    elseif result == ACTION_RESULT_DOT_TICK then kind = "dot"
    elseif result == ACTION_RESULT_DOT_TICK_CRITICAL then kind, critical = "dot", true end
    if not kind then return end
    if settings.validate and GetGameTimeMilliseconds() - validationTime < 1500 then
        local validationModel = validationModels[abilityId]
        local matched, count = nil, 0
        for _, component in ipairs(validationModel and validationModel.components or {}) do
            if component.kind == kind and Live.DamageTypeId(component.damageType) == damageType then
                matched, count = component, count + 1
            end
        end
        if count == 1 and matched and targetId and targetId == currentTargetId and validationModel.targetId == targetId then
            local c = CombatCue.State.Copy(matched)
            c.canCrit = false
            local predicted = CombatCue.Damage.Amount(c, validationModel.stats, validationModel.target, validationModel.modifiers)
            if critical then predicted = predicted * CombatCue.Damage.CritMultiplier(c, validationModel.stats,
                validationModel.target, validationModel.modifiers) end
            CombatCue.Validation.Record(validation, abilityId, validationModel.name, kind, c.damageType,
                critical, predicted * (validationModel.factor or 1), hitValue,
                tostring(validationModel.fingerprint) .. "/" .. tostring(targetId), predicted,
                { build = validationModel.buildFingerprint, target = targetId, calibrated = validationModel.calibrated })
        end
    end
    if not settings.calibrate or GetGameTimeMilliseconds() - validationTime >= 1500 then return end
    local model = observedModels[abilityId]
    if not model or not targetId or model.targetId ~= targetId or currentTargetId ~= targetId
        or not model.damageTypeId or model.component.kind ~= kind then return end
    if model.damageTypeId and model.damageTypeId ~= damageType then return end
    local c = CombatCue.State.Copy(model.component)
    c.canCrit = false
    local predicted = CombatCue.Damage.Amount(c, model.stats, model.target, model.modifiers or {})
    local hitScale = critical and CombatCue.Damage.CritMultiplier(c, model.stats, model.target, model.modifiers) or 1
    local observed = hitValue / hitScale
    local key = Calibration.Key(model.fingerprint, targetId, abilityId, kind, c.damageType, critical and "critical" or "normal")
    Calibration.Observe(calibration, key, observed, predicted, { scale = hitScale, ability = abilityId,
        component = kind, damageType = c.damageType, hitClass = critical and "critical" or "normal",
        build = model.buildFingerprint, target = targetId, state = model.effectState,
        targetContext = Calibration.TargetContext(model.target),
        predictedFactor = model.calibrationTarget == targetId and model.calibrationFactor or 1 })
    lastTargetId = targetId
end
-- Combat observations include incoming hits, pets, third-party healing and dynamic procs.
-- A source, target, result or ability filter would discard required observations.
local function onCombatEvent(_, result, isError, abilityName, _, slotType, sourceName, sourceType, targetName, targetType, hitValue,
    _, damageType, _, sourceId, targetId, abilityId, overflow)
    if ready and CombatCue.DevLog and CombatCue.DevLog.Enabled()
        and (sourceType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_PLAYER
            or (COMBAT_UNIT_TYPE_PLAYER_PET and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET)) then
        CombatCue.DevLog.Record("combat", { abilityId = abilityId, result = result, amount = hitValue,
            damageType = damageType, sourceType = sourceType, targetType = targetType,
            error = isError, overflow = overflow,
            source = sourceType == COMBAT_UNIT_TYPE_PLAYER and 0 or CombatCue.DevLog.Unit(sourceId),
            target = targetType == COMBAT_UNIT_TYPE_PLAYER and 0 or CombatCue.DevLog.Unit(targetId) })
    end
    if ready and settings and sourceType == COMBAT_UNIT_TYPE_PLAYER and CombatCue.Patch51.IsVenom(abilityId) then
        local landed = CombatCue.Corpses.VenomOutcome(result, hitValue)
        if landed ~= nil then
            local credited = CombatCue.Corpses.ObserveVenomResult(GetGameTimeMilliseconds() / 1000, targetId,
                landed and not isError, settings.corpseForecast == true)
            if CombatCue.DevLog and CombatCue.DevLog.Enabled() then
                CombatCue.DevLog.Record("venom", { abilityId = abilityId, target = CombatCue.DevLog.Unit(targetId),
                    landed = landed and not isError, credited = credited,
                    uncertain = (CombatCue.Corpses.live.venomUncertainUntil or 0) > GetGameTimeMilliseconds() / 1000 })
            end
        end
    end
    if ready and not isError and targetId and targetId == currentTargetId and (hitValue or 0) > 0 then
        local event
        if ACTION_RESULT_DAMAGE_SHIELDED and result == ACTION_RESULT_DAMAGE_SHIELDED then event = "shielded"
        elseif result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE
            or result == ACTION_RESULT_DOT_TICK or result == ACTION_RESULT_DOT_TICK_CRITICAL then event = "health" end
        if event then
            local previous = CombatCue.State.TargetShieldObservation
            CombatCue.State.TargetShieldObservation = CombatCue.Bonuses.ObserveTargetShield(previous, targetId, event, GetGameTimeMilliseconds() / 1000)
            if previous ~= CombatCue.State.TargetShieldObservation and (CombatCue.Bonuses.Champion().bastion or 0) > 0 then nextPrediction = 0 end
        end
    end
    if ready and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER and CombatCue.Passives.Get().veil
        and IsUnitInCombat("player")
        and ((ACTION_RESULT_HEAL and result == ACTION_RESULT_HEAL)
            or (ACTION_RESULT_CRITICAL_HEAL and result == ACTION_RESULT_CRITICAL_HEAL)) then
        local unit, index, identity
        if targetType == COMBAT_UNIT_TYPE_PLAYER then
            unit, index, identity = "player", -1, "player"
        elseif targetName then
            for i = 1, math.min(12, GetGroupSize()) do
                local tag = GetGroupUnitTagByIndex(i)
                local name = tag and GetUnitName(tag)
                if name and name ~= "" and string.lower(name) == string.lower(targetName) then
                    unit, index, identity = tag, i, name
                    break
                end
            end
        end
        if unit then
            local current, maximum, effective = GetUnitPower(unit, COMBAT_MECHANIC_FLAGS_HEALTH)
            CombatCue.Passives.ObserveVeil(index, identity, current, effective and effective > 0 and effective or maximum,
                hitValue, GetGameTimeMilliseconds() / 1000)
        end
    end
    if ready and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER
        and ((ACTION_RESULT_HEAL and result == ACTION_RESULT_HEAL)
            or (ACTION_RESULT_CRITICAL_HEAL and result == ACTION_RESULT_CRITICAL_HEAL)
            or (ACTION_RESULT_HOT_TICK and result == ACTION_RESULT_HOT_TICK)
            or (ACTION_RESULT_HOT_TICK_CRITICAL and result == ACTION_RESULT_HOT_TICK_CRITICAL)) then
        CombatCue.Passives.ObserveInkScribe(hitValue, overflow, IsUnitInCombat("player"))
    end
    if ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER then
        if ACTION_RESULT_EFFECT_FADED and result == ACTION_RESULT_EFFECT_FADED then
            CombatCue.Patch51.ObserveMeditation(abilityName, GetGameTimeMilliseconds() / 1000, true)
        elseif sourceType == COMBAT_UNIT_TYPE_PLAYER and ((ACTION_RESULT_HEAL and result == ACTION_RESULT_HEAL)
            or (ACTION_RESULT_HOT_TICK and result == ACTION_RESULT_HOT_TICK)
            or (ACTION_RESULT_POWER_ENERGIZE and result == ACTION_RESULT_POWER_ENERGIZE)) then
            CombatCue.Patch51.ObserveMeditation(abilityName, GetGameTimeMilliseconds() / 1000, false)
        end
    end
    if ready and clientCompatible and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER
        and ACTION_RESULT_INTERRUPT and result == ACTION_RESULT_INTERRUPT
        and IsUnitInCombat("player") then
        CombatCue.Bonuses.ObserveAnsuulInterrupt(GetActiveHotbarCategory(),
            string.lower(GetCVar("language.2")) == "en", GetGameTimeMilliseconds() / 1000, true)
    end
    if ready and not isError and COMBAT_UNIT_TYPE_PLAYER_PET and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE) then
        CombatCue.Bonuses.ObserveProc(abilityName, GetGameTimeMilliseconds() / 1000, "damage")
    end
    if ready and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER
        and ((ACTION_RESULT_HEAL and result == ACTION_RESULT_HEAL)
            or (ACTION_RESULT_CRITICAL_HEAL and result == ACTION_RESULT_CRITICAL_HEAL)) then
        CombatCue.Mend.ObserveHeal(abilityId)
    end
    if ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER
        and ((ACTION_RESULT_POWER_ENERGIZE and result == ACTION_RESULT_POWER_ENERGIZE)
            or (ACTION_RESULT_HEAL and result == ACTION_RESULT_HEAL)
            or (ACTION_RESULT_CRITICAL_HEAL and result == ACTION_RESULT_CRITICAL_HEAL)) then
        CombatCue.Passives.ObserveRacial(abilityName, GetGameTimeMilliseconds() / 1000)
        CombatCue.Bonuses.ObserveProc(abilityName, GetGameTimeMilliseconds() / 1000)
        CombatCue.Patch51.ObserveProc(abilityName, GetGameTimeMilliseconds() / 1000)
    end
    local failed = ready and sourceType == COMBAT_UNIT_TYPE_PLAYER and lastUseBar.pendingNecroCast
        and lastUseBar.pendingNecroCast.id == abilityId and result ~= nil and
        (result == ACTION_RESULT_FAILED or result == ACTION_RESULT_FAILED_REQUIREMENTS
            or result == ACTION_RESULT_INSUFFICIENT_RESOURCE or result == ACTION_RESULT_ABILITY_ON_COOLDOWN)
    if (failed and GetGameTimeMilliseconds() / 1000 <= lastUseBar.pendingNecroCast.untilTime + 0.1) or (ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER
        and ACTION_RESULT_INTERRUPT and result == ACTION_RESULT_INTERRUPT) then
        CombatCue.Passives.ObserveRechargeCast(0, 0)
        local pending = lastUseBar.pendingNecroCast
        if Live.InterruptCast(pending, GetGameTimeMilliseconds() / 1000, lastUse, lastUseBar, useEpoch) then
            if pending.skull ~= nil then combatCounters["counter:skull"] = pending.skull end
            Live.RollbackCooldown(pending.identity, pending.at)
            CombatCue.Corpses.RollbackInventory(pending.inventory, GetGameTimeMilliseconds() / 1000)
            CombatCue.Corpses.RestoreVenom(pending.venomCheckpoint)
            if CombatCue.DevLog then CombatCue.DevLog.Record("interrupt", { abilityId = pending.id, castMs = (pending.untilTime - pending.at) * 1000 }) end
            CombatCue.State.InvalidateForecast()
            nextPrediction = 0
        end
        lastUseBar.pendingNecroCast = nil
    end
    if ready and not isError and ((ACTION_RESULT_HEAL and result == ACTION_RESULT_HEAL)
        or (ACTION_RESULT_CRITICAL_HEAL and result == ACTION_RESULT_CRITICAL_HEAL)
        or (ACTION_RESULT_HOT_TICK and result == ACTION_RESULT_HOT_TICK)
        or (ACTION_RESULT_HOT_TICK_CRITICAL and result == ACTION_RESULT_HOT_TICK_CRITICAL)) then
        CombatCue.Lifetime.RecordHealing(targetHistoryStore, targetId, hitValue, GetGameTimeMilliseconds() / 1000)
    end
    if ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER and ACTION_RESULT_POWER_ENERGIZE
        and result == ACTION_RESULT_POWER_ENERGIZE then
        CombatCue.Passives.ObserveConstitution(abilityName, GetGameTimeMilliseconds() / 1000)
        if sourceType == COMBAT_UNIT_TYPE_PLAYER then
            CombatCue.Passives.ObserveCombustion(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObservePeak(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveMountainGiant(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveImplacableOutcome(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveFateRealigned(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveCastUltimate(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveNaturesGift(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveBountifulHarvest(abilityName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveCorpseConsumption(abilityName, GetGameTimeMilliseconds() / 1000)
        end
    end
    if ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER and sourceType
        and sourceType ~= COMBAT_UNIT_TYPE_PLAYER and
        ((ACTION_RESULT_BLOCKED_DAMAGE and result == ACTION_RESULT_BLOCKED_DAMAGE)
            or (ACTION_RESULT_BLOCKED and result == ACTION_RESULT_BLOCKED)
            or (ACTION_RESULT_DODGED and result == ACTION_RESULT_DODGED)) then
        weaving.lastUltimateTrigger = GetGameTimeMilliseconds() / 1000
        if ACTION_RESULT_DODGED and result == ACTION_RESULT_DODGED and sourceId and sourceId == currentTargetId
            then
            CombatCue.Passives.ObserveCutthroat(sourceId, IsUnitPlayer("reticleover") and "player" or "npc",
                GetGameTimeMilliseconds() / 1000)
        end
    end
    if ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER and sourceType
        and sourceType ~= COMBAT_UNIT_TYPE_PLAYER and damageResults[result]
        and result ~= ACTION_RESULT_BLOCKED_DAMAGE then
        CombatCue.Mitigation.Record(incoming, GetGameTimeMilliseconds() / 1000, hitValue,
            result == ACTION_RESULT_CRITICAL_DAMAGE or result == ACTION_RESULT_DOT_TICK_CRITICAL,
            sourceId and sourceId == currentTargetId and IsUnitPlayer("reticleover") == false, sourceId,
            result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE, Live.DamageTypeName(damageType),
            result == ACTION_RESULT_DOT_TICK or result == ACTION_RESULT_DOT_TICK_CRITICAL)
    end
    if ready and not isError and targetType == COMBAT_UNIT_TYPE_PLAYER and sourceType
        and sourceType ~= COMBAT_UNIT_TYPE_PLAYER
        and ((ACTION_RESULT_BLOCKED_DAMAGE and result == ACTION_RESULT_BLOCKED_DAMAGE)
            or (ACTION_RESULT_BLOCKED and result == ACTION_RESULT_BLOCKED)) then
        CombatCue.Mitigation.RecordBlock(incoming, GetGameTimeMilliseconds() / 1000)
    end
    if ready and not isError and ACTION_RESULT_OFFBALANCE and result == ACTION_RESULT_OFFBALANCE
        and string.lower(GetUnitName("reticleover")) == string.lower(targetName or "")
        and (targetName or "") ~= "" then
        offBalanceUntil = GetGameTimeMilliseconds() + 7000
    end
    if ready and not isError and COMBAT_UNIT_TYPE_PLAYER_PET and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE) then
        CombatCue.Pets.ObservePresence(pets, sourceName, GetGameTimeMilliseconds() / 1000, sourceId)
    end
    if ready and not isError and COMBAT_UNIT_TYPE_PLAYER_PET and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE)
        and weaveSnapshot and GetGameTimeMilliseconds() - weaveSnapshot.time < 2000
        and (targetName or "") ~= "" and string.lower(GetUnitName("reticleover")) == string.lower(targetName) then
        CombatCue.Pets.Observe(pets, sourceName, weaveSnapshot.fingerprint, targetId, sourceId, abilityId,
            Live.DamageTypeName(damageType), hitValue, result == ACTION_RESULT_CRITICAL_DAMAGE,
            weaveSnapshot.stats, weaveSnapshot.target, weaveSnapshot.modifiers, GetGameTimeMilliseconds() / 1000)
    end
    -- Pet damage belongs to the player's contribution even when no weave
    -- snapshot is available. Include periodic pet hits and exclude blocks.
    if ready and not isError and COMBAT_UNIT_TYPE_PLAYER_PET and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
        and damageResults[result] and result ~= ACTION_RESULT_BLOCKED_DAMAGE and targetId ~= sourceId
        and CombatCue.State.Finite(hitValue) and hitValue > 0 then
        if not currentTargetId and (targetName or "") ~= ""
            and string.lower(GetUnitName("reticleover")) == string.lower(targetName) then
            selectTarget(targetId)
        end
        local entry = CombatCue.Lifetime.RecordDamage(targetHistoryStore, targetId, hitValue, GetGameTimeMilliseconds() / 1000)
        if entry and targetId == currentTargetId then ownTargetDamage = entry.damage end
    end
    if ready and settings and not isError and (sourceType == COMBAT_UNIT_TYPE_PLAYER
        or (COMBAT_UNIT_TYPE_PLAYER_PET and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET))
        and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE) and (hitValue or 0) > 0 then
        CombatCue.Corpses.ObserveExplosion(CombatCue.Patch51.Family(abilityId), GetGameTimeMilliseconds() / 1000,
            settings.corpseForecast == true)
    end
    if ready and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER and ACTION_RESULT_BLOCKED_DAMAGE
        and result == ACTION_RESULT_BLOCKED_DAMAGE then
        observeBlocked(targetName, hitValue, damageType, targetId, abilityId)
    end
    if not ready or isError or sourceType ~= COMBAT_UNIT_TYPE_PLAYER or not damageResults[result]
        or not hitValue or hitValue <= 0 or not targetId or targetId <= 0 or targetId == sourceId then return end
    if result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE then
        CombatCue.Patch51.ObserveHeatHit(abilityId, targetId, GetGameTimeMilliseconds() / 1000)
    end
    CombatCue.Bonuses.ObserveTwiceFanged(GetActiveHotbarCategory(), string.lower(GetCVar("language.2")) == "en",
        GetGameTimeMilliseconds() / 1000)
    CombatCue.Passives.ObserveLandslide(GetGameTimeMilliseconds() / 1000, CombatCue.Patch51.IsShatterspike(abilityId))
    if result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE then
        CombatCue.Patch51.ObserveSurprise(abilityId, GetGameTimeMilliseconds() / 1000)
        CombatCue.Patch51.ObserveWeaponHit(abilityId, GetGameTimeMilliseconds() / 1000, targetId)
    end
    if (ACTION_SLOT_TYPE_LIGHT_ATTACK and slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK)
        or (ACTION_SLOT_TYPE_HEAVY_ATTACK and slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK) then
        CombatCue.Patch51.ObserveImbueWeave(GetGameTimeMilliseconds() / 1000)
        weaving.lastUltimateTrigger = GetGameTimeMilliseconds() / 1000
        if slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK
            and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE) then
            CombatCue.Bonuses.ObserveRoaringHeavy(GetActiveHotbarCategory(), string.lower(GetCVar("language.2")) == "en",
                GetGameTimeMilliseconds() / 1000)
        end
        if targetId == currentTargetId and weaveSnapshot and GetGameTimeMilliseconds() - weaveSnapshot.time < 2000
            and GetActiveHotbarCategory() == weaveSnapshot.bar
            and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE) then
            if slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then
                CombatCue.Bonuses.ObserveQueensLight(weaveSnapshot.bar, string.lower(GetCVar("language.2")) == "en",
                    GetGameTimeMilliseconds() / 1000)
            end
            if settings.heavyForecast and slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK then
                CombatCue.Weaving.ObserveHeavy(weaving, weaveSnapshot.fingerprint, targetId, weaveSnapshot.bar,
                    CombatCue.Equipment.WeaponTypes(weaveSnapshot.bar), Live.DamageTypeName(damageType), hitValue,
                    result == ACTION_RESULT_CRITICAL_DAMAGE, weaveSnapshot.stats, weaveSnapshot.target, weaveSnapshot.modifiers)
            end
            CombatCue.Weaving.ObserveWeaponHit(weaving, CombatCue.Equipment.Get().fingerprint, targetId, weaveSnapshot.bar,
                CombatCue.Equipment.WeaponTypes(weaveSnapshot.bar),
                slotType == ACTION_SLOT_TYPE_HEAVY_ATTACK and "heavy" or "light", hitValue,
                result == ACTION_RESULT_CRITICAL_DAMAGE, GetGameTimeMilliseconds() / 1000)
        end
    end
    if result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE then
        CombatCue.Bonuses.ObserveProc(abilityName, GetGameTimeMilliseconds() / 1000, "damage")
        CombatCue.Patch51.ObserveProc(abilityName, GetGameTimeMilliseconds() / 1000)
        CombatCue.Patch51.ObserveScholarship(abilityName, GetGameTimeMilliseconds() / 1000)
        if CombatCue.Patch51.KillRewardId(abilityId) 
            and string.lower(GetCVar("language.2")) == "en" then
            CombatCue.Patch51.ObserveKillReward(abilityId, targetId, GetGameTimeMilliseconds() / 1000,
                GetAbilityDescription(abilityId, nil, "player"))
        end
        CombatCue.Enchants.Observe(observedEnchantProcs, abilityName, GetGameTimeMilliseconds() / 1000)
    end
    if not currentTargetId and (targetName or "") ~= ""
        and string.lower(GetUnitName("reticleover")) == string.lower(targetName) then
        selectTarget(targetId)
    end
    if result ~= ACTION_RESULT_BLOCKED_DAMAGE then
        if CombatCue.Patch51.lightObservation and CombatCue.Patch51.lightObservation.target == targetId
            and CombatCue.Patch51.lightObservation.id == abilityId then
            CombatCue.Patch51.lightObservation.confirmed = true
        end
        CombatCue.Passives.ObserveBurning(abilityName, GetGameTimeMilliseconds() / 1000)
        CombatCue.Targets.Record(areaObservations, abilityId, targetId, GetGameTimeMilliseconds() / 1000)
        local entry = CombatCue.Lifetime.RecordDamage(targetHistoryStore, targetId, hitValue, GetGameTimeMilliseconds() / 1000)
        if entry and targetId == currentTargetId then ownTargetDamage = entry.damage end
    end
    if ACTION_SLOT_TYPE_LIGHT_ATTACK and slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK
        and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE) then
        local now = GetGameTimeMilliseconds()
        CombatCue.Bonuses.ObserveKjalnar(targetId, GetActiveHotbarCategory(),
            string.lower(GetCVar("language.2")) == "en", now / 1000)
        CombatCue.Bonuses.ObserveZens(targetId, GetActiveHotbarCategory(),
            string.lower(GetCVar("language.2")) == "en", now / 1000)
        CombatCue.Bonuses.ObserveSpellStrategist(targetId, GetActiveHotbarCategory(),
            string.lower(GetCVar("language.2")) == "en", now / 1000)
        if now - lastFocusLight >= 500 then
            for key, rule in pairs(focusSlotted) do
                local seconds = now / 1000
                if rule.expires and rule.expires <= seconds then focusCounts[key] = nil end
                focusCounts[key] = math.min(rule.cap, (focusCounts[key] or 0) + 1)
                if rule.duration then rule.expires = seconds + rule.duration end
            end
            lastFocusLight = now
        end
    end
    if settings.weave and ACTION_SLOT_TYPE_LIGHT_ATTACK and slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK
        and (result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE)
        and weaveSnapshot and GetGameTimeMilliseconds() - weaveSnapshot.time < 2000
        and GetActiveHotbarCategory() == weaveSnapshot.bar
        and string.lower(GetUnitName("reticleover")) == string.lower(targetName or "")
        and (targetName or "") ~= "" then
        for _, name in ipairs({ "physical", "poison", "disease", "bleed", "fire", "cold", "shock", "magic" }) do
            if damageType and Live.DamageTypeId(name) == damageType then
                CombatCue.Weaving.Observe(weaving, weaveSnapshot.fingerprint, targetId, weaveSnapshot.bar,
                    name, hitValue, result == ACTION_RESULT_CRITICAL_DAMAGE, weaveSnapshot.stats,
                    weaveSnapshot.target, weaveSnapshot.modifiers, GetGameTimeMilliseconds() / 1000)
                break
            end
        end
    end
    observeDamage(result, targetName, hitValue, damageType, targetId, abilityId)
    if targetType == COMBAT_UNIT_TYPE_OTHER or targetType == COMBAT_UNIT_TYPE_PLAYER then
        CombatCue.Targets.RecordRecent(recentTargets, targetId, GetGameTimeMilliseconds())
    end
end
local function effectState(slot, category, id, kind, info, now)
    local track = kind == info.kind and info.track or nil
    local target = track == "target" or (not track and (kind == "dot" or kind == "debuff" or kind == "taunt"))
    local timed = track ~= nil or target or kind == "buff" or kind == "offensive" or kind == "defensive" or kind == "shield"
    if not timed then return false, nil, false end
    if track == "cast" then
        local used = lastUse[id]
        local duration = settings.durations[id] or info.duration
        if used and duration and duration > 0 and duration > now - used then
            return true, duration - (now - used), false
        end
        return false, nil, false
    end
    local effects = target and targetEffects or playerEffects
    local effectId = settings.effectIds[id] or id
    local effect = effects.ids and effects.ids[effectId]
    if not effect and effects.names then
        local name = info.family or string.lower(info.name or "")
        effect = effects.names[name]
        if not effect and kind == "taunt" then effect = effects.names["taunt"] end
    end
    if effect and ((kind ~= "dot" and kind ~= "taunt") or effect.mine) then
        return true, effect.remaining, true
    end
    if not target then
        local ms = GetActionSlotEffectTimeRemaining(slot, category)
        if ms > 0 then return true, ms / 1000, false end
    end
    if target then
        local duration = settings.durations[id] or info.duration
        if not duration or duration <= 0 then duration = kind == "taunt" and 15 or 10 end
        if kind == "taunt" then
            local remaining, taunt = CombatCue.TargetEffects.TauntRemaining(targetUse, now)
            if remaining then return true, remaining, not taunt.estimated end
        end
        local remaining = CombatCue.TargetEffects.Remaining(targetUse, id, now, duration)
            or CombatCue.TargetEffects.Remaining(targetUse, effectId, now, duration)
        if remaining and remaining > 0 then return true, remaining, false end
        return false, nil, false
    end
    local used = lastUse[id]
    if used then
        local duration = settings.durations[id] or info.duration
        if not duration or duration <= 0 then duration = kind == "taunt" and 15 or 10 end
        local remaining = duration - (now - used)
        if remaining > 0 then return true, remaining, false end
    end
    return false, nil, false
end
local function actionKey(category, slot) return tostring(category) .. "/" .. tostring(slot) end
local function collectModel(context, slot, category, id, info, kind, found, left, observed, readyNow, readyAt, cooldown, canPlan, now, resourceBlocked, usable, funded)
    local key = actionKey(category, slot)
    local coverage = context.slotCoverage and context.slotCoverage[key]
    if not context.coverageOnly then context.considered[key] = true end
    local gate = settings.healthGates[id] or 0
    local window = settings.windows[id] or "any"
    local low = context.hostile and context.targetHealth <= (settings.windowThresholds[id] or 30)
    local windowReady = window == "any" or (window == "offbalance" and context.offBalance)
        or (window == "low" and low) or (window == "either" and (low or context.offBalance))
    local allowedNow = (gate <= 0 or context.playerHealth <= gate) and windowReady
    if readyNow and allowedNow and not context.coverageOnly then context.eligible[key] = true end
    if not context.collectModels then return end
    if kind == "ignore" or
        (kind == "taunt" and not Rules.TauntEnabled(settings.profile, settings.customWeights)) then
        if coverage then coverage.detail = "Excluded by current ability classification or profile" end
        return
    end
    local threshold = settings.thresholds[id]
    local identity, scripts = Live.Identity(slot, category, id)
    if not identity then
        if coverage then coverage.status, coverage.detail = "unsupported", "Safe Scribing identity unavailable" end
        return
    end
    if coverage and scripts then coverage.scripts = { primary = scripts[2], secondary = scripts[3], tertiary = scripts[4] } end
    if modelCache[false] ~= CombatCue.Definitions.revision then
        modelCache = { [false] = CombatCue.Definitions.revision }
    end
    local definitionKey = tostring(identity) .. "/" .. tostring(kind)
    local definition = modelCache[definitionKey]
    if definition == nil then
        local modelStarted = CombatCue.Performance.Now()
        CombatCue.Performance.Record("model cache misses", 1)
        local custom = settings.models[identity] or (not scripts and settings.models[id])
        if custom then
            definition = CombatCue.State.Copy(custom)
        elseif not scripts and info.cleanse and kind == "defensive" and not CombatCue.Patch51.Family(id) then
            local channeled, cast = false, 0
            channeled, cast = GetAbilityCastInfo(id, nil, "player")
            if not channeled then
                definition = { effects = {}, cleanse = info.cleanse, cast = (cast or 0) / 1000,
                    source = "cleanse estimate", confidence = 0.35 }
            end
        else
            definition = Live.Definition(id, identity, scripts, { kind = kind, duration = info.duration })
        end
        if definition and definition.resurrection and definition.resurrection.blastbones
            and string.lower(GetCVar("language.2")) == "en" then
            definition.resurrection.blast = Live.BlastbonesSummon()
        end
        modelCache[definitionKey] = definition or false
        CombatCue.Performance.Record("model rebuild ms", CombatCue.Performance.Now() - modelStarted)
    else
        CombatCue.Performance.Record("model cache hits", 1)
    end
    if not definition then
        if coverage then coverage.status, coverage.detail = "unsupported", "No safe model for this ability or script combination" end
        return
    end
    if coverage then
        coverage.status, coverage.detail, coverage.source = "estimated", definition.source or "Local definition",
            definition.source or "Local definition"
    end
    if context.coverageOnly then return end
    local futureCondition = kind == "execute" or gate > 0 or window ~= "any"
        or definition.mechanics or definition.mechanicsAtStart or definition.requiresCorpse or definition.corpseHarvest
    if not readyNow and not canPlan and not futureCondition and not definition.requires and not definition.variants then return end
    if context.supportOnly and not CombatCue.State.SupportAction(definition) then
        context.eligible[key] = nil
        if coverage then coverage.status, coverage.detail = "excluded", "A hostile target is required" end
        return
    end
    local action = CombatCue.State.Copy(definition)
    action.key, action.id, action.slot, action.bar = key, id, slot, category
    action.identity = identity
    if action.lifeGiver then
        local models = Live.LifeGiverModels(modelCache)
        local selfWard = settings.assumeWardSelf or (GetGroupSize()) <= 1
        if not CombatCue.Patch51.ComposeLifeGiver(action, models, selfWard) then
            action.confidence = 0.25
            if coverage then coverage.detail = "Life Giver automatic casts could not be resolved" end
        end
    end
    if scripts then action.scripts = { primary = scripts[2], secondary = scripts[3], tertiary = scripts[4] } end
    action.localDefinition = (settings.models[identity] or (not scripts and settings.models[id])
        or CombatCue.Definitions.registered[identity] or (not scripts and CombatCue.Definitions.registered[id])) and true or false
    action.liveReady = (readyNow or (usable and funded and readyAt > 0)) and allowedNow and true or false
    action.resourceBlocked = resourceBlocked
    action.conditions = { playerHealthMax = gate > 0 and gate / 100 or nil,
        targetHealthMax = (window == "low" or window == "either") and (settings.windowThresholds[id] or 30) / 100 or nil,
        offBalance = context.offBalance and true or false,
        window = window }
    action.name, action.kind = info.name, kind
    if action.mendToggle then
        CombatCue.Mend.Configure(action, IsSlotToggled(slot, category))
    end
    if action.meditationToggle then action.name = action.name .. " (toggle off after ~3s)" end
    if action.frenzyToggle then
        action.frenzyActive = IsSlotToggled(slot, category)
        if action.frenzyActive then action.name = action.name .. " (toggle off)" end
    end
    action.isUltimate = slot == lastSlot() or IsAbilityUltimate(id)
    action.weaponSkill = CombatCue.Passives.IsWeapon(id) or CombatCue.Patch51.Family(id) == "bladecloak"
    action.oneHandShield = CombatCue.Patch51.IsOneHandShield(id)
    action.destructionSkill = CombatCue.Passives.IsDestruction(id)
    local skillClass, classSkill = CombatCue.Passives.ResolveClass(id, info.class)
    action.class, action.classSkill = skillClass, classSkill
    action.graveLordDuration = CombatCue.Passives.GraveLordDuration(id, info.duration)
    local sample = context.cooldownSamples[category] and context.cooldownSamples[category][slot]
    local costs, estimatedCost
    if sample and sample.id == id then
        costs = sample.costs and CombatCue.State.Copy(sample.costs)
    else
        costs, estimatedCost = Live.Costs(slot, category, id, action.isUltimate, CombatCue.Passives.Get().costRules)
    end
    if not costs then
        context.eligible[key] = nil
        if coverage then coverage.status, coverage.detail = "unsupported", "Ability cost unavailable" end
        return
    end
    action.costs, action.costEstimated = costs, estimatedCost
    if estimatedCost and coverage then coverage.detail = "Ability cost estimated from base cost" end
    if action.frenzyToggle then CombatCue.Frenzy.Configure(action, action.costs) end
    local setCosts = CombatCue.Build.SetCosts(CombatCue.Equipment.Get(), category,
        string.lower(GetCVar("language.2")) == "en")
    CombatCue.Build.NormalizeNewMoon(action, setCosts.newMoon)
    CombatCue.Build.NormalizeViciousSerpent(action, setCosts.vicious)
    CombatCue.Build.NormalizeFalseGod(action, setCosts.falseGod)
    if action.mistForm then CombatCue.Patch51.NormalizeMistCost(action, lastUse[id], GetGameTimeMilliseconds() / 1000) end
    CombatCue.Bonuses.NormalizeQueensCost(action, GetGameTimeMilliseconds() / 1000)
    if action.flyingBlade then
        local baseCost, mechanic = GetAbilityBaseCostInfo(id, nil, "player")
        CombatCue.Patch51.NormalizeFlyingCost(action, targetEffects.names and targetEffects.names["flying blade"], baseCost, mechanic)
    end
    if action.overloadToggle and (action.costs.ultimate or 0) > 0 then
        action.overloadToggle.cost = action.costs.ultimate
    end
    if action.channelCost then
        local _, _, perTick = GetAbilityBaseCostInfo(id, nil, "player")
        if perTick == false then action.channelCost = nil end
    end
    local petFamily = CombatCue.Patch51.Family(id)
    if petFamily == "guardian-special" and action.source == "update51 template" then
        if not CombatCue.Patch51.ConfigureGuardian(action, settings.assumeGuardian) then return end
    end
    if (petFamily == "pet-healing" or petFamily == "pet-pulse" or petFamily == "pet-tormentor") and action.source == "update51 template" then
        local _, maxHealth, effectiveHealth = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH)
        local assumed = petFamily == "pet-healing" and settings.assumePetHealing
            or petFamily == "pet-pulse" and settings.assumeFamiliar or petFamily == "pet-tormentor" and settings.assumeTormentor
        if not CombatCue.Patch51.ConfigurePetSpecial(action, assumed, effectiveHealth and effectiveHealth > 0 and effectiveHealth or maxHealth) then return end
    end
    CombatCue.Passives.NormalizePersistenceCost(action, playerEffects.names and playerEffects.names.persistence, CombatCue.Passives.Get().persistence)
    CombatCue.Patch51.NormalizePowerSlamCost(action, playerEffects.names and playerEffects.names.resentment)
    CombatCue.Patch51.NormalizeWeaponCost(action, GetGameTimeMilliseconds() / 1000)
    CombatCue.Patch51.NormalizeFatigueCost(action, GetGameTimeMilliseconds() / 1000)
    if action.stackCostReduction then
        local visible = playerEffects.names and playerEffects.names["leeching strikes"]
        local baseCost = GetAbilityBaseCostInfo(id, nil, "player")
        CombatCue.Patch51.NormalizeLeechCost(action, visible, baseCost)
    end
    local crux = playerEffects.names and playerEffects.names.crux
    if CombatCue.Patch51.Family(id) == "runemend" and crux and action.costPerStack then
        local factor = 1 + action.costPerStack * math.min(3, crux.stacks or 0)
        if factor > 0 then
            for pool, cost in pairs(action.costs) do if pool ~= "ultimate" then action.costs[pool] = cost / factor end end
        end
    end
    -- Active Summoner's Armor is included in slot costs. Restore the base
    -- estimate so the simulator can apply or expire the observed discount.
    local summonerArmor = playerEffects.names and playerEffects.names["summoner's armor"]
    local family = CombatCue.Patch51.Family(id)
    CombatCue.Passives.ApplyEnduringRays(action, CombatCue.Passives.Get().enduringRays)
    if (family == "impulse" or family == "pulsar" or family == "elemental-ring") and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureImpulse(action, ((context.snapshot.statsByBar or {})[category] or {}).staffBonus, skillRank(id)) then return end
    if family == "elemental-rage" and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureElementalRage(action, ((context.snapshot.statsByBar or {})[category] or {}).staffBonus) then return end
    if family == "destructive-clench" and action.source == "update51 template" then
        if not CombatCue.Patch51.ConfigureClench(action, ((context.snapshot.statsByBar or {})[category] or {}).staffBonus, skillRank(id)) then return end
    end
    if (family == "destructive-touch" or family == "destructive-reach") and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureDestructiveTouch(action, ((context.snapshot.statsByBar or {})[category] or {}).staffBonus) then return end
    if family == "fear" and action.source == "update51 template" then CombatCue.Patch51.ConfigureFearTrap(action, settings.fearTrap) end
    if family == "bolt-escape" then CombatCue.Patch51.ConfigureStreak(action, settings.streakInPath) end
    if family == "dive" then CombatCue.Patch51.ConfigureDive(action, settings.assumeDiveRange) end
    if family == "tangling-webs" then CombatCue.Patch51.ConfigureWebs(action, settings.assumeWebsTarget) end
    if family == "orb" and not CombatCue.Patch51.ConfigureHealingOrb(action, settings.assumeHealingOrbPath) then return end
    if family == "blood-altar" and not CombatCue.Patch51.ConfigureBloodAltar(action, settings.assumeBloodAltar) then return end
    if family == "steadfast-ward" and not CombatCue.Patch51.ConfigureSteadfastWard(action,
        settings.assumeWardSelf or (GetGroupSize()) <= 1) then return end
    if family == "power-bash" then CombatCue.Patch51.ConfigurePowerBash(action, settings.assumeReverberatingStun) end
    if family == "rune-cage" and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureRuneCage(action, settings.assumeRuneCageStun) then return end
    if family == "fire-rune" and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureFireRune(action, settings.assumeFireRuneTrigger) then return end
    if family == "frozen-gate" and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureFrozen(action, settings.assumeFrozenTrigger) then return end
    if family == "grasp" and action.source == "update51 template"
        and not CombatCue.Patch51.ConfigureGrasp(action, settings.graspPatch) then return end
    if family == "encase" and not CombatCue.Patch51.ConfigureEncase(action, settings.assumeEncaseInFront) then return end
    if family == "daedric-mine" and not CombatCue.Patch51.ConfigureMines(action, settings.assumeMineTriggers, settings.assumeRefugeTriggers) then return end
    if family == "pull-chain" then CombatCue.Patch51.ConfigurePullChain(action, settings.assumeUnpullable) end
    if family == "totem" then CombatCue.Patch51.ConfigureTotem(action, settings.totemSelfInside, settings.totemTargetInside) end
    if family == "vibrant-shroud" then CombatCue.Patch51.ConfigureShroud(action, settings.shroudInPath) end
    if family == "sweep" then CombatCue.Patch51.ConfigureSweep(action, settings.sweepInPath) end
    if family == "soul-shred" then CombatCue.Patch51.ConfigureSoulTether(action, settings.soulTether) end
    if family == "healing-forest" then CombatCue.Patch51.ConfigureForest(action, settings.forestLinger) end
    if family == "healing-seed" then CombatCue.Patch51.ConfigureSeed(action, settings.seedEnemyInside) end
    if family == "protection-circle" and not CombatCue.Patch51.ConfigureCircle(action, settings.circleInside) then return end
    if family == "pounce" then CombatCue.Patch51.ConfigurePounce(action, settings.pounceMelee) end
    if family == "claws" then CombatCue.Patch51.ConfigureClaws(action, context.modelTarget and context.modelTarget.kind) end
    if family == "focus" then CombatCue.Patch51.ConfigureFocus(action, settings.focusMelee) end
    if family == "rune-focus" then CombatCue.Patch51.ConfigureRuneFocus(action, settings.runeFocusInside) end
    if family == "rune-focus" or family == "cleansing-ritual" or family == "rite-of-passage" then
        action.sacredGroundInside = settings.sacredGroundInside or (family == "rune-focus" and settings.runeFocusInside) or false
    end
    local summonerDiscount = summonerArmor and CombatCue.Patch51.SummonerDiscount(GetAbilityDescription(118244, nil, "player"))
    if summonerArmor and summonerArmor.remaining > 0 and summonerDiscount
        and (family == "blastbones" or family == "skeletal-mage" or family == "spirit-mender") then
        for pool, cost in pairs(action.costs) do if pool ~= "ultimate" then action.costs[pool] = cost / (1 - summonerDiscount) end end
    end
    local reusable = CombatCue.Passives.Get().reusableParts
    local visibleReusable = playerEffects.names and playerEffects.names["reusable parts"]
    if reusable and visibleReusable and visibleReusable.remaining > 0
        and CombatCue.Passives.IsReusable(CombatCue.Patch51.Family(id)) then
        -- Slot costs include the visible discount. Normalize the forecast baseline
        -- so the one-use discount can be consumed across different candidates.
        for pool, cost in pairs(action.costs) do
            if pool ~= "ultimate" then action.costs[pool] = cost / (1 - reusable.reduction) end
        end
    end
    action.effectKey = "ability:" .. identity
    action.confidence = action.confidence or 0.6
    action.readyAt = readyAt or 0
    action.cooldownKey = "cast:" .. identity
    if cooldown and cooldown > 0 then action.cooldown = cooldown end
    action.refreshWindow = settings.refresh[id]
    action.preference = (settings.priorities[id] or 0) * (context.referenceDps or 10000) / 1000
    local timed = 0
    local snapshotDots, unknownDots = 0, 0
    local skillLineId
    if not scripts then
        local skillType, line = GetSpecificSkillAbilityKeysByAbilityId(id)
        if skillType and line then skillLineId = GetSkillLineId(skillType, line) end
    end
    action.skillLineId = skillLineId
    CombatCue.Passives.ApplyDarkVeil(action, CombatCue.Passives.Get().darkVeil)
    local fightersStamina = false
    if skillLineId and string.lower(GetCVar("language.2")) == "en" then
        local lineName = string.lower(GetSkillLineNameById(skillLineId))
        action.elderDragonDuration = CombatCue.Passives.ElderDragonDuration(lineName)
        action.oneHandShield = action.oneHandShield or lineName == "one hand and shield"
        action.assaultSkill = lineName == "assault"
        fightersStamina = lineName == "fighters guild" and not action.isUltimate and (action.costs.stamina or 0) > 0
        local wall = playerEffects.names and playerEffects.names["shield discipline"]
        if action.oneHandShield and not action.isUltimate and wall and wall.remaining > 0 then
            local base, mechanic = GetAbilityBaseCostInfo(id, nil, "player")
            local pool = mechanic == COMBAT_MECHANIC_FLAGS_STAMINA and "stamina"
                or mechanic == COMBAT_MECHANIC_FLAGS_MAGICKA and "magicka"
            if pool and base and base > 0 and (action.costs[pool] or 0) < base then action.costs[pool] = base end
        end
    end
    CombatCue.Definitions.BindVitalScales(action, context.snapshot.stats)
    for index, component in ipairs(action.effects or {}) do
        if component.groupFromPlayer and info.radiusMeters then component.groupRadiusMeters = info.radiusMeters end
        if component.kind == "dot" then
            if not component.statBehavior then
                component.statBehavior = CombatCue.Patch51.IsGround(id, component) and "dynamic" or "unknown"
            end
            if component.statBehavior == "offense-snapshot" then snapshotDots = snapshotDots + 1
            elseif component.statBehavior == "unknown" then unknownDots = unknownDots + 1 end
        end
        if component.goliath then component.goliath.baseline = context.snapshot.stats.maxHealth end
        if component.lowHealthHeal then
            component.lowHealthHeal.healthScaleBaseline = context.snapshot.stats.maxHealth
        end
        if component.projectileHeal and component.projectileHeal.healHealthScaling then
            component.projectileHeal.healthScaleBaseline = context.snapshot.stats.maxHealth
        end
        if component.wardPhase then component.wardPhase.healthScaleBaseline = context.snapshot.stats.maxHealth end
        if component.wardRetaliation and (context.snapshot.stats.armor or 0) > 0 then
            component.wardRetaliation.armorScaleBaseline = context.snapshot.stats.armor
        end
        for _, grant in ipairs(component.onHitGrants or {}) do
            if grant.healHealthScaling then
                grant.healthScaleBaseline, grant.powerScaling = context.snapshot.stats.maxHealth, false
            end
        end
        if component.endHeal and component.endHeal.resourceScale then
            component.endHeal.resourceScaleBaseline = math.max(context.snapshot.stats.maxMagicka or 0, context.snapshot.stats.maxStamina or 0)
        end
        if component.resourceScale then
            component.resourceScaleBaseline = math.max(context.snapshot.stats.maxMagicka or 0, context.snapshot.stats.maxStamina or 0)
        end
        if skillLineId then component.skillLineId = skillLineId end
        if fightersStamina then component.fightersStamina = true end
        if component.kind == "direct" and not component.pet and not component.isProc
            and CombatCue.Bonuses.MartialMelee(component.damageType, info.maxRange) then
            component.martialMelee = true
        end
        if component.distanceBonus then
            local distance = family == "javelin" and (100 * (settings.javelinDistance or 0) / (component.distanceMeters or 20))
                or settings.chargeDistance
            component.amount = CombatCue.Patch51.ChargeAmount(component, distance)
        end
        if action.source == "update51 template" and CombatCue.Patch51.LandingKind(id, component) then
            component.landingChance = math.max(0, math.min(100, settings.landingPercent or 90)) / 100
        end
        if action.destructionSkill then component.destructionSkill = true end
        if action.source == "tooltip" or action.source == "compound tooltip" or action.source == "update51 template" or action.source == "scribed tooltip"
            or action.source == "execute tooltip" then
            CombatCue.Bonuses.MarkAbilityChampion(component)
            if component.kind == "direct" or component.kind == "dot" or component.kind == "channel" then
                component.barScaling, component.applyConditionalChampion = true, true
                component.applyWeaponPassive = true
                component.applyConditionalSets = true
                if component.onHitFury then
                    local explosion = component.onHitFury.explosion
                    explosion.barScaling, explosion.applyConditionalChampion = true, true
                    explosion.applyWeaponPassive, explosion.applyConditionalSets = true, true
                end
            elseif component.kind == "heal" or component.kind == "hot" or component.healingSummon then
                component.barScaling = true
            end
        end
        if component.execute and threshold and kind == "execute" then component.execute.threshold = threshold / 100 end
        if settings.durations[id] and (component.kind == "dot" or component.kind == "hot") then
            component.duration = settings.durations[id]
        end
        if component.powerPercent and not CombatCue.Effects.IsNamedPower(component.trackName) then
            local active = (playerEffects.names and playerEffects.names[component.trackName or ""])
                or (context.oakensoul and component.trackName == "major brutality")
            component.powerMultiplier = CombatCue.Damage.PowerBuffMultiplier(context.snapshot.stats, component.powerPercent, active)
            if active then context.snapshot.stats.baselinePowerMultiplier = component.powerMultiplier end
        end
        for _, grant in ipairs(component.onHitGrants or {}) do
            if grant.powerPercent and not CombatCue.Effects.IsNamedPower(grant.trackName) then
                local active = (playerEffects.names and playerEffects.names[grant.trackName or ""])
                    or (context.oakensoul and grant.trackName == "major brutality")
                grant.powerMultiplier = CombatCue.Damage.PowerBuffMultiplier(context.snapshot.stats, grant.powerPercent, active)
                if active then context.snapshot.stats.baselinePowerMultiplier = grant.powerMultiplier end
            end
        end
        if component.armorBonus or component.damageTakenMultiplier then
            local active = playerEffects.names and playerEffects.names[component.trackName or ""]
            local defenseKey = component.key or action.effectKey .. ":" .. index
            if active and not context.baselineDefenseKeys[defenseKey] then
                context.baselineDefenseKeys[defenseKey] = true
                if component.armorBonus then context.snapshot.stats.baselineArmorBonus = component.armorBonus end
                if component.damageTakenMultiplier then
                    context.snapshot.stats.baselineTakenMultiplier = (context.snapshot.stats.baselineTakenMultiplier or 1)
                        * component.damageTakenMultiplier
                end
            end
        end
        if component.kind == "dot" or component.kind == "hot" or component.kind == "summon" or component.kind == "buff"
            or (component.kind == "resource" and component.duration)
            or component.kind == "debuff" or component.kind == "taunt" then
            timed = timed + 1
            component.key = component.key or action.effectKey .. ":" .. index
        end
    end
    for _, component in ipairs(action.effects or {}) do
        if component.triggeredProc then CombatCue.Patch51.PrepareProc(component.triggeredProc, GetGameTimeMilliseconds() / 1000) end
        if component.key then
            local castTargetDot = CombatCue.Patch51.IsCastTargetDot(id, component)
            local ground = CombatCue.Patch51.IsGround(id, component) or CombatCue.Patch51.IsCorpseLink(id, component)
                or castTargetDot or CombatCue.Patch51.IsCastSelfHot(id, component)
            if ground and lastUseBar[id] == category and (not castTargetDot or useEpoch[id] == targetEpoch) then
                local used = lastUse[id]
                if family == "healing-seed" and action.seedBloom then used = CombatCue.Patch51.SeedUsed(id) end
                local effect = Live.RestoreGround(component, id, category, used, now, action.cast, action.weaponSkill,
                    action.corpseConsumer, ((context.snapshot.statsByBar or {})[category] or {}).staffBonus)
                if effect and effect.component then
                    if action.classSkill then effect.component.classSkill = true end
                    if action.class then effect.component.skillClassName = action.class end
                end
                if effect then context.initialEffects[component.key] = effect end
            end
            local tracked
            if component.kind == "taunt" and found and left and left > 0 then
                tracked = { remaining = left, mine = true }
            elseif component.lowHealthHeal then
                local visible = playerEffects.names and playerEffects.names[component.trackName]
                local used = lastUse[id]
                if visible and used and now - used < component.duration then
                    tracked = { remaining = math.min(visible.remaining, component.duration - (now - used)), mine = true }
                end
            elseif family == "force-siphon" and component.onTargetHitBuff then
                local used = useEpoch[id] == targetEpoch and lastUse[id] or nil
                local remaining = used and component.duration - (now - used - (action.cast or 0)) or 0
                if used and now >= used and remaining > 0 then
                    context.initialEffects[component.key] = { expires = math.min(component.duration, remaining),
                        target = true, trackName = component.trackName, sourceId = id,
                        onTargetHitBuff = CombatCue.State.Copy(component.onTargetHitBuff) }
                end
            elseif action.lifeGiver and component.autoRegenerationId and component.kind == "hot" then
                local visible = playerEffects.names and playerEffects.names[string.lower(component.autoRegenerationName or "")]
                local restored = lastUseBar[id] == category and Live.RestoreRegeneration(component,
                    component.autoRegenerationId, lastUse[id], now, action.cast, visible) or nil
                context.initialEffects[component.key] = restored
            elseif family == "regeneration" and component.kind == "hot" then
                local visible = playerEffects.names and playerEffects.names[string.lower(action.name or "")]
                local restored = lastUseBar[id] == category and Live.RestoreRegeneration(component, id, lastUse[id], now, action.cast, visible) or nil
                if restored and restored.component then restored.component.barScaling = component.barScaling end
                context.initialEffects[component.key] = restored
            elseif family == "rune-focus" and (component.kind == "hot" or component.kind == "resource") then
                local restored = Live.RestoreCore(component, id, lastUse[id], now, action.cast)
                if restored and restored.component then
                    restored.component.classSkill, restored.component.skillClassName = action.classSkill, action.class
                end
                context.initialEffects[component.key] = restored
            elseif component.reactiveEclipse then
                -- Enemy-bound effects cannot follow a target change.
                local used = (not component.target or useEpoch[id] == targetEpoch) and lastUse[id] or nil
                local source = component.target and targetEffects or playerEffects
                local visible = source.names and source.names[component.trackName]
                context.initialEffects[component.key] = Live.RestoreEclipse(component, action, used, now, context.snapshot,
                    incoming.events, currentTargetId, visible, lastUseBar[id] or category)
            elseif family == "pet-tormentor" and component.tormentorMultiplier then
                local used = lastUse[id]
                if used and now >= used and now - used < component.duration then
                    tracked = { remaining = component.duration - (now - used), mine = true }
                end
            elseif component.reactiveArmor then
                local visible = playerEffects.names and playerEffects.names[component.trackName]
                local used = lastUse[id]
                if visible and visible.remaining > 0 then tracked = visible
                elseif used and now >= used and now - used < component.duration then
                    tracked = { remaining = component.duration - (now - used), mine = true }
                end
            elseif component.projectOnly then
                -- Projected one-use discounts are not inferred from an unrelated visible buff.
            elseif (family == "corpse-harvest" or family == "corpse-restoration") and component.kind == "hot" then
                -- Corpse count determines duration, using the recorded cast estimate below.
            elseif ground then
                -- Ground placement is inferred from the casting bar, never from an unrelated aura.
            elseif component.trackId then
                local source = component.target and targetEffects or playerEffects
                tracked = source.ids and source.ids[component.trackId]
            elseif component.trackName then
                local source = component.target and targetEffects or playerEffects
                tracked = source.names and source.names[component.trackName]
            elseif timed == 1 and found and observed then
                tracked = { remaining = left, mine = true }
            end
            if component.kind == "dot" and tracked and tracked.mine ~= true then tracked = nil end
            if component.deathReward and tracked and tracked.mine ~= true then tracked = nil end
            if component.reactiveHeal and tracked and tracked.mine ~= true then tracked = nil end
            if tracked and tracked.remaining and tracked.remaining > 0 then
                local tick = CombatCue.State.Copy(component)
                if component.statBehavior == "offense-snapshot" then
                    local capture = Live.OffenseFor(lastUseBar.captures, id, currentTargetId, now)
                    local unbound = lastUseBar.offense and lastUseBar.offense[id]
                    if not capture and unbound and unbound.time == lastUse[id] and useEpoch[id] == targetEpoch
                        and now >= unbound.time and now - unbound.time <= 60 then capture = unbound end
                    if capture then tick.offenseSnapshot = CombatCue.State.Copy(capture.snapshot) end
                end
                if action.classSkill then tick.classSkill = true end
                if action.class then tick.skillClassName = action.class end
                if tick.kind == "hot" then tick.kind = "heal" end
                if tick.kind == "summon" then tick.kind = component.healingSummon and "heal" or "direct" end
                if tick.kind == "dot" then
                    tick.kind, tick.damageClass = "direct", tick.damageClass or "periodic"
                    tick.skillDot = tick.damageClass == "periodic" and not tick.isProc and not tick.statusEffect and not tick.pet
                end
                context.initialEffects[component.key] = { expires = tracked.remaining,
                    sourceId = id, trackName = component.trackName, thriveGranted = component.thriveInChaos or nil,
                    nextTick = component.phaseFromDuration and component.interval and
                        (component.interval - (math.max(0, (component.duration or 0) - tracked.remaining) % component.interval))
                        or (component.kind == "dot" or component.kind == "hot" or component.kind == "summon"
                        or component.kind == "resource")
                        and component.interval or nil,
                    interval = component.interval, component = tick,
                    tickCount = (component.kind == "summon" or component.kind == "dot" or component.rampPercent) and math.max(0,
                        math.floor(((component.duration or 0) - tracked.remaining) / (component.interval or 1))) or nil,
                    damageMultiplier = component.damageMultiplier, healingMultiplier = component.healingMultiplier,
                    healingDoneBonus = component.healingDoneBonus, namedBuff = component.namedBuff,
                    shieldMultiplier = component.shieldMultiplier, critBonus = component.critBonus,
                    armorReduction = component.armorReduction, armorReductionPhysical = component.armorReductionPhysical,
                    armorReductionSpell = component.armorReductionSpell, armorBonus = component.armorBonus,
                    armorBonusPhysical = component.armorBonusPhysical, armorBonusSpell = component.armorBonusSpell,
                    targetCritChanceReduction = component.targetCritChanceReduction,
                    targetCritDamageReduction = component.targetCritDamageReduction,
                    powerMultiplier = component.powerMultiplier,
                    powerBonus = component.powerBonus, maxResourceBonus = component.maxResourceBonus,
                    critResistanceBonus = component.critResistanceBonus,
                    classDamageBonus = component.classDamageBonus, fightersStaminaBonus = component.fightersStaminaBonus,
                    necromancerOrDotBonus = component.necromancerOrDotBonus, sacrificeArea = component.sacrificeArea,
                    critChanceBonus = component.critChanceBonus, penetrationBonus = component.penetrationBonus,
                    guaranteedDirectCrit = component.guaranteedDirectCrit,
                    incomingHitCap = component.incomingHitCap, noUltimate = component.noUltimate,
                    ignoreArmorDirect = component.ignoreArmorDirect,
                    armorBonus = component.armorBonus, damageTakenMultiplier = component.damageTakenMultiplier,
                    blockBonus = component.blockBonus,
                    reactiveArmor = CombatCue.State.Copy(component.reactiveArmor), weaponHeal = CombatCue.State.Copy(component.weaponHeal),
                    resourceRecovery = component.resourceRecovery,
                    costFamilies = component.costFamilies,
                    petDamageMultiplier = component.petDamageMultiplier, tormentorMultiplier = component.tormentorMultiplier,
                    monsterDamageBonus = component.monsterDamageBonus, monsterTakenMultiplier = component.monsterTakenMultiplier,
                    flatMonsterDamage = component.flatMonsterDamage,
                    targetCritBonus = component.targetCritBonus, targetMaim = component.targetMaim, targetPowerReduction = component.targetPowerReduction,
                    utilityPerSecond = component.utilityPerSecond, triggeredProc = component.triggeredProc,
                    lowHealthHeal = component.lowHealthHeal, reactiveHeal = CombatCue.State.Copy(component.reactiveHeal),
                    deathReward = component.deathReward,
                    target = component.target or component.kind == "taunt" }
                if context.initialEffects[component.key].reactiveHeal then
                    context.initialEffects[component.key].reactiveHeal.classSkill = action.classSkill
                    context.initialEffects[component.key].reactiveHeal.skillClassName = action.class
                end
                if family == "fatewoven-armor" and action.cruxBlockPer and component.blockBonus then
                    context.initialEffects[component.key].blockBonus = component.blockBonus
                        + action.cruxBlockPer * (lastUseBar.fateCruxSpent[id] or 0)
                end
                if component.kind == "summon" then
                    local restored = Live.RestoreSummon(component, id, lastUse[id], now, action.cast)
                    if restored then
                        context.initialEffects[component.key].nextTick = restored.nextTick
                        context.initialEffects[component.key].tickCount = restored.tickCount
                    end
                end
            elseif family == "corpse-harvest" and component.kind == "hot" and lastUse[id] then
                context.initialEffects[component.key] = Live.RestoreHarvest(component, id, lastUse[id], now, action.cast,
                    CombatCue.Corpses.HarvestCount(id, lastUse[id]))
            elseif family == "corpse-restoration" and component.kind == "hot" and lastUse[id] then
                local effect = Live.RestoreCorpseHeal(component, id, lastUse[id], now, action.cast,
                    CombatCue.Corpses.RestorationCount(id, lastUse[id]))
                if effect and effect.component then
                    if action.classSkill then effect.component.classSkill = true end
                    if action.class then effect.component.skillClassName = action.class end
                end
                context.initialEffects[component.key] = effect
            elseif family == "corpse-siphon" and component.flatRecovery and lastUse[id] and lastUseBar[id] == category then
                local remaining = (component.duration or 0) - (now - lastUse[id] - (action.cast or 0))
                if remaining > 0 then context.initialEffects[component.key] = { expires = remaining,
                    sourceId = id, flatRecovery = component.flatRecovery } end
            elseif family == "core-flame" and component.projectOnly and lastUse[id] then
                context.initialEffects[component.key] = Live.RestoreCore(component, id, lastUse[id], now, action.cast)
            elseif family == "earthspike" and lastUse[id] and component.flatMonsterDamage then
                local remaining = (component.duration or 0) - (now - lastUse[id] - (action.cast or 0))
                if remaining > 0 then context.initialEffects[component.key] = { expires = remaining,
                    sourceId = id, trackName = component.trackName, flatMonsterDamage = component.flatMonsterDamage } end
            elseif family == "earthspike" and lastUse[id] and component.kind == "dot" and useEpoch[id] == targetEpoch then
                context.initialEffects[component.key] = Live.RestoreEarthspike(component, id, lastUse[id], now, action.cast)
            elseif family == "netch" and component.kind == "resource" and component.projectOnly and lastUse[id] then
                context.initialEffects[component.key] = Live.RestoreNetch(component, id, lastUse[id], now, action.cast)
            elseif component.kind == "summon" and lastUse[id] and component.duration then
                -- A cast timestamp is only an estimate when the summon buff is not visible.
                context.initialEffects[component.key] = Live.RestoreSummon(component, id, lastUse[id], now, action.cast)
            end
        end
    end
    action.dotScaling = { snapshot = snapshotDots, unknown = unknownDots }
    local one = action.effects and #action.effects == 1 and action.effects[1]
    if one and (one.kind == "direct" or one.kind == "dot") and not scripts and not action.stackScaling
        and not action.variants and not action.mechanics then
        local snapshot = context.snapshot
        local observation = { component = CombatCue.State.Copy(one), stats = snapshot.stats, targetId = currentTargetId,
            target = context.modelTarget, fingerprint = snapshot.fingerprint .. "/" .. Live.ArmorKey(settings, "reticleover"),
            damageTypeId = Live.DamageTypeId(one.damageType) }
        action.observation = observation
        if settings.calibrate and lastTargetId then
            local kindName = one.kind == "direct" and "direct" or "dot"
            local physical = one.damageType == "physical" or one.damageType == "poison"
                or one.damageType == "disease" or one.damageType == "bleed"
            local chance = one.canCrit == false and 0 or (one.critChance
                or (physical and snapshot.stats.physicalCrit or snapshot.stats.spellCrit) or 0)
            local factor, n, quality, error = Calibration.Expected(calibration, observation.fingerprint, lastTargetId, id,
                kindName, one.damageType, chance, one.critMultiplier or snapshot.stats.critMultiplier)
            action.calibrationSamples, action.calibrationQuality, action.calibrationError = n, quality, error
            action.calibrationBands = {}
            for _, hitClass in ipairs({ "normal", "critical" }) do
                if (hitClass == "normal" and chance < 1) or (hitClass == "critical" and chance > 0) then
                    local key = Calibration.Key(observation.fingerprint, lastTargetId, id, kindName, one.damageType, hitClass)
                    local band = Calibration.Band(calibration, key)
                    if band then action.calibrationBands[hitClass] = band end
                end
            end
            action.calibrationBandRisk = Calibration.BandRisk(action.calibrationBands, chance,
                one.critMultiplier or snapshot.stats.critMultiplier)
            if quality > 0 then
                one.amount = (one.amount or 0) * factor
                action.calibrationFactor = factor
                observation.calibrationTarget, observation.calibrationFactor = lastTargetId, factor
                action.confidence = math.max(0.1, math.min(0.65,
                    action.confidence + 0.1 * quality * (1 - 2 * (error or 0.6))
                    - 0.08 * (action.calibrationBandRisk or 0)))
            end
        end
    end
    if action.costEstimated then action.confidence = math.min(action.confidence or 0.6, 0.25) end
    context.actions[#context.actions + 1] = action
    context.byKey[key] = action
end
local function evaluateBar(category, active, context, now)
    if context.collectModels then
        context.coverageBars = context.coverageBars or {}
        context.coverageBars[category] = true
    end
    local profile = Rules.Profile(settings.profile, settings.customWeights)
    local best, refresh
    for slot = firstSlot(), lastSlot() do
        local id = abilityAt(slot, category)
        if id and (CombatCue.Patch51.Family(id) ~= "pet-healing" or settings.assumePetHealing)
            and (CombatCue.Patch51.Family(id) ~= "pet-pulse" or settings.assumeFamiliar)
            and (CombatCue.Patch51.Family(id) ~= "pet-tormentor" or settings.assumeTormentor)
            and (CombatCue.Patch51.Family(id) ~= "guardian-special" or settings.assumeGuardian) then
            if context.collectModels and context.slotCoverage then
                context.slotCoverage[actionKey(category, slot)] = { id = id, name = Live.SlotName(slot, category, tostring(id)),
                    status = "not evaluated", detail = "Excluded by target mode or bar settings", bar = category, slot = slot }
            end
            local usable = not active or IsSlotUsable(slot, category)
                or (CombatCue.Patch51.Family(id) == "mend-wounds" and (CombatCue.Mend.Active(id) or (IsSlotToggled(slot, category))))
                or (CombatCue.Patch51.Family(id) == "blood-frenzy" and IsSlotToggled(slot, category))
            local cooldown = (context.cooldownSamples[category] or {})[slot] or {}
            if cooldown.unknown and active then context.unknownTiming = true end
            local isUltimate = slot == lastSlot() or (IsAbilityUltimate(id))
            local hasResources, slotCosts, resourceReason = Live.SlotResources(slot, category, context.liveResources, id, isUltimate)
            cooldown.costs, cooldown.problem, cooldown.id = slotCosts, resourceReason, id
            if not slotCosts and not context.coverageOnly then context.unknownCosts = true end
            local toggleOff = (CombatCue.Patch51.Family(id) == "mend-wounds" and CombatCue.Mend.Active(id))
                or ((CombatCue.Patch51.Family(id) == "mend-wounds" or CombatCue.Patch51.Family(id) == "blood-frenzy")
                    and IsSlotToggled(slot, category))
            local mode = settings.targetModes[id] or "any"
            local modeMatches = mode == "any" or (mode == "single" and context.recentTargets <= 1)
                or (mode == "area" and context.recentTargets >= 2)
            local readyNow = usable and not cooldown.unknown and (cooldown.skill or 0) <= (active and (context.globalCooldown or 0) or 0) + 0.00001
                and (hasResources or toggleOff)
            if context.slotDiagnostics and not context.coverageOnly then
                context.slotDiagnostics[#context.slotDiagnostics + 1] = { id = id, slot = slot, bar = category,
                    usable = usable and true or false, funded = hasResources, costs = slotCosts or {},
                    skill = cooldown.skill or 0, source = cooldown.source,
                    reason = not modeMatches and "target-mode" or cooldown.unknown and "unknown-cooldown"
                        or (not hasResources and not toggleOff and resourceReason)
                        or (cooldown.skill or 0) > 0 and "skill-cooldown"
                        or not usable and "slot-unusable" or "ready-no-score" }
            end
            if active and modeMatches and not toggleOff then
                if not usable then context.unusable = true end
                if resourceReason == "insufficient:health" then context.blockedPool = "Health cost unsafe"
                elseif resourceReason == "insufficient:ultimate" and settings.ultimate then
                    context.blockedPool = context.blockedPool or "Not enough Ultimate"
                end
                if resourceReason == "insufficient:magicka" or resourceReason == "insufficient:stamina" then
                    context.shortage = resourceReason == "insufficient:magicka" and "Magicka" or "Stamina"
                elseif hasResources and (cooldown.skill or 0) > 0 then
                    context.nextReady = math.min(context.nextReady or math.huge, cooldown.skill)
                end
            end
            local future = context.collectModels and (cooldown.skill or 0) > 0
            local focus = context.collectModels and CombatCue.Patch51.WeaveStackRule(id)
            local planFocus = focus and not usable and hasResources and (cooldown.skill or 0) <= 0
            local canPlan = context.collectModels and (future or not hasResources)
            if cooldown.unknown and context.slotCoverage and context.slotCoverage[actionKey(category, slot)] then
                context.slotCoverage[actionKey(category, slot)].detail = "Cooldown unavailable"
            end
            if not cooldown.unknown and modeMatches and (readyNow or future or planFocus or canPlan or context.collectModels) then
                local info, kind = abilityInfo(id, slot, category), kindFor(id, slot, category)
                local gate = settings.healthGates[id] or 0
                local window = settings.windows[id] or "any"
                local lowTarget = context.hostile and context.targetHealth <= (settings.windowThresholds[id] or 30)
                local offBalance = context.hostile and context.offBalance
                local windowReady = window == "any" or (window == "offbalance" and offBalance)
                    or (window == "low" and lowTarget) or (window == "either" and (offBalance or lowTarget))
                local repeatReady = not (kind == info.kind and info.repeatDelay and lastUse[id])
                    or now - lastUse[id] >= info.repeatDelay
                if context.slotDiagnostics and not context.coverageOnly then
                    local row = context.slotDiagnostics[#context.slotDiagnostics]
                    if row and row.reason == "ready-no-score" then
                        row.reason = kind == "ignore" and "ignored"
                            or (slot == lastSlot() or kind == "ultimate") and not settings.ultimate and "ultimate-disabled"
                            or gate > 0 and context.playerHealth > gate and "health-gate"
                            or not windowReady and "conditional" or not repeatReady and "repeat-delay" or row.reason
                    end
                end
                if (slot ~= lastSlot() and kind ~= "ultimate") or settings.ultimate then
                    local found, left, observed = effectState(slot, category, id, kind, info, now)
                    collectModel(context, slot, category, id, info, kind, found, left, observed,
                        readyNow and repeatReady, cooldown.skill or 0, cooldown.duration,
                        canPlan or planFocus, now, not hasResources and not toggleOff, usable, hasResources or toggleOff)
                end
                if ((slot ~= lastSlot() and kind ~= "ultimate") or settings.ultimate)
                    and (gate <= 0 or context.playerHealth <= gate) and repeatReady and windowReady
                    and CombatCue.Patch51.Family(id) ~= "pet-pulse" and CombatCue.Patch51.Family(id) ~= "pet-tormentor"
                    and (not context.supportOnly or kind == "heal" or kind == "groupheal"
                        or kind == "shield" or kind == "defensive" or kind == "resource"
                        or CombatCue.Patch51.Family(id) == "glyphic" or CombatCue.Patch51.Family(id) == "resurrection"
                        or CombatCue.Patch51.Family(id) == "maneuver" or CombatCue.Patch51.Family(id) == "pariahs-resolve"
                        or (CombatCue.Patch51.Family(id) == "blood-frenzy" and IsSlotToggled(slot, category))) then
                    local found, left, observed = effectState(slot, category, id, kind, info, now)
                    local window = settings.refresh[id] or 1.2
                    local state = {
                        usable = true, hostile = context.hostile, playerHealth = context.playerHealth,
                        targetHealth = context.targetHealth, groupHealth = context.groupHealth,
                        resource = info.resource == "magicka" and context.magicka or
                            (info.resource == "stamina" and context.stamina or math.min(context.magicka, context.stamina)),
                        resourceName = info.resource == "magicka" and "Magicka" or
                            (info.resource == "stamina" and "Stamina" or "Lowest resource"),
                        active = found and left and left > window, remaining = left,
                        observed = observed, offBalance = context.offBalance,
                        cleanseCount = context.cleanseCount,
                    }
                    local score, reason
                    if readyNow then
                        score, reason = Rules.Evaluate(kind, state, profile, {
                            threshold = settings.thresholds[id], execute = info.execute,
                            cleanse = kind == "defensive" and info.cleanse,
                            label = Live.SlotName(slot, category, info.name),
                        })
                    end
                    if readyNow and active and found and left and left > window and left <= window + 2
                        and (kind == "dot" or kind == "debuff" or kind == "taunt" or kind == "buff"
                            or kind == "offensive" or kind == "defensive") then
                        if not refresh or left < refresh.left then refresh = { slot = slot, left = left } end
                    end
                    if score then
                        if context.slotDiagnostics and not context.coverageOnly then
                            local row = context.slotDiagnostics[#context.slotDiagnostics]
                            if row and row.slot == slot then row.reason = "eligible" end
                        end
                        if kind == "debuff" and (info.family == "major breach" or info.family == "minor breach")
                            and context.resistanceLeft == 0 then
                            score = score - 50
                            reason = "Estimated resistance is covered. Breach has lower priority."
                        end
                        score = score + (settings.priorities[id] or 0)
                        local candidate = { slot = slot, id = id, score = score, reason = reason, kind = kind, category = category,
                            cleanse = kind == "defensive" and info.cleanse }
                        if not best or score > best.score or
                            (score == best.score and active and slot == selected) then best = candidate end
                        if active and slot == selected then context.previous = candidate end
                    end
                end
            end
        end
    end
    return best, refresh
end
local function preview()
    if Display.Advanced then Display.Advanced(nil, true) end
    local category = GetActiveHotbarCategory()
    for slot = firstSlot(), lastSlot() do
        if abilityAt(slot, category) then
            Display.Render(slot, nil, { title = "Combat Cue preview", reason = "Drag the panel while unlocked.",
                icon = GetSlotTexture(slot, category) }, GetGameTimeMilliseconds())
            return
        end
    end
    Display.Render(nil, nil, { title = "Combat Cue preview", reason = "No abilities on this bar." }, GetGameTimeMilliseconds())
end
-- Kept outside the update closure to stay within Lua 5.1's upvalue limit.
local function logDecision(context, decision, predicted, manualCue, swap, best, category, hostile, pvp)
    if CombatCue.DevLog and CombatCue.DevLog.Enabled() then
        local cue = swap or best
        local snapshot = lastForecastInput and lastForecastInput.snapshot
        local buildKey = CombatCue.DevLog.BuildContext(snapshot and snapshot.fingerprint)
        local forecastState, fallbackReason = Live.ForecastStatus(settings.predictive, clientCompatible,
            settings.profile ~= "pvp" or pvp, forecastRuntime.failure, lastPrediction, decision)
        CombatCue.DevLog.Forecast({ forecastState = forecastState, fallbackReason = fallbackReason,
            forecastAttempted = forecastRuntime.attempted == true, predictionPresent = lastPrediction ~= nil,
            predictive = settings.predictive == true, compatible = clientCompatible,
            compatibilityReason = compatibilityReason or "supported-client",
            clientVersion = forecastRuntime.clientVersion, fullVersion = forecastRuntime.fullVersion,
            api = GetAPIVersion(), buildKey = buildKey, errorDetail = forecastRuntime.errorDetail,
            abilityId = decision.source == "forecast" and predicted and predicted.id or nil,
            candidateAbilityId = lastPrediction and lastPrediction.byKey and lastPrediction.byKey[lastPrediction.first]
                and lastPrediction.byKey[lastPrediction.first].id or nil,
            score = lastPrediction and lastPrediction.score, confidence = decision.confidence,
            truncated = lastPrediction and lastPrediction.truncated, nodes = lastPrediction and lastPrediction.nodes,
            events = lastPrediction and lastPrediction.events })
        local cd = not manualCue and cue and (context.cooldownSamples[cue.category] or {})[cue.slot] or {}
        local costs = cd.costs or {}
        if not manualCue and not cue and context.slotDiagnostics then
            for _, row in ipairs(context.slotDiagnostics or {}) do
                row.rawCosts = Live.SlotCostProbe(row.slot, row.bar, row.id)
            end
            CombatCue.DevLog.Availability(context.slotDiagnostics or {}, context.liveResources,
                context.globalCooldown, hostile, lastPrediction and lastPrediction.fallback)
        end
        CombatCue.DevLog.Recommend({ abilityId = decision.source == "forecast" and predicted and predicted.id
                or (not manualCue and cue and cue.id) or nil,
            bar = cue and cue.category or category, mode = decision.mode, source = decision.source, reason = decision.reason,
            slot = not manualCue and cue and cue.slot or nil, hostile = hostile,
            healthCurrent = context.liveResources.health, ultimateCurrent = context.liveResources.ultimate,
            api = GetAPIVersion(), compatible = clientCompatible,
            target = hostile and CombatCue.DevLog.Unit(currentTargetId) or nil, health = context.playerHealth,
            score = lastPrediction and lastPrediction.score, confidence = decision.confidence,
            pvpForecast = lastPrediction and lastPrediction.pvpForecast,
            suppressionUnknown = lastPrediction and lastPrediction.buildCoverage
                and lastPrediction.buildCoverage.suppression and lastPrediction.buildCoverage.suppression.unknown,
            suppressionSuppressed = lastPrediction and lastPrediction.buildCoverage
                and lastPrediction.buildCoverage.suppression and lastPrediction.buildCoverage.suppression.suppressed,
            nodes = lastPrediction and lastPrediction.nodes, events = lastPrediction and lastPrediction.events,
            magicka = context.liveResources.magicka, stamina = context.liveResources.stamina,
            magickaCost = costs and costs.magicka, staminaCost = costs and costs.stamina,
            healthCost = costs and costs.health, ultimateCost = costs and costs.ultimate,
            skillCooldownMs = cd and cd.skill and math.floor(cd.skill * 1000 + 0.5),
            globalCooldownMs = math.floor((context.globalCooldown or 0) * 1000 + 0.5),
            cooldownSource = cd and cd.source,
            buildKey = buildKey, forecastState = forecastState, fallbackReason = fallbackReason,
            fallback = lastPrediction and (lastPrediction.invalidSnapshot and "invalid-snapshot"
                or lastPrediction.fallback and "fallback" or nil),
            truncated = lastPrediction and lastPrediction.truncated })
    end
end

local function updateInner()
    if not ready or not settings then return end
    local ms = GetGameTimeMilliseconds()
    if ms < nextUpdate then return end
    nextUpdate = ms + UPDATE_MS
    if ms < testUntil or settings.unlocked then preview(); return end
    if settings.enabled and clientCompatible and not IsUnitDead("player") then
        local pools = {}
        for name, flag in pairs({ health = COMBAT_MECHANIC_FLAGS_HEALTH, magicka = COMBAT_MECHANIC_FLAGS_MAGICKA,
            stamina = COMBAT_MECHANIC_FLAGS_STAMINA }) do
            local current, maximum, effective = GetUnitPower("player", flag)
            pools[name] = { current = current, max = effective and effective > 0 and effective or maximum }
        end
        CombatCue.State.ObserveResources(CombatCue.State.PlayerResourceHistory, ms / 1000, pools)
    else
        CombatCue.State.PlayerResourceHistory = {}
    end
    if not settings.enabled or IsUnitDead("player") or not IsUnitInCombat("player") then
        if IsUnitDead("player") or not IsUnitInCombat("player") then weaving.lastUltimateTrigger = nil end
        selected = nil
        CombatCue.Display.Hide()
        return
    end
    if SCENE_MANAGER and not (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) then
        CombatCue.Display.Hide()
        return
    end
    local category = GetActiveHotbarCategory()
    if category ~= previousCategory then
        if previousCategory then lastSwap = ms end
        previousCategory, selected = category, nil
        CombatCue.Live.InvalidateSlots()
        nextPrediction, lastPrediction = 0, nil
    end
    local hostile = DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") and not IsUnitDead("reticleover")
    sample(hostile, ms)
    local hp = percent("player", COMBAT_MECHANIC_FLAGS_HEALTH)
    local context = { hostile = hostile, playerHealth = hp,
        targetHealth = hostile and percent("reticleover", COMBAT_MECHANIC_FLAGS_HEALTH) or 100,
        groupHealth = groupHealth(hp), magicka = percent("player", COMBAT_MECHANIC_FLAGS_MAGICKA),
        stamina = percent("player", COMBAT_MECHANIC_FLAGS_STAMINA), recentTargets = recentTargetCount(ms),
        offBalance = targetEffects.offBalance or ms < offBalanceUntil, eligible = {}, considered = {},
        actions = {}, byKey = {}, initialEffects = {}, baselineDefenseKeys = {}, slotCoverage = {} }
    local urgentHealth, urgencyChanged = CombatCue.Diagnostics.HealthUrgency(CombatCue.State.UrgentHealth,
        context.playerHealth, context.groupHealth)
    if urgencyChanged then
        -- Reconsider at the next update when survival urgency changes.
        nextPrediction, lastPredictionAt, lastPrediction = 0, -10000, nil
    end
    CombatCue.State.UrgentHealth = urgentHealth
    if hostile and currentTargetId then
        local entry = CombatCue.Lifetime.Target(targetHistoryStore, currentTargetId, ms / 1000)
        if entry then
            targetHistory, ownTargetDamage = entry.history, entry.damage
            CombatCue.Lifetime.Record(targetHistory, ms / 1000, context.targetHealth / 100, ownTargetDamage)
        end
    end
    context.cleanseEffects = CombatCue.Cleanse.Snapshot(playerEffects.names)
    context.cleanseCount = CombatCue.Cleanse.Count(context.cleanseEffects, 0)
    local other = otherBar(category)
    context.cooldownSamples, context.globalCooldown = CombatCue.Live.SampleCooldowns(category, other, firstSlot(), lastSlot(), ms / 1000, abilityAt)
    context.liveResources = CombatCue.Live.ReadResources()
    if CombatCue.DevLog and CombatCue.DevLog.AvailabilityDue() then context.slotDiagnostics = {} end
    local _, locked = GetActiveWeaponPairInfo()
    context.oakensoul = clientCompatible and CombatCue.Bonuses.OakensoulActive(CombatCue.Equipment.Get(), category,
        string.lower(GetCVar("language.2")) == "en") or nil
    local canSwap = settings.swap and other and not locked and not context.oakensoul and ms - lastSwap > 2000
    local pvp, pvpFallback = false, nil
    if settings.profile == "pvp" then
        local maxHealth
        if hostile then
            local _, maximum, effective = GetUnitPower("reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
            maxHealth = effective and effective > 0 and effective or maximum
        end
        pvp, pvpFallback = CombatCue.Pvp.Policy(settings.profile, hostile,
            hostile and IsUnitPlayer("reticleover"), maxHealth,
            playerEffects.names and playerEffects.names["battle spirit"],
            string.lower(GetCVar("language.2")) == "en")
    end
    local predict = settings.predictive and clientCompatible and (settings.profile ~= "pvp" or pvp)
    context.supportOnly = not hostile
    if lastPrediction and lastPrediction.noTarget ~= context.supportOnly then
        lastPrediction, nextPrediction, selected = nil, 0, nil
    end
    if not predict then
        lastPrediction, lastForecastInput, forecastRuntime.failure, forecastRuntime.errorDetail, forecastRuntime.attempted = nil, nil, nil, nil, false
    end
    context.collectModels = predict and ms >= nextPrediction and ms - lastPredictionAt >= 300
    if context.collectModels then
        local previous = lastPrediction and lastPrediction.first
        local previousStabilityKey = lastPrediction and lastPrediction.stabilityKey
        lastPredictionAt = ms
        forecastRuntime.failure, forecastRuntime.errorDetail, forecastRuntime.attempted = nil, nil, false
        context.snapshot, forecastRuntime.failure, forecastRuntime.errorDetail = CombatCue.Live.TrySnapshot(
            CombatCue.Pets.Presence(pets, ms / 1000, CombatCue.State.PetActive))
        if not context.snapshot then
            lastPrediction, lastForecastInput, nextPrediction = nil, nil, ms + 650
            context.collectModels = false
        else
            context.snapshot.permanentPetCount = CombatCue.Pets.PermanentCount(pets, ms / 1000, CombatCue.State.PetActive)
            if not hostile then
                context.modelTarget = { kind = "none", health = 1, maxHealth = 1, armor = 0, noTarget = true }
            else
            local _, maximum, effective = GetUnitPower("reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
            local maxHealth = effective and effective > 0 and effective or maximum
            -- Some units expose only a percentage rather than a usable health pool.
            if not maxHealth or maxHealth <= 100 then maxHealth = nil end
            local lifetime, lifetimeUncertainty = CombatCue.Lifetime.Estimate(targetHistory)
            local externalRate, externalRateUncertainty = CombatCue.Lifetime.ExternalRate(targetHistory, maxHealth)
            local _, _, healAge = CombatCue.Lifetime.HealingEvidence(targetHistoryStore.entries[currentTargetId], ms / 1000)
            if healAge and healAge < 2 then
                lifetimeUncertainty = math.max(lifetimeUncertainty or 0, 0.75)
                if externalRateUncertainty then externalRateUncertainty = math.max(externalRateUncertainty, 0.75) end
            end
            context.modelTarget = { health = context.targetHealth / 100,
                armor = (settings.resistance or 0) > 0 and settings.resistance or nil,
                kind = IsUnitPlayer("reticleover") and "player" or "npc",
                lifetime = lifetime, lifetimeUncertainty = lifetimeUncertainty, maxHealth = maxHealth,
                externalRate = externalRate, externalRateUncertainty = externalRateUncertainty }
            context.modelTarget.shieldEvidenceFor = CombatCue.Bonuses.TargetShieldEvidence(CombatCue.State.TargetShieldObservation, currentTargetId, ms / 1000)
            context.modelTarget.bastionShieldChance = CombatCue.Bonuses.TargetShieldChance(context.modelTarget.shieldEvidenceFor, 0)
            -- Enemy world positions are unavailable for addon use. Distance-dependent
            -- rewards remain unconfirmed until supported evidence is available.
            if CombatCue.State.StructureEpoch == targetEpoch then context.modelTarget.structure = true end
            CombatCue.Lifetime.ObserveVitals(targetHistoryStore.entries[currentTargetId], context.modelTarget.health,
                maxHealth, context.modelTarget.kind, ms / 1000)
            CombatCue.Lifetime.ObserveDebuffs(targetHistoryStore.entries[currentTargetId], targetEffects.names,
                ms / 1000, GetFrameTimeSeconds())
            if currentTargetId and controlImmuneTarget == currentTargetId then
                context.modelTarget.controlImmune = controlImmuneValue
            end
            if currentTargetId and CombatCue.Live.facingTarget == currentTargetId then
                context.modelTarget.controlFacing = CombatCue.Live.facingValue
            end
            local assumedCrit = settings.targetCritResistance or -1
            context.modelTarget.critResistance = assumedCrit >= 0 and assumedCrit
                or (context.modelTarget.kind == "player" and 1320 or 0)
            CombatCue.State.ApplyTargetArmor(context.modelTarget, CombatCue.Live.TargetArmor(settings, "reticleover"))
            end
            if pvp then
                context.snapshot.stats.pvpForecast = true
                for _, stats in pairs(context.snapshot.statsByBar or {}) do stats.pvpForecast = true end
                CombatCue.Pvp.Target(context.modelTarget, hostile and targetEffects.names or nil)
            end
            context.snapshot.fingerprint = context.snapshot.fingerprint .. "/pvp:" .. tostring(pvp) .. "/target:"
                .. CombatCue.Live.ContextFingerprint(context.modelTarget, targetEffects, playerEffects)
                .. "/local:" .. tostring(settings.modelRevision or 0)
        end
    end
    if hostile then
        local _, _, _, _, left = defenseInfo(targetEffects)
        context.resistanceLeft = left
    end
    local best, refresh = evaluateBar(category, true, context, ms / 1000)
    -- Hold a near-equal valid choice briefly to reduce border flicker.
    if not urgentHealth and best and context.previous and best.slot ~= selected and ms - selectedSince < 400
        and best.score - context.previous.score < 10 then best = context.previous end
    local swap
    if canSwap then
        local candidate = evaluateBar(other, false, context, ms / 1000)
        if candidate and candidate.kind ~= "spammable" and
            (not best or candidate.score >= best.score + 12) then swap = candidate end
    elseif context.collectModels and other then
        -- Effects cast on the inactive bar can persist while swaps are disabled
        -- or temporarily locked. Reconcile them for the current forecast.
        for id, bar in pairs(lastUseBar) do
            if bar == other and lastUse[id] and ms / 1000 - lastUse[id] < 60 then
                evaluateBar(other, false, context, ms / 1000)
                break
            end
        end
    end
    if context.collectModels and other and not (context.coverageBars or {})[other] then
        -- Inspect the inactive bar for diagnostics without adding swap candidates.
        context.coverageOnly = true
        evaluateBar(other, false, context, ms / 1000)
        context.coverageOnly = nil
    end
    if context.collectModels then
        local forecastTargetId = hostile and currentTargetId or nil
        nextPrediction = ms + 650
        lastForecastInput, forecastRuntime.errorDetail, forecastRuntime.attempted = nil, nil, false
        forecastRuntime.failure = #context.actions == 0 and "no-actions" or nil
        lastPrediction, lastActions, observedModels, validationModels = nil, context.actions, {}, {}
        CombatCue.State.LastSlotCoverage = context.slotCoverage
        validationTime = ms
        if #context.actions >= 1 then
            local snap = context.snapshot
            for _, action in ipairs(context.actions) do
                if action.rewind then
                    snap.rewindHistory = CombatCue.State.RelativeResources(CombatCue.State.PlayerResourceHistory, ms / 1000, snap.pools)
                    break
                end
            end
            if settings.includePassiveBlock == false then
                snap.stats.passiveBlockBonus = 0
                for _, stats in pairs(snap.statsByBar or {}) do stats.passiveBlockBonus = 0 end
            end
            if settings.includePassiveBlock ~= false then
                CombatCue.Passives.ConfigureResoluteDefense(snap, CombatCue.Passives.Get().resoluteDefense)
            end
            snap.blockProfile = { blockableFraction = math.max(0, math.min(100, settings.blockSharePercent or 0)) / 100,
                baseMitigation = math.max(0, math.min(90, settings.blockBasePercent or 50)) / 100 }
            snap.moveUntil = math.max(0, (CombatCue.State.MoveUntil or 0) - ms / 1000)
            CombatCue.Bonuses.ConfigureHighland(snap, playerEffects.names and playerEffects.names["sentinel's eye"])
            if snap.highland and CombatCue.Live.PlayerMotion(ms / 1000) == "moving" then
                snap.highland.movingUntil = 1
            end
            snap.portalAllowed = CombatCue.State.PortalPath == true
            if CombatCue.State.SprintPlan then
                local plan = CombatCue.State.SprintPlan
                local remaining = math.max(0, plan.untilTime - ms / 1000)
                if remaining > 0 then
                    snap.manualSprint = { untilTime = math.min(15, remaining), rate = plan.rate,
                        byBar = CombatCue.Mitigation.DefenseCosts(snap.ledger, snap.statsByBar) }
                end
            end
            if CombatCue.State.BlockPlan then
                local plan = CombatCue.State.BlockPlan
                local remaining = math.max(0, plan.untilTime - ms / 1000)
                if remaining > 0 then
                    snap.manualBlock = { untilTime = math.min(15, remaining), rate = plan.rate,
                        blockableFraction = math.max(0, math.min(100, settings.blockSharePercent or 0)) / 100,
                        baseMitigation = math.max(0, math.min(90, settings.blockBasePercent or 50)) / 100,
                        byBar = CombatCue.Mitigation.DefenseCosts(snap.ledger, snap.statsByBar, plan.baseCost) }
                end
            end
            if hostile and (settings.bashPerMinute or 0) > 0 and (settings.bashCost or 0) > 0 then
                snap.manualBash = { perMinute = math.min(60, settings.bashPerMinute), cost = math.min(10000, settings.bashCost) }
            end
            snap.cleanseEffects = CombatCue.State.Copy(context.cleanseEffects)
            snap.negativeEffects = CombatCue.Cleanse.NegativeSnapshot(playerEffects.names)
            if (snap.stats.champion or {}).wardMaster then
                snap.observedBracing = IsBlockActive() == true or false
            end
            snap.bar, snap.target, snap.effects, snap.stacks = category, context.modelTarget, context.initialEffects, {}
            CombatCue.Definitions.RestoreContingency(snap.effects, CombatCue.Live.contingency, ms / 1000)
            snap.tundrasMaw = CombatCue.Passives.Get().tundrasMaw
            snap.cruxResourceRestore = CombatCue.Passives.Get().cruxResourceRestore
            CombatCue.Passives.RestoreDaedricProtection(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            CombatCue.Passives.RestoreDisdainHarm(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            local observedAegisArmor = CombatCue.Passives.RestoreAegisOfTheUnseen(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            CombatCue.Passives.RestoreLightWeaver(snap, ms / 1000)
            CombatCue.Passives.RestoreSacredGround(snap, context.actions, lastUse, ms / 1000,
                settings.sacredGroundInside, settings.runeFocusInside)
            CombatCue.Passives.SyncBastion(snap)
            CombatCue.Passives.ConfigureDevoutGuardian(snap, CombatCue.Passives.Get().devoutGuardian,
                playerEffects.names and playerEffects.names["devout guardian"], ms / 1000)
            CombatCue.Passives.ConfigureSphereOfInfluence(snap, CombatCue.Passives.Get().sphereOfInfluence,
                playerEffects.names and playerEffects.names["sphere of influence"])
            CombatCue.Passives.ConfigureMalevolent(snap, CombatCue.Passives.Get().malevolent,
                CombatCue.Passives.Get().corpseConsumption, CombatCue.Passives.Get().deathGleaning,
                targetEffects.names and (targetEffects.names["death's touch"] or targetEffects.names["death’s touch"]))
            CombatCue.Passives.ConfigureCutthroat(snap, CombatCue.Passives.Get().cutthroat)
            CombatCue.Passives.ConfigureSteadfast(snap, CombatCue.Passives.Get().steadfast, CombatCue.Passives.Get().sacredGround)
            CombatCue.Passives.ConfigureErudite(snap, CombatCue.Passives.Get().erudite)
            CombatCue.Passives.ConfigureWildfire(snap, CombatCue.Passives.Get().wildfire,
                targetEffects.names and targetEffects.names["wildfire embers"])
            CombatCue.Passives.ConfigureInkScribe(snap, CombatCue.Passives.Get().inkScribe)
            CombatCue.Passives.ConfigureCalculatedDefense(snap, CombatCue.Passives.Get().calculatedDefense,
                playerEffects.names and playerEffects.names["calculated defense"])
            CombatCue.Passives.RestoreImplacableOutcome(snap, ms / 1000)
            CombatCue.Passives.RestorePersistence(snap, playerEffects.names and playerEffects.names.persistence, CombatCue.Passives.Get().persistence)
            CombatCue.Passives.RestoreTraumaticBurns(snap, targetEffects.names)
            snap.effects["passive:landslide"] = CombatCue.Passives.LandslideEffect(ms / 1000)
            CombatCue.Bonuses.ApplyOakensoul(snap, context.oakensoul)
            local permanentSets = CombatCue.Bonuses.ApplyPermanentSets(snap, CombatCue.Equipment.Get(),
                string.lower(GetCVar("language.2")) == "en", category)
            snap.surpriseReadyAt = CombatCue.Patch51.SurpriseReady(ms / 1000)
            for _, action in ipairs(context.actions) do
                if action.needsBurning then snap.trackBurning = true; break end
            end
            local frostbite = false
            for _, barStats in pairs(snap.statsByBar or {}) do
                if barStats.conditionalSets and barStats.conditionalSets.frostbite then frostbite = true; break end
            end
            if snap.trackBurning or snap.stats.wildAdaptation or snap.stats.greenKeepersHide or frostbite
                or (snap.stats.champion or {}).forceOfNature then
                for damageType, name in pairs(CombatCue.Effects.StatusNames) do
                    local visible = targetEffects.names and targetEffects.names[name]
                    if visible and visible.remaining > 0 then
                        CombatCue.Effects.TrackStatus(snap.effects, damageType, 1, 0, visible.remaining)
                    end
                end
            end
            CombatCue.Passives.RestoreBurning(snap, ms / 1000, playerEffects.names and playerEffects.names["judgment's brand"])
            CombatCue.Passives.RestoreCombustion(snap, ms / 1000)
            CombatCue.Patch51.RestoreKillReward(snap, forecastTargetId, ms / 1000)
            CombatCue.Patch51.RestoreDeathStroke(snap, context.actions, targetEffects.names)
            CombatCue.Patch51.RestoreTraps(snap, context.actions, targetEffects.names)
            CombatCue.Simulator.RestoreStatusDots(snap, targetEffects.names)
            for _, action in ipairs(context.actions) do
                if CombatCue.Patch51.Family(action.id) == "fury" and useEpoch[action.id] == targetEpoch then
                    CombatCue.Patch51.RestoreFury(snap, action, lastUse[action.id], ms / 1000)
                end
            end
            snap.ultimateAttempts = {}
            if weaving.lastUltimateTrigger and ms / 1000 - weaving.lastUltimateTrigger < CombatCue.Ultimate.Duration then
                CombatCue.Ultimate.Attempt(snap.ultimateAttempts, weaving.lastUltimateTrigger - ms / 1000, 1)
            end
            -- Heroism may come from a group member or equipment, so restore
            -- visible buffs even when no slotted ability grants them.
            for _, name in ipairs({ "major heroism", "minor heroism" }) do
                local visible = playerEffects.names and playerEffects.names[name]
                local effect = visible and CombatCue.Definitions.Heroism(name, visible.remaining)
                if effect and visible.remaining > 0 and not snap.effects[effect.key] then
                    snap.effects[effect.key] = { expires = visible.remaining, nextTick = effect.interval,
                        interval = effect.interval, component = effect, multiplier = 1,
                        trackName = name, namedBuff = true }
                end
            end
            CombatCue.Patch51.RestoreSiege(snap, playerEffects.names)
            local groupPoolsObserved, _, groupNames = groupPools()
            snap.groupPools = groupPoolsObserved
            CombatCue.Bonuses.RestorePillager(snap, CombatCue.State.GroupHealthHistory, ms / 1000)
            CombatCue.Bonuses.RestoreRoaringGroup(snap, CombatCue.State.GroupHealthHistory, ms / 1000)
            if CombatCue.Passives.Get().veil then
                local identities = { [-1] = "player" }
                for _, ally in ipairs(groupPoolsObserved) do
                    local tag = GetGroupUnitTagByIndex(ally.index)
                    identities[ally.index] = tag and GetUnitName(tag)
                end
                CombatCue.Passives.RestoreVeil(snap, CombatCue.Passives.Get().veil, ms / 1000, identities)
            end
            CombatCue.Live.RestoreGroupRegeneration(snap, context.actions, lastUse, lastUseBar, ms / 1000, groupNames)
            local guardPlan = CombatCue.State.GuardPlan
            if guardPlan then
                local unit = GetGroupUnitTagByIndex(guardPlan.index)
                if not unit or GetUnitName(unit) ~= guardPlan.identity then
                    CombatCue.State.GuardPlan = nil
                else
                    CombatCue.Patch51.RestoreGuard(snap, guardPlan)
                end
            end
            CombatCue.Passives.ConfigureMasterRitualist(snap)
            local groupSize = GetGroupSize()
            if CombatCue.State.Finite(groupSize) then
                snap.groupAllyCount = math.max(0, math.min(11, groupSize - 1))
                local dead, positions, unknown = CombatCue.Live.GroupDeadCount(snap.groupAllyCount)
                snap.groupDeadCount = dead
                if dead and dead > 0 then
                    local nearby = CombatCue.State.ResurrectionTargets(CombatCue.Live.UnitWorldPosition("player"),
                        positions, unknown, 3)
                    snap.resurrectionTargets = nearby and math.min(dead, nearby) or nil
                elseif dead == 0 then snap.resurrectionTargets = 0 end
            end
            local offEffect = targetEffects.names and targetEffects.names["off balance"]
            snap.offBalanceUntil = math.max(0, (offBalanceUntil - ms) / 1000, offEffect and offEffect.remaining or 0)
            refreshFocusSlots()
            snap.weaveMechanics = focusSlotted
            local weaveFingerprint = snap.fingerprint .. "/" .. CombatCue.Live.ArmorKey(settings, "reticleover")
            snap.inCombat = true
            snap.assumeWeaponMelee, snap.assumeFlanking = settings.assumeWeaponMelee, settings.assumeFlanking
            snap.procs = CombatCue.Bonuses.ProcState(category, string.lower(GetCVar("language.2")) == "en", ms / 1000)
            snap.spellRechargeReduction = CombatCue.Passives.RechargeCastReduction()
            local rechargeCast = CombatCue.Passives.RechargeCastEffect(ms / 1000)
            if rechargeCast then snap.effects["racial:spell-recharge:cast"] = rechargeCast end
            CombatCue.Bonuses.ConfigureZaan(snap, settings.zaanTether)
            CombatCue.Bonuses.ConfigureRallyingCry(snap, settings.rallyingMembers)
            CombatCue.Bonuses.ConfigureDirectional(snap, settings.directionalSets)
            CombatCue.Bonuses.RestoreAnsuul(snap, ms / 1000)
            CombatCue.Bonuses.RestoreMoragTong(snap, targetEffects.names)
            CombatCue.Bonuses.ConfigureAzureblight(snap, settings.azureWearers, settings.azureMonsters)
            CombatCue.Bonuses.RestoreAzureblight(snap, targetEffects.names and targetEffects.names["blight seed"])
            if clientCompatible and string.lower(GetCVar("language.2")) == "en" then
                for _, bar in ipairs({ category, other }) do
                    local id = GetSlotBoundId(lastSlot(), bar)
                    if CombatCue.Patch51.IsSoulHarvest(id) then
                        local bars = { [category] = true }
                        if other then bars[other] = true end
                        local proc = CombatCue.Patch51.SoulHarvestProc(id, GetAbilityDescription(id, nil, "player"), bars)
                        if proc then snap.procs[proc.key] = proc end
                        break
                    end
                end
            end
            for key, proc in pairs(CombatCue.Passives.CombatProcs(ms / 1000, CombatCue.Equipment.Get())) do snap.procs[key] = proc end
            for key, proc in pairs(CombatCue.Bonuses.ChampionProcs(ms / 1000)) do snap.procs[key] = proc end
            CombatCue.Bonuses.RestorePyrebrand(snap, targetEffects.names and targetEffects.names["pyrebrand"])
            CombatCue.Bonuses.RestoreRelequen(snap, targetEffects.names and targetEffects.names["harmful winds"])
            CombatCue.Bonuses.RestoreKinras(snap, playerEffects.names and playerEffects.names["burning heart"])
            CombatCue.Bonuses.RestoreSergeant(snap, playerEffects.names and playerEffects.names["sergeant's focus"])
            CombatCue.Bonuses.RestoreQueens(snap, ms / 1000)
            for _, name in ipairs({ "undaunted infiltrator", "undaunted unweaver" }) do
                CombatCue.Bonuses.RestoreUndauntedWeapon(snap, name, playerEffects.names and playerEffects.names[name])
            end
            local visibleClever = CombatCue.Bonuses.RestoreClever(snap,
                playerEffects.names and playerEffects.names["clever alchemist"], ms / 1000)
            local visibleSpellweave = CombatCue.Bonuses.RestoreSpellweave(snap,
                playerEffects.names and playerEffects.names["burning spellweave"])
            local visibleAssault = CombatCue.Bonuses.RestorePowerfulAssault(snap,
                playerEffects.names and playerEffects.names["powerful assault"])
            local visibleTruth = CombatCue.Bonuses.RestoreArmorOfTruth(snap,
                playerEffects.names and playerEffects.names["armor of truth"])
            local visibleStuhns = CombatCue.Bonuses.RestoreStuhns(snap,
                playerEffects.names and playerEffects.names["stuhn's favor"])
            if visibleStuhns then
                snap.stats.baselinePenetrationBonus = snap.effects["set:stuhns-favor:penetration"].penetrationBonus
            end
            local tzogvinBonus = CombatCue.Bonuses.RestoreTzogvin(snap,
                playerEffects.names and playerEffects.names["precision"],
                (snap.statsByBar and snap.statsByBar[category] or snap.stats).critRatingScale)
            if tzogvinBonus then snap.stats.baselineCritChanceBonus = tzogvinBonus end
            local berserkingBonus = CombatCue.Bonuses.RestoreBerserking(snap,
                playerEffects.names and playerEffects.names["berserking warrior"])
            if berserkingBonus then
                snap.stats.baselineCritChanceBonus = (snap.stats.baselineCritChanceBonus or 0) + berserkingBonus
            end
            local kiltChance, kiltCrit = CombatCue.Bonuses.RestoreKilt(snap,
                playerEffects.names and playerEffects.names["hunter's focus"])
            if kiltChance then
                snap.stats.baselineCritChanceBonus = (snap.stats.baselineCritChanceBonus or 0) + kiltChance
                snap.stats.baselineCritBonus = (snap.stats.baselineCritBonus or 0) + kiltCrit
            end
            local sulxanChance, sulxanCrit = CombatCue.Bonuses.RestoreSulXan(snap,
                playerEffects.names and playerEffects.names["sul-xan's torment"], ms / 1000)
            if sulxanChance then
                snap.stats.baselineCritChanceBonus = (snap.stats.baselineCritChanceBonus or 0) + sulxanChance
                snap.stats.baselineCritBonus = (snap.stats.baselineCritBonus or 0) + sulxanCrit
            end
            local acuityChance = CombatCue.Bonuses.RestoreAcuity(snap,
                playerEffects.names and playerEffects.names["mechanical acuity"], ms / 1000)
            if acuityChance then
                snap.stats.baselineCritChanceBonus = (snap.stats.baselineCritChanceBonus or 0) + acuityChance
            end
            CombatCue.Bonuses.RestoreBahsei(snap)
            CombatCue.Bonuses.RestoreCoral(snap)
            CombatCue.Bonuses.RestoreTitanborn(snap)
            CombatCue.Bonuses.RestoreDraugrkin(snap)
            CombatCue.Bonuses.RestoreSeaSerpent(snap, playerEffects.names and playerEffects.names["serpent's rebuke"])
            CombatCue.Bonuses.RestorePearlescent(snap)
            CombatCue.Bonuses.RestoreMarkyn(snap, CombatCue.Equipment.Get())
            CombatCue.Bonuses.RestoreInfallible(snap)
            for _, name in ipairs({ "storm master", "noble duelist's silks" }) do
                CombatCue.Bonuses.RestoreMonsterWeapon(snap, name, playerEffects.names and playerEffects.names[name])
            end
            CombatCue.Bonuses.ConfigureTremorscale(snap, targetEffects.names and targetEffects.names["tremorscale"])
            snap.tooltipBar, snap.arenaBonuses = category, {}
            for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
                snap.arenaBonuses[bar] = CombatCue.Bonuses.Arena(bar, string.lower(GetCVar("language.2")) == "en")
            end
            CombatCue.Bonuses.RestoreMerciless(snap, playerEffects.names)
            CombatCue.Patch51.RestoreHeat(snap, forecastTargetId, targetEffects.names and targetEffects.names["heat shock"], ms / 1000)
            CombatCue.Patch51.RestoreOnslaught(snap, context.actions, lastUse, useEpoch, targetEpoch, ms / 1000, playerEffects.names)
            CombatCue.Patch51.RestoreBerserker(snap, context.actions, lastUse, useEpoch, targetEpoch, ms / 1000, playerEffects.names)
            CombatCue.Patch51.RestoreAutoBlock(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            CombatCue.Patch51.RestoreBloodAltar(snap, context.actions, lastUse, ms / 1000)
            CombatCue.Patch51.RestoreWings(snap, context.actions, lastUse, ms / 1000)
            CombatCue.Patch51.RestoreRally(snap, context.actions, lastUse, playerEffects.names, ms / 1000)
            CombatCue.Patch51.RestoreThrive(snap, playerEffects.names, context.actions)
            CombatCue.Patch51.RestoreFlyingBlade(snap, context.actions, lastUse, useEpoch, targetEpoch, targetEffects.names, ms / 1000)
            CombatCue.Patch51.RestoreCarnage(snap, context.actions, lastUse, useEpoch, targetEpoch, targetEffects.names, ms / 1000)
            CombatCue.Patch51.RestoreHircine(snap, context.actions, playerEffects.names)
            CombatCue.Patch51.RestoreToxicBarrage(snap, context.actions, lastUse, useEpoch, targetEpoch,
                targetEffects.names, ms / 1000)
            if settings.assumeRuneCageStun then
                CombatCue.Patch51.RestoreRuneCage(snap, context.actions, lastUse, useEpoch, targetEpoch, ms / 1000)
            end
            CombatCue.Patch51.RestorePowerBash(snap, context.actions, lastUse, useEpoch, targetEpoch, ms / 1000, playerEffects.names)
            CombatCue.Patch51.RestoreDetonation(snap, context.actions, lastUse, useEpoch, targetEpoch,
                playerEffects.names, targetEffects.names, ms / 1000)
            CombatCue.Patch51.RestoreStormForms(snap, context.actions, playerEffects.names)
            CombatCue.Patch51.RestoreTakeFlight(snap, context.actions, lastUse, ms / 1000)
            CombatCue.Patch51.RestoreWinterStorm(snap, context.actions, lastUse, ms / 1000)
            CombatCue.Patch51.RestoreCrystalWeapon(snap, context.actions, forecastTargetId, ms / 1000)
            CombatCue.Patch51.RestoreImbue(snap, context.actions, ms / 1000)
            CombatCue.Patch51.RestoreLashGates(snap, playerEffects.names, ms / 1000)
            local observedProtection = false
            local visibleDive = CombatCue.Patch51.RestoreDive(snap, context.actions, playerEffects.names)
            if CombatCue.Bonuses.RestoreSpectralCloak(snap, playerEffects.names) then observedProtection = true end
            for _, effect in pairs(snap.effects) do
                local tick = effect.component
                if tick and tick.castBar and CombatCue.Patch51.Family(effect.sourceId) == "wall" then
                    local castBonus = (snap.arenaBonuses[tick.castBar] or {}).wall or 0
                    local liveBonus = (snap.arenaBonuses[category] or {}).wall or 0
                    tick.amount = math.max(0, (tick.amount or 0) + castBonus - liveBonus)
                end
            end
            observedEnchantProcs = CombatCue.Enchants.Procs(CombatCue.Equipment.Get(),
                string.lower(GetCVar("language.2")) == "en", ms / 1000)
            for key, proc in pairs(observedEnchantProcs) do snap.procs[key] = proc end
            snap.areaCounts, snap.areaTargets = {}, {}
            snap.corpseExpiries = CombatCue.Corpses.Snapshot(ms / 1000)
            snap.selfCorpse = CombatCue.Corpses.SelfSnapshot(ms / 1000)
            snap.corpseForecast = settings.corpseForecast == true
            for _, action in ipairs(context.actions) do
                snap.areaCounts[action.id] = CombatCue.Targets.Count(areaObservations, action.id, forecastTargetId, ms / 1000)
                snap.areaTargets[action.id] = CombatCue.Targets.AreaTargets(areaObservations, action.id, forecastTargetId,
                    ms / 1000, targetHistoryStore, context.modelTarget)
            end
            local rate, criticalFraction, monsterFraction, incomingAge, targetFraction, directRate, directTargetRate, hitRate, directTargetFraction,
                physicalFraction, spellFraction, targetCriticalFraction, periodicFraction =
                CombatCue.Mitigation.Rate(incoming, ms / 1000, hostile and forecastTargetId or nil)
            if rate and snap.stats.maxHealth > 0 and snap.stats.armor > 0 then
                local incomingModifiers = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category)
                local targetModifiers = CombatCue.Effects.Modifiers(snap.effects, 0)
                snap.incoming = { rate = math.min(rate, snap.stats.maxHealth * 0.15), criticalFraction = criticalFraction,
                    directRate = directRate, directTargetRate = directTargetRate, hitRate = hitRate, directTargetFraction = directTargetFraction,
                    monsterFraction = monsterFraction, targetFraction = targetFraction,
                    hitAmounts = CombatCue.Mitigation.HitAmounts(incoming, ms / 1000),
                    areaFraction = math.max(0, math.min(100, settings.areaDamagePercent or 0)) / 100,
                    areaTakenBaseline = incomingModifiers.areaTakenMultiplier or 1,
                    projectileFraction = math.max(0, math.min(100, settings.projectileDamagePercent or 0)) / 100,
                    siegeFraction = math.max(0, math.min(100, settings.siegeSharePercent or 0)) / 100,
                    siegeBaseline = incomingModifiers.siegeReduction,
                    projectileTakenBaseline = incomingModifiers.projectileTakenMultiplier or 1,
                    statusCount = targetModifiers.statusCount or 0,
                    targetMaimBaseline = targetModifiers.targetMaim or 0,
                    enemyScalingPower = math.max(1000, math.min(100000, settings.enemyScalingPower or 10000)),
                    targetPowerReductionBaseline = targetModifiers.targetPowerReduction or 0,
                    targetCritChanceBaseline = targetModifiers.targetCritChanceReduction or 0,
                    targetCritDamageBaseline = targetModifiers.targetCritDamageReduction or 0,
                    runicCruxBaseline = math.min(0.3, (snap.stats.runicCruxMitigation or 0)
                        * CombatCue.Mechanics.Count(snap.stacks, "name:crux", 0)),
                    forecastAge = incomingAge, forecastDecay = 4, forecastFloor = 0.65,
                    armor = snap.stats.armor, armorPhysical = snap.stats.armorPhysical, armorSpell = snap.stats.armorSpell,
                    physicalFraction = physicalFraction, spellFraction = spellFraction,
                    targetCriticalFraction = targetCriticalFraction, critResistance = snap.stats.critResistance,
                    periodicFraction = periodicFraction, disdainBaseline = CombatCue.Passives.DisdainHarmAt(snap.effects, 0),
                    daedricBaseline = CombatCue.Passives.DaedricProtectionAt(snap.effects, 0) }
            end
            CombatCue.Passives.PlanIcyAura(snap, CombatCue.Passives.Get().icyAura, incoming.events, ms / 1000,
                hostile and forecastTargetId or nil, settings.assumeIcyAuraMelee)
            snap.cooldowns = {}
            snap.globalCooldown = context.globalCooldown or 0
            for _, action in ipairs(context.actions) do
                snap.cooldowns[action.key] = action.readyAt
                if action.cooldownKey then snap.cooldowns[action.cooldownKey] = action.readyAt end
            end
            -- Carry confirmed marks and same-target ground delays into the next search.
            -- Ground placement is an estimate because the API does not expose the area.
            snap.pending = {}
            CombatCue.Passives.RestoreBondWithNature(snap, context.actions, CombatCue.Passives.Get().bondWithNature)
            CombatCue.Passives.RestoreCatalyst(snap, CombatCue.State.PotionPlan, ms / 1000, CombatCue.Passives.Get().catalyst)
            CombatCue.Bonuses.ScheduleClever(snap, CombatCue.State.PotionPlan, ms / 1000)
            CombatCue.Passives.RestoreRebate(snap, context.actions, lastUse, useEpoch, targetEpoch, ms / 1000, CombatCue.Passives.Get().rebate)
            CombatCue.Live.RestoreGlyph(snap, context.actions, lastUse, ms / 1000, CombatCue.Live.glyphObservation)
            CombatCue.Live.RestoreDefensiveRune(snap, context.actions, lastUse, playerEffects.names, ms / 1000)
            CombatCue.Patch51.RestoreWebs(snap, context.actions, lastUse, useEpoch, targetEpoch, ms / 1000)
            CombatCue.Live.RestoreMines(snap, context.actions, lastUse, lastUseBar, useEpoch, targetEpoch, ms / 1000)
            CombatCue.Live.RestoreFrozen(snap, context.actions, targetEpoch, ms / 1000)
            CombatCue.Live.RestoreFireRune(snap, context.actions, targetEpoch, targetEffects.names, ms / 1000)
            CombatCue.Live.RestoreVinesCooldown(snap, context.actions, lastUse, ms / 1000)
            CombatCue.Patch51.RestoreMist(snap, context.actions, lastUse, ms / 1000)
            CombatCue.Frenzy.Restore(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            CombatCue.Mend.Restore(snap)
            CombatCue.Live.RestoreScion(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            CombatCue.Live.RestoreGoliath(snap, context.actions, lastUse, ms / 1000, playerEffects.names)
            do
                local latest
                for _, action in ipairs(context.actions) do
                    if CombatCue.Patch51.Family(action.id) == "runespite-ward" and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then latest = action end
                end
                if latest and latest.effects[1] then
                    local ward = CombatCue.State.Copy(latest.effects[1])
                    ward.wardSourceId = latest.id
                    local shield, phase = CombatCue.Live.RestoreWard(ward, lastUse[latest.id], ms / 1000, snap,
                        lastUseBar[latest.id] or latest.bar, incoming.events)
                    if shield then
                        snap.shields = snap.shields or {}
                        snap.shields[ward.key] = shield
                        if phase then snap.pending[#snap.pending + 1] = phase end
                    end
                end
            end
            do
                local latest = {}
                for _, action in ipairs(context.actions) do
                    if (CombatCue.Patch51.Family(action.id) == "bone-shield" or CombatCue.Patch51.Family(action.id) == "shield-charge")
                        and lastUse[action.id] then
                        for _, ward in ipairs(action.effects or {}) do
                            if (ward.key == "skill:bone-shield:ward" or ward.key == "skill:shield-charge:ward")
                                and (not latest[ward.key] or lastUse[action.id] > lastUse[latest[ward.key].id]) then
                                latest[ward.key] = action
                            end
                        end
                    end
                end
                for key, action in pairs(latest) do
                    for _, ward in ipairs(action.effects or {}) do
                        if ward.key == key then
                            local shield, pending = CombatCue.Live.RestoreReactiveWard(ward, action.id, lastUse[action.id], ms / 1000,
                                snap, lastUseBar[action.id] or action.bar)
                            if shield then snap.shields = snap.shields or {}; snap.shields[key] = shield end
                            if pending then snap.pending[#snap.pending + 1] = pending end
                        end
                    end
                end
            end
            do
                local latest
                for _, action in ipairs(context.actions) do
                    if (CombatCue.Patch51.Family(action.id) == "sun-shield" or CombatCue.Patch51.Family(action.id) == "gibbering-shield"
                        or CombatCue.Patch51.Family(action.id) == "barrier") and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then latest = action end
                end
                if latest then
                    for _, ward in ipairs(latest.effects or {}) do
                        if ward.key == "skill:sun-shield:shield" or ward.key == "skill:gibbering:shield" or ward.key == "skill:barrier:shield" then
                            local shield, explosion = CombatCue.Live.RestoreSunShield(ward, latest.id, lastUse[latest.id], ms / 1000,
                                snap, lastUseBar[latest.id] or latest.bar)
                            if shield then
                                snap.shields = snap.shields or {}
                                snap.shields[ward.key] = shield
                                if explosion then snap.pending[#snap.pending + 1] = explosion end
                            end
                        end
                    end
                end
            end
            do
                local latest, visible
                for _, action in ipairs(context.actions) do
                    local ward = CombatCue.Patch51.Family(action.id) == "defensive-posture"
                    local observed = ward and playerEffects.names and playerEffects.names[string.lower(action.name or "")]
                    if observed and observed.mine and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then
                        latest, visible = action, observed
                    end
                end
                if latest and latest.effects[1] then
                    local ward = latest.effects[1]
                    local shield, heal = CombatCue.Live.RestoreDefensivePosture(ward, latest.id, lastUse[latest.id],
                        ms / 1000, snap, lastUseBar[latest.id] or latest.bar, visible)
                    if shield then
                        snap.shields = snap.shields or {}
                        snap.shields[ward.key] = shield
                        if heal then snap.pending[#snap.pending + 1] = heal end
                    end
                end
            end
            do
                local latest, visible
                for _, action in ipairs(context.actions) do
                    local ward = CombatCue.Patch51.Family(action.id) == "steadfast-ward"
                    local observed = ward and playerEffects.names and playerEffects.names[string.lower(action.name or "")]
                    if observed and observed.mine and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then
                        latest, visible = action, observed
                    end
                end
                if latest and latest.effects[1] then
                    local ward = latest.effects[1]
                    local shield, ticks = CombatCue.Live.RestoreSteadfastWard(ward, latest.id, lastUse[latest.id],
                        ms / 1000, snap, lastUseBar[latest.id] or latest.bar, visible)
                    if shield then
                        snap.shields = snap.shields or {}
                        snap.shields[ward.key] = shield
                        for _, tick in ipairs(ticks or {}) do snap.pending[#snap.pending + 1] = tick end
                    end
                end
            end
            do
                local latest
                for _, action in ipairs(context.actions) do
                    if CombatCue.Patch51.Family(action.id) == "chakram" and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then latest = action end
                end
                if latest and latest.effects[1] then
                    local ward = latest.effects[1]
                    local shield, ticks = CombatCue.Live.RestoreChakram(ward, latest.id, lastUse[latest.id], ms / 1000,
                        snap, lastUseBar[latest.id] or latest.bar, lastUseBar.chakram[latest.id])
                    if shield then
                        snap.shields = snap.shields or {}
                        snap.shields[ward.key] = shield
                        for _, tick in ipairs(ticks or {}) do snap.pending[#snap.pending + 1] = tick end
                    end
                end
            end
            do
                local latest
                for _, action in ipairs(context.actions) do
                    if CombatCue.Patch51.Family(action.id) == "volcanic-ward" and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then latest = action end
                end
                if latest and latest.effects[1] then
                    local ward = latest.effects[1]
                    local shield = CombatCue.Live.RestoreVolcanicWard(ward, latest.id, lastUse[latest.id], ms / 1000, snap, lastUseBar[latest.id] or latest.bar)
                    if shield then
                        snap.shields = snap.shields or {}; snap.shields[ward.key] = shield
                        snap.pending[#snap.pending + 1] = { time = shield.expires, sourceId = latest.id, component = { kind = "shieldEnd", key = ward.key } }
                    end
                end
            end
            do
                local latest
                for _, action in ipairs(context.actions) do
                    if CombatCue.Patch51.Family(action.id) == "crystallized-shield" and lastUse[action.id]
                        and (not latest or lastUse[action.id] > lastUse[latest.id]) then latest = action end
                end
                if latest and latest.effects[1] then
                    local ward = latest.effects[1]
                    local shield = CombatCue.Live.RestoreProjectileShield(ward, latest.id, lastUse[latest.id], ms / 1000,
                        snap, lastUseBar[latest.id] or latest.bar)
                    if shield then snap.shields = snap.shields or {}; snap.shields[ward.key] = shield end
                end
            end
            CombatCue.Patch51.RestoreRunePrime(snap, context.actions, forecastTargetId, ms / 1000)
            CombatCue.Bonuses.RestoreKjalnar(snap, forecastTargetId, ms / 1000)
            CombatCue.Bonuses.RestoreZens(snap, forecastTargetId, ms / 1000)
            CombatCue.Bonuses.RestoreSpellStrategist(snap, forecastTargetId, ms / 1000)
            for _, event in ipairs(CombatCue.Pets.Events(pets, weaveFingerprint, forecastTargetId, ms / 1000, settings.horizon, settings.assumeFamiliar)) do
                snap.pending[#snap.pending + 1] = event
            end
            local scheduled = {}
            for _, action in ipairs(context.actions) do
                local family = CombatCue.Patch51.Family(action.id)
                local used = family == "light" and CombatCue.TargetEffects.Started(targetUse, action.id, ms / 1000) or
                    (useEpoch[action.id] == targetEpoch and lastUse[action.id] or nil)
                if family == "light" then
                    local observation = CombatCue.Patch51.lightObservation
                    used = observation and observation.confirmed and observation.id == action.id
                        and observation.target == forecastTargetId and observation.at or nil
                end
                if family == "wall" then used = lastUseBar[action.id] == action.bar and lastUse[action.id] or nil end
                if family == "core-flame" then used = lastUseBar[action.id] == action.bar and lastUse[action.id] or nil end
                if family == "corpse-siphon" then used = lastUseBar[action.id] == action.bar and lastUse[action.id] or nil end
                if family == "sacrifice" then used = lastUse[action.id] end
                if used and not scheduled[action.id] then
                    scheduled[action.id] = true
                    for _, component in ipairs(action.effects or {}) do
                        if component.statusPulse then
                            local pulse = CombatCue.Live.RestoreElementalPulse(component, action.id, used, ms / 1000,
                                action.cast, targetEffects.names and targetEffects.names["major breach"])
                            if pulse then snap.effects[component.key] = pulse end
                        end
                        if not component.runeDetonation and (component.kind == "direct" or component.kind == "debuff"
                            or (family == "sacrifice" and component.kind == "buff"))
                            and component.delay and component.delay > 0 then
                            local when = used + (action.cast or 0) + component.delay - ms / 1000
                            if when > 0 and when <= settings.horizon then
                                local pending = CombatCue.State.Copy(component)
                                if action.classSkill then pending.classSkill = true end
                                if action.class then pending.skillClassName = action.class end
                                if action.weaponSkill then pending.weaponSkill, pending.castBar = true, action.bar end
                                snap.pending[#snap.pending + 1] = { time = when, component = pending,
                                    multiplier = 1, key = component.replaceKey, sourceId = action.id,
                                    storedDamage = family == "light" and CombatCue.Patch51.lightObservation
                                        and math.max(0, ownTargetDamage - CombatCue.Patch51.lightObservation.damage) or nil }
                            end
                        end
                    end
                end
            end
            for _, name in ipairs(CombatCue.Effects.TargetDebuffNames()) do
                local effect = targetEffects.names and targetEffects.names[name]
                if effect and effect.remaining > 0 then
                    local entry = CombatCue.Effects.NamedDebuff(name, effect.remaining)
                    entry.expires = effect.remaining
                    snap.effects[entry.key] = entry
                end
            end
            CombatCue.Passives.RestoreCutthroat(snap, forecastTargetId, ms / 1000)
            local hasOakensoul = context.oakensoul ~= nil
            observedProtection = observedProtection or hasOakensoul
            local observedResolve, observedForce, observedCourage, observedAegis =
                hasOakensoul, hasOakensoul, hasOakensoul, hasOakensoul
            local observedChance = hasOakensoul and { major = 0.12 } or {}
            for name in pairs(permanentSets) do
                local buff = CombatCue.Effects.NamedBuff(name, 1)
                if buff then
                    observedProtection = observedProtection or buff.damageTakenMultiplier ~= nil
                    observedResolve = observedResolve or buff.armorBonus ~= nil
                    observedForce = observedForce or buff.critBonus ~= nil
                    observedCourage = observedCourage or buff.powerBonus ~= nil
                    observedAegis = observedAegis or buff.monsterTakenMultiplier ~= nil
                    if buff.critChanceBonus then
                        local tier = name:match("^(%a+)")
                        observedChance[tier] = math.max(observedChance[tier] or 0, buff.critChanceBonus)
                    end
                end
            end
            for _, name in ipairs(CombatCue.Effects.PlayerBuffNames()) do
                local visible = playerEffects.names and playerEffects.names[name]
                if visible and visible.remaining > 0 then
                    local buff = CombatCue.Effects.NamedBuff(name, visible.remaining)
                    local effect = snap.effects[buff.key] or {}
                    effect.expires, effect.trackName = math.max(effect.expires or 0, visible.remaining), name
                    for key, value in pairs(buff) do
                        if key ~= "kind" and key ~= "duration" and key ~= "key" then effect[key] = value end
                    end
                    snap.effects[buff.key] = effect
                    if buff.damageTakenMultiplier then observedProtection = true end
                    if buff.armorBonus then observedResolve = true end
                    if buff.critBonus then observedForce = true end
                    if buff.powerBonus then observedCourage = true end
                    if buff.monsterTakenMultiplier then observedAegis = true end
                    if buff.critChanceBonus then
                        local tier = name:match("^(%a+)")
                        observedChance[tier] = math.max(observedChance[tier] or 0, buff.critChanceBonus)
                    end
                end
            end
            snap.stats.baselineResourceRecovery = CombatCue.Effects.Recovery(snap.effects, 0, category)
            for key, effect in pairs(snap.effects) do
                CombatCue.Passives.AttachUndeadRecovery(effect, key, effect.sourceId)
            end
            snap.stats.baselineFlatRecovery = CombatCue.Effects.FlatRecovery(snap.effects, 0, category)
            for _, stats in pairs(snap.statsByBar or {}) do stats.baselineFlatRecovery = snap.stats.baselineFlatRecovery end
            local summonerArmor = playerEffects.names and playerEffects.names["summoner's armor"]
            local summonerDiscount = summonerArmor and CombatCue.Patch51.SummonerDiscount(GetAbilityDescription(118244, nil, "player"))
            if summonerArmor and summonerArmor.remaining > 0 and summonerDiscount then
                local buff = CombatCue.Patch51.SummonerCostBuff(summonerArmor.remaining, summonerDiscount)
                buff.expires, buff.projected = summonerArmor.remaining, true
                snap.effects[buff.key] = buff
            end
            if string.lower(GetCVar("language.2")) == "en" then
                for _, bar in ipairs({ category, other }) do
                    for slot = firstSlot(), lastSlot() do
                        local id = abilityAt(slot, bar)
                        local family = CombatCue.Patch51.Family(id)
                        if family == "defensive-posture" and WEAPONTYPE_SHIELD then
                            local shield = false
                            for _, item in ipairs((CombatCue.Equipment.Bar(bar) or {}).items or {}) do
                                if item.bar and item.weaponType == WEAPONTYPE_SHIELD then shield = true; break end
                            end
                            CombatCue.Patch51.MergeDefensiveStance(snap.effects, id, GetAbilityDescription(id, nil, "player"), bar, shield)
                        end
                        if CombatCue.Patch51.IsTemporalSlot(id) then
                            local applied = CombatCue.Patch51.MergeTemporalSlot(snap.effects, id, GetAbilityDescription(id, nil, "player"), bar)
                            if applied and bar == category then observedProtection = true end
                        end
                        if CombatCue.Patch51.IsFlareSlot(id) then
                            local applied = CombatCue.Patch51.MergeFlareSlot(snap.effects, id, GetAbilityDescription(id, nil, "player"), bar)
                            if applied and bar == category then observedProtection = true end
                        end
                        if CombatCue.Patch51.GuildSlotFamily(id) then
                            local rule = CombatCue.Patch51.MergeGuildSlot(snap.effects, id, GetAbilityDescription(id, nil, "player"), bar)
                            if rule and bar == category then
                                observedChance.major = math.max(observedChance.major or 0, rule.crit)
                            end
                        end
                        if family == "bound-armor" or family == "bound-armaments" or family == "scholarship"
                            or family == "inferno" or family == "cloak" or family == "siphoning" or family == "aura"
                            or family == "falcons-swiftness" then
                            for _, buff in ipairs(CombatCue.Patch51.BoundSlotted(id, GetAbilityDescription(id, nil, "player"))) do
                                if buff.triggeredProc then CombatCue.Patch51.PrepareProc(buff.triggeredProc, ms / 1000) end
                                if buff.powerPercent and not CombatCue.Effects.IsNamedPower(buff.trackName) then
                                    buff.powerMultiplier = CombatCue.Damage.PowerBuffMultiplier(snap.stats, buff.powerPercent, true)
                                    snap.stats.baselinePowerMultiplier = buff.powerMultiplier
                                    for _, stats in pairs(snap.statsByBar or {}) do stats.baselinePowerMultiplier = buff.powerMultiplier end
                                end
                                local effect = snap.effects[buff.key] or {}
                                effect.expires, effect.trackName = math.max(effect.expires or 0, buff.duration), buff.trackName
                                for key, value in pairs(buff) do
                                    if key ~= "kind" and key ~= "duration" and key ~= "key" then effect[key] = value end
                                end
                                if family == "falcons-swiftness" then
                                    effect.activeBars = effect.activeBars or {}
                                    effect.activeBars[bar] = true
                                end
                                snap.effects[buff.key] = effect
                                if buff.damageTakenMultiplier then observedProtection = true end
                                if buff.armorBonus then observedResolve = true end
                                if buff.critChanceBonus then observedChance.major = math.max(observedChance.major or 0, buff.critChanceBonus) end
                            end
                        end
                    end
                end
            end
            CombatCue.Patch51.ReconcileTemporalSlot(snap.effects, playerEffects.names and playerEffects.names["minor protection"],
                category, hasOakensoul or permanentSets["minor protection"])
            CombatCue.Patch51.ReconcileFlareSlot(snap.effects, playerEffects.names and playerEffects.names["major protection"],
                category, hasOakensoul or permanentSets["major protection"])
            CombatCue.Patch51.ReconcileGuildSlot(snap.effects, playerEffects.names and playerEffects.names["major savagery"],
                category, hasOakensoul)
            -- Include slotted recovery buffs in the baseline already present
            -- in the live character sheet, including the inactive bar.
            snap.stats.baselineResourceRecovery = CombatCue.Effects.Recovery(snap.effects, 0, category)
            for _, stats in pairs(snap.statsByBar or {}) do
                stats.baselineResourceRecovery = snap.stats.baselineResourceRecovery
            end
            for _, bonus in pairs(observedChance) do
                snap.stats.baselineCritChanceBonus = (snap.stats.baselineCritChanceBonus or 0) + bonus
            end
            local fatigue = CombatCue.Patch51.FatigueSnapshot(ms / 1000)
            if fatigue then snap.stacks["fatigue:bolt-escape"] = fatigue end
            for key, count in pairs(combatCounters) do snap.stacks[key] = { count = count } end
            local venomCount, venomCooldown = CombatCue.Corpses.VenomSnapshot(ms / 1000)
            snap.stacks["counter:venom-skull"] = { count = venomCount }
            if venomCooldown > 0 then
                snap.stacks["cooldown:venom-corpse"] = { count = 1, expires = venomCooldown }
            end
            local stackNow = ms / 1000
            for key, count in pairs(focusCounts) do
                local expires = focusSlotted[key] and focusSlotted[key].expires
                if not expires or expires > stackNow then
                    snap.stacks[key] = { count = count, expires = expires and (expires - stackNow) or nil }
                end
            end
            for id, effect in pairs(playerEffects.ids or {}) do
                snap.stacks["effect:" .. tostring(id)] = { count = effect.stacks, expires = effect.remaining }
            end
            for name, effect in pairs(playerEffects.names or {}) do
                local key = "name:" .. name
                CombatCue.Live.MergeSlottedStacks(snap.stacks, key, effect, focusSlotted[key])
            end
            -- A usable stack spender confirms at least its required stack count.
            for _, action in ipairs(context.actions) do
                local focus = CombatCue.Patch51.WeaveStackRule(action.id)
                if focus and action.bar == category and action.liveReady then
                    local current = CombatCue.Mechanics.Count(snap.stacks, focus.key, 0)
                    if current < focus.required then snap.stacks[focus.key] = { count = focus.required } end
                end
            end
            CombatCue.Patch51.Decorate(context.actions)
            -- Slotted Runic mitigation applies even when the skill is on cooldown.
            local runicByBar = {}
            if string.lower(GetCVar("language.2")) == "en" then
                for _, bar in ipairs({ category, other }) do
                    for slot = firstSlot(), lastSlot() do
                        local id = abilityAt(slot, bar)
                        if CombatCue.Patch51.IsRunicTaunt(id) then
                            runicByBar[bar] = CombatCue.Patch51.RunicMitigation(id, GetAbilityDescription(id, nil, "player"))
                        end
                    end
                end
            end
            for bar, stats in pairs(snap.statsByBar or {}) do stats.runicCruxMitigation = runicByBar[bar] or 0 end
            snap.stats.runicCruxMitigation = runicByBar[category] or 0
            CombatCue.Passives.Decorate(context.actions)
            local fateArmor = snap.effects["skill:fatewoven:armor"]
            if fateArmor and fateArmor.reactiveArmor then
                for _, action in ipairs(context.actions) do
                    if action.id == fateArmor.sourceId and action.effects[2] and action.effects[2].reactiveArmor then
                        fateArmor.reactiveArmor.fortune = CombatCue.State.Copy(action.effects[2].reactiveArmor.fortune)
                    end
                end
            end
            local fortune = CombatCue.Passives.Get().fatedFortune
            CombatCue.Passives.RestoreCycle(snap, playerEffects.names and playerEffects.names["cycle unending"],
                playerEffects.names and playerEffects.names["reusable parts"])
            local visibleFortune = playerEffects.names and playerEffects.names["fated fortune"]
            if fortune and visibleFortune then
                snap.stats.baselineCritBonus = fortune.bonus
                for _, stats in pairs(snap.statsByBar or {}) do stats.baselineCritBonus = fortune.bonus end
                snap.effects["fated-fortune"] = { expires = visibleFortune.remaining, critBonus = fortune.bonus,
                    fatedDamageBonus = CombatCue.Passives.FortuneDamage() }
            end
            local rallyingResistance = CombatCue.Bonuses.RestoreRallyingCry(snap,
                playerEffects.names and playerEffects.names["rallying cry"])
            if rallyingResistance then
                snap.stats.baselineCritResistanceBonus = rallyingResistance
                for _, stats in pairs(snap.statsByBar or {}) do stats.baselineCritResistanceBonus = rallyingResistance end
            end
            CombatCue.Passives.RestoreBloodMagic(snap, playerEffects.names)
            CombatCue.Passives.RestoreExploitation(snap, playerEffects.names)
            if playerEffects.names and playerEffects.names["minor toughness"] then
                snap.stats.baselineMaxHealthBonus = 0.1
                for _, stats in pairs(snap.statsByBar or {}) do stats.baselineMaxHealthBonus = 0.1 end
            end
            local horn = playerEffects.names and (playerEffects.names["war horn"]
                or playerEffects.names["aggressive horn"] or playerEffects.names["sturdy horn"])
            if horn and horn.remaining > 0 then
                snap.effects["name:war horn"] = { trackName = "war horn", expires = horn.remaining, maxResourceBonus = 0.1 }
                snap.stats.baselineMaxResourceBonus = 0.1
                for _, stats in pairs(snap.statsByBar or {}) do stats.baselineMaxResourceBonus = 0.1 end
            end
            local sturdy = playerEffects.names and playerEffects.names["sturdy horn"]
            if sturdy and sturdy.remaining > 0 then
                snap.effects["skill:sturdy-horn:resistance"] = { expires = sturdy.remaining, critResistanceBonus = 1320 }
                snap.stats.baselineCritResistanceBonus = (snap.stats.baselineCritResistanceBonus or 0) + 1320
                for _, stats in pairs(snap.statsByBar or {}) do
                    stats.baselineCritResistanceBonus = snap.stats.baselineCritResistanceBonus
                end
            end
            local visibleBriarheart = playerEffects.names and playerEffects.names["briarheart"]
            local briarheart = snap.procs["set:briarheart"]
            if visibleBriarheart and briarheart and briarheart.effects[1] then
                local power = briarheart.effects[1].powerBonus or 0
                snap.stats.baselinePowerBonus = power
                for _, stats in pairs(snap.statsByBar or {}) do stats.baselinePowerBonus = power end
                snap.effects["set:briarheart:power"] = { expires = visibleBriarheart.remaining, powerBonus = power }
            end
            local visiblePower = CombatCue.Enchants.VisiblePower(observedEnchantProcs, playerEffects.names)
            if visiblePower then
                snap.stats.baselinePowerBonus = (snap.stats.baselinePowerBonus or 0) + visiblePower.amount
                for _, stats in pairs(snap.statsByBar or {}) do
                    stats.baselinePowerBonus = (stats.baselinePowerBonus or 0) + visiblePower.amount
                end
                snap.effects["enchant:weapon-power"] = { expires = visiblePower.remaining, powerBonus = visiblePower.amount }
                for _, proc in pairs(observedEnchantProcs) do
                    if proc.powerGlyph then
                        local wait = visiblePower.count == 1 and
                            (proc.cooldown - visiblePower.duration + visiblePower.remaining) or visiblePower.remaining
                        proc.readyAt = math.max(proc.readyAt or 0, wait)
                    end
                end
            end
            local sunderer = playerEffects.names and playerEffects.names["sunderer"]
            if sunderer and sunderer.remaining > 0 then
                snap.effects["status:sunderer"] = { trackName = "sunderer", expires = sunderer.remaining, powerBonus = 100 }
            end
            local visibleCrusher = CombatCue.Enchants.VisibleCrusher(observedEnchantProcs, targetEffects.names)
            if visibleCrusher then
                snap.effects["enchant:crushing"] = { expires = visibleCrusher.remaining,
                    armorReduction = visibleCrusher.amount, target = true }
                for _, proc in pairs(observedEnchantProcs) do
                    if proc.armorGlyph then
                        local wait = visibleCrusher.count == 1 and
                            (proc.cooldown - visibleCrusher.duration + visibleCrusher.remaining) or visibleCrusher.remaining
                        proc.readyAt = math.max(proc.readyAt or 0, wait)
                    end
                end
            end
            local standard = snap.effects["skill:standard:buff"]
            if observedProtection or standard or snap.effects["set:sea-serpent"] then
                snap.stats.baselineTakenMultiplier = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).damageTakenMultiplier
            end
            if CombatCue.Passives.RestoreIlluminate(snap, playerEffects.names) then observedResolve = true end
            if observedResolve or observedAegisArmor or snap.effects["set:markyn:" .. tostring(category)] or snap.effects["skill:berserker-strike:resistance"] then
                snap.stats.baselineArmorBonus = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).armorBonus
            end
            if snap.effects["skill:onslaught:grant"] then
                local modifiers = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category)
                if not modifiers.battleSpirit then snap.stats.baselineCritChanceBonus = (snap.stats.baselineCritChanceBonus or 0) + 1 end
            end
            if observedForce or snap.effects["set:tzogvin:force"] then
                snap.stats.baselineCritBonus = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).critBonus
            end
            local coral = snap.procs["set:coral"]
            if visibleClever then
                for bar, stats in pairs(snap.statsByBar or {}) do
                    stats.baselinePowerBonus = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, bar).powerBonus
                end
            end
            if visibleClever or rallyingResistance or observedCourage or snap.effects["passive:bright-harbinger"] or snap.effects["set:titanborn"] or snap.effects["skill:dawnbreaker:power"] or snap.effects["skill:frenzy:power"] or snap.effects["set:markyn:" .. tostring(category)] or snap.effects["set:pearlescent"] or snap.effects["set:serpents-rebuke"] or standard or sunderer or visibleSpellweave or visibleTruth or visibleAssault or visibleDive or (coral and coral.activeBars[category]) then
                snap.stats.baselinePowerBonus = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).powerBonus
            end
            if snap.effects["set:titanborn"] then
                snap.stats.baselinePenetrationBonus = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).penetrationBonus
            end
            if snap.effects["passive:exploitation"] and not snap.effects["set:titanborn"] then
                snap.stats.baselinePenetrationBonus = (snap.stats.baselinePenetrationBonus or 0)
                    + snap.effects["passive:exploitation"].penetrationBonus
            end
            local twicePen = CombatCue.Bonuses.RestoreTwiceFanged(snap, ms / 1000)
            if twicePen then snap.stats.baselinePenetrationBonus = (snap.stats.baselinePenetrationBonus or 0) + twicePen end
            if observedAegis or snap.effects["set:pearlescent"] then
                snap.stats.baselineMonsterTakenMultiplier = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).monsterTakenMultiplier
            end
            CombatCue.Bonuses.ConfigureMora(snap, playerEffects.names)
            CombatCue.Bonuses.ConfigureOakfather(snap, targetEffects.names)
            snap.stats.baselineNamedPowerPercent = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category).namedPowerPercent
            local namedByBar = {}
            for bar in pairs(snap.statsByBar or {}) do
                namedByBar[bar] = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, bar).namedPowerPercent
            end
            CombatCue.Build.SyncBaselines(snap.stats, snap.statsByBar, snap.ledger, category, namedByBar, snap.petActive, snap.permanentPetActive)
            CombatCue.Passives.RestoreHarnessedQuintessence(snap, playerEffects.names and playerEffects.names["harnessed quintessence"],
                CombatCue.Passives.Get().harnessedQuintessence)
            CombatCue.Passives.RestoreAbyssalEmergence(snap, playerEffects.names and playerEffects.names["abyssal emergence"],
                CombatCue.Passives.Get().abyssalEmergence)
            CombatCue.Passives.RestoreBoomingVoice(snap, context.actions, lastUse, lastUseBar, ms / 1000,
                playerEffects.names and playerEffects.names["booming voice"], CombatCue.Passives.Get().boomingVoice,
                CombatCue.Passives.Get().stormVoice)
            CombatCue.Passives.RestoreGlacialObstinance(snap, CombatCue.Passives.Get().glacialObstinance,
                CombatCue.Passives.Get().bondWithNature, playerEffects.names and playerEffects.names["glacial obstinance"])
            CombatCue.Passives.ConfigurePoundOfFlesh(snap, CombatCue.Passives.Get().poundOfFlesh)
            CombatCue.Passives.RestoreNothingWasted(snap, CombatCue.Passives.Get().nothingWasted,
                CombatCue.Passives.Get().corpseConsumption, playerEffects.names and playerEffects.names["nothing wasted"])
            CombatCue.Passives.RestoreLeadFromFront(snap, CombatCue.Passives.Get().leadFromFront,
                CombatCue.Passives.Get().stormVoice)
            CombatCue.Passives.RestoreFateRealigned(snap, playerEffects.names and playerEffects.names["fate realigned"],
                ms / 1000, CombatCue.Passives.Get().fateRealigned)
            -- Calibration and validation must use the same restored effects
            -- and live baselines as the forecast.
            local observedModifiers = CombatCue.Effects.Modifiers(snap.effects, 0, snap.pools, category)
            local observationState = CombatCue.Calibration.StateLabel(CombatCue.Live.EffectFingerprint(playerEffects),
                CombatCue.Live.EffectFingerprint(targetEffects))
            for _, action in ipairs(context.actions) do
                if action.observation and action.bar == category then
                    action.observation.modifiers = observedModifiers
                    action.observation.buildFingerprint = snap.buildFingerprint
                    action.observation.effectState = observationState
                    observedModels[action.id] = action.observation
                end
                if settings.validate and action.bar == category and not action.stackScaling and not action.variants
                    and not action.mechanics and not action.mechanicsAtStart then
                    local components = {}
                    for _, effect in ipairs(action.effects or {}) do
                        if effect.kind == "direct" or effect.kind == "dot" then
                            components[#components + 1] = CombatCue.State.Copy(effect)
                        end
                    end
                    if action.observation and #components == 1 then components[1] = action.observation.component end
                    validationModels[action.id] = { targetId = currentTargetId, components = components, stats = snap.stats,
                        target = snap.target, modifiers = observedModifiers, name = action.name,
                        factor = action.calibrationFactor or 1, calibrated = settings.calibrate == true,
                        buildFingerprint = snap.buildFingerprint,
                        fingerprint = snap.fingerprint .. "/" .. CombatCue.Live.ArmorKey(settings, "reticleover") }
                end
            end
            CombatCue.Patch51.RestoreOverload(snap, context.actions, playerEffects.names)
            weaveSnapshot = hostile and { fingerprint = weaveFingerprint, bar = category, time = ms, stats = snap.stats,
                target = snap.target, modifiers = observedModifiers } or nil
            snap.weaves = {}
            local weaveRates, inputDelay = {}, settings.inputDelay
            if hostile and settings.weave and forecastTargetId then
                for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
                    snap.weaves[bar] = CombatCue.Weaving.Get(weaving, weaveFingerprint, forecastTargetId, bar)
                    if snap.weaves[bar] then
                        snap.weaves[bar].martialMelee = CombatCue.Bonuses.MeleeWeapon(bar)
                            and CombatCue.Bonuses.MartialMelee(snap.weaves[bar].damageType, 700)
                    end
                    local rate, delay = CombatCue.Weaving.Profile(settings.weaveProfile, settings.weavePercent / 100, settings.inputDelay)
                    if settings.weaveProfile == "auto" then
                        rate, delay = CombatCue.Weaving.Estimate(weaving, weaveFingerprint, forecastTargetId, bar, rate, delay)
                    end
                    weaveRates[bar] = rate
                    if bar == category then inputDelay = delay end
                end
            end
            local mendAvailable = snap.mend ~= nil
            for _, action in ipairs(context.actions) do
                if action.mendToggle then mendAvailable = true; break end
            end
            if mendAvailable and settings.weave and #(snap.groupPools or {}) > 0 and not hostile then
                local rate = CombatCue.Weaving.Profile(settings.weaveProfile, settings.weavePercent / 100, settings.inputDelay)
                for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do weaveRates[bar] = rate end
            end
            if mendAvailable and settings.weave and #(snap.groupPools or {}) > 0 then
                local mendLight = CombatCue.Mend.LightAction(category)
                context.actions[#context.actions + 1] = mendLight
                context.byKey[mendLight.key], context.eligible[mendLight.key] = mendLight, true
            end
            if mendAvailable and settings.heavyForecast and #(snap.groupPools or {}) > 0 then
                local mendHeavy = CombatCue.Mend.HeavyAction(category)
                context.actions[#context.actions + 1] = mendHeavy
                context.byKey[mendHeavy.key], context.eligible[mendHeavy.key] = mendHeavy, true
            end
            if hostile and settings.heavyForecast and forecastTargetId then
                local heavy = CombatCue.Weaving.HeavyAction(weaving, weaveFingerprint, forecastTargetId, category,
                    CombatCue.Equipment.WeaponTypes(category), settings.heavySeconds)
                if heavy then
                    context.actions[#context.actions + 1] = heavy
                    context.byKey[heavy.key], context.eligible[heavy.key] = heavy, true
                end
                local overloadAvailable = snap.overload ~= nil
                for _, action in ipairs(context.actions) do
                    if action.bar == category and action.overloadToggle then overloadAvailable = true; break end
                end
                if overloadAvailable then
                    local pulse = CombatCue.Patch51.OverloadHeavyAction(category, settings.heavySeconds)
                    context.actions[#context.actions + 1] = pulse
                    context.byKey[pulse.key], context.eligible[pulse.key] = pulse, true
                end
            end
            local reference = 1
            for _, action in ipairs(context.actions) do
                local value = 0
                for _, component in ipairs(action.effects or {}) do
                    if component.kind == "direct" or component.kind == "dot" or component.kind == "channel"
                        or component.kind == "summon" then
                        value = value + CombatCue.Damage.Amount(component, snap.stats, snap.target, {})
                            * ((component.kind == "dot" or component.kind == "channel" or component.kind == "summon")
                                and math.floor((component.duration or 0) / (component.interval or 1)) or 1)
                    end
                end
                reference = math.max(reference, value / math.max(1, action.cast or 0))
            end
            local objective = CombatCue.Rules.Objective(settings.profile, settings.customWeights)
            for _, action in ipairs(context.actions) do
                action.preference = (settings.priorities[action.id] or 0) * reference / 1000
                for _, component in ipairs(action.effects or {}) do
                    if component.kind == "taunt" then component.utilityPerSecond = reference * objective.tauntScale end
                end
            end
            if snap.effects.taunt and CombatCue.Rules.TauntEnabled(settings.profile, settings.customWeights) then
                snap.effects.taunt.utilityPerSecond = reference * objective.tauntScale
            end
            snap.ledger = nil
            local limits = CombatCue.Performance.SearchLimits()
            local searchOptions = {
                horizon = settings.horizon, width = limits.width, depth = limits.depth, maxNodes = limits.maxNodes,
                maxEvents = limits.maxEvents, budgetMs = limits.budgetMs,
                clock = GetGameTimeMilliseconds, allowSwap = canSwap, swapTime = settings.swapTime,
                inputDelay = inputDelay, weaveRates = weaveRates, weaveRate = 0, overloadHeavyEnabled = settings.heavyForecast,
                procConfidence = settings.procConfidence,
                reserve = settings.reserve / 100,
                resourcePenalty = (context.supportOnly and math.max(1, (snap.stats.maxHealth or 0) * 0.05) or reference) * objective.resourceScale,
                referenceDps = context.supportOnly and 0 or reference,
                damageWeight = context.supportOnly and 0 or objective.damageWeight, healingWeight = objective.healingWeight,
                survivalWeight = objective.survivalWeight, utilityWeight = objective.utilityWeight,
                groupUltimateValue = settings.groupUltimateValue or 0,
                groupSlayerValue = settings.groupSlayerValue or 0,
                uncertaintyWeight = objective.uncertaintyWeight, earlyDamageWeight = objective.earlyDamageWeight,
                scenarioRisk = pvp and 0.35 or 0.25,
                groundLanding = math.max(0, math.min(1, (settings.landingPercent or 90) / 100)),
                controlValue = (pvp or settings.profile == "tank" or settings.profile == "custom")
                    and (snap.stats.maxHealth or 0) * 0.02 or 0,
            }
            searchOptions.compareIdle = true
            lastForecastInput = { snapshot = snap, actions = context.actions, options = searchOptions, time = ms }
            forecastRuntime.attempted = true
            lastPrediction, forecastRuntime.failure, forecastRuntime.errorDetail = CombatCue.Optimizer.TrySearch(snap, context.actions, searchOptions)
            if lastPrediction then
                lastPrediction.pvpForecast = pvp
                lastPrediction.noTarget = context.supportOnly
                if context.supportOnly and not lastPrediction.idleScore then
                    lastPrediction.idleScore = CombatCue.Simulator.Score(CombatCue.Simulator.New(snap, settings.horizon), searchOptions)
                end
                CombatCue.Performance.SearchSample(lastPrediction.durationMs)
                CombatCue.Performance.Record("search nodes", lastPrediction.nodes)
                CombatCue.Performance.Record("search events", lastPrediction.events)
                CombatCue.Performance.Record("search truncations", lastPrediction.truncated and 1 or 0)
                lastPrediction.liveEligible = CombatCue.State.Copy(context.eligible)
                lastPrediction.byKey = context.byKey
                local eligible = 0
                for _ in pairs(context.considered) do eligible = eligible + 1 end
                lastPrediction.coverage, lastPrediction.eligible = #context.actions, eligible
                lastPrediction.buildCoverage = CombatCue.Diagnostics.BuildCoverage(CombatCue.Equipment.Get(),
                    CombatCue.Passives.Get(), string.lower(GetCVar("language.2")) == "en")
                lastPrediction.armor, lastPrediction.lifetime = snap.target.armor, snap.target.lifetime
                lastPrediction.lifetimeUncertainty = snap.target.lifetimeUncertainty
                lastPrediction.externalRate, lastPrediction.externalRateUncertainty = snap.target.externalRate, snap.target.externalRateUncertainty
                lastPrediction.targetHealth, lastPrediction.profile, lastPrediction.horizon = snap.target.health, settings.profile, settings.horizon
                lastPrediction.activeBar = category == HOTBAR_CATEGORY_PRIMARY and "front"
                    or (category == HOTBAR_CATEGORY_BACKUP and "back" or "special")
                lastPrediction.specialBar = snap.specialBar
                lastPrediction.landingPercent = settings.landingPercent or 90
                lastPrediction.incomingKnown = snap.incoming ~= nil
                lastPrediction.groupKnown = #snap.groupPools > 0
                for _, ally in ipairs(snap.groupPools) do
                    if (ally.damageRate or 0) > 0 then lastPrediction.groupPressureKnown = true; break end
                end
                lastPrediction.stabilityKey = CombatCue.Diagnostics.StabilityContext(snap.fingerprint,
                    hostile and currentTargetId or nil, category, settings.profile, context.playerHealth,
                    context.groupHealth, canSwap, hostile)
                if context.eligible[previous] then
                    CombatCue.Diagnostics.Stabilize(lastPrediction, previous, (settings.stabilityPercent or 1.5) / 100,
                        { previousKey = previousStabilityKey, currentKey = lastPrediction.stabilityKey,
                            urgent = urgentHealth })
                end
            end
        end
    end
    if not context.collectModels and lastPrediction and lastPrediction.liveEligible then
        for key in pairs(context.eligible) do
            if not lastPrediction.liveEligible[key] then
                lastPrediction, nextPrediction = nil, 0
                break
            end
        end
    end
    local predicted = predict and lastPrediction and lastPrediction.byKey[lastPrediction.first]
    if predicted and predicted.slot then
        local now = (context.cooldownSamples[predicted.bar] or {})[predicted.slot]
        if not now or now.id ~= predicted.id or now.identity ~= predicted.identity then
            predicted, nextPrediction = nil, 0
        end
    end
    local bestModel = best and lastPrediction and lastPrediction.byKey[actionKey(category, best.slot)]
    local modeledDefense = bestModel and context.playerHealth >= 35 and (lastPrediction.incomingKnown
        or (bestModel.estimatedGroupShield and lastPrediction.groupPressureKnown))
    local protected = best and ((best.kind == "heal" and (not bestModel or not lastPrediction.incomingKnown
            or context.playerHealth < 35))
        or (best.kind == "groupheal" and (not bestModel or not lastPrediction.groupKnown or context.groupHealth < 35))
        or ((best.kind == "shield" or best.kind == "defensive") and not modeledDefense
            and not (best.cleanse and bestModel))
        or best.kind == "taunt" or (best.kind == "resource" and not bestModel)
        or ((best.kind == "buff" or best.kind == "offensive" or best.kind == "debuff" or best.kind == "execute")
            and not (lastPrediction and lastPrediction.byKey[actionKey(category, best.slot)])))
    if best and best.kind == "buff" and lastPrediction
        and lastPrediction.rejected[actionKey(category, best.slot)] == "missing proc or stack" then protected = true end
    if lastPrediction then
        lastPrediction.fallback, lastPrediction.fallbackCode = nil, nil
        if lastPrediction.invalidSnapshot then
            lastPrediction.fallback, lastPrediction.fallbackCode = "Invalid model state · " .. lastPrediction.invalidSnapshot, "invalid-snapshot"
        elseif protected then
            lastPrediction.fallback, lastPrediction.fallbackCode = "Existing survival or utility advice takes precedence.", "survival-override"
        elseif not predicted or not context.eligible[predicted.key] then
            lastPrediction.fallback, lastPrediction.fallbackCode = "The predicted first action is unavailable.", "first-action-unavailable"
        elseif predicted.bar ~= category and not canSwap then
            lastPrediction.fallback, lastPrediction.fallbackCode = "The predicted weapon swap is unavailable.", "swap-unavailable"
        end
    end
    if lastPrediction and not lastPrediction.invalidSnapshot and not lastPrediction.truncated
        and lastPrediction.idleScore and predicted and lastPrediction.score <= lastPrediction.idleScore + 0.01
        and not protected and not urgentHealth and not swap and bestModel and context.eligible[predicted.key] then
        context.idle, best, predicted = true, nil, nil
    end
    if context.supportOnly and lastPrediction and not protected and (not predicted or lastPrediction.score <= (lastPrediction.idleScore or 0) + 0.01) then
        best, swap, predicted = nil, nil, nil
    end
    local manualCue, manualTitle, cueConfidence
    if predicted and context.eligible[predicted.key] and not protected and (predicted.bar == category or canSwap) then
        cueConfidence = CombatCue.Diagnostics.CueConfidence(lastPrediction, predicted)
        local confidence = cueConfidence
        local reason = string.format("Predicted %.0f points over %.1fs · %s confidence.",
            lastPrediction.score, settings.horizon, CombatCue.Confidence.Label(confidence))
        if lastPrediction.pvpForecast then reason = reason .. " PvP mitigation and cleansing are estimated." end
        if (predicted.kind == "heavy" or predicted.mendLight) and predicted.bar == category then
            manualCue, swap = reason, nil
            manualTitle = predicted.mendLight and "Mend Wounds light heal"
                or (predicted.overloadHeavy and "Overload heavy channel")
                or (predicted.mendHeavy and "Mend Wounds heavy heal" or "Heavy attack")
        elseif predicted.bar == category then
            best = { slot = predicted.slot, id = predicted.id, kind = predicted.kind, category = category, reason = reason }
            swap = nil
        else
            swap = { slot = predicted.slot, id = predicted.id, kind = predicted.kind, category = predicted.bar, reason = reason }
        end
    end
    if pvpFallback and best and best.reason then best.reason = best.reason .. " " .. pvpFallback end
    local decision = CombatCue.Live.Decision(context, manualCue, swap, best,
        not protected and predicted and context.eligible[predicted.key] and predicted or nil, lastPrediction, category)
    -- Log the same final confidence shown on the cue, including gear uncertainty.
    decision.confidence = decision.source == "forecast" and cueConfidence or nil
    if lastPrediction then lastPrediction.decision = decision.source end
    if CombatCue.Display.Advanced then CombatCue.Display.Advanced(lastPrediction) end
    logDecision(context, decision, predicted, manualCue, swap, best, category, hostile, pvp)
    if decision.mode == "wait" then
        selected = nil
        CombatCue.Performance.Recommend(nil)
        CombatCue.Display.Render(nil, nil, { title = decision.title, reason = decision.reason,
            icon = best and GetSlotTexture(best.slot, category) }, ms)
    elseif manualCue then
        selected = nil
        CombatCue.Performance.Recommend("manual:" .. tostring(category))
        CombatCue.Display.Render(nil, nil, { title = manualTitle or "Heavy attack", swap = true,
            reason = manualCue .. " Act manually. Timing is estimated." }, ms)
    elseif swap then
        CombatCue.Performance.Recommend("swap:" .. tostring(swap.id))
        selected = nil
        local barName = swap.category == HOTBAR_CATEGORY_PRIMARY and "front" or "back"
        CombatCue.Display.Render(nil, refresh and refresh.slot, {
            title = string.format("Swap to %s bar · Skill %d", barName, slotNumber(swap.slot)),
            reason = swap.reason .. " Swap manually.", swap = true,
            abilityName = GetSlotName(swap.slot, swap.category),
            icon = GetSlotTexture(swap.slot, swap.category),
        }, ms)
    elseif best then
        CombatCue.Performance.Recommend(actionKey(category, best.slot))
        if selected ~= best.slot then selected, selectedSince = best.slot, ms end
        CombatCue.Display.Render(best.slot, refresh and refresh.slot, {
            title = string.format("Next ability · Skill %d", slotNumber(best.slot)),
            abilityName = GetSlotName(best.slot, category),
            reason = decision.reason, icon = GetSlotTexture(best.slot, category),
        }, ms)
    else
        selected = nil
        CombatCue.Performance.Recommend(nil)
        if hostile and (settings.advanced or context.unknownTiming or context.shortage or context.nextReady or context.unknownCosts or context.blockedPool or context.unusable or context.idle or context.globalCooldown > 0) then
            CombatCue.Display.Render(nil, refresh and refresh.slot, { title = decision.title, reason = decision.reason }, ms)
        elseif refresh then CombatCue.Display.Render(nil, refresh.slot, nil, ms) else CombatCue.Display.Hide() end
    end
end
local function update()
    local started = CombatCue.Performance.Now()
    updateInner()
    CombatCue.Performance.UpdateSample(CombatCue.Performance.Now() - started)
end

local function onAbilityUsed(_, slot)
    if not ready or not settings or slot < firstSlot() or slot > lastSlot() then return end
    local id = abilityAt(slot, GetActiveHotbarCategory())
    if id then
        local now = GetGameTimeMilliseconds() / 1000
        local kind, info = kindFor(id, slot), abilityInfo(id, slot)
        local castClass = CombatCue.Passives.ResolveClass(id, info.class)
          local _, castMs
          _, castMs = GetAbilityCastInfo(id, nil, "player")
          lastUseBar.pendingNecroCast = Live.NecroCastWindow(id, castMs, now, castClass)
          if lastUseBar.pendingNecroCast then
              lastUseBar.pendingNecroCast.identity = Live.Identity(slot, GetActiveHotbarCategory(), id)
              lastUseBar.pendingNecroCast.skull = combatCounters["counter:skull"]
              lastUseBar.pendingNecroCast.inventory = CombatCue.Corpses.InventoryCheckpoint()
          end
          CombatCue.Passives.ObserveRechargeCast(now, castMs)
          CombatCue.Passives.ObserveRechargeActivation(now)
        local category = GetActiveHotbarCategory()
        if CombatCue.DevLog and CombatCue.DevLog.Enabled() then
            local remaining, duration, global
            remaining, duration, global = GetSlotCooldownInfo(slot, category)
            local _, costs = Live.SlotResources(slot, category, Live.ReadResources(), id, slot == lastSlot())
            costs = costs or {}
            CombatCue.DevLog.Record("cast", { abilityId = id, slot = slot, bar = category, castMs = castMs,
                class = castClass, target = CombatCue.DevLog.Unit(CombatCue.State.ReticleUnitId),
                skillCooldownMs = not global and remaining or nil, globalCooldownMs = global and remaining or nil,
                magicka = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA),
                magickaCost = costs.magicka, staminaCost = costs.stamina, healthCost = costs.health,
                ultimateCost = costs.ultimate })
        end
        Live.ObserveCooldownCast(Live.Identity(slot, category, id), now)
        Live.ObserveContingencyCast(slot, category, id, now)
        if IsUnitInCombat("player") and (slot == lastSlot() or IsAbilityUltimate(id)) then
            local bar = GetActiveHotbarCategory()
            local english = string.lower(GetCVar("language.2")) == "en"
            if CombatCue.Bonuses.Sets(bar, english)["set:pillagers-profit"] then
                local group = groupPools()
                CombatCue.Bonuses.ObservePillager(now, group, CombatCue.State.GroupHealthHistory)
            end
        end
        CombatCue.Passives.ObserveClassCast(id, now)
        if CombatCue.Passives.Get().lightWeaver then
            local channeled, castMs = GetAbilityCastInfo(id, nil, "player")
            CombatCue.Passives.ObserveLightWeaverCast(now, IsUnitInCombat("player"), channeled, castMs)
        end
        if CombatCue.Patch51.UsesOffenseSnapshot(id) then
            lastUseBar.offense = lastUseBar.offense or {}
            local category = GetActiveHotbarCategory()
            local captured
            if weaveSnapshot and weaveSnapshot.bar == category and now >= weaveSnapshot.time / 1000
                and now - weaveSnapshot.time / 1000 <= 1 then
                captured = CombatCue.Damage.CaptureOffense(weaveSnapshot.stats, weaveSnapshot.modifiers)
            end
            Live.RecordOffense(lastUseBar.captures, id, currentTargetId, now, captured)
            lastUseBar.offense[id] = not currentTargetId and captured and { time = now, snapshot = captured } or nil
        end
        if CombatCue.Patch51.Family(id) == "meditate" then CombatCue.Patch51.ToggleMeditation(now) end
        if CombatCue.Patch51.Family(id) == "mend-wounds" then CombatCue.Mend.ObserveCast(id) end
        CombatCue.Bonuses.ObserveQueensCast(slot == lastSlot() or IsAbilityUltimate(id))
        if CombatCue.Patch51.Family(id) == "chakram" then
            local crux = playerEffects.names and playerEffects.names.crux
            lastUseBar.chakram[id] = { crux = math.max(0, math.min(3, crux and crux.reportedStacks or 0)),
                recast = lastUse[id] and now - lastUse[id] < 6 or false,
                tidalPerCrux = id % 10000000 == 186209 and 0.33 or 0 }
        end
        if CombatCue.Patch51.Family(id) == "fatewoven-armor" then
            local crux = playerEffects.names and playerEffects.names.crux
            lastUseBar.fateCruxSpent[id] = math.max(0, math.min(3, crux and crux.reportedStacks or 0))
        end
        if CombatCue.Patch51.Family(id) == "corpse-harvest" and CombatCue.Passives.Get().veil
            and #CombatCue.Corpses.Snapshot(now) == 0 then
            local own = CombatCue.Corpses.SelfSnapshot(now)
            if not own or own.readyAt > 0 then
                local group = groupPools()
                local identities = { [-1] = "player" }
                for _, ally in ipairs(group) do
                    local tag = GetGroupUnitTagByIndex(ally.index)
                    identities[ally.index] = tag and GetUnitName(tag)
                end
                CombatCue.Passives.ObserveVeilHarvest(now, group, identities)
            end
        end
        CombatCue.Corpses.ObserveCast(CombatCue.Patch51.Family(id), now, id)
        if CombatCue.Patch51.Family(id) == "bone-armor" then
            local action = CombatCue.Patch51.Build(id, GetAbilityDescription(id, nil, "player"), 0, false)
            if action then CombatCue.Corpses.ObserveSelf(action.selfCorpse, now) end
        end
        if CombatCue.Patch51.Family(id) == "arcanist-rune" then
            CombatCue.Patch51.ObserveRunePrime(id, currentTargetId, now, GetAbilityDescription(id, nil, "player"))
        end
        if settings.weave and weaveSnapshot and currentTargetId
            and GetActiveHotbarCategory() == weaveSnapshot.bar
            and now - weaveSnapshot.time / 1000 < 2 then
            CombatCue.Weaving.Ability(weaving, weaveSnapshot.fingerprint, currentTargetId, weaveSnapshot.bar, now)
        end
        CombatCue.Passives.ObserveGraveLord(id, now, info.duration)
        local focus = CombatCue.Patch51.WeaveStackRule(id)
        if focus then
            local visible = playerEffects.names and playerEffects.names[string.sub(focus.key, 6)]
            local consumed = focus.volley or focus.required
            local tracked, slotRule = focusCounts[focus.key], focusSlotted[focus.key]
            if slotRule and slotRule.expires and slotRule.expires <= now then tracked = 0 end
            local seen = visible and visible.reportedStacks and visible.reportedStacks > 0 and visible.reportedStacks or nil
            focusCounts[focus.key] = math.max(0, (seen or tracked or focus.required) - consumed)
            if slotRule and focusCounts[focus.key] == 0 then slotRule.expires = nil end
        end
        local stats = sessionStats[id] or { name = Live.SlotName(slot, GetActiveHotbarCategory(), info.name), uses = 0, early = 0 }
        stats.uses = stats.uses + 1
        if kind == "dot" or kind == "debuff" or kind == "taunt" or kind == "buff"
            or kind == "offensive" or kind == "defensive" then
            local found, left = effectState(slot, GetActiveHotbarCategory(), id, kind, info, now)
            if found and left and left > (settings.refresh[id] or 1.2) + 2 then stats.early = stats.early + 1 end
        end
        sessionStats[id] = stats
        CombatCue.Patch51.ObserveGuard(CombatCue.State.GuardPlan, id)
        CombatCue.Patch51.ObserveHeatCast(id, now)
        CombatCue.Patch51.ObserveSeedCast(id, now)
        if settings.assumeFrozenTrigger then Live.ObserveFrozenCast(id, now, GetActiveHotbarCategory(), targetEpoch) end
        if settings.assumeFireRuneTrigger then Live.ObserveFireRuneCast(id, now, GetActiveHotbarCategory(), targetEpoch) end
        CombatCue.Patch51.ObserveFatigue(id, now)
        CombatCue.Patch51.ObserveWeaponCast(id, now, slot == lastSlot() or IsAbilityUltimate(id))
        lastUse[id] = now
        lastUseBar[id] = GetActiveHotbarCategory()
        useEpoch[id] = targetEpoch
        if CombatCue.Patch51.Family(id) == "light" then
            CombatCue.Patch51.lightObservation = currentTargetId and { id = id, target = currentTargetId,
                at = now, damage = ownTargetDamage } or nil
        end
        if CombatCue.Patch51.IsFetcher(id) then
            combatCounters["counter:fetcher"] = ((combatCounters["counter:fetcher"] or 0) + 1) % 2
        end
        if combatCounters["counter:skull"] ~= nil and CombatCue.Patch51.Family(id) == "skull"
            and not CombatCue.Patch51.IsVenom(id) then
            combatCounters["counter:skull"] = (combatCounters["counter:skull"] + 1) % 3
        end
        local venom = CombatCue.Patch51.IsVenom(id)
        local other = not venom and castClass == "necromancer"
            and IsUnitInCombat("player")
        if other then
            local bar, slotted = GetActiveHotbarCategory(), false
            for index = firstSlot(), lastSlot() do
                if CombatCue.Patch51.IsVenom(abilityAt(index, bar)) then slotted = true; break end
            end
            other = slotted
        end
        if (venom or other) and lastUseBar.pendingNecroCast then
            lastUseBar.pendingNecroCast.venomCheckpoint = CombatCue.Corpses.VenomCheckpoint()
        end
        local targetHint = CombatCue.State.ReticleUnitId and IsUnitAttackable("reticleover")
            and CombatCue.State.ReticleUnitId or nil
        CombatCue.Corpses.ObserveVenomCast(venom, other, now, targetHint)
        if lastUseBar.pendingNecroCast then CombatCue.Corpses.SealInventory(lastUseBar.pendingNecroCast.inventory) end
        nextUpdate, nextSample = 0, 0
    end
    lastPrediction = nil
    nextPrediction = math.min(nextPrediction, GetGameTimeMilliseconds() + 200)
end
-- Drop snapshots immediately when their build, target or bar is no longer
-- valid. Combat events may arrive before the next scheduled forecast.
function CombatCue.State.InvalidateForecast()
    forecastRuntime.failure, forecastRuntime.errorDetail, forecastRuntime.attempted = nil, nil, false
    observedModels, validationModels, lastForecastInput = {}, {}, nil
    lastPrediction, lastActions, nextPrediction, nextUpdate, lastPredictionAt = nil, nil, 0, 0, -10000
    CombatCue.State.LastSlotCoverage = nil
    Display.Hide()
end

-- A buff or debuff can change between forecasts. Keep the displayed forecast
-- until the scheduled refresh, but do not learn from the old effect state.
function CombatCue.State.InvalidateObservations()
    observedModels, validationModels = {}, {}
end
local function onTargetChanged()
    if CombatCue.DevLog then CombatCue.DevLog.Record("target", { mode = "changed" }) end
    targetUse, targetEffects = {}, {}
    targetEpoch = targetEpoch + 1
    currentTargetId, CombatCue.State.ReticleUnitId, offBalanceUntil = nil, nil, 0
    CombatCue.State.TargetShieldObservation = nil
    controlImmuneTarget, controlImmuneValue = nil, nil
    CombatCue.State.StructureEpoch = nil
    Live.facingTarget, Live.facingValue = nil, nil
    lastPredictionAt = -10000
    ownTargetDamage = 0
    weaveSnapshot = nil
    targetHistory, lastTargetId = {}, nil
    CombatCue.State.InvalidateForecast()
    nextSample = 0
end
local assumptionKeys = {
    wardself = "assumeWardSelf", reverbbash = "assumeReverberatingStun", runecage = "assumeRuneCageStun", firerune = "assumeFireRuneTrigger", frozengate = "assumeFrozenTrigger", encase = "assumeEncaseInFront", mines = "assumeMineTriggers", refuge = "assumeRefugeTriggers",
    unpullable = "assumeUnpullable", totemself = "totemSelfInside", totemtarget = "totemTargetInside",
    shroud = "shroudInPath", streak = "streakInPath", dive = "assumeDiveRange", runefocus = "runeFocusInside", sacredground = "sacredGroundInside",
    sweep = "sweepInPath", seed = "seedEnemyInside", forest = "forestLinger", pethealing = "assumePetHealing",
    familiar = "assumeFamiliar", tormentor = "assumeTormentor", guardian = "assumeGuardian",
    directional = "directionalSets", zaantether = "zaanTether", soultether = "soulTether",
    focusmelee = "focusMelee", feartrap = "fearTrap", icyaura = "assumeIcyAuraMelee",
}
local function help()
    chat("/combatcue info | /combatcue list | /combatcue stats")
    chat("/combatcue on|off|test|list [back] | profile solo|dps|dungeon|trial|tank|healer|pvp|custom")
    chat("/combatcue weight damage|healing|survival|utility|resource|taunt|risk <0-300>")
    chat("/combatcue style gold|pulse|minimal|float|arrow | text|swap|ultimate on|off")
    chat("/combatcue panel on|off | unlock|lock | resetposition")
      chat("/combatcue ui shows action-bar overlay status.")
    chat("/combatcue rule <1-6> <auto|spammable|dot|debuff|execute|heal|groupheal|shield|buff|offensive|defensive|taunt|resource|ultimate|ignore>")
    chat("/combatcue priority <1-6> <-50..50> | threshold <1-6> <1-100>")
    chat("/combatcue duration|refresh <1-6> <seconds> | effect <1-6> <effect ID or 0>")
    chat("/combatcue gate <1-6> <health % or 0> | clear <1-6>")
    chat("/combatcue mode <1-6> any|single|area | stats [reset]")
    chat("/combatcue window <1-6> any|offbalance|low|either | windowhp <1-6> <1-100>")
    chat("/combatcue color gold|green|cyan|red | opacity <20-100> | size <24-64>")
    chat("/combatcue resistance <0-100000> | resistance physical|spell <-1-100000> | critresistance <-1-100000> | defense")
    chat("/combatcue resistance encounter physical|spell|all <0-100000> | encounter clear | encounters")
    chat("/combatcue resistance encounters remove <number> removes a saved NPC assumption.")
    chat("/combatcue block shows manual blocking and equipped block-cost traits.")
    chat("/combatcue blockplan <seconds> <charged hits/s> [base cost] | off")
    chat("/combatcue potionplan <1-15 seconds> | off assumes one manual potion use for Catalyst or Clever Alchemist.")
    chat("/combatcue groupultimate <0-10000> sets the estimated value per ally Ultimate point.")
    chat("/combatcue groupslayer <0-100000> sets the value per ally-second of Major Slayer. Zero disables group scoring.")
    chat("/combatcue blockshare <0-100 share %> [0-90 base mitigation %]")
    chat("/combatcue blockpassives on|off")
    chat("/combatcue siegeshare <0-100> assumes this share of incoming damage is siege while inside the shield.")
    chat("/combatcue rollcost <prior rolls> [base cost] estimates a manual dodge cost.")
    chat("/combatcue sprint <1-15 seconds> <base stamina/sec> | off forecasts manual sprinting.")
    chat("/combatcue petactive on|off|auto sets the Necropotence pet assumption.")
    chat("/combatcue gatepath on|off assumes manual traversal of an Arcanist portal.")
    chat("/combatcue guard lists group indexes. guard <index> <damage/sec>|off sets a manual Guard forecast.")
    chat("/combatcue guardactive base|mystic|stalwart|off corrects the assumed active bond.")
    chat("/combatcue sulxan <seconds>|off|auto sets the remaining Sul-Xan buff.")
    chat("/combatcue sulxan pickup on|off controls predicted soul collection.")
    chat("/combatcue controlimmune on|off|unknown sets the current target's stun assumption.")
    chat("/combatcue targetfacing on|off|unknown sets whether the current target faces you.")
    chat("/combatcue structure on|off declares the current target a structure for Sundering Swing.")
    chat("/combatcue move <1-15 seconds>|off requests movement utility temporarily.")
    chat("/combatcue predict on|off | horizon <3-8> | reserve <0-50> | swaptime <0.3-2>")
    chat("/combatcue weave on|off | weaveprofile auto|conservative|standard|advanced|custom")
    chat("/combatcue weaverate <0-100> | inputdelay <0-0.5>")
    chat("/combatcue glyphhealth <0-100>|auto estimates the current glyphic's Health.")
    chat("/combatcue weapons shows observed light and heavy hits for the current target and bar.")
    chat("/combatcue heavy on|off | heavytime <1-3> enables estimated manual heavy cues.")
    chat("/combatcue corpse <0-8> [seconds] | corpse forecast on|off estimates nearby corpses.")
    chat("/combatcue explain | calibrate on|off|reset | calibrate metrics all|ability|component|build|target|state|hit|context")
chat("/combatcue validate on|off|report|reset|save|saved|forget | validate report all|ability|component|build|target|blocked")
    chat("/combatcue gear [items|explain|coverage|procs] | sets | enchants | traits | passives | champion | mechanics")
    chat("/combatcue consumables shows observed food, drink and potion effects.")
    chat("/combatcue group shows recognized buffs on observable nearby group members.")
    chat("/combatcue target shows recent observed healing for the selected target.")
    chat("/combatcue taunts lists recently observed own taunts on tracked targets.")
    chat("/combatcue coverage [all|abilities|sets|traits|enchants|passives|champion|scribing|mechanics]")
    chat("/combatcue stats live|front|back | forecast [sample] | compare | confidence | performance [reset|memory] | model coverage")
    chat("/combatcue forecast recovery compares assumed recovery tick phases.")
    chat("/combatcue searchcheck compares two bounded searches on the latest snapshot.")
    chat("/combatcue stability <0-5> | procconfidence <50-95>")
    chat("/combatcue assume [name on|off] lists or changes manual model assumptions.")
    chat("/combatcue grasppatch <0-3> selects the estimated Necromancer Grasp patch.")
    chat("/combatcue rallyingmembers <0-11> sets the estimated nearby group count for Rallying Cry.")
    chat("/combatcue landing <0-100> sets estimated ground and delayed-hit uptime (%).")
    chat("/combatcue evasion <0-100> sets the assumed share of incoming area damage (%).")
    chat("/combatcue charge <0-100> sets the assumed share of Critical Rush's distance bonus.")
    chat("/combatcue model <1-6> <amount> <physical|poison|disease|bleed|fire|cold|shock|magic> [duration interval]")
    chat("/combatcue modelclear <1-6> removes the local model override.")
end
local function command(input)
    if not settings then return end
    local args = {}
    for word in string.gmatch(string.lower(input or ""), "%S+") do args[#args + 1] = word end
    local cmd = args[1]
    if cmd == "devlog" and CombatCue.DevLog then
        chat(CombatCue.DevLog.Command(args, input))
    elseif cmd == "assume" then
        if not args[2] then
            local lines = {}
            for name, key in pairs(assumptionKeys) do
                lines[#lines + 1] = name .. " · " .. (settings[key] and "on" or "off")
            end
            table.sort(lines)
            chatPage(lines, nil, "/combatcue assume")
            return
        end
        local key = assumptionKeys[args[2]]
        if not key or (args[3] ~= "on" and args[3] ~= "off") then
            chat("Use /combatcue assume to list names, then assume <name> on|off.")
            return
        end
        settings[key] = args[3] == "on"
        modelCache, lastPrediction, nextPrediction, nextUpdate = {}, nil, 0, 0
        chat(args[2] .. " assumption " .. args[3] .. ".")
    elseif cmd == "glyphhealth" then
        if args[2] == "auto" then Live.glyphObservation = nil
        else
            local percent = tonumber(args[2])
            local id, at = Live.GlyphCast(lastUse, GetGameTimeMilliseconds() / 1000)
            if not id or not percent or percent < 0 or percent > 100 then
                chat("Use /combatcue glyphhealth <0-100>|auto after casting a glyphic.")
                return
            end
            Live.glyphObservation = { id = id, at = at, health = percent / 100 }
        end
        lastPrediction, nextPrediction = nil, 0
        chat("Glyphic Health estimate updated.")
    elseif cmd == "grasppatch" then
        local patch = tonumber(args[2])
        if not patch or patch < 0 or patch > 3 or patch % 1 ~= 0 then
            chat("Use /combatcue grasppatch <0-3>. Zero disables the frontal-patch estimate.")
            return
        end
        settings.graspPatch, modelCache, lastPrediction, nextPrediction, nextUpdate = patch, {}, nil, 0, 0
        chat("Grasp target patch estimate set to " .. patch .. ".")
    elseif cmd == "rallyingmembers" then
        local count = tonumber(args[2])
        if not count or count < 0 or count > 11 or count % 1 ~= 0 then
            chat("Use /combatcue rallyingmembers <0-11> for other affected group members.")
            return
        end
        settings.rallyingMembers, lastPrediction, nextPrediction, nextUpdate = count, nil, 0, 0
        chat("Rallying Cry nearby group estimate set to " .. count .. ".")
    elseif cmd == "corpse" then
        local now = GetGameTimeMilliseconds() / 1000
        if args[2] == "forecast" and (args[3] == "on" or args[3] == "off") then
            settings.corpseForecast = args[3] == "on"
            CombatCue.Corpses.Reset()
            lastPrediction, nextPrediction = nil, 0
            chat("Blastbones nearby-corpse estimate " .. args[3] .. ". Session corpse estimates cleared.")
        elseif args[2] then
            local count, duration = tonumber(args[2]), tonumber(args[3]) or 6
            if CombatCue.Corpses.Declare(count, duration, now) then
                lastPrediction, nextPrediction = nil, 0
                chat("Declared " .. count .. " nearby corpses for " .. duration .. " seconds.")
            else chat("Use /combatcue corpse <0-8> [0.1-60 seconds] or /combatcue corpse forecast on|off.") end
        else
            chat("Nearby corpse estimates " .. #CombatCue.Corpses.Snapshot(now) .. ". Blastbones forecast "
                .. (settings.corpseForecast and "on" or "off") .. ".")
        end
    elseif cmd == "on" or cmd == "off" then
        settings.enabled = cmd == "on"
        if not settings.enabled then Display.Hide() end
        chat(settings.enabled and "Enabled." or "Disabled.")
    elseif cmd == "info" then
        chat(string.format("v%s by %s | Target ESO %s / API %d", VERSION, AUTHOR, GAME_VERSION, API_VERSION))
        chat(string.format("Running ESO %s / API %d", forecastRuntime.clientVersion or forecastRuntime.fullVersion or "unknown", GetAPIVersion()))
        chat(clientCompatible and "Update 51 predictive models enabled."
            or ("Predictive models unavailable · " .. tostring(compatibilityReason) .. ". Basic guidance remains available."))
        chat("Manual combat guidance with class-independent skill rules. See Combat Cue settings or /combatcue help.")
    elseif cmd == "test" then
        testUntil = GetGameTimeMilliseconds() + 3000
        chat("Preview for three seconds.")
    elseif cmd == "unlock" or cmd == "lock" then
        settings.unlocked = cmd == "unlock"
        if not settings.unlocked then Display.Hide() end
        chat(settings.unlocked and "Drag the indicator, then use /combatcue lock." or "Indicator locked.")
    elseif cmd == "resetposition" then
        settings.x, settings.y = nil, nil
        settings.advancedX, settings.advancedY = nil, nil
        Display.Init(settings)
        chat("Indicator and forecast panel positions reset.")
    elseif cmd == "panel" and (args[2] == "on" or args[2] == "off") then
        settings.advanced = args[2] == "on"
        if Display.Advanced then Display.Advanced(nil) end
        chat("Forecast panel " .. args[2] .. ".")
    elseif cmd == "ui" then
        if not Display.OverlayStatus then chat("Action-bar overlay status unavailable."); return end
        local count, limit, issue = Display.OverlayStatus()
        chat(string.format("Action-bar overlays %d/%d · %s", count, limit, issue or "no current lookup issue"))
    elseif cmd == "performance" then
        if args[2] == "reset" then CombatCue.Performance.Reset(); chat("Performance samples cleared.")
        elseif args[2] == "memory" then chat(CombatCue.Performance.MemorySample())
        else for _, line in ipairs(CombatCue.Performance.Lines()) do chat(line) end end
    elseif cmd == "confidence" then
        local value, reasons = CombatCue.Diagnostics.CueConfidence(lastPrediction)
        chat("Heuristic confidence · " .. CombatCue.Confidence.Label(value) .. ".")
        for _, reason in ipairs(reasons) do chat(reason) end
    elseif cmd == "coverage" then
        local categories = { all = true, abilities = true, sets = true, traits = true,
            enchants = true, passives = true, champion = true, scribing = true, mechanics = true }
        local category = args[2] or "all"
        if not categories[category] then help(); return end
        local gear, english = CombatCue.Equipment.Get(), string.lower(GetCVar("language.2")) == "en"
        local now = GetGameTimeMilliseconds() / 1000
        local rows = CombatCue.Registry.Build(gear, CombatCue.Passives.Get(), lastActions,
            CombatCue.Bonuses.ChampionRows(), CombatCue.Enchants.Procs(gear, english, now), english,
            CombatCue.Bonuses.ChampionPassives(), CombatCue.State.LastSlotCoverage)
        chatPage(CombatCue.Registry.Lines(rows, category), args[3], "/combatcue coverage " .. category)
    elseif cmd == "mechanics" then
        if args[2] == "sources" then
            local lines = CombatCue.Patch51.SourceLines()
            for _, line in ipairs(CombatCue.Bonuses.SourceLines()) do lines[#lines + 1] = line end
            chatPage(lines, args[3], "/combatcue mechanics sources")
            chat("Skill references use the Update 51 UESP Skill Browser. Set references remain provisional.")
            return
        end
        chat("Mechanics use equipped skill lines, including subclassed lines.")
        for _, action in ipairs(lastActions or {}) do
            local structured = action.requires or action.mechanics or action.mechanicsAtStart
                or action.stackScaling or action.variants
            for _, effect in ipairs(action.effects or {}) do
                structured = structured or effect.onHitMechanic or effect.onHitEffect
            end
            if structured then
                chat(action.name .. " · " .. tostring(action.source or "custom") .. " · structured mechanic")
            end
        end
        chat("Scribing · " .. tostring(Live.scribingStatus or "No script query this session."))
    elseif cmd == "searchcheck" then
        if not lastForecastInput or GetGameTimeMilliseconds() - lastForecastInput.time > 2000 then
            chat("Enter combat to generate a recent forecast. Hostile targets enable offensive forecasts.")
            return
        end
        local comparison = Optimizer.CompareBudgets(lastForecastInput.snapshot, lastForecastInput.actions, lastForecastInput.options)
        for _, label in ipairs({ "fast", "expanded" }) do
            local result = comparison[label]
            chat(string.format("%s · %s · %.0f points · %d/%d initial candidates · %d nodes%s",
                label, tostring(result.first or "no action"), result.score, result.rootEvaluated or 0,
                result.rootTotal or 0, result.nodes or 0, result.truncated and " · limited" or ""))
        end
        chat(string.format("Expanded score difference %+.1f points%s.", comparison.difference,
            comparison.changed and " · preferred action changed" or " · same preferred action"))
        if comparison.limited then chat("At least one search was limited or found no action. The comparison is inconclusive.") end
    elseif cmd == "forecast" or cmd == "compare" then
        if not lastForecastInput or GetGameTimeMilliseconds() - lastForecastInput.time > 2000 or not lastPrediction then
            chat("Enter combat to generate a recent forecast. Hostile targets enable offensive forecasts."); return
        end
        if cmd == "forecast" and args[2] == "recovery" then
            local report = Optimizer.CompareRecovery(lastForecastInput.snapshot, lastForecastInput.actions,
                lastPrediction, lastForecastInput.options)
            if not report.complete then chat("Recovery scenarios · " .. tostring(report.reason)); return end
            local keys = {}
            for key in pairs(report.candidates) do keys[#keys + 1] = key end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, key in ipairs(keys) do
                local row = report.candidates[key]
                chat(string.format("%s · mean %.0f · worst %.0f · adjusted %.0f · %d shortened.",
                    tostring(key), row.mean, row.worst, row.adjusted, row.shortened or 0))
            end
            chat("Recovery scenarios favor " .. tostring(report.first) .. ". Tick phases are assumed. Highlight unchanged.")
            return
        end
        if cmd == "forecast" and args[2] == "incoming" then
            local report = Optimizer.CompareIncoming(lastForecastInput.snapshot, lastForecastInput.actions,
                lastPrediction, lastForecastInput.options)
            if not report.complete then chat("Incoming scenarios · " .. tostring(report.reason)); return end
            local keys = {}
            for key in pairs(report.candidates) do keys[#keys + 1] = key end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, key in ipairs(keys) do
                local row = report.candidates[key]
                chat(string.format("%s · mean %.0f · worst %.0f · adjusted %.0f points.",
                    tostring(key), row.mean, row.worst, row.adjusted))
            end
            chat("Incoming scenarios favor " .. tostring(report.first) .. ". Pressure scales are estimates. Highlight unchanged.")
            return
        end
        if cmd == "forecast" and args[2] == "survival" then
            local report = Optimizer.CompareSurvival(lastForecastInput.snapshot, lastForecastInput.actions,
                lastPrediction, lastForecastInput.options)
            if not report.complete then chat("Target survival · " .. tostring(report.reason)); return end
            local keys = {}
            for key in pairs(report.candidates) do keys[#keys + 1] = key end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, key in ipairs(keys) do
                local row = report.candidates[key]
                chat(string.format("%s · mean %.0f · worst %.0f · adjusted %.0f points.",
                    tostring(key), row.mean, row.worst, row.adjusted))
            end
            chat("Target survival scenarios favor " .. tostring(report.first) .. ". Rates are assumptions. Highlight unchanged.")
            return
        end
        if cmd == "forecast" and args[2] == "scenarios" then
            local opts = CombatCue.State.Copy(lastForecastInput.options)
            opts.scenarioRisk = opts.scenarioRisk or 0.25
            local report = Optimizer.CompareScenarios(lastForecastInput.snapshot, lastForecastInput.actions,
                lastPrediction, opts)
            if not report.complete then chat("Armor scenarios · " .. tostring(report.reason)); return end
            for key, row in pairs(report.candidates) do
                chat(string.format("%s · mean %.0f · worst %.0f · adjusted %.0f points.",
                    tostring(key), row.mean, row.worst, row.adjusted))
            end
            chat("Armor scenarios favor " .. tostring(report.first) .. ". Weights are assumptions.")
            return
        end
        if cmd == "forecast" and args[2] == "sample" then
            local plans, names = {}, {}
            local first = lastPrediction.first
            if first and lastPrediction.alternatives[first] then
                plans[1], names[1] = lastPrediction.alternatives[first].sequence, first
                local second, value
                for key, alternative in pairs(lastPrediction.alternatives) do
                    if key ~= first and (not value or alternative.score > value
                        or (alternative.score == value and tostring(key) < tostring(second))) then second, value = key, alternative.score end
                end
                if second then plans[2], names[2] = lastPrediction.alternatives[second].sequence, second end
            end
            if #plans == 0 then chat("No forecast plans are available to sample."); return end
            local sample = Sim.Rollouts(lastForecastInput.snapshot, lastForecastInput.actions, plans, lastForecastInput.options, 8)
            for i, row in ipairs(sample.rows) do
                chat(string.format("%s · %d valid samples · mean %.0f · SD %.0f · %d invalid.",
                    names[i], row.n, row.mean, row.sd, row.invalid))
            end
            if sample.paired.n > 0 then
                chat(string.format("Paired difference %.0f · SD %.0f · %d pairs.",
                    sample.paired.mean, sample.paired.sd, sample.paired.n))
                chat(string.format("Sample wins · %s %d · %s %d · ties %d%s.",
                    tostring(names[1]), sample.paired.firstWins, tostring(names[2]), sample.paired.secondWins,
                    sample.paired.ties, sample.paired.standardError and
                        string.format(" · mean standard error %.1f", sample.paired.standardError) or ""))
            end
            if sample.truncated then chat("Sampling reached the event budget.") end
            chat("Fixed-plan samples are estimates. The live highlight uses expected values.")
        elseif cmd == "forecast" then
            for _, line in ipairs(CombatCue.Diagnostics.Lines(lastPrediction, lastActions)) do chat(line) end
        else
            local comparisons = {}
            for _, horizon in ipairs({ 3, 5, 8 }) do
                local opts = CombatCue.State.Copy(lastForecastInput.options)
                opts.horizon = horizon
                local result = Optimizer.Search(lastForecastInput.snapshot, lastForecastInput.actions, opts)
                comparisons[#comparisons + 1] = { horizon = horizon, result = result }
                chat(string.format("%ds · %.0f points · %s%s", horizon, result.score,
                    result.first or "no action", result.truncated and " · budget limited" or ""))
            end
            local evidence = CombatCue.Diagnostics.HorizonEvidence(comparisons, (settings.stabilityPercent or 1.5) / 100)
            for _, row in ipairs(evidence.rows) do
                for _, rival in ipairs(row.rivals) do
                    chat(string.format("%ds · %s vs %s · gap %.1f%%%s.", row.horizon, tostring(row.first),
                        tostring(rival.first), rival.relative * 100, rival.meaningful and " · above stability margin" or ""))
                end
            end
            if evidence.sensitive then
                chat(evidence.meaningful and "The preferred action changes with a gap above the stability margin."
                    or "The preferred action changes within the stability margin or lacks comparable scores.")
            end
            if evidence.limited then chat("A search or comparison was incomplete. Horizon conclusions are provisional.") end
            if not evidence.sensitive and not evidence.limited then chat("The preferred action agrees across the tested horizons.") end
        end
    elseif cmd == "blockpassives" then
        if args[2] ~= "on" and args[2] ~= "off" then help(); return end
        settings.includePassiveBlock, lastPrediction, nextPrediction = args[2] == "on", nil, 0
        chat("Modeled passive block bonuses " .. args[2] .. ".")
    elseif cmd == "groupultimate" then
        local value = tonumber(args[2])
        if not value or value < 0 or value > 10000 then help(); return end
        settings.groupUltimateValue, lastPrediction, nextPrediction = value, nil, 0
        chat("Estimated value per ally Ultimate point updated.")
    elseif cmd == "groupslayer" then
        local value = tonumber(args[2])
        if not value or value < 0 or value > 100000 then help(); return end
        settings.groupSlayerValue, lastPrediction, nextPrediction = value, nil, 0
        chat("Estimated value per ally-second of Major Slayer updated.")
    elseif cmd == "blockshare" then
        local share, base = tonumber(args[2]), tonumber(args[3] or tostring(settings.blockBasePercent or 50))
        if not share or share < 0 or share > 100 or not base or base < 0 or base > 90 then help(); return end
        settings.blockSharePercent, settings.blockBasePercent, lastPrediction, nextPrediction = share, base, nil, 0
        chat("Estimated blockable share and base block mitigation updated.")
    elseif cmd == "siegeshare" then
        local value = tonumber(args[2])
        if not value or value < 0 or value > 100 then help(); return end
        settings.siegeSharePercent, lastPrediction, nextPrediction = value, nil, 0
        chat("Assumed incoming siege damage share updated.")
    elseif cmd == "evasion" then
        local value = tonumber(args[2])
        if not value or value < 0 or value > 100 then help(); return end
        settings.areaDamagePercent, lastPrediction, nextPrediction = value, nil, 0
        chat("Assumed incoming area damage share updated.")
    elseif cmd == "landing" then
        local value = tonumber(args[2])
        if not value or value < 0 or value > 100 then help(); return end
        settings.landingPercent, lastPrediction, nextPrediction = value, nil, 0
        chat("Estimated ground and delayed-hit uptime updated.")
    elseif cmd == "stability" or cmd == "procconfidence" then
        local value = tonumber(args[2])
        local low, high = cmd == "stability" and 0 or 50, cmd == "stability" and 5 or 95
        if not value or value < low or value > high then help(); return end
        if cmd == "stability" then settings.stabilityPercent = value else settings.procConfidence = value / 100 end
        lastPrediction, nextPrediction = nil, 0
        chat(cmd .. " updated.")
    elseif cmd == "passives" then
        chatPage(CombatCue.Passives.Lines(), args[2], "/combatcue passives")
    elseif cmd == "champion" then
        local rows = args[2] == "passives" and CombatCue.Bonuses.ChampionPassives() or CombatCue.Bonuses.ChampionRows()
        local lines = {}
        for _, row in ipairs(rows) do lines[#lines + 1] = tostring(row.name) .. " · " .. tostring(row.description)
            .. " · " .. tostring(row.modeled or "unclassified") end
        chatPage(lines, args[2] == "passives" and args[3] or args[2],
            args[2] == "passives" and "/combatcue champion passives" or "/combatcue champion")
        if #rows == 0 then chat("Slotted Champion information unavailable.") end
    elseif cmd == "consumables" then
        chatPage(CombatCue.Consumables.Lines(GetFrameTimeSeconds()), args[2], "/combatcue consumables")
        chat("Consumable effects are included in live stats. Timing associations are estimates.")
    elseif cmd == "group" then
        local pools, observations = groupPools()
        local lines, byIndex = {}, {}
        for _, ally in ipairs(pools) do byIndex[ally.index] = ally end
        for _, member in ipairs(observations) do
            local names = {}
            for _, effect in pairs(member.effects) do
                names[#names + 1] = string.format("%s %.1fs", effect.trackName, effect.expires)
            end
            table.sort(names)
            local ally, details = byIndex[member.index], {}
            if ally then
                details[#details + 1] = string.format("%.0f%% Health", 100 * ally.current / ally.max)
                details[#details + 1] = ally.damageRate and string.format("net loss %.0f/s", ally.damageRate) or "Health trend unknown"
                details[#details + 1] = ally.distanceMeters and string.format("%.1fm", ally.distanceMeters) or "distance unknown"
            else details[#details + 1] = "Health unavailable" end
            details[#details + 1] = #names > 0 and table.concat(names, ", ") or "no recognized buffs visible"
            lines[#lines + 1] = "Group slot " .. member.index .. " · " .. table.concat(details, " · ")
        end
        if #lines == 0 then chat("No eligible nearby group members are observable.")
        else chatPage(lines, args[2], "/combatcue group") end
        chat("Remote buff visibility is limited. Net Health loss includes healing; distance does not establish line of sight.")
    elseif cmd == "taunts" then
        chatPage(CombatCue.TargetEffects.TauntLines(targetTimers, GetGameTimeMilliseconds() / 1000),
            args[2], "/combatcue taunts")
    elseif cmd == "target" then
        local entry = currentTargetId and targetHistoryStore.entries[currentTargetId]
        if not entry then chat("No tracked target is selected."); return end
        local now = GetGameTimeMilliseconds() / 1000
        chat("Target health trend " .. CombatCue.Lifetime.TrendStatus(entry.history, now) .. ".")
        local amount, count, age = CombatCue.Lifetime.HealingEvidence(entry, now)
        if count == 0 then chat("No healing reported for this target in the last six seconds.")
        else chat(string.format("Reported target healing %.0f across %d events in six seconds; latest %.1fs ago.",
            amount, count, age)) end
        chat("Healing reports may include overheal. Health trends already include observed net changes.")
    elseif cmd == "gear" or cmd == "sets" or cmd == "enchants" or cmd == "traits" then
        if cmd == "gear" and args[2] == "procs" then
            chatPage(CombatCue.Bonuses.ProcLines(string.lower(GetCVar("language.2")) == "en",
                GetGameTimeMilliseconds() / 1000), args[3], "/combatcue gear procs")
            return
        end
        if cmd == "gear" and args[2] == "coverage" then
            local coverage = CombatCue.Diagnostics.BuildCoverage(CombatCue.Equipment.Get(), CombatCue.Passives.Get(),
                string.lower(GetCVar("language.2")) == "en")
            chatPage(CombatCue.Diagnostics.GearCoverageLines(coverage), args[3], "/combatcue gear coverage")
            return
        end
        if cmd == "gear" and args[2] == "explain" then
            local snap = Live.Snapshot(CombatCue.Pets.Presence(pets, GetGameTimeMilliseconds() / 1000, CombatCue.State.PetActive))
            local lines = CombatCue.Build.Lines(snap.ledger)
            for _, line in ipairs(CombatCue.Build.MundusLines(snap.ledger)) do lines[#lines + 1] = line end
            chatPage(lines, args[3], "/combatcue gear explain")
            chat("Static bonuses are already included in live stats. Only estimated bar differences are applied.")
            return
        end
        local mode = cmd == "enchants" and "enchants" or cmd == "traits" and "traits"
            or (cmd == "gear" and args[2] == "items" and "items") or "sets"
        chatPage(CombatCue.Equipment.Lines(mode), args[2] == "items" and args[3] or args[2], "/combatcue " .. cmd)
    elseif cmd == "weapons" then
        if not currentTargetId then
            chat("Select a target to inspect observed weapon hits.")
            return
        end
        local lines = CombatCue.Weaving.WeaponLines(weaving, CombatCue.Equipment.Get().fingerprint,
            currentTargetId, GetActiveHotbarCategory())
        if #lines == 0 then chat("No matching weapon hits recorded for this target and bar.") end
        for _, line in ipairs(lines) do chat(line) end
        chat("Counts are observed hits, including channel ticks. Full-charge status is unknown.")
    elseif cmd == "stats" then
        if args[2] == "live" or args[2] == "front" or args[2] == "back" then
            local bar = args[2] == "front" and HOTBAR_CATEGORY_PRIMARY or
                (args[2] == "back" and HOTBAR_CATEGORY_BACKUP or "live")
            for _, line in ipairs(Live.StatLines(Live.Snapshot(CombatCue.Pets.Presence(pets, GetGameTimeMilliseconds() / 1000, CombatCue.State.PetActive)), bar)) do chat(line) end
        elseif args[2] == "reset" then
            sessionStats = {}
            chat("Session statistics cleared.")
        else
            local found = false
            for _, stats in pairs(sessionStats) do
                found = true
                chat(string.format("%s: %d uses, %d estimated early refreshes.", stats.name, stats.uses, stats.early))
            end
            if not found then chat("No ability uses recorded this session.") end
        end
    elseif cmd == "resistance" then
        local family = args[2]
        if family == "encounter" then
            local zone, name = Live.EncounterIdentity("reticleover")
            if not zone then chat("Select a hostile NPC with a known zone and name."); return end
            local field = args[3]
            if not field then
                local _, physical, spell = CombatCue.State.ResolveTargetArmor(settings, zone, name)
                chat("Encounter " .. name .. " · physical " .. tostring(physical or -1) .. ", spell " .. tostring(spell or -1) .. ".")
                return
            end
            local value = field == "clear" and -1 or tonumber(args[4])
            if field == "clear" then field = "all" end
            local ok, reason = CombatCue.State.SetEncounterArmor(settings, zone, name, field, value)
            if not ok then chat(reason); return end
            chat("Encounter resistance updated for " .. name .. ".")
        elseif family == "encounters" then
            local rows = CombatCue.State.EncounterArmorList(settings)
            if args[3] == "remove" then
                local index = tonumber(args[4])
                local row = index and index % 1 == 0 and rows[index]
                if not row then chat("Use resistance encounters remove <number> from the list."); return end
                CombatCue.State.SetEncounterArmor(settings, row.zone, row.name, "all", -1)
                chat("Removed encounter resistance for " .. row.name .. ".")
            else
                if #rows == 0 then chat("No saved NPC encounter resistance assumptions.") end
                for index, row in ipairs(rows) do
                    chat(index .. ". Zone " .. row.zone .. " · " .. row.name .. " · physical "
                        .. tostring(row.physical or "inherit") .. ", spell " .. tostring(row.spell or "inherit"))
                end
                return
            end
        elseif family == "physical" or family == "spell" then
            local value = tonumber(args[3])
            if not value or value < -1 or value > 100000 or value % 1 ~= 0 then help(); return end
            local key = family == "physical" and "targetPhysicalArmor" or "targetSpellArmor"
            settings[key] = value
            chat(value == -1 and ("Target " .. family .. " resistance uses the shared assumption.")
                or ("Assumed target " .. family .. " resistance set to " .. value .. "."))
        else
            local value = tonumber(family)
            if not value or value < 0 or value > 100000 or value % 1 ~= 0 then help(); return end
            settings.resistance = value
            chat(value == 0 and "Shared target armor is unknown. Sensitivity scenarios will be used where needed."
                or "Shared assumed target resistance set to " .. value .. ".")
        end
        lastPrediction, nextPrediction = nil, 0
    elseif cmd == "critresistance" then
        local value = tonumber(args[2])
        if not value or value < -1 or value > 100000 or value % 1 ~= 0 then help(); return end
        settings.targetCritResistance = value
        lastPrediction, nextPrediction = nil, 0
        chat(value == -1 and "Target critical resistance uses the default assumption."
            or "Assumed target critical resistance set to " .. value .. ".")
    elseif cmd == "validate" then
        if args[2] == "report" then
            local dimension = args[3]
            if dimension == "blocked" then
                chatPage(CombatCue.Validation.BlockedLines(validation), args[4], "/combatcue validate report blocked")
                return
            end
            if dimension and dimension ~= "all" and dimension ~= "ability" and dimension ~= "component"
                and dimension ~= "build" and dimension ~= "target" then help(); return end
            local lines = dimension and CombatCue.Validation.SummaryLines(validation, dimension)
                or CombatCue.Validation.Lines(validation)
            for _, line in ipairs(lines) do chat(line) end
        elseif args[2] == "save" then
            settings.validationArchives = settings.validationArchives or {}
            local api = GetAPIVersion()
            local version = forecastRuntime.clientVersion or forecastRuntime.fullVersion or "unknown"
            local ok, result = CombatCue.Validation.Archive(validation, settings.validationArchives, {
                addon = VERSION, client = version, api = api, profile = settings.profile,
                calibrated = settings.calibrate, resistance = settings.resistance,
                critResistance = settings.targetCritResistance,
            })
            chat(ok and ("Saved validation summary " .. result .. " in character settings.") or result)
        elseif args[2] == "saved" then
            local index, dimension = args[3] and tonumber(args[3]), args[4]
            if (args[3] and (not index or index < 1 or index % 1 ~= 0))
                or (dimension and dimension ~= "all" and dimension ~= "ability" and dimension ~= "component"
                    and dimension ~= "build" and dimension ~= "target") then help(); return end
            for _, line in ipairs(CombatCue.Validation.ArchiveLines(settings.validationArchives, index, dimension)) do chat(line) end
        elseif args[2] == "forget" then
            local index = tonumber(args[3])
            if CombatCue.Validation.ForgetArchive(settings.validationArchives, index) then
                chat("Saved validation summary removed.")
            else chat("Specify an existing saved summary number.") end
        elseif args[2] == "reset" then
            validation = CombatCue.Validation.New(); chat("Validation samples cleared.")
        elseif args[2] == "on" or args[2] == "off" then
            settings.validate = args[2] == "on"
            lastPrediction, nextPrediction, validationModels = nil, 0, {}
            chat("Validation " .. args[2] .. ".")
        else help(); return end
    elseif cmd == "predict" or cmd == "calibrate" or cmd == "weave" then
        if cmd == "calibrate" and args[2] == "metrics" then
            chatPage(Calibration.MetricLines(calibration, args[3] or "all"), args[4], "/combatcue calibrate metrics " .. (args[3] or "all"))
        elseif cmd == "calibrate" and args[2] == "reset" then
            calibration, lastTargetId = Calibration.New(), nil
            chat("Session calibration cleared.")
        elseif args[2] == "on" or args[2] == "off" then
            local keys = { predict = "predictive", calibrate = "calibrate", weave = "weave" }
            settings[keys[cmd]] = args[2] == "on"
            lastPrediction, nextPrediction = nil, 0
            chat(cmd .. " " .. args[2] .. ".")
        else help(); return end
    elseif cmd == "heavy" then
        if args[2] ~= "on" and args[2] ~= "off" then help(); return end
        settings.heavyForecast = args[2] == "on"
        lastPrediction, nextPrediction = nil, 0
        chat("Heavy forecast " .. args[2] .. ".")
    elseif cmd == "heavytime" then
        local value = tonumber(args[2])
        if not value or value < 1 or value > 3 then help(); return end
        settings.heavySeconds = value
        lastPrediction, nextPrediction = nil, 0
        chat("Heavy attack time updated.")
    elseif cmd == "weaveprofile" then
        local valid = { auto = true, conservative = true, standard = true, advanced = true, custom = true }
        if not valid[args[2]] then help(); return end
        settings.weaveProfile = args[2]
        lastPrediction, nextPrediction = nil, 0
        chat("Weaving profile " .. args[2] .. ".")
    elseif cmd == "horizon" or cmd == "reserve" or cmd == "swaptime" or cmd == "weaverate" or cmd == "inputdelay"
        or cmd == "charge" then
        local value = tonumber(args[2])
        local low, high = 3, 8
        if cmd == "reserve" then low, high = 0, 50 end
        if cmd == "swaptime" then low, high = 0.3, 2 end
        if cmd == "weaverate" then low, high = 0, 100 end
        if cmd == "inputdelay" then low, high = 0, 0.5 end
        if cmd == "charge" then low, high = 0, 100 end
        if not value or value < low or value > high then help(); return end
        local keys = { swaptime = "swapTime", weaverate = "weavePercent", inputdelay = "inputDelay", charge = "chargeDistance" }
        settings[keys[cmd] or cmd] = value
        if cmd == "weaverate" or cmd == "inputdelay" then settings.weaveProfile = "custom" end
        lastPrediction, nextPrediction = nil, 0
        chat(cmd .. " updated.")
    elseif cmd == "explain" then
        for _, line in ipairs(CombatCue.Diagnostics.Lines(lastPrediction, lastActions)) do chat(line) end
        if not lastPrediction then chat("Predictive guidance needs a compatible client and at least one modeled action in combat.") end
    elseif cmd == "model" and args[2] == "coverage" then
        for _, line in ipairs(CombatCue.Diagnostics.Coverage(CombatCue.Equipment.Get(), CombatCue.Passives.Get(), lastPrediction,
            string.lower(GetCVar("language.2")) == "en")) do chat(line) end
    elseif cmd == "model" or cmd == "modelclear" then
        local index = tonumber(args[2])
        if not index or index % 1 ~= 0 or index < 1 or index > lastSlot() - firstSlot() + 1 then help(); return end
        local slot, category = firstSlot() + index - 1, GetActiveHotbarCategory()
        local id = abilityAt(slot, category)
        if not id then chat("That slot has no ability."); return end
        local identity = Live.Identity(slot, category, id)
        if not identity then chat("Unable to identify that ability."); return end
        if cmd == "modelclear" then
            settings.models[identity], settings.models[id] = nil, nil
        else
            local amount, damageType = tonumber(args[3]), args[4]
            local types = { physical = true, poison = true, disease = true, bleed = true, fire = true,
                cold = true, shock = true, magic = true }
            local duration, interval = tonumber(args[5]), tonumber(args[6])
            if not amount or amount <= 0 or amount > 1000000 or not types[damageType]
                or ((args[5] or args[6]) and (not duration or not interval or duration > 60
                    or interval < 0.1 or duration < interval)) then help(); return end
            settings.models[identity] = { source = "manual", confidence = 0.6,
                effects = { { kind = duration and "dot" or "direct", amount = amount,
                    damageType = damageType, duration = duration, interval = interval } } }
        end
        modelCache, lastPrediction, nextPrediction = {}, nil, 0
        settings.modelRevision = (settings.modelRevision or 0) + 1
        calibration = Calibration.New()
        chat("Local model updated for " .. (Live.SlotName(slot, category, tostring(id))) .. ".")
    elseif cmd == "guard" then
        if args[2] == "off" then
            CombatCue.State.GuardPlan = nil
        elseif not args[2] then
            for _, ally in ipairs(groupPools()) do
                chat(string.format("Group index %d · %.0f%% Health", ally.index, 100 * ally.current / ally.max))
            end
            return
        else
            local index, rate = tonumber(args[2]), tonumber(args[3])
            local plan = { index = index, rate = rate }
            if not CombatCue.Patch51.ValidGuardPlan(plan) then
                chat("Use /combatcue guard <group index> <incoming damage/sec>|off."); return
            end
            local unit = GetGroupUnitTagByIndex(index)
            local identity = unit and GetUnitName(unit)
            if not CombatCue.Patch51.ValidGuardPlan(plan) or not identity or identity == "" then
                chat("Use /combatcue guard <group index> <incoming damage/sec>|off."); return
            end
            plan.identity = identity
            CombatCue.State.GuardPlan = plan
        end
        lastPrediction, nextPrediction = nil, 0
        chat("Manual Guard forecast updated.")
    elseif cmd == "guardactive" then
        local plan = CombatCue.State.GuardPlan
        local ids = { base = 63318, mystic = 63335, stalwart = 63351 }
        if not plan or (args[2] ~= "off" and not ids[args[2]]) then
            chat("Set a guard plan first, then use /combatcue guardactive base|mystic|stalwart|off."); return
        end
        plan.activeId = ids[args[2]]
        lastPrediction, nextPrediction = nil, 0
        chat("Assumed active Guard bond updated.")
    elseif cmd == "gatepath" then
        if args[2] ~= "on" and args[2] ~= "off" then chat("Use /combatcue gatepath on|off."); return end
        CombatCue.State.PortalPath = args[2] == "on"
        lastPrediction, nextPrediction = nil, 0
        chat("Portal traversal assumption " .. args[2] .. ".")
    elseif cmd == "sulxan" then
        if args[2] == "pickup" and (args[3] == "on" or args[3] == "off") then
            CombatCue.Bonuses.SetSulXanPickup(args[3] == "on")
            chat("Sul-Xan soul pickup forecast " .. args[3] .. ".")
        else
            local value = (args[2] == "auto" or args[2] == "off") and args[2] or tonumber(args[2])
            if not value or not CombatCue.Bonuses.SetSulXan(value, GetGameTimeMilliseconds() / 1000) then
                chat("Use /combatcue sulxan <1-30>|off|auto or /combatcue sulxan pickup on|off.")
                return
            end
            chat("Sul-Xan buff estimate updated.")
        end
        lastPrediction, nextPrediction = nil, 0
    elseif cmd == "petactive" then
        if args[2] == "auto" then CombatCue.State.PetActive = nil
        elseif args[2] == "on" then CombatCue.State.PetActive = true
        elseif args[2] == "off" then CombatCue.State.PetActive = false
        else chat("Use /combatcue petactive on|off|auto."); return end
        lastPrediction, nextPrediction = nil, 0
        chat("Combat pet assumption set to " .. args[2] .. ".")
    elseif cmd == "sprint" then
        local seconds, rate = tonumber(args[2]), tonumber(args[3])
        if args[2] == "off" then CombatCue.State.SprintPlan = nil
        elseif seconds and seconds >= 1 and seconds <= 15 and rate and rate > 0 and rate <= 100000 then
            CombatCue.State.SprintPlan = { untilTime = GetGameTimeMilliseconds() / 1000 + seconds, rate = rate }
        else chat("Use /combatcue sprint <1-15 seconds> <base stamina/sec> | off."); return end
        lastPrediction, nextPrediction = nil, 0
        chat(args[2] == "off" and "Sprint forecast disabled." or "Manual sprint resource forecast enabled temporarily.")
    elseif cmd == "move" then
        local seconds = tonumber(args[2])
        if args[2] == "off" then CombatCue.State.MoveUntil = 0
        elseif seconds and seconds >= 1 and seconds <= 15 then CombatCue.State.MoveUntil = GetGameTimeMilliseconds() / 1000 + seconds
        else chat("Use /combatcue move <1-15 seconds>|off."); return end
        lastPrediction, nextPrediction = nil, 0
        chat(args[2] == "off" and "Movement utility disabled." or "Movement utility requested temporarily.")
    elseif cmd == "structure" then
        if args[2] == "off" then CombatCue.State.StructureEpoch = nil
        elseif args[2] == "on" and DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") then
            CombatCue.State.StructureEpoch = targetEpoch
        else chat("Select an attackable structure, then use /combatcue structure on|off."); return end
        lastPrediction, nextPrediction = nil, 0
        chat("Current target structure assumption updated.")
    elseif cmd == "targetfacing" then
        if args[2] == "unknown" then Live.facingTarget, Live.facingValue = nil, nil
        elseif currentTargetId and (args[2] == "on" or args[2] == "off") then
            Live.facingTarget, Live.facingValue = currentTargetId, args[2] == "on"
        else chat("Select a tracked target, then use /combatcue targetfacing on|off|unknown."); return end
        lastPrediction, nextPrediction = nil, 0
        chat("Current target facing assumption updated.")
    elseif cmd == "controlimmune" then
        if args[2] == "unknown" then
            controlImmuneTarget, controlImmuneValue = nil, nil
        elseif (args[2] == "on" or args[2] == "off") and currentTargetId then
            controlImmuneTarget, controlImmuneValue = currentTargetId, args[2] == "on"
        else
            chat("Select a tracked target, then use /combatcue controlimmune on|off|unknown.")
            return
        end
        lastPrediction, nextPrediction = nil, 0
        chat("Current target stun-immunity assumption set to " .. args[2] .. ".")
    elseif cmd == "potionplan" then
        local seconds = tonumber(args[2])
        if args[2] == "off" then CombatCue.State.PotionPlan = nil
        elseif seconds and seconds >= 1 and seconds <= 15 then
            local english = string.lower(GetCVar("language.2")) == "en"
            if not CombatCue.Passives.Get().catalyst and not CombatCue.Bonuses.CleverAvailable(english) then
                chat("Catalyst or Clever Alchemist is required for a potion forecast."); return
            end
            CombatCue.State.PotionPlan = { time = GetGameTimeMilliseconds() / 1000 + seconds }
        else chat("Use /combatcue potionplan <1-15 seconds> or off."); return end
        lastPrediction, nextPrediction = nil, 0
        chat(args[2] == "off" and "Manual potion forecast disabled." or "One manual potion use is assumed for Catalyst and Clever Alchemist.")
    elseif cmd == "blockplan" then
        local seconds, rate, base = tonumber(args[2]), tonumber(args[3]), tonumber(args[4] or "1750")
        if args[2] == "off" then CombatCue.State.BlockPlan = nil
        elseif seconds and seconds >= 1 and seconds <= 15 and rate and rate >= 0 and rate <= 4
            and base and base >= 0 and base <= 100000 then
            CombatCue.State.BlockPlan = { untilTime = GetGameTimeMilliseconds() / 1000 + seconds, rate = rate, baseCost = base }
        else chat("Use /combatcue blockplan <1-15 seconds> <0-4 charged hits/s> [base cost] or off."); return end
        lastPrediction, nextPrediction = nil, 0
        chat(args[2] == "off" and "Block cost forecast disabled." or "Manual block cost forecast enabled temporarily.")
    elseif cmd == "rollcost" then
        local rolls, base = tonumber(args[2]), tonumber(args[3] or "4040")
        if not rolls or rolls < 0 or rolls > 5 or rolls % 1 ~= 0 or not base or base < 0 or base > 100000 then
            chat("Use /combatcue rollcost <0-5 prior rolls> [base cost]."); return
        end
        local ledger = CombatCue.Build.Ledger(CombatCue.Equipment.Get(),
            string.lower(GetCVar("language.2")) == "en")
        local bar = GetActiveHotbarCategory()
        local costs = CombatCue.Mitigation.DefenseCosts(ledger, nil, nil, base)[bar]
        if costs then
            chat(string.format("Estimated next roll %.0f Stamina · movement-trait reduction %.1f%%.",
                CombatCue.Mitigation.RollCost(costs.roll, rolls), costs.movementReduction * 100))
        else chat("No equipment ledger available for this bar.") end
    elseif cmd == "block" then
        local active = IsBlockActive()
        local category = GetActiveHotbarCategory()
        local ledger = CombatCue.Build.Ledger(CombatCue.Equipment.Get(),
            string.lower(GetCVar("language.2")) == "en")
        local count = CombatCue.Mitigation.BlockCount(incoming, GetGameTimeMilliseconds() / 1000)
        chat("Blocking " .. (active and "active" or "inactive")
            .. " · " .. count .. " blocked results in the last 6s.")
        for _, row in ipairs(ledger[category] or {}) do
            if row.stat == "blockCostReduction" then
                chat(string.format("%s · block cost tooltip reduction %.1f%%", tostring(row.slot or "item"), row.value * 100))
            end
        end
        local passives = CombatCue.Passives.Get()
        local cold = passives.piercingCold
        if cold then chat(string.format("Piercing Cold · block effectiveness bonus %.1f%%.", cold.block * 100)) end
        if passives.burnishedScales then chat(string.format("Burnished Scales · block effectiveness bonus %.1f%%.", passives.burnishedScales * 100)) end
        chat(string.format("Combined modeled passive block effectiveness %.1f%%. Blocked damage remains unmeasured.", CombatCue.Passives.BlockBonus() * 100))
        chat("Block results do not reveal original damage or stamina cost. Blocking remains manual.")
    elseif cmd == "defense" then
        local exists = DoesUnitExist("reticleover") and IsUnitAttackable("reticleover")
        local effects = exists and scanEffects("reticleover") or {}
        local physical, spell, major, minor, _, leftPhysical, leftSpell = defenseInfo(effects)
        chat(string.format("Your penetration: physical %d, spell %d. Visible breach: major %s, minor %s.",
            physical, spell, major and "yes" or "no", minor and "yes" or "no"))
        if exists then
            chat("Estimated remaining resistance after penetration and visible breach · physical "
                .. (leftPhysical and tostring(leftPhysical) or "unknown") .. ", spell "
                .. (leftSpell and tostring(leftSpell) or "unknown") .. ".")
        else
            chat("No hostile target is selected.")
        end
    elseif cmd == "profile" and Rules.profiles[args[2]] then
        settings.profile = args[2]
        lastPrediction, nextPrediction = nil, 0
        chat("Profile set to " .. args[2] .. ".")
    elseif cmd == "weight" then
        local key, value = args[2], tonumber(args[3])
        if not key or not Rules.customDefaults[key] or not value or value < 0 or value > 300 then help(); return end
        settings.customWeights[key] = value
        lastPrediction, nextPrediction = nil, 0
        chat("Custom " .. key .. " weight set to " .. value .. "%.")
    elseif cmd == "style" and (args[2] == "gold" or args[2] == "pulse" or args[2] == "minimal" or args[2] == "float" or args[2] == "arrow") then
        settings.style = args[2]
        chat("Style set to " .. args[2] .. ".")
    elseif cmd == "color" and (args[2] == "gold" or args[2] == "green" or args[2] == "cyan" or args[2] == "red") then
        settings.color = args[2]
        chat("Color set to " .. args[2] .. ".")
    elseif cmd == "opacity" or cmd == "size" then
        local value = tonumber(args[2])
        local minimum, maximum = cmd == "opacity" and 20 or 24, cmd == "opacity" and 100 or 64
        if not value or value % 1 ~= 0 or value < minimum or value > maximum then help(); return end
        settings[cmd == "opacity" and "opacity" or "indicatorSize"] = value
        chat(cmd .. " updated.")
    elseif (cmd == "text" or cmd == "swap" or cmd == "ultimate") and (args[2] == "on" or args[2] == "off") then
        settings[cmd] = args[2] == "on"
        chat(cmd .. " " .. args[2] .. ".")
    elseif cmd == "list" then
        local category = GetActiveHotbarCategory()
        if args[2] == "back" then category = otherBar(category) end
        if not category then chat("No secondary bar available."); return end
        for slot = firstSlot(), lastSlot() do
            local id = abilityAt(slot, category)
            if id then
                local info = abilityInfo(id, slot, category)
                local identity = Live.Identity(slot, category, id)
                chat(string.format("%d. %s [%d] %s, %s, priority %d", slotNumber(slot),
                    Live.SlotName(slot, category, "?"), id, kindFor(id, slot, category),
                    info.catalogue and "catalogue" or "detected", settings.priorities[id] or 0))
                if identity and identity ~= tostring(id) then chat("Scribing model key: " .. identity) end
            end
        end
    elseif cmd == "rule" or cmd == "priority" or cmd == "threshold" or cmd == "duration" or cmd == "refresh"
        or cmd == "effect" or cmd == "gate" or cmd == "clear" or cmd == "mode"
        or cmd == "window" or cmd == "windowhp" then
        local index = tonumber(args[2])
        if not index or index % 1 ~= 0 or index < 1 or index > lastSlot() - firstSlot() + 1 then help(); return end
        local slot, category = firstSlot() + index - 1, GetActiveHotbarCategory()
        local id = abilityAt(slot, category)
        if not id then chat("That slot has no ability."); return end
        local value = tonumber(args[3])
        if cmd == "rule" then
            if not Rules.kinds[args[3]] then help(); return end
            settings.overrides[id] = args[3] ~= "auto" and args[3] or nil
        elseif cmd == "priority" then
            if not value or value % 1 ~= 0 or value < -50 or value > 50 then help(); return end
            settings.priorities[id] = value
        elseif cmd == "threshold" then
            if not value or value < 1 or value > 100 then help(); return end
            settings.thresholds[id] = value
        elseif cmd == "duration" then
            if not value or value <= 0 or value > 300 then help(); return end
            settings.durations[id] = value
        elseif cmd == "refresh" then
            if not value or value < 0 or value > 30 then help(); return end
            settings.refresh[id] = value
        elseif cmd == "effect" then
            if not value or value < 0 or value % 1 ~= 0 then help(); return end
            settings.effectIds[id] = value > 0 and value or nil
        elseif cmd == "gate" then
            if not value or value < 0 or value > 100 then help(); return end
            settings.healthGates[id] = value > 0 and value or nil
        elseif cmd == "mode" then
            if args[3] ~= "any" and args[3] ~= "single" and args[3] ~= "area" then help(); return end
            settings.targetModes[id] = args[3] ~= "any" and args[3] or nil
        elseif cmd == "window" then
            if args[3] ~= "any" and args[3] ~= "offbalance" and args[3] ~= "low" and args[3] ~= "either" then help(); return end
            settings.windows[id] = args[3] ~= "any" and args[3] or nil
        elseif cmd == "windowhp" then
            if not value or value < 1 or value > 100 then help(); return end
            settings.windowThresholds[id] = value
        elseif cmd == "clear" then
            for _, key in ipairs(settingKeys) do
                settings[key][id] = nil
            end
            local identity = Live.Identity(slot, category, id)
            if identity then settings.models[identity] = nil end
            settings.models[id] = nil
            modelCache, lastPrediction, nextPrediction = {}, nil, 0
            settings.modelRevision = (settings.modelRevision or 0) + 1
            calibration = Calibration.New()
        end
        chat("Updated " .. (Live.SlotName(slot, category, tostring(id))) .. ".")
    else
        help()
    end
    nextUpdate = 0
end
local function onLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    settings = ZO_SavedVars:NewCharacterIdSettings("CombatCue_SavedVariables", 1, nil, defaults)
    if CombatCue.DevLog then
        CombatCue.DevLog.Init()
        chat("Development logging loaded. Use /combatcue devlog status or /combatcue devlog off.")
    end
    local api = GetAPIVersion()
    forecastRuntime.clientVersion, forecastRuntime.fullVersion = CombatCue.Patch51.ClientVersions()
    clientCompatible, compatibilityReason = CombatCue.Patch51.Compatibility(api, forecastRuntime.clientVersion, forecastRuntime.fullVersion)
    if CombatCue.DevLog then
        CombatCue.DevLog.Compatibility({ api = api, clientVersion = forecastRuntime.clientVersion, fullVersion = forecastRuntime.fullVersion,
            compatible = clientCompatible, predictive = settings.predictive == true,
            compatibilityReason = compatibilityReason or "supported-client" })
    end
    if not clientCompatible then
        chat("Predictive models unavailable · " .. tostring(compatibilityReason) .. ". Basic guidance remains available.")
    end
    CombatCue.SettingsMigration.Apply(settings)
    for _, key in ipairs(settingKeys) do
        settings[key] = settings[key] or {}
    end
    settings.models = settings.models or {}
    settings.unlocked = false
    CombatCue.Display.Init(settings)
    if CombatCue.Options then
        CombatCue.Options.Init(settings, function()
            nextUpdate, nextPrediction, lastPrediction, modelCache = 0, 0, nil, {}
        end,
            function(index)
                local category = GetActiveHotbarCategory()
                local slot = firstSlot() + index - 1
                return abilityAt(slot, category), slot, category
            end)
    end
    SLASH_COMMANDS["/combatcue"] = command
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        ready, nextUpdate, nextSample = true, 0, 0
        CombatCue.Equipment.Invalidate()
        CombatCue.Mend.Reset()
        CombatCue.Bonuses.ResetObservations()
        CombatCue.Bonuses.Invalidate()
        CombatCue.Passives.Invalidate()
        CombatCue.Enchants.Invalidate()
        observedEnchantProcs = {}
        CombatCue.Live.InvalidateSlots()
        lastPredictionAt = -10000
        refreshFocusSlots()
        EVENT_MANAGER:RegisterForUpdate(NAME, UPDATE_MS, update)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        ready = false
        CombatCue.Mend.Reset()
        CombatCue.State.PlayerResourceHistory = {}
        CombatCue.State.MoveUntil = 0
        CombatCue.State.PortalPath = nil
        CombatCue.State.GuardPlan = nil
        CombatCue.State.SprintPlan = nil
        CombatCue.State.PetActive = nil
        CombatCue.State.BlockPlan = nil
        CombatCue.State.PotionPlan = nil
        CombatCue.Consumables.Reset()
        CombatCue.Passives.ResetObservations()
        CombatCue.Patch51.ResetKillRewards()
        CombatCue.Patch51.ResetSeed()
        CombatCue.Patch51.ResetSurprise()
        CombatCue.Patch51.ResetLashGates()
        CombatCue.Patch51.ResetRunePrimes()
        CombatCue.Live.ResetFrozenCasts()
        CombatCue.Live.ResetFireRuneCasts()
        CombatCue.Live.ResetSkillCooldowns()
        CombatCue.Patch51.fatigueObservation = nil
        EVENT_MANAGER:UnregisterForUpdate(NAME)
        CombatCue.Display.Hide()
        lastUse, targetUse, abilityCache = {}, {}, {}
        CombatCue.Live.glyphObservation, CombatCue.Live.contingency = nil, nil
        CombatCue.Patch51.ResetWeaponObservation()
        lastUseBar = { fateCruxSpent = {}, chakram = {}, captures = {} }
        recentTargets, sessionStats = {}, {}
        modelCache, observedModels, targetHistory = {}, {}, {}
        targetHistoryStore = CombatCue.Lifetime.NewTargets()
        targetTimers, currentTargetId, offBalanceUntil = {}, nil, 0
        CombatCue.Patch51.lightObservation = nil
        ownTargetDamage = 0
        targetEpoch, useEpoch = 0, {}
        combatCounters = {}
        CombatCue.Effects.GroupBuffCache = {}
        CombatCue.State.GroupHealthHistory = {}
        focusSlotted, focusCounts, lastFocusLight = {}, {}, -10000
        incoming = CombatCue.Mitigation.New()
        areaObservations = CombatCue.Targets.New()
        CombatCue.Corpses.Reset()
        weaving, weaveSnapshot = CombatCue.Weaving.New(), nil
        pets = CombatCue.Pets.New()
        validation, validationModels = CombatCue.Validation.New(), {}
        calibration, lastTargetId, lastPrediction, lastActions, nextPrediction = Calibration.New(), nil, nil, nil, 0
        CombatCue.State.InvalidateForecast()
        CombatCue.State.LastSlotCoverage = nil
        selected, previousCategory, lastSwap = nil, nil, -10000
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, onAbilityUsed)
    -- One broad registration preserves all consumers and avoids duplicate delivery.
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, onCombatEvent)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_ITEM_USED, function(_, category)
        CombatCue.Consumables.Used(category, GetFrameTimeSeconds())
        if ITEM_SOUND_CATEGORY_POTION and category == ITEM_SOUND_CATEGORY_POTION then
            do
                CombatCue.Bonuses.ObserveCleverPotion(GetActiveHotbarCategory(),
                    string.lower(GetCVar("language.2")) == "en", GetGameTimeMilliseconds() / 1000,
                    IsUnitInCombat("player"))
            end
            CombatCue.State.PotionPlan = nil
            lastPrediction, nextPrediction = nil, 0
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, onTargetChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOTBAR_SLOT_UPDATED, function(_, slot, category)
        if HOTBAR_CATEGORY_CHAMPION and category == HOTBAR_CATEGORY_CHAMPION then CombatCue.Bonuses.Invalidate() end
        CombatCue.Build.InvalidateLedger()
        refreshFocusSlots()
        CombatCue.Live.InvalidateSlots()
        abilityCache, modelCache, nextSample = {}, {}, 0
        CombatCue.State.InvalidateForecast()
    end)
    -- Effects on the player, current target, other targets and group members are required.
    -- Filtering to a unit tag or ability would lose proc and per-target timer observations.
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_EFFECT_CHANGED, function(_, change, effectSlot, effectName, unitTag,
        beginTime, endTime, stacks, icon, deprecatedType, effectType, abilityType, statusType, unitName,
        unitId, abilityId, sourceType)
        if unitTag == "player" or unitTag == "reticleover" then
            CombatCue.State.InvalidateObservations()
            nextSample = 0
            nextPrediction = math.min(nextPrediction, GetGameTimeMilliseconds() + 250)
        end
        if unitTag and CombatCue.Effects.GroupBuffCache[unitTag] then
            CombatCue.Effects.GroupBuffCache[unitTag] = nil
            nextPrediction = math.min(nextPrediction, GetGameTimeMilliseconds() + 250)
        end
        if unitTag == "player" and EFFECT_RESULT_GAINED and change == EFFECT_RESULT_GAINED then
            CombatCue.Bonuses.ObserveProc(effectName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Bonuses.ObserveRoaringEffect(effectName, sourceType == COMBAT_UNIT_TYPE_PLAYER,
                GetActiveHotbarCategory(), string.lower(GetCVar("language.2")) == "en", GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveFateRealigned(effectName, GetGameTimeMilliseconds() / 1000)
            CombatCue.Passives.ObserveDevoutGuardian(effectName, GetGameTimeMilliseconds() / 1000)
        end
        if unitTag and unitTag ~= "player" and EFFECT_RESULT_GAINED and change == EFFECT_RESULT_GAINED
            and sourceType == COMBAT_UNIT_TYPE_PLAYER and string.lower(effectName or "") == "major slayer"
            then
            for index = 1, math.min(GetGroupSize(), 12) do
                if GetGroupUnitTagByIndex(index) == unitTag then
                    CombatCue.Bonuses.ObserveRoaringGroup(effectName, true, GetActiveHotbarCategory(),
                        string.lower(GetCVar("language.2")) == "en", GetGameTimeMilliseconds() / 1000,
                        index, CombatCue.State.GroupHealthHistory)
                    break
                end
            end
        end
        if unitTag == "player" then
            CombatCue.Consumables.Effect(change, abilityId, effectName, endTime, GetFrameTimeSeconds())
        end
        if unitTag == "reticleover" and unitId and unitId > 0 then
            CombatCue.State.ReticleUnitId = unitId
            selectTarget(unitId)
        end
        if unitTag ~= "player" and unitId and unitId > 0 and abilityId and abilityId > 0
            and sourceType == COMBAT_UNIT_TYPE_PLAYER then
            if EFFECT_RESULT_GAINED and change == EFFECT_RESULT_GAINED then
                CombatCue.Bonuses.ObserveProc(effectName, GetGameTimeMilliseconds() / 1000)
            end
            local timer = targetTimers[unitId] or {}
            targetTimers[unitId] = timer
            local event = EFFECT_RESULT_FADED and change == EFFECT_RESULT_FADED and "faded"
                or (EFFECT_RESULT_GAINED and change == EFFECT_RESULT_GAINED and "gained")
                or (EFFECT_RESULT_UPDATED and change == EFFECT_RESULT_UPDATED and "updated")
            if event then
                local frameNow, now = GetFrameTimeSeconds(), GetGameTimeMilliseconds() / 1000
                CombatCue.TargetEffects.Observe(timer, abilityId, event, beginTime, endTime, frameNow, now)
                local info = CombatCue.Rules.known[abilityId]
                local namedTaunt = string.lower(GetCVar("language.2")) == "en"
                    and string.lower(effectName or "") == "taunt"
                CombatCue.TargetEffects.ObserveTaunt(timer, abilityId, event, endTime, beginTime, frameNow, now,
                    unitName, (info and info.kind == "taunt") or namedTaunt)
            end
            local count, oldestId, oldest = 0, nil, math.huge
            for id, entry in pairs(targetTimers) do
                count = count + 1
                if (entry.lastSeen or 0) < oldest then oldestId, oldest = id, entry.lastSeen or 0 end
            end
            if count > 64 and oldestId then targetTimers[oldestId] = nil end
        end
        if currentTargetId then targetUse = targetTimers[currentTargetId] or {} end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, function()
        CombatCue.Effects.GroupBuffCache = {}
        CombatCue.State.GroupHealthHistory = {}
        CombatCue.State.InvalidateForecast()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_UPDATE_COOLDOWNS, function()
        nextPrediction = 0
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_POWER_UPDATE, function()
        nextPrediction = math.min(nextPrediction, GetGameTimeMilliseconds() + 250)
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_STATS_UPDATED, function()
        modelCache = {}
        CombatCue.State.InvalidateForecast()
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_STATS_UPDATED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if CombatCue.DevLog then CombatCue.DevLog.Record("combatState", { inCombat = inCombat }) end
        if not inCombat then
            lastUseBar.pendingNecroCast = nil
            CombatCue.Passives.ResetInkScribe()
            CombatCue.Passives.ResetVeil()
            CombatCue.Passives.ResetCutthroat()
            CombatCue.Corpses.Reset()
            CombatCue.Patch51.ResetSeed()
            CombatCue.Patch51.ResetRunePrimes()
            weaving.lastUltimateTrigger = nil
            CombatCue.Bonuses.ResetKjalnar()
            CombatCue.Passives.ResetBurning()
        end
        combatCounters = inCombat and { ["counter:skull"] = 0 } or {}
        incoming = CombatCue.Mitigation.New()
        areaObservations = CombatCue.Targets.New()
        CombatCue.State.InvalidateForecast()
    end)
    local function invalidateBuild()
        CombatCue.Live.ResetSkillCooldowns()
        abilityCache, modelCache = {}, {}
        CombatCue.State.InvalidateForecast()
        -- Samples are bounded and keyed by the full forecast fingerprint and target.
        -- Keep them across noisy inventory events so an unchanged build retains training.
        lastTargetId = nil
        weaving, weaveSnapshot = CombatCue.Weaving.New(), nil
        pets = CombatCue.Pets.New()
        -- Keep session proc cooldowns across equipment and Champion changes.
        -- Invalidate clears build-dependent observations and cached rules.
        CombatCue.Bonuses.Invalidate()
        CombatCue.Equipment.Invalidate()
        CombatCue.Passives.Invalidate()
        CombatCue.Build.InvalidateLedger()
        CombatCue.Enchants.Invalidate(true)
        observedEnchantProcs = {}
        CombatCue.Live.InvalidateSlots()
        validationModels = {}
    end
    CombatCue.State.InvalidateBuild = invalidateBuild
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, invalidateBuild)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, invalidateBuild)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CHAMPION_POINT_UPDATE, invalidateBuild)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_CHAMPION_POINT_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CHAMPION_PURCHASE_RESULT, invalidateBuild)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SKILL_BUILD_SELECTION_UPDATED, invalidateBuild)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SKILLS_FULL_UPDATE, invalidateBuild)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SKILL_RANK_UPDATE, invalidateBuild)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SKILL_RESPEC_RESULT, invalidateBuild)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, function()
        modelCache = {}
        CombatCue.State.InvalidateForecast()
    end)
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
