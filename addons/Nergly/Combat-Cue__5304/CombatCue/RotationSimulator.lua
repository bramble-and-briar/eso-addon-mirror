-- Deterministic, bounded event simulation. Times are seconds from the snapshot.
CombatCueSimulator = {}
local Sim, S, E, R = CombatCueSimulator, CombatCueState, CombatCueEffects, CombatCueResources
local D, M, L = CombatCueDamage, CombatCueMechanics, CombatCueLifetime
local eventBudget
-- Keep projected effects on observed secondary enemies independent of the
-- selected target. Unknown enemies never acquire an invented identity.
local function secondaryStore(state, id)
    local stores = state.secondaryEffects
    if stores[id] then return stores[id] end
    local count = 0
    for other, effects in pairs(stores) do
        local active = false
        for _, effect in pairs(effects) do if effect.expires > state.t then active = true; break end end
        if active then count = count + 1 else stores[other] = nil end
    end
    if count >= 32 then return nil end
    stores[id] = {}
    return stores[id]
end
local function secondaryRows(state, sourceId, maxTargets)
    local rows = state.areaTargets and state.areaTargets[sourceId] or {}
    local count = math.max(1, math.min(8, maxTargets or 8, state.areaCounts and state.areaCounts[sourceId] or 1))
    local index = 0
    return function()
        index = index + 1
        if index < count then return rows[index] end
    end
end
local function recordContribution(state, component, sourceId, field, amount)
    if amount <= 0 then return end
    local category = component.procSource or component.damageClass or component.kind
    local key = tostring(sourceId or "?") .. "/" .. tostring(category) .. "/" .. tostring(component.damageType or "")
    local row = state.breakdown[key]
    if not row then
        if state.breakdownCount >= 24 then key = "other" end
        row = state.breakdown[key]
        if not row then
            row = { sourceId = key == "other" and "other" or sourceId, category = key == "other" and "other" or category,
                damage = 0, healing = 0 }
            state.breakdown[key], state.breakdownCount = row, state.breakdownCount + 1
        end
    end
    row[field] = row[field] + amount
end
function Sim.BeginBudget(limit) eventBudget = { limit = math.max(1, math.min(30000, limit or 12000)), count = 0 } end
function Sim.EndBudget() local result = eventBudget; eventBudget = nil; return result end
function Sim.BudgetExceeded() return eventBudget and eventBudget.count >= eventBudget.limit end

-- Expected ready-time distribution for damage-only procs. Each branch
-- represents probability mass, so a 10% proc is useful within a short horizon.
local function expectedProc(state, key, proc, chance)
    state.procBranches = state.procBranches or {}
    local old = state.procBranches[key] or { { ready = state.procCooldowns[key] or proc.readyAt or 0, mass = 1 } }
    local nextBranches, fired = {}, 0
    local function add(ready, mass)
        if mass < 0.000001 then return end
        for _, branch in ipairs(nextBranches) do
            if math.abs(branch.ready - ready) < 0.00001 then branch.mass = branch.mass + mass; return end
        end
        nextBranches[#nextBranches + 1] = { ready = ready, mass = mass }
    end
    for _, branch in ipairs(old) do
        if branch.ready <= state.t then
            local success = branch.mass * chance
            fired = fired + success
            add(state.t + proc.cooldown, success)
            add(branch.ready, branch.mass - success)
        else add(branch.ready, branch.mass) end
    end
    table.sort(nextBranches, function(a, b) return a.ready < b.ready end)
    -- Merge the closest readiness times if a custom effect creates many hits.
    while #nextBranches > 24 do
        local index, distance = 1, math.huge
        for i = 1, #nextBranches - 1 do
            local gap = nextBranches[i + 1].ready - nextBranches[i].ready
            if gap < distance then index, distance = i, gap end
        end
        nextBranches[index + 1].mass = nextBranches[index + 1].mass + nextBranches[index].mass
        table.remove(nextBranches, index)
    end
    state.procBranches[key] = nextBranches
    return fired
end

local function queueProc(state, key, effect, weight, amount)
    local component = effect
    if effect.critRatingBonus then
        component = S.Copy(effect)
        component.critChanceBonus = effect.critRatingBonus * (state.stats.critRatingScale or 0)
    end
    if effect.scaleWithAmount or effect.durationPerSpent then
        component = S.Copy(effect)
        if effect.scaleWithAmount then component.amount = (effect.amount or 0) * math.max(0, amount or 0) end
        if effect.durationPerSpent then component.duration = math.min(60, effect.durationPerSpent * math.max(0, amount or 0)) end
    end
    state.pending[#state.pending + 1] = { time = state.t + (effect.delay or 0),
        component = component, multiplier = weight, sourceId = key, key = key }
end
local function queuePoisonSet(state, effects, weight)
    local proc = state.procs and state.procs["set:legacy-of-karth"]
    local rule = proc and proc.karthRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] then return end
    local duration = 0
    for _, effect in ipairs(effects or {}) do duration = math.max(duration, effect.duration or 0) end
    if duration < rule.interval then return end
    queueProc(state, proc.key, { kind = "dot", key = "set:legacy-of-karth:dot", amount = rule.amount,
        damageType = "disease", interval = rule.interval, duration = duration,
        weaponPowerScaling = true, isProc = true, procSource = "set" }, weight)
end
-- Search states share the equipment proc catalog until a skill adds a proc.
local function registerTriggeredProc(state, proc)
    if not proc or (state.procs and state.procs[proc.key]) then return end
    local procs, order = {}, {}
    for key, value in pairs(state.procs or {}) do procs[key] = value end
    for i, key in ipairs(state.procOrder or {}) do order[i] = key end
    procs[proc.key], order[#order + 1] = proc, proc.key
    table.sort(order)
    state.procs, state.procOrder = procs, order
end
local function triggerProcs(state, component, sourceId, event, amount, eventChance, modifiers)
    event = event or "damage"
    component = component or {}
    local enchantUsed = false
    for _, key in ipairs(state.procOrder or {}) do
        local proc = state.procs[key]
        local rule = proc.trigger or {}
        local class = component.damageClass or (component.kind == "dot" and "periodic" or "direct")
        local sourceBar = component.weaponSkill and component.castBar or state.bar
        local activeEffect = rule.activeEffect and state.effects[rule.activeEffect]
        local effectEligible = not rule.activeEffect or (activeEffect and activeEffect.expires > state.t)
        local barEligible = proc.activeBars and (rule.enchantment or rule.poison or proc.activeBars[state.bar]
            or (rule.persistWhileActive and activeEffect and activeEffect.expires > state.t))
        local enchantEligible = not rule.enchantment or (event == "damage" and not enchantUsed
            and component.weaponEnchantEligible ~= false and (component.lightAttack or component.weaponSkill)
            and proc.activeBars and proc.activeBars[sourceBar])
        local poisonEligible = not rule.poison or (event == "damage" and component.weaponEnchantEligible ~= false
            and (component.lightAttack or component.heavyAttack or component.weaponSkill)
            and proc.activeBars and proc.activeBars[sourceBar])
        local effects = proc.effectsByBar and proc.effectsByBar[sourceBar] or proc.effects
        -- A summoned unit's hits cannot be assumed to trigger wearer sets.
        local matches = (not proc.setId or not component.pet)
            and ((rule.event or "damage") == event or (rule.onSkillDamage and event == "damage")
            or (rule.criticalAny and (event == "damage" or event == "heal")))
            and (not rule.skillLineId or rule.skillLineId == component.skillLineId)
            and (not rule.onSkillDamage or not E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks).noUltimate)
            and (not proc.sulxanRule or state.sulxanPickup == true)
            and (not rule.damageType or rule.damageType == component.damageType)
            and (not rule.skillClass or rule.skillClass == component.skillClassName)
            and (not rule.classAbility or (component.classSkill and not component.lightAttack and not component.heavyAttack
                and not component.isProc and not component.pet))
            and (not rule.assaultSkill or component.assaultSkill)
            and (not rule.inCombat or state.inCombat)
            and (not rule.ultimateAbility or component.ultimateAbility)
            and (not rule.maxDistance or (state.target.distanceMeters and state.target.distanceMeters <= rule.maxDistance))
            and (not rule.battleSpirit or (modifiers and modifiers.battleSpirit))
            and (not rule.damageClass or rule.damageClass == class)
            and (not rule.abilityId or rule.abilityId == sourceId)
            and (not rule.lightAttack or component.lightAttack)
            and (not rule.martialMelee or component.martialMelee)
            and (not rule.weaponAttack or component.lightAttack or component.heavyAttack)
            and (not rule.weaponSkill or component.weaponSkill)
            and (not rule.weaponDamage or component.weaponSkill or component.lightAttack or component.heavyAttack)
            and (not rule.pool or rule.pool == component.pool)
            and (not rule.minAmount or (amount or 0) >= rule.minAmount)
            and (not rule.targetKind or rule.targetKind == state.target.kind) and enchantEligible and poisonEligible and effectEligible
        local damageOnly = #(effects or {}) > 0
        for _, effect in ipairs(effects or {}) do
            if effect.kind ~= "direct" and effect.kind ~= "dot"
                and not (proc.expectedHealing and (effect.kind == "heal" or effect.kind == "hot"))
                and not (proc.expectedResource and effect.kind == "resource") then damageOnly = false end
        end
        local hasBranches = state.procBranches and state.procBranches[key]
        if matches and barEligible and (hasBranches or (state.procCooldowns[key] or proc.readyAt or 0) <= state.t) then
            local chance = (eventChance or 1) * math.max(0, math.min(1, rule.chance or 1))
            if rule.critical and (event == "damage" or event == "heal") then
                local target = S.Copy(state.target)
                target.health = L.Health(target, state.t, state.targetDamage)
                local m = modifiers or E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
                local crit = component.kind == "heal" and D.HealCritChance(component, state.stats, m)
                    or D.CritChance(component, state.stats, target, m)
                chance = chance * crit
            elseif rule.critical then
                chance = 0
            end
            if rule.weaponCritChance then
                local m = modifiers or E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
                chance = chance * D.CritChance({ damageType = "physical" }, state.stats, nil, m)
            end
            if proc.staticReverberation then
                local r = proc.staticReverberation
                local health = L.Health(state.target, state.t, state.targetDamage)
                local pets = state.permanentPetCount or (state.permanentPetActive and 1 or 0)
                chance = chance * math.min(1, (r.base + (1 - S.Clamp(health, 0, 1)) * r.missingMultiplier) / (1 + math.max(0, pets)))
            end
            local expectedResource = proc.expectedResource and #(effects or {}) == 1 and effects[1].kind == "resource"
            if not state.randomState and (damageOnly or expectedResource) and (chance < 1 or hasBranches) then
                local weight = expectedProc(state, key, proc, chance)
                if weight > 0 then
                    if rule.enchantment then enchantUsed = true end
                    for _, effect in ipairs(effects or {}) do
                        queueProc(state, key, effect, weight, amount)
                    end
                    if rule.poison then queuePoisonSet(state, effects, weight) end
                end
                matches = false
            elseif state.randomState then
                chance = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0
            end
            if matches and chance < 1 then
                local cumulative = 1 - (1 - (state.procProbability[key] or 0)) * (1 - chance)
                state.procProbability[key] = cumulative
                matches = cumulative >= (state.procConfidence or 0.8)
            end
        end
        if matches and not hasBranches and barEligible
            and (state.procCooldowns[key] or proc.readyAt or 0) <= state.t then
            if rule.enchantment then enchantUsed = true end
            state.procProbability[key] = nil
            state.procCooldowns[key] = state.t + proc.cooldown
            if proc.bountifulHarvest then CombatCuePassives.ApplyBountifulHarvest(state, proc.bountifulHarvest) end
            if proc.shareTheSpoils then CombatCuePassives.ApplyShareTheSpoils(state, proc.shareTheSpoils) end
            if proc.pillagerRule then CombatCueBonuses.ProjectPillager(state, amount, proc.pillagerRule) end
            if proc.onTriggerMechanic then M.Apply(state.stacks, { proc.onTriggerMechanic }, state.t) end
            for _, component in ipairs(effects or {}) do
                queueProc(state, key, component, 1, amount)
            end
            if rule.poison then queuePoisonSet(state, effects, 1) end
        end
    end
end
local function scionStats(base, bonus)
    local result = {}
    for key, value in pairs(base or {}) do result[key] = value end
    for _, field in ipairs({ "maxHealth", "maxMagicka", "maxStamina" }) do
        result[field] = (result[field] or 0) + bonus
    end
    return result
end
local function transformedStats(base, bonus)
    local result = {}
    for key, value in pairs(base or {}) do result[key] = value end
    result.maxHealth = (result.maxHealth or 0) + bonus
    return result
end
-- Maximum-resource buffs change capacity without granting a free resource return.
local function syncMaxResources(state)
    if not state.stats or not state.hasMaxResourceBonus then return end
    local modifiers = E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
    local bonus = modifiers.maxResourceBonus or 0
    for key, field in pairs({ health = "maxHealth", magicka = "maxMagicka", stamina = "maxStamina" }) do
        local pool, base = state.pools[key], state.stats[field]
        if pool and base and base > 0 then
            pool.max = base * CombatCueDamage.ResourceRatio(state.stats, bonus, key, modifiers.maxHealthBonus, key == "magicka" and modifiers.maxMagickaBonus or key == "stamina" and modifiers.maxStaminaBonus or 0)
            pool.current = math.min(pool.current, pool.max)
        end
    end
end
local applyEvent, applyHemorrhaging, applyStatus
-- Crux rewards require an actual increase in stacks, including on-hit and
-- reactive generation. A capped stack refresh earns no resource return.
local function rewardCrux(state, before, after)
    if not state.cruxResourceRestore or after <= before then return end
    for _, pool in ipairs({ "magicka", "stamina" }) do
        applyEvent(state, { kind = "resource", pool = pool, amount = state.cruxResourceRestore * (after - before) },
            1, nil, "passive:hideous-clarity")
    end
end
local function rewardCruxConsumption(state, before, after)
    local rule = state.implacableOutcome
    if not rule or after >= before or state.t + 0.00001 < rule.readyAt then return end
    rule.readyAt = state.t + rule.cooldown
    applyEvent(state, { kind = "resource", pool = "ultimate", amount = rule.amount }, 1, nil, "passive:implacable-outcome")
    local fate = state.fateRealigned
    if fate and rule.amount == 4 and state.t + 0.00001 >= fate.readyAt then
        fate.readyAt = state.t + fate.cooldown
        local crux = M.Count(state.stacks, "name:crux", state.t)
        M.Apply(state.stacks, { { key = "name:crux", generate = 3, cap = 3, duration = 30 } }, state.t)
        rewardCrux(state, crux, M.Count(state.stacks, "name:crux", state.t))
        applyEvent(state, { kind = "buff", key = "passive:fate-realigned", duration = fate.duration,
            powerBonus = fate.power }, 1, nil, "passive:fate-realigned")
    end
end
local function applyMechanics(state, changes, time)
    if not state.cruxResourceRestore and not state.implacableOutcome then return M.Apply(state.stacks, changes, time) end
    for _, change in ipairs(changes or {}) do
        local before = change.key == "name:crux" and M.Count(state.stacks, change.key, time) or 0
        M.Apply(state.stacks, { change }, time)
        if change.key == "name:crux" and (change.generate or 0) > 0 then
            rewardCrux(state, before, M.Count(state.stacks, change.key, time))
        end
        if change.key == "name:crux" and (change.consumeAll or (change.consume or 0) > 0) then
            rewardCruxConsumption(state, before, M.Count(state.stacks, change.key, time))
        end
    end
end
local function applyHealBuffs(state, effects, buffs, time, healthFraction, player)
    for _, rule in ipairs(buffs or {}) do
        local buff = (not rule.below or healthFraction < rule.below) and E.NamedBuff(rule.name, rule.duration)
        if buff then
            local duration = CombatCueBonuses.ExtendedDuration(state, buff, rule.duration)
            local expires = math.max(time + duration, (effects[buff.key] or {}).expires or 0)
            buff.expires, buff.appliedAt, buff.projected = expires, time, true
            effects[buff.key] = buff
        elseif (not rule.below or healthFraction < rule.below) and (rule.name == "minor heroism" or rule.name == "major heroism") then
            local hero = CombatCueDefinitions.Heroism(rule.name, rule.duration)
            local prior = effects[hero.key]
            local duration = CombatCueBonuses.ExtendedDuration(state, hero, rule.duration)
            local expires = math.max(time + duration, prior and prior.expires or 0)
            effects[hero.key] = { expires = expires, trackName = rule.name, namedBuff = true, projected = true,
                nextTick = player and (prior and prior.nextTick and prior.nextTick > time and prior.nextTick or time + hero.interval) or nil,
                interval = hero.interval, component = player and hero or nil, multiplier = 1 }
        end
    end
end
local function inkScribeHeal(state, amount)
    local plan = state.inkScribe
    if not plan or not state.inCombat or amount <= 0 then return end
    local total = plan.progress + amount
    local triggers = math.floor(total / plan.rule.threshold)
    plan.progress = total % plan.rule.threshold
    if triggers < 1 then return end
    local before = M.Count(state.stacks, "name:crux", state.t)
    M.Apply(state.stacks, { { key = "name:crux", generate = math.min(3, triggers), cap = 3, duration = 30 } }, state.t)
    rewardCrux(state, before, M.Count(state.stacks, "name:crux", state.t))
    local buffs = { { name = "major force", duration = plan.rule.duration } }
    applyHealBuffs(state, state.effects, buffs, state.t, 1, true)
    for _, ally in ipairs(state.groupPools or {}) do
        if not ally.projectedDead and ally.current > 0 then
            ally.effects = ally.effects or {}
            applyHealBuffs(state, ally.effects, buffs, state.t, 1, false)
        end
    end
end
local function triggerLowHeal(state, component, sourceId, healthFraction, effective)
    local growth = state.procs and state.procs["passive:accelerated-growth"]
    if growth and not component.isProc and effective > 0 and healthFraction < growth.trigger.threshold then
        triggerProcs(state, component, sourceId, "low-heal")
    end
end
local function syncAllyToughness(ally, time)
    local effect = (ally.effects or {})["minor-toughness"]
    if not ally.toughnessBase then
        local bonus = effect and effect.expires > time and effect.maxHealthBonus or 0
        ally.toughnessBase = ally.max / (1 + bonus)
    end
    local bonus = effect and effect.expires > time and effect.maxHealthBonus or 0
    ally.max = ally.toughnessBase * (1 + bonus)
    ally.current = math.min(ally.current, ally.max)
end
local function maturation(state, component, ally)
    local duration = state.stats.maturationDuration
    if not duration or component.isProc then return end
    if ally then
        ally.effects = ally.effects or {}
        syncAllyToughness(ally, state.t)
        applyHealBuffs(state, ally.effects, { { name = "minor toughness", duration = duration } }, state.t, 1, false)
        syncAllyToughness(ally, state.t)
        state.pending[#state.pending + 1] = { time = ally.effects["minor-toughness"].expires,
            component = { kind = "groupToughnessExpire", index = ally.index } }
    else
        applyEvent(state, E.NamedBuff("minor toughness", duration), 1, "minor-toughness", "passive:maturation")
    end
end
local function applyHealingArmor(effects, rule, healed, time)
    if not rule or healed <= 0 then return end
    effects["skill:resistant-flesh:armor"] = { expires = time + rule.duration,
        armorBonus = healed * rule.fraction, projected = true }
end
local function applyAmount(state, component, multiplier, sourceId)
    if state.target.noTarget and component.kind ~= "heal" and component.kind ~= "shield" then return end
    if state.dead then return end
    local mineLock = component.mineHit and state.effects["skill:daedric-mine:lockout"]
    if mineLock and mineLock.expires > state.t + 0.00001 then return end
    if component.linkedDamageKey then
        local linked = state.effects[component.linkedDamageKey]
        if type(linked) ~= "table" or not CombatCueState.Finite(linked.lastDamageTick)
            or math.abs(linked.lastDamageTick - state.t) > 0.00001 then return end
    end
    local c = S.Copy(component)
    if c.targetCountBonus then
        local count = math.max(1, math.min(c.targetCountBonusCap or 8, (state.areaCounts and state.areaCounts[sourceId]) or 1))
        local factor = 1 + count * c.targetCountBonus
        c.amount = (c.amount or 0) * factor
        if c.scaling then
            c.scaling = S.Copy(c.scaling)
            for key, value in pairs(c.scaling) do c.scaling[key] = value * factor end
        end
    end
    if (c.missingHealthDamageBonus or c.playerCritThreshold) and state.pools.health and state.pools.health.max > 0 then
        c.playerHealth = state.pools.health.current / state.pools.health.max
        if c.playerCritThreshold and c.playerHealth < c.playerCritThreshold then c.critChance = 1 end
    end
    if c.playerHealthBonus and state.pools.health and state.pools.health.max > 0 then
        c.playerHealth = state.pools.health.current / state.pools.health.max
    end
    c.amount = (c.amount or 0) * (multiplier or 1)
    c.flatDamageWeight = multiplier or 1
    if c.scaling then
        c.scaling = S.Copy(c.scaling)
        for key, value in pairs(c.scaling) do c.scaling[key] = value * (multiplier or 1) end
    end
    local target = S.Copy(state.target)
    target.bastionShieldChance = CombatCueBonuses.TargetShieldChance(target.shieldEvidenceFor, state.t - (state.shieldEvidenceStart or 0))
    target.health = L.Health(state.target, state.t, state.targetDamage)
    target.pvpTime = state.t
    target.offBalance = (state.offBalanceUntil or 0) > state.t
    if c.kind ~= "heal" and c.kind ~= "shield" and L.Expired(state.target, state.t, state.targetDamage) then return end
    local landing = S.Clamp(c.landingChance or 1, 0, 1)
    if state.randomState and landing < 1 then
        if not CombatCueProbability.Roll(state.randomState, landing) then return end
        landing = 1
    end
    if landing <= 0 then return end
    if c.guaranteedCritWindow and state.t >= (state.surpriseReadyAt or 0) then c.critChance = 1 end
    local disguise = state.effects["skill:shadowy-disguise:crit"]
    local useDisguise = disguise and disguise.expires > state.t and disguise.guaranteedDirectCrit
        and c.kind == "direct" and (c.damageClass or "direct") == "direct"
        and not c.isProc and not c.statusEffect and c.canCrit ~= false
    if useDisguise then c.critChance = 1 end
    if c.blockHealBonus and (c.kind == "heal" or c.kind == "hot")
        and CombatCueMitigation.BlockWindow(state, state.t, state.t + 0.001) > 0 then
        c.amount = c.amount * (1 + c.blockHealBonus)
    end
    local modifiers = E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
    if c.requiresStatus == "fire" then
        local chance = modifiers.burningChance or 0
        if state.randomState then chance = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0 end
        landing = landing * chance
        if landing <= 0 then return end
    end
    modifiers.dismemberActive = (state.graveLordUntil or 0) > state.t
    if c.kind == "heal" and (state.stats.curativeCurse or 0) > 0
        and CombatCueCleanse.Count(state.negativeEffects, state.t) > 0 then
        modifiers.curativeCurse = state.stats.curativeCurse
    end
    local healthPool = state.pools.health
    if c.kind == "heal" and healthPool and healthPool.max > 0 then
        modifiers.healTargetHealth = healthPool.current / healthPool.max
    end
    local groupHeal = c.kind == "heal" and (c.targetMode == "group" or c.targetMode == "lowest") and S.Copy(c) or nil
    -- A sampled critical is shared by damage and critical-triggered procs.
    if state.randomState and c.canCrit ~= false and c.kind ~= "shield" then
        local chance = c.kind == "heal" and D.HealCritChance(c, state.stats, modifiers)
            or D.CritChance(c, state.stats, target, modifiers)
        local critical = CombatCueProbability.Roll(state.randomState, chance)
        c.canCrit, c.critChance = critical, critical and 1 or 0
    end
    local value = (c.reflected and c.amount or D.Amount(c, c.snapshotStats or state.stats, target, modifiers)) * landing
    if c.kind == "heal" or c.kind == "shield" then
        local pool, effectiveTotal, healCritChance = state.pools.health, 0, 0
        local refund, refundEligible = c.refundOnHeal, false
        local lowUltimate = false
        local selfSelected, selectedAllies = true, nil
        if c.kind == "heal" and c.targetMode == "lowest" then
            local candidates = {}
            local locked = c.healTargetKey and state.healTargets and state.healTargets[c.healTargetKey]
            local fixed = c.useHealTarget and locked and locked.expires > state.t and locked.index or nil
            local fixedSet = c.useHealTarget and c.healTargetSet and locked and locked.expires > state.t and locked.indices or nil
            local function eligible(index)
                if not c.useHealTarget then return true end
                if c.healTargetSet then return fixedSet and fixedSet[index] == true end
                return fixed ~= nil and fixed == index
            end
            if pool and pool.max > 0 and (pool.current < pool.max or state.inkScribe or (state.stats.maturationDuration and not c.isProc)) and not state.dead and not c.excludeSelf
                and (not c.excludePreviousHeal or state.lastHealRecipient ~= -1) and eligible(-1) then
                candidates[#candidates + 1] = { pool = pool, self = true, index = -1 }
            end
            for _, ally in ipairs(state.groupPools or {}) do
                if not ally.projectedDead and ally.max > 0 and (ally.current < ally.max or state.inkScribe or (state.stats.maturationDuration and not c.isProc)) and S.GroupCoverage(ally, c) > 0
                    and (not c.excludePreviousHeal or state.lastHealRecipient ~= (ally.index or 0))
                    and eligible(ally.index or 0) then
                    candidates[#candidates + 1] = { pool = ally, index = ally.index or 0 }
                end
            end
            table.sort(candidates, function(a, b)
                local ah, bh = a.pool.current / a.pool.max, b.pool.current / b.pool.max
                if ah == bh then return a.index < b.index end
                return ah < bh
            end)
            selfSelected, selectedAllies = false, {}
            if c.healTargetSet and not c.useHealTarget and c.healTargetKey and state.healTargets then
                state.healTargets[c.healTargetKey] = nil
            end
            local selectedSet = {}
            for i = 1, math.min(#candidates, math.max(1, math.floor(c.groupLimit or 1))) do
                local candidate = candidates[i]
                state.lastHealRecipient = candidate.index
                if c.healTargetKey and not c.useHealTarget then
                    state.healTargets = state.healTargets or {}
                    for key, row in pairs(state.healTargets) do if row.expires <= state.t then state.healTargets[key] = nil end end
                    local count = 0
                    for _ in pairs(state.healTargets) do count = count + 1 end
                    if state.healTargets[c.healTargetKey] or count < 16 then
                        if c.healTargetSet then
                            selectedSet[candidate.index] = true
                            state.healTargets[c.healTargetKey] = { indices = selectedSet, expires = state.t + c.healTargetDuration }
                        else
                            state.healTargets[c.healTargetKey] = { index = candidate.index, expires = state.t + c.healTargetDuration }
                        end
                    end
                end
                if candidate.self then selfSelected = true else selectedAllies[#selectedAllies + 1] = candidate.pool end
            end
        end
        if pool and not state.dead and selfSelected and (c.targetMode ~= "group" or c.selfHeal ~= false) then
            local received = math.max(0, modifiers.receivedMultiplier + (state.stats.armorHealingReceived or 0)
                + (state.stats.slottedHealingReceived or 0) + (c.kind == "heal" and (state.stats.setHealingReceived or 0) or 0)
                + ((state.stats.champion or {}).healingReceived or 0)
                - (c.kind == "heal" and (modifiers.draugrkinHealingPenalty or 0)
                    * (state.target.kind == "player" and 0.5 or 1) or 0))
            local before = pool.current
            if c.kind == "heal" then inkScribeHeal(state, value * received * (1 + (c.selfHealBonus or 0)) * S.Clamp(c.selfCoverage or 1, 0, 1)) end
            if c.kind == "heal" and not c.isProc and value * received > math.max(0, pool.max - before)
                and (c.selfCoverage or 1) > 0 then
                triggerProcs(state, c, sourceId, "overheal", value * received - math.max(0, pool.max - before))
            end
            local effective = math.min(value * received * (1 + (c.selfHealBonus or 0)), math.max(0, pool.max - pool.current))
                * S.Clamp(c.selfCoverage or 1, 0, 1)
            if effective > 0 and c.kind == "heal" then
                local chance = D.HealCritChance(c, state.stats, modifiers)
                healCritChance = 1 - (1 - healCritChance) * (1 - chance)
            end
            if c.lowHealUltimate and pool.max > 0 and before / pool.max < c.lowHealThreshold and effective > 0 then lowUltimate = true end
            if refund and pool.max > 0 and before / pool.max < refund.threshold and effective > 0 then refundEligible = true end
            state.healing = state.healing + effective
            effectiveTotal = effectiveTotal + effective
            pool.current = pool.current + effective
            if c.bondWithNature and value > 0 then
                local power = CombatCuePassives.BondPower(state)
                if power then applyEvent(state, power, 1, nil, "passive:glacial-obstinance") end
            end
            if c.kind == "heal" and pool.max > 0 then
                if c.kind == "heal" then CombatCuePassives.VeilHeal(state, c, -1, before / pool.max, effective) end
            triggerLowHeal(state, c, sourceId, before / pool.max, effective)
                if value > 0 and (c.selfCoverage or 1) > 0 then maturation(state, c) end
            end
            if (effective > 0 or (c.buffOnContact and value > 0)) and c.onHealBuffs then applyHealBuffs(state, state.effects, c.onHealBuffs, state.t, before / pool.max, true) end
            if c.onSelfHealBuffs and value > 0 then applyHealBuffs(state, state.effects, c.onSelfHealBuffs, state.t, before / pool.max, true) end
            if c.onHealArmor then applyHealingArmor(state.effects, c.onHealArmor, effective, state.t) end
        end
        if c.kind == "heal" and (c.targetMode == "group" or c.targetMode == "lowest") then
            local allies = selectedAllies or {}
            if not selectedAllies then
                local gift = state.procs and state.procs["passive:natures-gift"]
                local giftEligible = gift and gift.trigger and gift.trigger.skillLineId == c.skillLineId and not c.isProc
                for _, ally in ipairs(state.groupPools or {}) do
                    if not ally.projectedDead and ally.max > 0 and S.GroupCoverage(ally, c) > 0
                        and (not c.fixedGroupIndex or ally.index == c.fixedGroupIndex)
                        and (ally.current < ally.max or c.buffOnContact or giftEligible or state.inkScribe or (state.stats.maturationDuration and not c.isProc)) then allies[#allies + 1] = ally end
                end
            end
            table.sort(allies, function(a, b)
                if a.current / a.max == b.current / b.max then return (a.index or 0) < (b.index or 0) end
                return a.current / a.max < b.current / b.max
            end)
            -- Group support range does not establish the skill's radius or line of sight.
            for i = 1, math.min(#allies, math.max(0, math.floor(c.groupLimit or 1))) do
                local ally = allies[i]
                local coverage = S.GroupCoverage(ally, c)
                local before = ally.current
                local received = E.Modifiers(ally.effects or {}, state.t).receivedMultiplier
                local restoration = (state.stats.staffBonus or {}).restorationExpert
                local bonus = restoration and ally.current / ally.max < restoration.threshold and restoration.bonus or 0
                local groupModifiers = S.Copy(modifiers)
                groupModifiers.healTargetHealth = ally.current / ally.max
                local allyHeal = S.Copy(groupHeal)
                if state.randomState and allyHeal.canCrit ~= false then
                    local critical = CombatCueProbability.Roll(state.randomState, D.HealCritChance(allyHeal, state.stats, groupModifiers))
                    allyHeal.canCrit, allyHeal.critChance = critical, critical and 1 or 0
                end
                local allyValue = D.Amount(allyHeal, allyHeal.snapshotStats or state.stats, target, groupModifiers) * landing
                local nearbyBonus = (c.allyHealingBonus or 0) * (c.allyNearFraction or 0)
                local rawHeal = allyValue * received * (1 + bonus) * (1 + nearbyBonus)
                inkScribeHeal(state, rawHeal * coverage)
                if not c.isProc and rawHeal > ally.max - ally.current and coverage > 0 then
                    triggerProcs(state, c, sourceId, "overheal", rawHeal - (ally.max - ally.current), coverage, groupModifiers)
                end
                local effective = math.min(allyValue * received * (1 + bonus) * (1 + nearbyBonus), ally.max - ally.current) * coverage
                if effective > 0 then
                    local chance = D.HealCritChance(allyHeal, state.stats, groupModifiers)
                    healCritChance = 1 - (1 - healCritChance) * (1 - chance)
                end
                if c.lowHealUltimate and before / ally.max < c.lowHealThreshold and effective > 0 then lowUltimate = true end
                if refund and before / ally.max < refund.threshold and effective > 0 then refundEligible = true end
                CombatCuePassives.VeilHeal(state, c, ally.index, before / ally.max, effective)
                CombatCuePassives.LightWeaverAllyHeal(state, c, ally, before, effective, coverage)
                ally.current = ally.current + effective
                triggerLowHeal(state, c, sourceId, before / ally.max, effective)
                if allyValue > 0 and coverage > 0 then maturation(state, c, ally) end
                if (effective > 0 or (c.buffOnContact and allyValue > 0 and coverage > 0)) and c.onHealBuffs then
                    ally.effects = ally.effects or {}
                    applyHealBuffs(state, ally.effects, c.onHealBuffs, state.t, before / ally.max, false)
                end
                if effective > 0 and c.onHealArmor then
                    ally.effects = ally.effects or {}
                    applyHealingArmor(ally.effects, c.onHealArmor, effective, state.t)
                end
                state.healing = state.healing + effective
                effectiveTotal = effectiveTotal + effective
                state.contributions.groupHealing = (state.contributions.groupHealing or 0) + effective
            end
        end
        if lowUltimate and state.pools.ultimate then
            local ultimate = state.pools.ultimate
            ultimate.current = math.min(ultimate.max, ultimate.current + c.lowHealUltimate)
        end
        if refundEligible and refund.amount and refund.amount > 0 then
            state.effects[refund.key] = { expires = state.t + refund.duration, nextTick = state.t + refund.interval,
                interval = refund.interval, component = { kind = "resource", pool = refund.pool, amount = refund.amount },
                multiplier = 1, sourceId = sourceId }
        end
        if c.kind == "heal" and not c.isProc and effectiveTotal > 0 then
            -- A group heal can crit independently on multiple recipients.
            local trigger = S.Copy(c)
            trigger.canCrit, trigger.critChance = true, healCritChance
            triggerProcs(state, trigger, sourceId, "heal", effectiveTotal, nil, modifiers)
        end
        if c.kind == "heal" then
            state.uncertainHealing = (state.uncertainHealing or 0) + effectiveTotal * S.Clamp(c.uncertainty or 0, 0, 1)
        end
        if c.kind == "heal" then recordContribution(state, c, sourceId, "healing", effectiveTotal) end
    else
        local count = c.targetMode == "area" and state.areaCounts and state.areaCounts[sourceId] or 1
        count = math.max(1, math.min(8, c.maxTargets or 8, count or 1))
        if c.secondaryOnly and count <= (c.secondaryOrdinal or 1) then return end
        local primary = c.secondaryOnly and 0 or value * (c.primaryMultiplier or 1)
        if primary > 0 and state.effects["passive:landslide"] and CombatCuePassives then
            local landslide = state.effects["passive:landslide"].landslide
            CombatCuePassives.LandslideHit(landslide, state.t)
            if c.landslideExtra then CombatCuePassives.LandslideHit(landslide, state.t, true) end
        end
        if useDisguise and primary > 0 then state.effects["skill:shadowy-disguise:crit"] = nil end
        -- A damage skill remains usable when control is unknown or immune.
        -- Credit a single control window only for an explicitly susceptible target.
        if c.controlDuration and primary > 0 and state.target.controlImmune == false and not state.controlUsed
            and (state.controlValue or 0) > 0 then
            local remaining = state.target.maxHealth and state.target.maxHealth > 0
                and math.max(0, target.health * state.target.maxHealth - primary) or nil
            local duration = math.max(0, math.min(c.controlDuration, state.horizon - state.t,
                (state.target.lifetime or math.huge) - state.t))
            if remaining == 0 then duration = 0 end
            local externalRate = state.target.externalRate or 0
            if remaining and externalRate > 0 then duration = math.min(duration, remaining / externalRate) end
            if duration > 0 then
                state.controlUsed, state.controlUntil = true, state.t + c.controlDuration
                local expected = duration * landing * (c.hitProbability or 1)
                state.utility = state.utility + expected * state.controlValue
                state.contributions.control = (state.contributions.control or 0) + expected
            end
        end
        if state.target.maxHealth and state.target.maxHealth > 0 then
            primary = math.min(primary, target.health * state.target.maxHealth)
            state.targetDamage = state.targetDamage + primary
        end
        if c.guaranteedCritWindow and primary > 0 and state.t >= (state.surpriseReadyAt or 0) then
            state.surpriseReadyAt = state.t + c.guaranteedCritWindow
        end
        local targetTrigger = state.effects["skill:quick-siphon:trigger"]
        if primary > 0 and targetTrigger and targetTrigger.expires > state.t and targetTrigger.onTargetHitBuff then
            local rule = targetTrigger.onTargetHitBuff
            local buff = E.NamedBuff(rule.name, rule.duration)
            if buff then applyEvent(state, buff, 1, buff.key, targetTrigger.sourceId) end
        end
        if c.onHitFury and primary > 0 then
            local rule = c.onHitFury
            state.effects["skill:fury:mark"] = { expires = state.t + rule.window, target = true,
                furyMark = { threshold = rule.threshold, explosion = rule.explosion, sourceId = sourceId, multiplier = landing } }
            if rule.refund then
                state.effects["skill:fury:refund"] = { expires = state.t + rule.refundWindow, target = true,
                    sourceId = sourceId, component = { onTargetDeath = { magicka = rule.refund } } }
            end
        end
        local dealt, known, liveSecondary = primary, 0, 0
        local secondaryComponent = c
        if c.secondaryAmount then
            secondaryComponent = S.Copy(c)
            secondaryComponent.amount, secondaryComponent.secondaryAmount = c.secondaryAmount, nil
        end
        -- Selected-target debuffs cannot be assumed on other enemies.
        local secondaryModifiers = modifiers
        if c.targetMode == "area" and count > 1 then
            secondaryModifiers = E.OtherTargetModifiers(state.effects, state.t, state.pools, state.bar)
            secondaryModifiers.dismemberActive = modifiers.dismemberActive
            for observed in secondaryRows(state, sourceId, c.maxTargets) do
                known = known + 1
                if not c.secondaryOrdinal or known == c.secondaryOrdinal then
                    local secondary = S.Copy(observed)
                    secondary.pvpForecast, secondary.pvpTime = state.target.pvpForecast, state.t
                    secondary.pvpDefenses = nil
                    secondary.offBalance = false
                    local previous = state.secondaryDamage[secondary.id] or 0
                    secondary.health = L.Health(observed, state.t, previous)
                    if secondary.health > 0 then
                        liveSecondary = liveSecondary + 1
                        local targetModifiers = secondaryModifiers
                        local projected = state.secondaryEffects[secondary.id]
                        if (observed.debuffs and next(observed.debuffs)) or (projected and next(projected)) then
                            targetModifiers = E.OtherTargetModifiers(state.effects, state.t, state.pools, state.bar,
                                observed.debuffs, projected)
                            targetModifiers.dismemberActive = modifiers.dismemberActive
                        end
                        local amount = D.Amount(secondaryComponent, c.snapshotStats or state.stats, secondary, targetModifiers) * landing
                        amount = math.min(amount, secondary.health * secondary.maxHealth)
                        state.secondaryDamage[secondary.id] = previous + amount
                        dealt = dealt + amount
                        if c.onHitDebuff and amount > 0 then
                            local effects = secondaryStore(state, secondary.id)
                            if effects then E.TriggeredDebuff(effects, c.onHitDebuff.name,
                                CombatCuePassives.VeilDuration(state, c.onHitDebuff.name, c.onHitDebuff.duration),
                                landing * (c.hitProbability or 1), state.t) end
                        end
                    end
                end
            end
        end
        -- Units without observed vitals use the primary target's modeled value.
        local assumedSecondary = S.Copy(target)
        assumedSecondary.offBalance, assumedSecondary.pvpDefenses = false, nil
        local secondaryValue = count > 1 and D.Amount(secondaryComponent, c.snapshotStats or state.stats,
            assumedSecondary, secondaryModifiers) * landing or value
        local unobserved = count - 1 - known
        if c.secondaryOrdinal then unobserved = known < c.secondaryOrdinal and count > c.secondaryOrdinal and 1 or 0 end
        dealt = dealt + secondaryValue * unobserved
        state.damage = state.damage + dealt
        if dealt > 0 and sourceId == "passive:burning-light" and state.judgmentsBrand then
            local rule = state.judgmentsBrand
            state.effects["passive:judgments-brand"] = { expires = state.t + rule.duration, templarFlatDamage = rule.amount }
        end
        if dealt > 0 and state.procs and state.procs["set:elemental-succession"] then
            CombatCueBonuses.ProjectElementalSuccession(state, c, (c.hitProbability or 1) * landing)
        end
        if c.createsCorpse and primary > 0 then
            if c.venomCorpse then CombatCueCorpses.ProjectVenomCorpse(state)
            elseif state.corpseForecast then CombatCueCorpses.Add(state.corpseExpiries, state.t + c.createsCorpse) end
        end
        if dealt > 0 and c.damageClass == "periodic" and c.castBar then
            CombatCueBonuses.ProjectSpectralCloak(state, c.castBar, sourceId, landing * (c.hitProbability or 1))
        end
        if (modifiers.targetPowerBonus or 0) > 0 and c.powerScaling ~= false and primary > 0 then
            local captured = c.offenseSnapshot
            local stats = captured and captured.stats or c.snapshotStats or state.stats
            local powerModifiers = captured and captured.modifiers or modifiers
            local base = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
                + math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
                + (powerModifiers.powerBonus or 0) - (stats.baselinePowerBonus or 0)
            local bonus = primary * modifiers.targetPowerBonus / math.max(1, base + modifiers.targetPowerBonus)
            state.contributions.spellStrategist = (state.contributions.spellStrategist or 0) + bonus
            state.contributions.set = (state.contributions.set or 0) + bonus
        end
        if (modifiers.zenBonus or 0) > 0 then
            local bonus = primary * modifiers.zenBonus / (1 + modifiers.zenBonus)
            state.contributions.zenDamage = (state.contributions.zenDamage or 0) + bonus
            state.contributions.set = (state.contributions.set or 0) + bonus
        end
        -- Stored damage belongs to the tracked target and the active mark only.
        -- The burst itself is removed from pending before it resolves.
        if primary > 0 and not c.pet then
            for _, event in ipairs(state.pending or {}) do
                if event.component and event.component.storedBurst and event.time > state.t then
                    event.storedDamage = (event.storedDamage or 0) + primary
                end
            end
        end
        state.uncertainDamage = (state.uncertainDamage or 0) + dealt * S.Clamp(c.uncertainty or 0, 0, 1)
        recordContribution(state, c, sourceId, "damage", dealt)
        if c.onslaughtPercent and primary > 0 then
            local effect = CombatCuePatch51.OnslaughtEffect(state, c.onslaughtPercent, c.onslaughtDuration, state.t)
            if effect then state.effects["skill:onslaught:grant"] = effect end
        end
        if c.berserkerDuration and primary > 0 then
            local effect = CombatCuePatch51.BerserkerEffect(state, c.berserkerDuration, state.t)
            if effect then state.effects["skill:berserker-strike:resistance"] = effect end
        end
        if c.mineHit and primary > 0 then
            state.effects["skill:daedric-mine:lockout"] = { expires = state.t + 2, target = true, projected = true }
        end
        if c.heatShock and dealt > 0 then CombatCuePatch51.HeatHit(state, c.heatShock, state.t) end
        if c.onHitDebuff and dealt > 0 then
            E.TriggeredDebuff(state.effects, c.onHitDebuff.name,
                CombatCuePassives.VeilDuration(state, c.onHitDebuff.name, c.onHitDebuff.duration),
                landing * (c.hitProbability or 1), state.t)
        end
        if dealt > 0 and (c.onHitEffect or c.onHitMechanic or c.onHitGrants or c.onHitResources or c.onHitHeal) then
            local chance = landing * (c.hitProbability or 1)
            if state.randomState and chance < 1 then
                chance = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0
            end
            if chance > 0 and c.onHitEffect then
                local effect = S.Copy(c.onHitEffect)
                if effect.damageMultiplier then effect.damageMultiplier = 1 + (effect.damageMultiplier - 1) * chance end
                applyEvent(state, effect, 1, effect.key, sourceId)
            end
            if chance > 0 and c.onHitGrants then
                for _, definition in ipairs(c.onHitGrants) do
                    local grant = S.Copy(definition)
                    if grant.kind == "buff" then
                        local active = state.effects[grant.key]
                        if chance < 1 then
                            grant.critBonus = grant.critBonus and grant.critBonus * chance or nil
                            grant.namedBuff = false
                        end
                        if not active or active.expires <= state.t or chance >= 1 then
                            applyEvent(state, grant, 1, grant.key, sourceId)
                        end
                    else
                        applyEvent(state, grant, chance, grant.key, sourceId)
                    end
                end
            end
        if chance > 0 and c.onHitResources then
            for _, resource in ipairs(c.onHitResources) do
                local grant = S.Copy(resource)
                grant.amount = grant.amount * chance
                applyEvent(state, grant, 1, "hit-resource", sourceId)
            end
        end
        if chance > 0 and c.onHitMechanic then
                local rule = c.onHitMechanic
                local before = M.Count(state.stacks, rule.key, state.t)
            if not rule.onlyIfEmpty or before == 0 then
                local attempts = rule.perTarget and count or 1
                for _ = 1, attempts do
                    M.GenerateChance(state.stacks, rule.key, chance, rule.cap, state.t, state.procConfidence or 0.8)
                end
                state.stacks[rule.key].expires = state.t + (rule.duration or 30)
                if rule.key == "name:crux" then rewardCrux(state, before, M.Count(state.stacks, rule.key, state.t)) end
            end
                if c.onHitCruxPassive and M.Count(state.stacks, rule.key, state.t) > before then
                    applyEvent(state, c.onHitCruxPassive, 1, "fated-fortune", sourceId)
                end
            end
        end
        if dealt > 0 and c.onOffBalancePower
            and landing * (c.hitProbability or 1) >= (state.procConfidence or 0.8) then
            local rule = c.onOffBalancePower
            state.effects["skill:screaming-cliff-racer:power"] = { expires = state.t + rule.duration, projected = true,
                powerBonus = rule.base * ((state.offBalanceUntil or 0) > state.t and rule.multiplier or 1) }
        end
        if c.channelHitProc and dealt > 0 and (state.procCooldowns[c.channelHitProc.key] or 0) <= state.t + 0.00001 then
            local rule = c.channelHitProc
            state.procCooldowns[rule.key] = state.t + rule.cooldown
            applyAmount(state, { kind = "heal", amount = rule.heal, powerScaling = false,
                healthScaleBaseline = c.healthScaleBaseline }, 1, sourceId)
            M.Apply(state.stacks, { { key = "name:blood hunger", generate = 1, cap = 4 } }, state.t)
        end
        if c.healFlatOnHit and dealt > 0 then
            local extra = math.min(c.healAdditionalCap or 0, math.max(0, count - 1 - known + liveSecondary))
            local heal = c.healFlatOnHit + (c.healPerAdditionalTarget or 0) * extra
            local healing = { kind = "heal", amount = heal * landing, uncertainty = c.uncertainty,
                healthScaleBaseline = c.healthScaleBaseline, barScaling = c.healOnHitBarScaling and c.barScaling }
            if c.healHealthScaling then healing.powerScaling = false end
            applyAmount(state, healing, 1, sourceId)
        end
        if c.onHitUltimatePerTarget and dealt > 0 then
            local hits = (primary > 0 and 1 or 0) + liveSecondary + math.max(0, count - 1 - known)
            local pool = state.pools.ultimate
            if pool and not E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks).noUltimate then
                local gain = c.onHitUltimatePerTarget * math.min(6, hits) * landing
                pool.current = S.Clamp(pool.current + gain, 0, pool.max)
            end
        end
        if c.vampireDrain and dealt > 0 then
            local rule, chance = c.vampireDrain, landing * (c.hitProbability or 1)
            local health = state.pools.health
            if health then
                applyAmount(state, { kind = "heal", amount = math.max(0, health.max - health.current) * rule.heal,
                    powerScaling = false, canCrit = false }, chance, sourceId)
            end
            local stamina = state.pools.stamina
            if rule.stamina and stamina then
                applyEvent(state, { kind = "resource", pool = "stamina",
                    amount = math.max(0, stamina.max - stamina.current) * rule.stamina * chance }, 1, nil, sourceId)
            end
            if rule.ultimate then
                applyEvent(state, { kind = "resource", pool = "ultimate", amount = rule.ultimate * chance }, 1, nil, sourceId)
            end
        end
        if c.onHitHeal and dealt > 0 then
            local rule = c.onHitHeal
            local hits = (primary > 0 and 1 or 0) + liveSecondary + math.max(0, count - 1 - known)
            applyAmount(state, { kind = "heal", amount = rule.amount * (1 + rule.perTarget * math.min(rule.cap, hits)),
                targetMode = "group", selfHeal = true, groupLimit = rule.groupLimit, groupCoverage = 0.5,
                barScaling = c.barScaling, uncertainty = c.uncertainty }, landing, sourceId)
        end
        if c.onHitKillReward and primary > 0 and sourceId then
            local chance = landing * (c.hitProbability or 1)
            if state.randomState and chance < 1 then
                chance = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0
            end
            if chance > 0 then
                local reward = c.onHitKillReward
                state.effects[reward.key or ("kill-reward:" .. tostring(sourceId))] = { expires = state.t + reward.duration,
                    sourceId = sourceId, component = { onTargetDeath = { health = reward.health * chance } } }
            end
        end
        -- Only a predicted death of the current target is observable in this
        -- simulation. An externally caused death cannot award a reliable refund.
        if not state.deathTriggered and state.target.maxHealth and state.target.maxHealth > 0
            and target.health > 0 and primary >= target.health * state.target.maxHealth - 0.00001 then
            state.deathTriggered = true
            triggerProcs(state, c, sourceId, "kill", primary)
            local deathBuff, deathSource
            for _, effect in pairs(state.effects) do
                local rewards = effect.expires >= state.t and effect.component and effect.component.onTargetDeath
                if rewards then
                    for pool, amount in pairs(rewards) do
                        if pool == "health" then
                            applyAmount(state, { kind = "heal", amount = amount }, 1, effect.sourceId)
                        elseif state.pools[pool] then
                            CombatCuePassives.RestoreActiveResource(state, pool, amount)
                        end
                    end
                end
                local reward = effect.expires >= state.t and effect.deathReward
                if reward then
                    if reward.fullHealth and state.pools.health then
                        applyAmount(state, { kind = "heal", amount = state.pools.health.max, canCrit = false }, 1, effect.sourceId)
                    end
                    if reward.buff then deathBuff, deathSource = reward.buff, effect.sourceId end
                end
            end
            if deathBuff then applyEvent(state, deathBuff, 1, deathBuff.key, deathSource) end
        end
        if c.linkedHot and dealt > 0 then
            local hot = c.linkedHot
            local old = state.effects[hot.key]
            local nextTick = old and old.nextTick and old.nextTick > state.t and old.nextTick
                or state.t + hot.interval
            state.effects[hot.key] = { expires = state.t + hot.duration, nextTick = nextTick,
                interval = hot.interval, component = { kind = "heal", amount = dealt * hot.fraction, canCrit = false,
                    targetMode = hot.targets and "lowest" or nil, groupLimit = hot.targets, groupCoverage = 0.65,
                    uncertainty = c.uncertainty },
                multiplier = 1, sourceId = sourceId, appliedAt = state.t, projected = true }
        end
        local pale = state.stats.conditionalSets and state.stats.conditionalSets.paleOrder
        if pale and dealt > 0 then
            local fraction = CombatCueBuild.PaleOrderFraction(pale, state.groupAllyCount)
            if fraction > 0 then
                applyAmount(state, { kind = "heal", amount = dealt * fraction, canCrit = false,
                    isProc = true, procSource = "pale order healing" }, 1, "set:pale-order")
            end
        end
        if state.scion and state.scion.expires > state.t and dealt > 0 then
            applyAmount(state, { kind = "heal", amount = dealt * state.scion.leech, powerScaling = false,
                canCrit = false }, 1, "skill:scion:leech")
        end
        if c.healFromDamage and c.healFromDamage > 0 then
            -- Damage-linked healing uses the dealt amount and cannot crit again.
            applyAmount(state, { kind = "heal", amount = dealt * c.healFromDamage, canCrit = false },
                1, sourceId)
        end
        if c.damageReturn and dealt > 0 then
            applyEvent(state, { kind = "resource", pool = c.damageReturn.pool,
                amount = dealt * c.damageReturn.fraction }, 1, "damage-return", sourceId)
        end
        local form = state.goliath
        if (c.lightAttack or c.heavyAttack) and dealt > 0 and form and form.expires > state.t then
            applyAmount(state, { kind = "heal", amount = c.heavyAttack and form.heavy or form.light,
                healthScaleBaseline = form.baseline, powerScaling = false, canCrit = false },
                (multiplier or 1) * landing, "skill:goliath:weapon-heal")
        end
        local lotus = state.effects["skill:lotus:weapon-heal"]
        if (c.lightAttack or c.heavyAttack) and dealt > 0 and lotus and lotus.expires > state.t and lotus.weaponHeal then
            local rule = lotus.weaponHeal
            applyAmount(state, { kind = "heal", amount = c.heavyAttack and rule.heavy or rule.light,
                targetMode = "lowest", groupLimit = rule.targets, groupCoverage = 0.65, procSource = "lotus healing" },
                (multiplier or 1) * landing, "skill:lotus:weapon-heal")
        end
        local reaving = (state.stats.champion or {}).reavingBlows or 0
        local damageClass = c.damageClass or (c.kind == "dot" and "periodic" or "direct")
        if reaving > 0 and damageClass == "direct" and not c.isProc and dealt > 0 then
            applyAmount(state, { kind = "heal", amount = dealt * reaving, canCrit = false, isProc = true,
                procSource = "champion:reaving-blows" }, 1, "champion:reaving-blows")
        end
        if c.procSource then
            state.contributions[c.procSource] = (state.contributions[c.procSource] or 0) + dealt
        end
        local stats = c.snapshotStats or state.stats
        if (c.barScaling or c.weaponPowerScaling or (c.scaling and (c.scaling.power or 0) > 0))
            and (stats.bloodthirsty or 0) > 0
            and target.health < (stats.bloodthirstyThreshold or 0) then
            local without = S.Copy(stats)
            without.bloodthirsty = 0
            local base = D.Amount(c, without, target, E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks))
            state.contributions.bloodthirsty = (state.contributions.bloodthirsty or 0)
                + math.max(0, dealt * (1 - base / math.max(1, value)))
        end
        -- Break equal-score plans in favor of damage delivered earlier.
        state.earlyDamage = (state.earlyDamage or 0) + dealt * math.max(0, 1 - state.t / state.horizon)
        -- Minor Lifesteal heals this attacker at most once per second.
        if value > 0 and not c.statusEffect and not c.reflected and state.pools.health then
            local uptime = E.Chance(state.effects, "minor lifesteal", state.t)
            if uptime > 0 then
                local weight
                if state.randomState then
                    local ready = state.procCooldowns["status:lifesteal"] or 0
                    weight = ready <= state.t and CombatCueProbability.Roll(state.randomState, uptime) and 1 or 0
                    if weight > 0 then state.procCooldowns["status:lifesteal"] = state.t + 1 end
                else
                    weight = expectedProc(state, "status:lifesteal", { cooldown = 1 }, uptime)
                end
                if weight > 0 then applyAmount(state, { kind = "heal", amount = 600 }, weight, sourceId) end
            end
        end
        -- Minor Magickasteal can restore Magicka once per second per attacker.
        -- Its predicted uptime is treated as an independent chance.
        if value > 0 and not c.statusEffect and not c.reflected and state.pools.magicka then
            local uptime = E.Chance(state.effects, "minor magickasteal", state.t)
            if uptime > 0 then
                local weight
                if state.randomState then
                    local ready = state.procCooldowns["status:magickasteal"] or 0
                    weight = ready <= state.t and CombatCueProbability.Roll(state.randomState, uptime) and 1 or 0
                    if weight > 0 then state.procCooldowns["status:magickasteal"] = state.t + 1 end
                else
                    weight = expectedProc(state, "status:magickasteal", { cooldown = 1 }, uptime)
                end
                CombatCuePassives.RestoreActiveResource(state, "magicka", 168 * weight, weight)
            end
        end
        local spellweave
        if value > 0 and not c.isProc and not c.secondaryOnly then
            triggerProcs(state, c, sourceId, "damage", value, (c.hitProbability or 1) * landing, modifiers)
            local traumatic = state.traumaticBurns
            if traumatic and damageClass == "direct" and c.skillLineId == traumatic.lineId
                and dealt > 0 and (c.hitProbability or 1) * landing >= (state.procConfidence or 0.8) then
                state.effects["passive:traumatic-burns"] = { target = true, trackName = "traumatic burns",
                    expires = state.t + traumatic.duration, damageTakenByType = { fire = traumatic.bonus }, projected = true }
            end
            local mountain = state.procs and state.procs["passive:mountain-giant"]
            if mountain and mountain.activeBars and mountain.activeBars[state.bar] and c.heavyAttack and c.fullyChargedHeavy then
                local chance = (c.hitProbability or 1) * landing
                triggerProcs(state, c, sourceId, "mountain-heavy", value, chance, modifiers)
                if chance >= (state.procConfidence or 0.8) and (state.offBalanceUntil or 0) <= state.t
                    and (state.offBalanceImmuneUntil or 0) <= state.t then
                    state.offBalanceUntil = state.t + 7
                    state.offBalanceImmuneUntil = state.offBalanceUntil + 15
                end
            end
            local lash = c.onOffBalanceStack
            if lash and (state.offBalanceUntil or 0) > state.t
                and (c.hitProbability or 1) * landing >= (state.procConfidence or 0.8)
                and M.Count(state.stacks, lash.gate, state.t) == 0 then
                M.Apply(state.stacks, { { key = lash.key, generate = lash.count, cap = lash.count, duration = lash.duration },
                    { key = lash.gate, generate = 1, cap = 1, duration = lash.cooldown } }, state.t)
            end
            if c.offBalanceDuration and (c.hitProbability or 1) * landing >= (state.procConfidence or 0.8)
                and (state.offBalanceUntil or 0) <= state.t and (state.offBalanceImmuneUntil or 0) <= state.t then
                state.offBalanceUntil = state.t + c.offBalanceDuration
                state.offBalanceImmuneUntil = state.offBalanceUntil + 15
            end
            if c.reverseExecute and c.execute and primary > 0 and target.health < c.execute.threshold then
                local fraction = S.Clamp(1 - target.health / c.execute.threshold, 0, 1)
                triggerProcs(state, c, sourceId, "reverse-execute", fraction, (c.hitProbability or 1) * landing, modifiers)
            end
            if not c.pet and state.procs and state.procs["set:tzogvin"] then
                CombatCueBonuses.ProjectTzogvin(state, state.bar, (c.hitProbability or 1) * landing
                    * D.CritChance(c, state.stats, target, modifiers))
            end
            if c.lightAttack or c.heavyAttack then
                local chance = (c.hitProbability or 1) * landing
                if c.lightAttack then CombatCueBonuses.ProjectPyrebrandLight(state, chance) end
                if c.heavyAttack and c.fullyChargedHeavy then
                    local blast = CombatCueBonuses.ProjectPyrebrandHeavy(state, chance)
                    if blast then applyAmount(state, blast, 1, "set:pyrebrand") end
                end
                local infused = state.effects["skill:imbue:charge"]
                local rule = infused and infused.weaponProc
                if rule and infused.expires > state.t and rule.probability > 0 then
                    local chance = S.Clamp((c.hitProbability or 1) * landing, 0, 1)
                    local weight = rule.probability * chance
                    rule.probability = rule.probability * (1 - chance)
                    if rule.probability < 0.000001 then state.effects["skill:imbue:charge"] = nil end
                    applyAmount(state, { kind = "direct", amount = rule.amount, damageType = rule.damageType,
                        barScaling = true, isProc = true, statusEligible = false }, weight, "imbue-weapon")
                    if rule.breach then
                        applyEvent(state, { kind = "debuff", key = "major-breach", trackName = "major breach",
                            namedBuff = true, target = true, duration = 6, armorReduction = rule.breach * weight }, 1, nil, "imbue-weapon")
                    end
                    if rule.elemental then
                        if state.randomState then
                            local element = CombatCueProbability.Roll(state.randomState, 1 / 3) and "fire"
                                or (CombatCueProbability.Roll(state.randomState, 1 / 2) and "shock" or "cold")
                            applyStatus(state, { damageType = element }, weight, "imbue-weapon")
                        else
                            for _, element in ipairs({ "fire", "shock", "cold" }) do
                                applyStatus(state, { damageType = element }, weight / 3, "imbue-weapon")
                            end
                        end
                    end
                end
                CombatCueBonuses.ProjectKinras(state, c.castBar or state.bar, (c.hitProbability or 1) * landing)
                CombatCueBonuses.ProjectSergeant(state, c, (c.hitProbability or 1) * landing)
                if landing > 0 then
                    local vulnerability = CombatCueBonuses.InfallibleDebuff(state, c)
                    if vulnerability then applyEvent(state, vulnerability, 1, nil, "set:infallible-mage") end
                    local empower = CombatCueBonuses.QueensHeavy(state, c)
                    if empower then applyEvent(state, empower, 1, nil, "set:queens-elegance") end
                    local slayer = CombatCueBonuses.ProjectRoaring(state, c, chance, modifiers)
                    if slayer then applyEvent(state, slayer, 1, nil, "set:roaring-opportunist") end
                end
            end
            CombatCuePassives.ProjectBurning(state, (c.hitProbability or 1) * landing, sourceId)
            CombatCueBonuses.ProjectElementalCatalyst(state, c, (c.hitProbability or 1) * landing)
            if (state.stats.conditionalSets or {}).nightMother then
                CombatCueBonuses.ProjectNightMother(state, c, D.CritChance(c, state.stats, target, modifiers)
                    * (c.hitProbability or 1) * landing)
            end
            CombatCueBonuses.ProjectStuhns(state, c, (c.hitProbability or 1) * landing)
            CombatCueBonuses.ProjectArmorOfTruth(state, c, (c.hitProbability or 1) * landing)
            CombatCueBonuses.ProjectBerserking(state, c, (c.hitProbability or 1) * landing)
            CombatCueBonuses.ProjectTwiceFanged(state, c, (c.hitProbability or 1) * landing)
            if state.effects["skill:guild:camouflaged-hunter"] then
                CombatCuePatch51.ProjectCamouflagedHunter(state, D.CritChance(c, state.stats, target, modifiers)
                    * (c.hitProbability or 1) * landing)
            end
            if c.lightAttack or c.heavyAttack then
                CombatCueBonuses.ProjectMonsterWeapon(state, c, (c.hitProbability or 1) * landing, D.CritChance(c, state.stats, target, modifiers))
            end
            CombatCueBonuses.ProjectKilt(state, c, (c.hitProbability or 1) * landing)
            if state.procs and state.procs["set:mechanical-acuity"] then
                CombatCueBonuses.ProjectAcuity(state, (1 - D.CritChance(c, state.stats, target, modifiers))
                    * (c.hitProbability or 1) * landing)
            end
            spellweave = CombatCueBonuses.ProjectSpellweave(state, c, (c.hitProbability or 1) * landing)
        end
        if value > 0 and not c.secondaryOnly and not c.statusEffect and (not c.isProc or c.procSource == "enchantment") then
            local classified = c
            if c.kind == "direct" and c.targetMode and not c.damageClass then
                classified = S.Copy(c); classified.damageClass = "direct"
            elseif c.damageClass == "periodic" and c.targetMode then
                classified = S.Copy(c); classified.statusTargetMode = c.targetMode
            end
            if c.statusDamageType then
                classified = S.Copy(classified)
                classified.damageType, classified.statusBaseChance = c.statusDamageType, 1
            end
            if spellweave then
                classified = S.Copy(classified)
                classified.lightAttack, classified.heavyAttack, classified.statusEligible = nil, nil, true
            end
            local chance = spellweave and (c.hitProbability or 1) * landing or D.StatusChance(classified, state.stats) * landing
            if state.randomState then
                chance = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0
            end
            applyStatus(state, classified, chance, sourceId)
        end
    end
end
applyStatus = function(state, component, chance, sourceId)
    if chance <= 0 then return end
    if (state.stats.wildAdaptation or state.stats.greenKeepersHide or (state.stats.champion or {}).forceOfNature or
        (component.damageType == "cold" and state.trackChilled) or (component.damageType == "fire" and state.trackBurning)) and component.statusEligible ~= false then
        CombatCueEffects.TrackStatus(state.effects, component.damageType, chance, state.t)
    end
    local status = chance > 0 and D.StatusComponent(component)
    if chance > 0 and (status or D.StatusDot(component)) then
        if component.damageType == "fire" and state.combustion
            and (not state.combustion.activeBars or state.combustion.activeBars[state.bar]) then
            local rule = state.combustion
            local probability = chance
            if state.randomState and chance < 1 then probability = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0 end
            local weight = expectedProc(state, "passive:combustion", rule, probability)
            for _, name in ipairs({ "magicka", "stamina" }) do
                local pool = state.pools[name]
                if pool then CombatCuePassives.RestoreActiveResource(state, name,
                    math.min(rule.amount, math.max(0, pool.max - pool.current)) * weight, weight) end
            end
        end
        triggerProcs(state, component, sourceId, "status", nil, chance)
        CombatCueEffects.StatusProc(state.effects, component.damageType, chance, state.t,
            (state.stats.staffBonus or {}).frostStaff, state.tundrasMaw and state.tundrasMaw.duration)
        if component.damageType == "magic" and state.pools.magicka then
            CombatCuePassives.RestoreActiveResource(state, "magicka", 65 * chance, chance)
        end
    end
    if status then
        applyAmount(state, status, chance, "status:" .. tostring(component.damageType))
    elseif chance > 0 then
        local tick = D.StatusDot(component)
        if tick and component.damageType == "bleed" then
            applyHemorrhaging(state, tick, chance, sourceId)
        elseif tick then
            -- Retain the probability mass of an older application when
            -- the new hit fails to proc. A new proc replaces its ticks.
            for _, effect in pairs(state.effects) do
                if effect.statusFamily == component.damageType then
                    effect.multiplier = (effect.multiplier or 1) * (1 - chance)
                end
            end
            state.statusSequence = (state.statusSequence or 0) + 1
            applyAmount(state, tick, chance, "status:" .. tostring(component.damageType))
            state.effects["status:" .. component.damageType .. ":" .. state.statusSequence] = {
                statusFamily = component.damageType, expires = state.t + 4, nextTick = state.t + 2,
                interval = 2, component = tick, multiplier = chance, sourceId = sourceId,
                appliedAt = state.t, projected = true }
        end
    end
end
-- Forced status applications do not roll a damage-derived status chance.
local function applyElementalPulse(state, chance, sourceId)
    if state.target.noTarget or state.dead or L.Expired(state.target, state.t, state.targetDamage) then return end
    for _, family in ipairs({ "fire", "cold", "shock" }) do
        applyStatus(state, { damageType = family }, S.Clamp(chance or 1, 0, 1), sourceId)
    end
end
-- Hemorrhaging is modeled as one refreshing status with up to three stacks.
-- Each branch carries the probability of a stack count and a refresh time.
-- A successful application starts a new three-tick cadence. The timing and
-- shared-refresh assumptions require live verification.
applyHemorrhaging = function(state, tick, chance, sourceId)
    local old, mass = {}, 0
    for key, effect in pairs(state.effects) do
        if effect.hemorrhageMass then
            old[#old + 1] = key
            if effect.expires > state.t + 0.00001 then
                mass = mass + effect.hemorrhageMass
            end
        end
    end
    local incoming = { 0, 0, 0 }
    incoming[1] = math.max(0, 1 - mass) * chance
    for _, key in ipairs(old) do
        local effect = state.effects[key]
        if effect.expires <= state.t + 0.00001 then
            state.effects[key] = nil
        else
            local amount = effect.hemorrhageMass
            local stacks = effect.hemorrhageStacks
            incoming[math.min(3, stacks + 1)] = incoming[math.min(3, stacks + 1)] + amount * chance
            effect.hemorrhageMass = amount * (1 - chance)
            effect.multiplier = effect.hemorrhageMass * (1 + 0.25 * (stacks - 1))
            if effect.hemorrhageMass < 0.000001 then state.effects[key] = nil end
        end
    end
    state.statusSequence = (state.statusSequence or 0) + 1
    for stacks, weight in ipairs(incoming) do
        if weight >= 0.000001 then
            local multiplier = weight * (1 + 0.25 * (stacks - 1))
            local key = "status:bleed:" .. state.statusSequence .. ":" .. stacks
            applyAmount(state, tick, multiplier, "status:bleed")
            local merged = false
            for _, existing in pairs(state.effects) do
                if existing.hemorrhageMass and existing.hemorrhageStacks == stacks
                    and existing.appliedAt == state.t and existing.sourceId == sourceId then
                    existing.hemorrhageMass = existing.hemorrhageMass + weight
                    existing.multiplier = existing.hemorrhageMass * (1 + 0.25 * (stacks - 1))
                    merged = true
                    break
                end
            end
            if not merged then
                state.effects[key] = { statusFamily = "bleed", hemorrhageMass = weight,
                    hemorrhageStacks = stacks, expires = state.t + 4, nextTick = state.t + 2,
                    interval = 2, component = tick, multiplier = multiplier, sourceId = sourceId,
                    appliedAt = state.t, projected = true }
            end
        end
    end
    -- Bound unlikely branches during dense multi-hit sequences.
    local branches = {}
    for key, effect in pairs(state.effects) do
        if effect.hemorrhageMass then branches[#branches + 1] = { key = key, mass = effect.hemorrhageMass } end
    end
    if #branches > 48 then
        table.sort(branches, function(a, b)
            if a.mass == b.mass then return a.key < b.key end
            return a.mass < b.mass
        end)
        for i = 1, #branches - 48 do state.effects[branches[i].key] = nil end
    end
end
local function explodeShield(state, key)
    local shield = state.shields and state.shields[key]
    if not shield or not shield.absorbExplosion then return end
    local amount = (shield.absorbed or 0) * shield.absorbExplosion
    shield.absorbExplosion = nil
    if amount > 0 then
        local duration = shield.absorbExplosionDuration
        if duration then
            for second = 1, duration do
                state.pending[#state.pending + 1] = { time = state.t + second, sourceId = shield.sourceId,
                    component = { kind = "direct", amount = amount / duration, damageType = "magic",
                        damageClass = "periodic", skillDot = true, powerScaling = false, targetMode = "area" } }
            end
        else
            applyAmount(state, { kind = "direct", amount = amount, damageType = "magic", powerScaling = false,
                targetMode = "area" }, 1, shield.sourceId)
        end
    end
end
local function scheduleReactiveExpiry(state, effect)
    local rule = effect and effect.reactiveHeal
    if not rule or not rule.expiry or effect.expires <= state.t then return end
    local key = "skill:vines:expiry"
    for i = #state.pending, 1, -1 do
        if state.pending[i].key == key then table.remove(state.pending, i) end
    end
    state.pending[#state.pending + 1] = { time = effect.expires, key = key, sourceId = effect.sourceId, multiplier = 1,
        component = { kind = "heal", amount = rule.expiry, barScaling = rule.barScaling,
            classSkill = rule.classSkill, skillClassName = rule.skillClassName } }
end
local function addAllyShield(ally, key, amount, duration, coverage, time)
    if (ally.damageRate or 0) <= 0 or ally.projectedDead or ally.current <= 0 or coverage <= 0 then return end
    ally.groupShields = ally.groupShields or {}
    local count = 0
    for existing, shield in pairs(ally.groupShields) do
        if shield.expires <= time or shield.amount <= 0 then ally.groupShields[existing] = nil
        else count = count + 1 end
    end
    if ally.groupShields[key] or count < 8 then
        local received = E.Modifiers(ally.effects or {}, time).receivedMultiplier
        ally.groupShields[key] = { amount = amount * received, expires = time + duration, coverage = coverage }
    end
end
-- The mastery creates a separate shield and recovery effect on each actual shield recipient.
local function sphereShield(state, ally, coverage)
    if ally and (ally.projectedDead or (ally.current or 0) <= 0) then return end
    local health = ally or state.pools.health
    local amount = health and CombatCuePassives.SphereOfInfluenceAmount(state, health.max, true)
    if not amount or amount <= 0 then return end
    local mods = E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
    amount = math.min(amount * (mods.shieldMultiplier or 1) * (mods.landslidePotency or 1)
        * (state.stats.slottedShieldRatio or 1) * CombatCueDamage.ShieldChampionFactor(state.stats),
        health.max * state.sphereOfInfluence.rule.cap)
    local key, duration = "passive:sphere-of-influence:shield", state.sphereOfInfluence.rule.duration
    if ally then
        addAllyShield(ally, key, amount, duration, coverage or 1, state.t)
    else
        state.shields = state.shields or {}
        state.shields[key] = { amount = amount * mods.receivedMultiplier, expires = state.t + duration, sourceId = key }
    end
    CombatCuePassives.GrantSphereOfInfluenceRecovery(state, ally)
end

applyEvent = function(state, component, multiplier, fallbackKey, sourceId)
    local kind = component.kind
    if kind == "groupToughnessExpire" then
        for _, ally in ipairs(state.groupPools or {}) do
            if ally.index == component.index then syncAllyToughness(ally, state.t); break end
        end
    elseif kind == "resourceMaxSync" then
        syncMaxResources(state)
    elseif kind == "direct" or kind == "heal" then
        local shield = component.requiresShield and state.shields and state.shields[component.requiresShield]
        if component.requiresShield and (not shield or shield.amount <= 0 or shield.expires < state.t) then return end
        applyAmount(state, component, multiplier, sourceId)
    elseif kind == "shield" then
        local sphereEligible = state.sphereOfInfluence and not component.isProc
            and not (type(sourceId) == "string" and (sourceId:find("^passive:") or sourceId:find("^set:")))
        local wardLock = component.mineWard and state.effects["skill:daedric-ward:lockout"]
        if wardLock and wardLock.expires > state.t + 0.00001 then return end
        if component.mineWard then
            state.effects["skill:daedric-ward:lockout"] = { expires = state.t + 2, projected = true }
        end
        local modifiers = E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
        local health = state.pools.health
        if health and health.max > 0 then modifiers.healTargetHealth = health.current / health.max end
        local baseValue = CombatCueDamage.Amount(component, state.stats, state.target, modifiers)
        local value = baseValue * modifiers.receivedMultiplier
        if component.shieldPerAdditionalTarget then
            local count = math.max(1, math.min(8, state.areaCounts and state.areaCounts[sourceId] or 1))
            value = value * (1 + (count - 1) * component.shieldPerAdditionalTarget)
        end
        if component.shieldPerTarget then
            local count = math.max(1, math.min(8, state.areaCounts and state.areaCounts[sourceId] or 1))
            value = value * (1 + math.min(component.shieldBonusCap or 0, count * component.shieldPerTarget))
        end
        state.shields = state.shields or {}
        local key = component.key or fallbackKey
        if component.recastMultiplier then
            for _, existing in pairs(state.shields) do
                if existing.amount > 0 and existing.expires > state.t then
                    value = value * component.recastMultiplier
                    break
                end
            end
        end
        local duration = CombatCueBonuses.ExtendedDuration(state, component, component.duration) or 0
        if component.targetedShield then
            local selected, ratio = nil, health and health.max > 0 and health.current / health.max or 1
            for _, ally in ipairs(state.groupPools or {}) do
                if not ally.projectedDead and ally.current > 0 and ally.max > 0 and ally.current / ally.max < ratio then
                    selected, ratio = ally, ally.current / ally.max
                end
            end
            if selected then
                addAllyShield(selected, key, baseValue, duration, component.groupCoverage, state.t)
                if sphereEligible and baseValue > 0 then sphereShield(state, selected, component.groupCoverage) end
                return
            end
            value = value * component.selfCoverage
        end
        if key == "skill:runespite:ward" then
            for i = #state.pending, 1, -1 do
                local pending = state.pending[i]
                if pending.component.kind == "wardPhase" and pending.component.key == key then table.remove(state.pending, i) end
            end
        end
        if component.absorbExplosion then
            for i = #state.pending, 1, -1 do
                local pending = state.pending[i]
                if pending.component.kind == "shieldExplosion" and pending.component.key == key then table.remove(state.pending, i) end
            end
        end
        if key == "skill:chakram:shield" or key == "skill:steadfast:ward" or component.tidalFraction then
            for i = #state.pending, 1, -1 do
                local pending = state.pending[i]
                if pending.component.kind == "shieldHeal" and pending.component.key == key then table.remove(state.pending, i) end
            end
        end
        state.shields[key] = { amount = value, expires = state.t + duration,
            wardRetaliation = S.Copy(component.wardRetaliation), sourceId = sourceId,
            endHeal = S.Copy(component.endHeal), endResource = S.Copy(component.endResource), nextHitReduction = component.nextHitReduction,
            absorbExplosion = component.absorbExplosion, absorbExplosionDuration = component.absorbExplosionDuration,
            absorbFraction = component.absorbFraction, absorbed = component.absorbExplosion and 0 or nil,
            projectileRule = S.Copy(component.projectileRule), reflectDirect = component.reflectDirect }
        if sphereEligible and value > 0 then sphereShield(state) end
        if component.groupShield then
            local groupBase = baseValue
            if component.groupFixedAmount then
                -- A separately listed allied amount has no established stat scaling.
                groupBase = component.groupFixedAmount * (modifiers.shieldMultiplier or 1) * (modifiers.landslidePotency or 1)
                    * (state.stats.slottedShieldRatio or 1) * CombatCueDamage.ShieldChampionFactor(state.stats)
            elseif component.groupTargetHealthCap then
                local uncapped = S.Copy(component)
                uncapped.shieldHealthCap = nil
                groupBase = CombatCueDamage.Amount(uncapped, state.stats, state.target, modifiers)
            end
            for _, ally in ipairs(state.groupPools or {}) do
                local coverage = S.GroupCoverage(ally, component)
                if coverage > 0 then
                    local allyBase = groupBase
                    if component.groupTargetHealthCap then
                        local shieldFactor = (modifiers.shieldMultiplier or 1) * (modifiers.landslidePotency or 1)
                            * (state.stats.slottedShieldRatio or 1) * CombatCueDamage.ShieldChampionFactor(state.stats)
                        allyBase = math.min(allyBase, ally.max * component.shieldHealthCap * shieldFactor)
                    end
                    addAllyShield(ally, key, allyBase, duration, coverage, state.t)
                    if sphereEligible and allyBase > 0 then sphereShield(state, ally, coverage) end
                end
            end
        end
        if component.projectileRule then
            local shield = state.shields[key]
            local share = state.incoming and state.incoming.projectileFraction or 0
            local rate = state.incoming and state.incoming.hitRate or 0
            shield.projectileFraction, shield.projectileHits, shield.projectileCredited, shield.absorbed = share, 0, 0, 0
            if share > 0 and rate > 0 then shield.nextProjectileAt = state.t + 1 / (rate * share) end
        end
        if key == "skill:defensive-posture:shield" then
            for i = #state.pending, 1, -1 do
                if state.pending[i].component.requiresShield == key then table.remove(state.pending, i) end
            end
        end
        if component.projectileHeal then
            local rate = state.incoming and (state.incoming.hitRate or 0) * (state.incoming.projectileFraction or 0) or 0
            if rate > 0 and 1 / rate < duration then
                local heal = S.Copy(component.projectileHeal)
                heal.requiresShield = key
                state.pending[#state.pending + 1] = { time = state.t + 1 / rate, sourceId = sourceId, component = heal }
            end
        end
        if component.endHeal or component.endResource then
            for i = #state.pending, 1, -1 do
                if state.pending[i].component.kind == "shieldEnd" and state.pending[i].component.key == key then table.remove(state.pending, i) end
            end
            state.pending[#state.pending + 1] = { time = state.t + duration, sourceId = sourceId,
                component = { kind = "shieldEnd", key = key } }
        end
        if component.tidalFraction and component.tidalFraction > 0 then
            for second = 1, math.floor(duration) do
                state.pending[#state.pending + 1] = { time = state.t + second, key = key, sourceId = sourceId,
                    component = { kind = "shieldHeal", key = key, fraction = component.tidalFraction } }
            end
        end
        if component.absorbExplosion then
            state.pending[#state.pending + 1] = { time = state.t + duration, sourceId = sourceId,
                component = { kind = "shieldExplosion", key = key } }
        end
        if component.wardPhase then
            state.pending[#state.pending + 1] = { time = state.t + duration, sourceId = sourceId,
                component = { kind = "wardPhase", key = key, phase = S.Copy(component.wardPhase) } }
        end
    elseif kind == "overloadPulse" then
        local rule, pool = state.overload, state.pools.ultimate
        if not rule or not pool or state.dead or L.Expired(state.target, state.t, state.targetDamage) then return end
        if pool.current + 0.00001 < rule.cost then state.overload = nil; return end
        R.Pay(state.pools, { ultimate = rule.cost })
        state.spent.ultimate = (state.spent.ultimate or 0) + rule.cost
        triggerProcs(state, { pool = "ultimate" }, rule.id or "overload", "spend", rule.cost)
        applyAmount(state, { kind = "direct", amount = rule.heavy, damageType = "shock", heavyAttack = true, targetMode = "area",
            barScaling = true, classSkill = true, skillClassName = "sorcerer", applyConditionalSets = true,
            applyWeaponChampion = true }, 1, "overload-heavy")
        if rule.restore > 0 then
            for _, name in ipairs({ "magicka", "stamina" }) do
                applyEvent(state, { kind = "resource", pool = name, amount = rule.restore }, 1, "overload-restore")
            end
        end
        if pool.current <= 0.00001 then state.overload = nil end
    elseif kind == "channelPay" then
        if not R.CanPay(state.pools, component.costs) then state.channelFailed = true; return end
        R.Pay(state.pools, component.costs)
        for pool, cost in pairs(component.costs) do
            state.spent[pool] = (state.spent[pool] or 0) + cost
            if cost > 0 then triggerProcs(state, { pool = pool }, sourceId, "spend", cost) end
        end
    elseif kind == "goliathBash" then
        local form, plan = state.goliath, state.manualBash
        if form and form.bash and plan and not state.dead and state.t < form.expires then
            if not L.Expired(state.target, state.t, state.targetDamage) and R.CanPay(state.pools, { stamina = plan.cost }) then
                R.Pay(state.pools, { stamina = plan.cost })
                state.spent.stamina = (state.spent.stamina or 0) + plan.cost
                triggerProcs(state, { pool = "stamina" }, "skill:goliath:bash", "spend", plan.cost)
                applyAmount(state, { kind = "direct", amount = form.bash, damageType = "physical", barScaling = true },
                    1, "skill:goliath:bash")
            end
            local nextAt = state.t + 60 / plan.perMinute
            if nextAt < form.expires then
                state.pending[#state.pending + 1] = { time = nextAt, component = { kind = "goliathBash" } }
            end
        end
    elseif kind == "scionEnd" then
        if state.scion then
            local bonus = state.scion.bonus
            state.scion = nil
            state.stats = state.baseStats
            for pool, field in pairs({ health = "maxHealth", magicka = "maxMagicka", stamina = "maxStamina" }) do
                local row = state.pools[pool]
                if row then
                    row.max = state.stats[field] or math.max(1, row.max - bonus)
                    row.current = math.min(row.current, row.max)
                end
            end
            state.effects["skill:scion:form"] = nil
        end
    elseif kind == "goliathEnd" then
        if state.goliath then
            state.goliath = nil
            state.stats = (state.statsByBar and state.statsByBar[state.bar]) or state.baseStats
            local health = state.pools.health
            if health and state.stats.maxHealth and state.stats.maxHealth > 0 then
                health.max = state.stats.maxHealth
                health.current = math.min(health.current, health.max)
            end
            state.effects["skill:goliath:form"] = nil
        end
    elseif kind == "shieldEnd" then
        local shield = state.shields and state.shields[component.key]
        if shield and shield.endHeal then
            local heal = shield.endHeal; shield.endHeal = nil
            if not state.dead then applyAmount(state, heal, 1, shield.sourceId) end
        end
        if shield and shield.endResource then
            local resource = shield.endResource; shield.endResource = nil
            if not state.dead then applyEvent(state, resource, 1, nil, shield.sourceId) end
        end
    elseif kind == "shieldHeal" then
        local shield = state.shields and state.shields[component.key]
        if shield and shield.amount > 0 and shield.expires + 0.00001 >= state.t and not state.dead then
            applyAmount(state, { kind = "heal", amount = shield.amount * component.fraction,
                powerScaling = false, canCrit = false }, 1, sourceId)
        end
    elseif kind == "shieldExplosion" then
        explodeShield(state, component.key)
    elseif kind == "wardPhase" then
        local shield, phase = state.shields and state.shields[component.key], component.phase
        if shield and shield.amount > 0 and phase then
            local nextShield = { kind = "shield", amount = phase.amount, duration = phase.duration,
                healthScaleBaseline = phase.healthScaleBaseline }
            local modifiers = E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
            shield.amount = CombatCueDamage.Amount(nextShield, state.stats, state.target, modifiers) * modifiers.receivedMultiplier
            shield.expires = state.t + CombatCueBonuses.ExtendedDuration(state, nextShield, phase.duration)
        end
    elseif kind == "buff" or kind == "debuff" or kind == "taunt" then
        local priorTaunt = state.effects[component.key or fallbackKey]
        if kind == "taunt" and component.preserveTaunt and priorTaunt and priorTaunt.expires > state.t then return end
        if kind == "taunt" and not L.Expired(state.target, state.t, state.targetDamage) then
            triggerProcs(state, component, sourceId, "taunt")
        end
        local key = component.key or fallbackKey
        -- A slotted Major Brutality source remains active through temporary recasts.
        if state.effects[key] and state.effects[key].slotted and state.effects[key].expires > state.t then return end
        local priorNamed = component.namedBuff and state.effects[key]
        if priorNamed and priorNamed.namedBuff and priorNamed.expires > state.t
            + (CombatCueBonuses.ExtendedDuration(state, component, component.duration) or 0) then return end
        state.effects[key] = { expires = state.t + (CombatCueBonuses.ExtendedDuration(state, component, component.duration) or 0), appliedAt = state.t, sourceId = sourceId,
            deathReward = component.deathReward,
            projected = true, trackName = component.trackName, stormRamp = component.stormRamp,
            weaponCharges = S.Copy(component.weaponCharges), weaponHeal = S.Copy(component.weaponHeal),
            directDamageBonus = component.directDamageBonus, areaTakenMultiplier = component.areaTakenMultiplier,
            projectileTakenMultiplier = component.projectileTakenMultiplier, reflectProjectiles = component.reflectProjectiles,
            mistProjectiles = component.mistProjectiles,
            damageMultiplier = component.damageMultiplier, healingMultiplier = component.healingMultiplier,
            healthScaledBonus = component.healthScaledBonus,
            healingDoneBonus = component.healingDoneBonus, namedBuff = component.namedBuff,
            shieldMultiplier = component.shieldMultiplier, costPool = component.costPool, costReduction = component.costReduction,
            receivedBonus = component.receivedBonus, targetMaim = component.targetMaim,
            armorReduction = component.armorReduction, armorReductionPhysical = component.armorReductionPhysical,
            armorReductionSpell = component.armorReductionSpell, armorBonusPhysical = component.armorBonusPhysical,
            armorBonusSpell = component.armorBonusSpell, targetCritChanceReduction = component.targetCritChanceReduction,
            targetCritDamageReduction = component.targetCritDamageReduction, powerMultiplier = component.powerMultiplier
                or (component.powerPercent and D.PowerBuffMultiplier(state.stats, component.powerPercent, false)),
            powerPercent = component.powerPercent, timedPowerPercent = component.timedPowerPercent,
            armorBonus = component.armorBonus, damageTakenMultiplier = component.damageTakenMultiplier,
            incomingHitCap = component.incomingHitCap, noUltimate = component.noUltimate,
            ignoreArmorDirect = component.ignoreArmorDirect,
            blockBonus = component.blockBonus, sacredGroundBlock = component.sacredGroundBlock, autoBlock = component.autoBlock,
            costOneHandShield = component.costOneHandShield,
            resourceRecovery = component.resourceRecovery,
            flatRecovery = component.flatRecovery,
            costFamilies = component.costFamilies,
            petDamageMultiplier = component.petDamageMultiplier, tormentorMultiplier = component.tormentorMultiplier,
            monsterDamageBonus = component.monsterDamageBonus, monsterTakenMultiplier = component.monsterTakenMultiplier,
            siegeReduction = component.siegeReduction,
            flatMonsterDamage = component.flatMonsterDamage, monsterWeaponFlatBonus = component.monsterWeaponFlatBonus,
            necromancerOrDotBonus = component.necromancerOrDotBonus, sacrificeArea = component.sacrificeArea,
            damageTakenByType = component.damageTakenByType,
            heavyMonsterBonus = component.heavyMonsterBonus, battleSpirit = component.battleSpirit,
            targetCritBonus = component.targetCritBonus,
            fatedDamageBonus = component.fatedDamageBonus,
            cycleUnending = component.cycleUnending,
            reusableReduction = component.reusableReduction,
            critBonus = component.critBonus, critChanceBonus = component.critChanceBonus,
            targetPowerReduction = component.targetPowerReduction, targetPowerBonus = component.targetPowerBonus,
            onTargetHitBuff = S.Copy(component.onTargetHitBuff),
            guaranteedDirectCrit = component.guaranteedDirectCrit,
            powerBonus = component.powerBonus, critResistanceBonus = component.critResistanceBonus, penetrationBonus = component.penetrationBonus,
            maxResourceBonus = component.maxResourceBonus, maxHealthBonus = component.maxHealthBonus,
            maxMagickaBonus = component.maxMagickaBonus, maxStaminaBonus = component.maxStaminaBonus,
            classDamageBonus = component.classDamageBonus, fightersStaminaBonus = component.fightersStaminaBonus,
            weaponAttackBonus = component.weaponAttackBonus, weaponProc = S.Copy(component.weaponProc),
            movementBonus = component.movementBonus,
            utilityPerSecond = component.utilityPerSecond, target = component.target or kind == "taunt",
            lowHealthHeal = component.lowHealthHeal, reactiveHeal = S.Copy(component.reactiveHeal), reactiveArmor = S.Copy(component.reactiveArmor),
            reactiveEclipse = S.Copy(component.reactiveEclipse),
            triggeredProc = component.triggeredProc, consumeOnNonUltimate = component.consumeOnNonUltimate }
        CombatCuePassives.AttachUndeadRecovery(state.effects[key], key, sourceId)
        if component.maxResourceBonus or component.maxHealthBonus or component.maxMagickaBonus or component.maxStaminaBonus then
            state.hasMaxResourceBonus = true
            syncMaxResources(state)
            state.pending[#state.pending + 1] = { time = state.effects[key].expires,
                component = { kind = "resourceMaxSync" } }
        end
        if component.scion then
            local form = S.Copy(component.scion)
            form.expires = state.effects[key].expires
            state.scion = form
            state.stats = scionStats(state.baseStats, form.bonus)
            for pool, field in pairs({ health = "maxHealth", magicka = "maxMagicka", stamina = "maxStamina" }) do
                local row = state.pools[pool]
                if row then row.max = state.stats[field] or row.max + form.bonus end
            end
            local health = state.pools.health
            if health then
                state.healing = state.healing + math.max(0, health.max - health.current)
                health.current = health.max
            end
            state.pending[#state.pending + 1] = { time = form.expires, sourceId = sourceId, component = { kind = "scionEnd" } }
        end
        if component.goliath then
            local form = S.Copy(component.goliath)
            form.baseline = form.baseline or state.stats.maxHealth
            form.expires = state.effects[key].expires
            state.goliath = form
            state.stats = transformedStats(state.baseStats, form.bonus)
            local health = state.pools.health
            if health then
                health.max = health.max + form.bonus
                if form.restore > 0 then
                    applyAmount(state, { kind = "heal", amount = form.restore, powerScaling = false, canCrit = false },
                        1, "skill:goliath:restore")
                end
            end
            state.pending[#state.pending + 1] = { time = form.expires, sourceId = sourceId, component = { kind = "goliathEnd" } }
            if form.bash and state.manualBash then
                local nextAt = state.t + 60 / state.manualBash.perMinute
                if nextAt < form.expires then state.pending[#state.pending + 1] = { time = nextAt, component = { kind = "goliathBash" } } end
            end
        end
        if state.effects[key].reactiveHeal then
            state.effects[key].reactiveHeal.classSkill = component.classSkill
            state.effects[key].reactiveHeal.skillClassName = component.skillClassName
            scheduleReactiveExpiry(state, state.effects[key])
        end
        if state.effects[key].reactiveEclipse then
            state.effects[key].reactiveEclipse.classSkill = component.classSkill
            state.effects[key].reactiveEclipse.skillClassName = component.skillClassName
            for _, hit in ipairs(state.effects[key].reactiveEclipse.stages or {}) do
                hit.classSkill, hit.skillClassName = component.classSkill, component.skillClassName
            end
        end
        if kind == "debuff" and component.target and component.targetMode == "area" then
            for observed in secondaryRows(state, sourceId, component.maxTargets) do
                local previous = state.secondaryDamage[observed.id] or 0
                if L.Health(observed, state.t, previous) > 0 then
                    local effects = secondaryStore(state, observed.id)
                    if effects then
                        local count = 0
                        for _ in pairs(effects) do count = count + 1 end
                        if effects[key] or count < 24 then effects[key] = S.Copy(state.effects[key]) end
                    end
                end
            end
        end
        if component.createsCorpse and state.corpseForecast then
            CombatCueCorpses.Add(state.corpseExpiries, state.t + component.createsCorpse)
        end
        registerTriggeredProc(state, component.triggeredProc)
    elseif kind == "resource" then
        if component.procSource == "poison" and component.interval and component.interval >= 0.1
            and component.duration and component.duration > 0 then
            local tick = S.Copy(component)
            tick.amount = (tick.amount or 0) * (multiplier or 1)
            tick.interval, tick.duration = nil, nil
            state.effects[component.key or fallbackKey or "proc:resource"] = {
                expires = state.t + component.duration, nextTick = state.t + (component.firstTick or component.interval),
                interval = component.interval, component = tick, multiplier = 1, sourceId = sourceId,
                appliedAt = state.t, projected = true }
            return
        end
        if component.vinesCompletion and not state.inCombat then return end
        if component.netchPulse then
            local removed = CombatCueCleanse.Apply(state, 1)
            if removed == 0 then
                applyEvent(state, { kind = "buff", key = "skill:netch:damage",
                    duration = component.netchPulse.duration, damageMultiplier = 1 + component.netchPulse.bonus },
                    1, fallbackKey, sourceId)
            end
            return
        end
        local pool = state.pools[component.pool]
        if component.pool == "lowest" then
            local magicka, stamina = state.pools.magicka, state.pools.stamina
            if magicka and magicka.max > 0 and stamina and stamina.max > 0 then
                -- ESO's racial return selects the lower maximum resource.
                -- Equal maxima are resolved to Magicka until live evidence distinguishes them.
                pool = magicka.max <= stamina.max and magicka or stamina
            end
        end
        if not pool then return end
        local amount = component.amount or 0
        if component.missingFraction then amount = math.max(0, pool.max - pool.current) * component.missingFraction end
        if component.healthScaledFraction then
            local health = state.pools.health
            local ratio = health and health.max > 0 and S.Clamp(health.current / health.max, 0, 1) or 0
            amount = pool.max * component.healthScaledFraction * (1 + ratio)
        end
        if component.drain then
            local paid = math.min(pool.current, math.max(0, amount))
            pool.current = pool.current - paid
            state.spent.health = (state.spent.health or 0) + paid
            if pool.current <= 0 then state.dead = true end
            return
        end
        if component.pool == "ultimate" and component.decisiveEligible and amount > 0 then
            amount = amount + (state.stats.decisiveChance or 0)
        end
        if component.pool == "ultimate" and amount > 0
            and E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks).noUltimate then return end
        if component.expectedResource then amount = amount * (multiplier or 1) end
        local poolName = component.pool
        if poolName == "lowest" then poolName = pool == state.pools.magicka and "magicka" or "stamina" end
        CombatCuePassives.RestoreActiveResource(state, poolName, amount,
            component.expectedResource and (multiplier or 1) or nil)
    elseif kind == "utility" then
        state.utility = state.utility + (component.amount or 0)
    elseif (kind == "dot" or kind == "hot") and component.interval and component.interval >= 0.1 and component.duration then
        local tick = S.Copy(component)
        tick.kind = kind == "hot" and "heal" or "direct"
        if kind == "hot" then tick.periodicHeal = true end
        tick.damageClass = tick.damageClass or "periodic"
        tick.skillDot = kind == "dot" and tick.damageClass == "periodic"
            and not tick.isProc and not tick.statusEffect and not tick.pet
        state.effects[component.key or fallbackKey or "proc:dot"] = {
            expires = state.t + component.duration, nextTick = state.t + (component.firstTick or component.interval),
            interval = component.interval, component = tick, multiplier = multiplier, sourceId = sourceId,
            appliedAt = state.t, projected = true, target = component.target }
    end
end
local function advanceUltimate(state, from, to)
    local blockedUntil = from
    for _, effect in pairs(state.effects or {}) do
        if effect.noUltimate and effect.expires > from then blockedUntil = math.max(blockedUntil, effect.expires) end
    end
    local split = math.min(to, blockedUntil)
    local gain = 0
    if split > from then
        gain = CombatCueUltimate.Advance(state.pools.ultimate, state.ultimateAttempts, from, split,
            state.stats and state.stats.decisiveChance, false)
    end
    if to > split then
        gain = gain + CombatCueUltimate.Advance(state.pools.ultimate, state.ultimateAttempts, split, to,
            state.stats and state.stats.decisiveChance)
    end
    return gain
end
local function advanceTimeStep(state, time)
    local dt = math.max(0, time - state.t)
    if state.steadfast and dt > 0.00001 then
        local automatic = CombatCueMitigation.AutoBlockWindow(state, state.t, time)
        if automatic > 0 and automatic < dt - 0.00001 then
            advanceTimeStep(state, state.t + automatic)
            return advanceTimeStep(state, time)
        end
    end
    -- Credit only externally observed target damage for group support.
    local external = (state.target.externalRate or 0) * (state.target.maxHealth or 0)
    if external > 0 and state.effects["set:zens:touch"] then
        local deathAt = state.t + CombatCueLifetime.Health(state.target, state.t, state.targetDamage)
            / state.target.externalRate
        local benefit = external * E.ZenIntegral(state.effects, state.t, math.min(time, deathAt))
        state.utility = state.utility + benefit
        state.contributions.zenGroup = (state.contributions.zenGroup or 0) + benefit
    end
    local health = state.pools.health
    if health and health.max and state.moveUntil then
        -- Conservative heuristic for a user-declared movement window.
        state.utility = state.utility + health.max * 0.005
            * E.MovementSeconds(state.effects, state.t, time, state.moveUntil)
    end
    for _, effect in pairs(state.effects) do
        if effect.utilityPerSecond then
            local ending = math.min(time, effect.expires)
            if effect.target and state.target.lifetime and not state.target.maxHealth then
                ending = math.min(ending, state.target.lifetime)
            end
            state.utility = state.utility + math.max(0, ending - state.t) * effect.utilityPerSecond
        end
    end
    if state.incoming and state.incoming.rate then
        -- Split at expirations so a buff or shield cannot protect past its end.
        while state.t < time - 0.00001 do
            local ending = time
            if state.steadfast then
                local automatic = CombatCueMitigation.AutoBlockWindow(state, state.t, ending)
                if automatic > 0 then ending = math.min(ending, state.t + automatic)
                else
                    local held = CombatCueMitigation.BlockWindow(state, state.t, ending)
                    if held > 0 then ending = math.min(ending, state.t + held) end
                end
            end
            local kilt = state.stacks["set:harpooners-kilt"]
            local lossAt
            if kilt and kilt.count > 0 and kilt.expires > state.t and (state.incoming.directRate or 0) > 0 then
                local interval = math.max(1, 1 / state.incoming.directRate)
                lossAt = state.procCooldowns["set:harpooners-kilt:loss"]
                if not lossAt or lossAt <= state.t then lossAt = state.t + interval end
                state.procCooldowns["set:harpooners-kilt:loss"] = lossAt
                ending = math.min(ending, lossAt)
            end
            local icyAt = CombatCuePassives.IcyAuraNext(state)
            if icyAt and icyAt > state.t then ending = math.min(ending, icyAt) end
            if state.stats.undeathMax and state.stats.undeathMax > 0 then ending = math.min(ending, state.t + 1) end
            if state.poundOfFlesh and state.incoming.rate > 0 then ending = math.min(ending, state.t + 1) end
            for _, effect in pairs(state.effects) do
                if effect.expires > state.t and effect.expires < ending then ending = effect.expires end
            end
            local reactive = state.effects["skill:fatewoven:armor"]
            if reactive and reactive.reactiveArmor and reactive.expires > state.t and state.incoming.rate > 0 and not state.dead then
                local rate = state.incoming.directRate or 0
                local interval = rate > 0 and math.max(0.25, 1 / rate) or 1
                reactive.nextReactiveAt = math.max(state.t, reactive.nextReactiveAt or state.t + interval)
                ending = math.min(ending, reactive.nextReactiveAt)
            end
            local vines = state.effects["skill:vines:reactive"]
            local vineRate = state.incoming.hitRate or state.incoming.directRate or 0
            if vines and vines.reactiveHeal and vines.expires > state.t and vineRate > 0 and state.incoming.rate > 0 and not state.dead then
                vines.nextReactiveHeal = math.max(state.t, vines.nextReactiveHeal
                    or state.t + math.max(vines.reactiveHeal.cooldown, 1 / vineRate))
                ending = math.min(ending, vines.nextReactiveHeal)
            end
            local guard = state.effects["skill:runic-defense:protection"]
            if guard and guard.lowHealthHeal and guard.expires > state.t then
                ending = math.min(ending, state.t + 1)
            end
            for _, shield in pairs(state.shields or {}) do
                if shield.expires > state.t and shield.expires < ending then ending = shield.expires end
                if shield.projectileRule and shield.nextProjectileAt and shield.nextProjectileAt > state.t
                    and shield.nextProjectileAt <= shield.expires then ending = math.min(ending, shield.nextProjectileAt) end
            end
            local serpent = state.effects["set:sea-serpent"]
            local seaEligible = serpent and serpent.seaSerpentRule and serpent.activeBars and serpent.activeBars[state.bar]
                and state.inCombat and state.pools.health and state.pools.health.current >= state.pools.health.max
                and not E.Active(state.effects["set:serpents-rebuke"] or {}, state.t) and state.incoming.rate > 0
            if serpent and not seaEligible then serpent.nextSeaHit = nil end
            if seaEligible then
                local rate = state.incoming.hitRate or state.incoming.directRate or 1
                if rate > 0 then
                    serpent.nextSeaHit = serpent.nextSeaHit or state.t + 1 / rate
                    ending = math.min(ending, serpent.nextSeaHit)
                end
            end
            local volcanic = state.shields and state.shields["skill:volcanic-ward:shield"]
            if volcanic and volcanic.nextHitReduction and not volcanic.nextHitUsed and volcanic.expires > state.t then
                local rate = state.incoming.hitRate or state.incoming.directRate or 0
                if rate > 0 and state.incoming.rate > 0 then
                    volcanic.nextHitAt = volcanic.nextHitAt or state.t + 1 / rate
                    ending = math.min(ending, volcanic.nextHitAt)
                end
            end
            local ward = state.shields and state.shields["skill:runespite:ward"]
            if ward and ward.wardRetaliation and not state.dead and ward.amount > 0 and ward.expires > state.t
                and state.incoming.rate > 0 and (state.incoming.directRate or 0) > 0 then
                ward.nextRetaliation = math.max(state.t, ward.nextRetaliation
                    or state.t + math.max(0.25, 1 / state.incoming.directRate))
                ending = math.min(ending, ward.nextRetaliation)
            end
            local eclipse = state.effects["skill:eclipse:reactive"]
            if eclipse and eclipse.reactiveEclipse and eclipse.expires > state.t and not state.dead then
                local rule = eclipse.reactiveEclipse
                local rate = rule.mode == "heal" and (state.incoming.directRate or 0)
                    or (state.incoming.directTargetRate or ((state.incoming.directRate or 0) * (state.incoming.targetFraction or 0)))
                if rate > 0 and (rule.mode == "heal" or (eclipse.eclipseStage or 0) < 3) then
                    local interval = math.max(rule.cooldown, 1 / rate)
                    eclipse.nextEclipseAt = math.max(state.t, eclipse.nextEclipseAt or state.t + interval)
                    ending = math.min(ending, eclipse.nextEclipseAt)
                end
            end
            local constitution = state.incoming.rate > 0 and state.constitution
            local plan = state.manualBlock
            if plan and not state.blockExhausted and plan.untilTime > state.t then
                ending = math.min(ending, plan.untilTime)
                local block = plan.byBar and plan.byBar[state.bar]
                local pool = block and state.pools[block.pool]
                local drain = block and block.block * plan.rate or 0
                if not pool or (drain > 0 and pool.current <= 0) then
                    state.blockExhausted = true
                elseif drain > 0 then
                    ending = math.min(ending, state.t + pool.current / drain)
                end
            end
            if constitution and constitution.nextAt > state.t and constitution.nextAt < ending then
                ending = constitution.nextAt
            end
            CombatCuePassives.AdvanceSteadfast(state, state.t, ending)
            local modifiers = E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
            local breakTime = CombatCueMitigation.ShieldBreakTime(state, ending - state.t, modifiers)
            if breakTime then ending = math.min(ending, state.t + breakTime) end
            local step = ending - state.t
            if volcanic and volcanic.nextHitReduction and not volcanic.nextHitUsed and volcanic.nextHitAt and volcanic.expires > state.t then
                modifiers = S.Copy(modifiers)
                modifiers.damageTakenMultiplier = (modifiers.damageTakenMultiplier or 1) * (1 - volcanic.nextHitReduction)
            end
            local beforeHealth = state.pools.health and state.pools.health.current
            local devoutRecovery = state.effects["passive:devout-guardian:recovery"]
            CombatCueMitigation.Step(state, step, modifiers)
            -- Recovery remains active up to the exact shield-break boundary.
            local devoutBroken = devoutRecovery and not state.effects["passive:devout-guardian:recovery"]
            if devoutBroken then state.effects["passive:devout-guardian:recovery"] = devoutRecovery end
            for _, shield in pairs(state.shields or {}) do
                local reflected = shield.reflectedPending or 0
                if reflected > 0 then
                    shield.reflectedPending = 0
                    applyAmount(state, { kind = "direct", amount = reflected, reflected = true, isProc = true,
                        canCrit = false, powerScaling = false, damageType = "unknown" }, 1, shield.sourceId)
                end
            end
            CombatCuePatch51.GuardStep(state, step)
            local afterDamage = state.pools.health and state.pools.health.current
            if state.pools.health and state.pools.health.current <= 0 then state.dead = true end
            CombatCueMitigation.AdvanceResources(state, state.t, ending)
            if devoutBroken then state.effects["passive:devout-guardian:recovery"] = nil end
            state.naturalUltimate = (state.naturalUltimate or 0) + advanceUltimate(state, state.t, ending)
            if state.pools.health and state.pools.health.current <= 0 then state.dead = true end
            S.AdvanceGroup(state, state.t, ending)
            state.t = ending
            local pound = state.poundOfFlesh
            if pound and not state.dead and beforeHealth and afterDamage and afterDamage < beforeHealth
                and state.pools.health and state.pools.health.max > 0 then
                local rule = pound.rule
                local hitRate = state.incoming.hitRate or state.incoming.directRate or 0
                local ratio = (beforeHealth + afterDamage) / (2 * state.pools.health.max)
                local expected = CombatCuePassives.PoundOfFleshExpected(rule, ratio, hitRate, step)
                if expected > 0 then
                    applyAmount(state, { kind = "heal", amount = rule.heal, canCrit = false, isProc = true,
                        healthScaleBaseline = pound.healthBaseline }, expected, rule.id)
                    local stamina = state.pools.stamina
                    if stamina then
                        CombatCuePassives.RestoreActiveResource(state, "stamina",
                            math.max(0, stamina.max - stamina.current) * rule.stamina * expected, 0, ending)
                    end
                end
            end
            if not state.dead and icyAt and icyAt <= ending + 0.00001 then CombatCuePassives.TriggerIcyAura(state, ending) end
            if seaEligible and serpent.nextSeaHit and serpent.nextSeaHit <= ending + 0.00001 then
                serpent.nextSeaHit = nil
                if not state.dead then CombatCueBonuses.TriggerSeaSerpent(state, serpent.seaSerpentRule.duration, ending) end
            end
            if volcanic and volcanic.nextHitAt and volcanic.nextHitAt <= ending + 0.00001 then volcanic.nextHitUsed = true; volcanic.nextHitAt = nil end
            for key, shield in pairs(state.shields or {}) do
                if shield.projectileRule and shield.nextProjectileAt and shield.nextProjectileAt <= ending + 0.00001 then
                    local rule = shield.projectileRule
                    if (shield.absorbed or 0) > (shield.projectileCredited or 0) + 0.00001 and not state.dead then
                        shield.projectileHits = (shield.projectileHits or 0) + 1
                        shield.projectileCredited = shield.absorbed
                        if rule.ultimate then applyEvent(state, { kind = "resource", pool = "ultimate",
                            amount = rule.ultimate, decisiveEligible = true }, 1, nil, shield.sourceId) end
                        if rule.heroism then applyHealBuffs(state, state.effects,
                            { { name = "major heroism", duration = rule.heroism } }, ending, 1, true) end
                        if rule.retaliation and (state.incoming.targetFraction or 0) > 0 then
                            applyAmount(state, rule.retaliation, S.Clamp(state.incoming.targetFraction, 0, 1), shield.sourceId)
                        end
                    end
                    local rate = (state.incoming.hitRate or 0) * (shield.projectileFraction or 0)
                    if shield.projectileHits >= rule.hits or shield.amount <= 0 or rate <= 0 then
                        shield.amount, shield.nextProjectileAt = 0, nil
                        shield.expires = math.min(shield.expires, ending)
                    else
                        shield.nextProjectileAt = ending + 1 / rate
                    end
                end
                if shield.endHeal and (shield.amount <= 0 or shield.expires <= ending + 0.00001) then
                    local heal = shield.endHeal; shield.endHeal = nil
                    if not state.dead then applyAmount(state, heal, 1, shield.sourceId) end
                end
                if shield.endResource and (shield.amount <= 0 or shield.expires <= ending + 0.00001) then
                    local resource = shield.endResource; shield.endResource = nil
                    local eligible = not shield.endResourceOnlyOnBreak or (shield.amount <= 0 and shield.expires > ending + 0.00001)
                    if not state.dead and eligible then applyEvent(state, resource, 1, nil, shield.sourceId) end
                end
                if shield.absorbExplosion and (shield.amount <= 0 or shield.expires <= ending + 0.00001) then
                    explodeShield(state, key)
                end
            end
            if ward and ward.wardRetaliation and ward.nextRetaliation and ward.nextRetaliation <= ending + 0.00001
                and ward.expires >= ending and not state.dead then
                local retaliation = ward.wardRetaliation
                ward.wardRetaliation, ward.nextRetaliation = nil, nil
                if (state.incoming.targetFraction or 0) > 0 and retaliation.amount > 0 then
                    applyAmount(state, retaliation, S.Clamp(state.incoming.targetFraction, 0, 1), ward.sourceId)
                end
            end
            if eclipse and eclipse.reactiveEclipse and eclipse.nextEclipseAt and eclipse.nextEclipseAt <= ending + 0.00001
                and eclipse.expires >= ending and not state.dead then
                local rule = eclipse.reactiveEclipse
                local rate = rule.mode == "heal" and (state.incoming.directRate or 0)
                    or (state.incoming.directTargetRate or ((state.incoming.directRate or 0) * (state.incoming.targetFraction or 0)))
                if rate > 0 then
                    eclipse.eclipseStage = (eclipse.eclipseStage or 0) + 1
                    if rule.mode == "heal" then
                        applyAmount(state, { kind = "heal", amount = rule.heal, classSkill = rule.classSkill,
                            skillClassName = rule.skillClassName }, 1, eclipse.sourceId)
                    elseif rule.mode == "damage" and rule.stages[eclipse.eclipseStage] then
                        applyAmount(state, rule.stages[eclipse.eclipseStage], 1, eclipse.sourceId)
                    end
                    eclipse.nextEclipseAt = ending + math.max(rule.cooldown, 1 / rate)
                end
            end
            if reactive and reactive.reactiveArmor and reactive.nextReactiveAt
                and reactive.nextReactiveAt <= ending + 0.00001 and reactive.expires >= ending and not state.dead then
                local rule = reactive.reactiveArmor
                local erudite, ultimate = CombatCuePassives.EruditeTrigger(state, ending)
                if erudite then
                    local buffs = { { name = "major vitality", duration = erudite.duration } }
                    applyHealBuffs(state, state.effects, buffs, ending, 1, true)
                    for _, ally in ipairs(state.groupPools or {}) do
                        if not ally.projectedDead and ally.current > 0 then
                            ally.effects = ally.effects or {}
                            applyHealBuffs(state, ally.effects, buffs, ending, 1, false)
                        end
                    end
                    if state.incoming.targetFraction and state.incoming.targetFraction > 0 then
                        local cowardice = E.NamedDebuff("minor cowardice", erudite.duration)
                        cowardice.key = "passive:erudite:minor-cowardice"
                        applyEvent(state, cowardice, 1, nil, reactive.sourceId)
                        state.effects[cowardice.key].expires = ending + erudite.duration
                    end
                    if ultimate > 0 then
                        applyEvent(state, { kind = "resource", pool = "ultimate", amount = ultimate }, 1, nil, "passive:erudite")
                    end
                end
                if (state.incoming.targetFraction or 0) > 0 then
                    local breach = E.NamedDebuff("minor breach", rule.breachDuration)
                    breach.key = "skill:fatewoven:breach"
                    applyEvent(state, breach, 1, nil, reactive.sourceId)
                end
                local gate = "skill:cruxweaver:crux"
                if rule.cruxCooldown and (state.cooldowns[gate] or 0) <= ending then
                    local before = M.Count(state.stacks, "name:crux", ending)
                    if before < 3 then
                        applyMechanics(state, { { key = "name:crux", generate = 1, cap = 3, duration = 30 } }, ending)
                        if rule.fortune then applyEvent(state, rule.fortune, 1, nil, reactive.sourceId) end
                    end
                    state.cooldowns[gate] = ending + rule.cruxCooldown
                end
                local rate = state.incoming.directRate or 0
                reactive.nextReactiveAt = ending + (rate > 0 and math.max(0.25, 1 / rate) or 1)
            end
            if lossAt and ending >= lossAt - 0.00001 and not state.dead then
                CombatCueBonuses.LoseKilt(state)
                state.procCooldowns["set:harpooners-kilt:loss"] = state.t + math.max(1, 1 / state.incoming.directRate)
            end
            if vines and vines.reactiveHeal and vines.nextReactiveHeal and vines.nextReactiveHeal <= ending + 0.00001
                and vines.expires >= ending and vineRate > 0 and not state.dead then
                local rule = vines.reactiveHeal
                if afterDamage and beforeHealth and afterDamage < beforeHealth then
                    applyAmount(state, { kind = "heal", amount = rule.amount, barScaling = rule.barScaling,
                        classSkill = rule.classSkill, skillClassName = rule.skillClassName }, 1, vines.sourceId)
                end
                vines.nextReactiveHeal = ending + math.max(rule.cooldown, 1 / vineRate)
            end
            if guard and guard.lowHealthHeal and guard.expires >= ending and not state.dead
                and beforeHealth and afterDamage and afterDamage < beforeHealth
                and afterDamage < state.pools.health.max * guard.lowHealthHeal.threshold then
                local rule = guard.lowHealthHeal
                state.effects["skill:runic-defense:protection"] = nil
                applyAmount(state, { kind = "heal", amount = rule.amount, powerScaling = false,
                    healthScaleBaseline = rule.healthScaleBaseline }, 1, guard.sourceId)
                if rule.armor and (state.cooldowns["skill:runeguard:armor"] or 0) <= state.t then
                    applyEvent(state, { kind = "buff", key = "skill:runeguard:armor", duration = rule.armorDuration,
                        armorBonus = rule.armor }, 1, nil, guard.sourceId)
                    state.cooldowns["skill:runeguard:armor"] = state.t + rule.cooldown
                end
            end
            -- Continuous incoming pressure approximates a damaging hit when
            -- Constitution is ready. No incoming observation means no refund.
            if constitution and not state.dead and constitution.nextAt <= ending + 0.00001 then
                for _, key in ipairs({ "magicka", "stamina" }) do
                    CombatCuePassives.RestoreActiveResource(state, key, constitution.amount, nil, ending)
                end
                constitution.nextAt = ending + constitution.cooldown
            end
        end
        state.t = time
    else
        CombatCuePassives.AdvanceSteadfast(state, state.t, time)
        local transfer = CombatCuePatch51.GuardStep(state, dt)
        if transfer and transfer > 0 and state.pools.health and state.pools.health.current <= 0 then state.dead = true end
        CombatCueMitigation.AdvanceResources(state, state.t, time)
        state.naturalUltimate = (state.naturalUltimate or 0) + advanceUltimate(state, state.t, time)
        S.AdvanceGroup(state, state.t, time)
        state.t = time
    end
end

-- Sample projected resource changes only when a rewind can be considered.
-- Small steps retain recovery caps and incoming-damage changes in the history.
local function advanceTimeCore(state, time)
    if not state.rewindHistory then return advanceTimeStep(state, time) end
    CombatCueState.RecordResources(state.rewindHistory, state.t, state.pools)
    while state.t < time - 0.000001 do
        advanceTimeStep(state, math.min(time, state.t + 0.2))
        CombatCueState.RecordResources(state.rewindHistory, state.t, state.pools)
    end
    if state.t < time then state.t = time end
end
local function advanceTimeBase(state, time)
    if not state.devoutGuardian then return advanceTimeCore(state, time) end
    CombatCuePassives.ActivateDevoutGuardian(state)
    while state.t < time - 0.000001 do
        local nextAt = CombatCuePassives.DevoutGuardianNext(state)
        advanceTimeCore(state, nextAt and math.min(time, nextAt) or time)
        CombatCuePassives.ActivateDevoutGuardian(state)
    end
    if state.t < time then state.t = time end
end
local function advanceTime(state, time)
    local h = state.highland
    while h and h.nextTick and h.nextTick <= time + 0.000001 do
        advanceTimeBase(state, math.max(state.t, h.nextTick))
        CombatCueBonuses.TickHighland(state)
    end
    advanceTimeBase(state, math.max(state.t, time))
end
local function burstMultiplier(state, event, at)
    local rule, multiplier = event.component.storedBurst, event.multiplier or 1
    if not rule then return multiplier end
    local target = S.Copy(state.target)
    target.health = L.Health(target, at, state.targetDamage)
    target.pvpTime = at
    local base = D.Amount(event.component, event.component.snapshotStats or state.stats, target,
        E.Modifiers(state.effects, at, state.pools, state.bar, state.stacks)) * multiplier
    if base <= 0 then return multiplier end
    local bonus = math.min(base * rule.maxBonus, (event.storedDamage or 0) * rule.fraction)
    return multiplier * (1 + math.max(0, bonus) / base)
end

function Sim.Advance(state, untilTime)
    untilTime = math.max(state.t, math.min(untilTime, state.horizon))
    -- A hard limit protects against malformed custom tick definitions.
    local processed = 0
    for _ = 1, 256 do
        local nextTime, nextKey, pendingIndex, furyTime = nil, nil, nil, nil
        local mark = state.effects["skill:fury:mark"]
        if mark and mark.furyMark and mark.expires >= state.t then
            local health = L.Health(state.target, state.t, state.targetDamage)
            local rate = state.target.maxHealth and (state.target.externalRate or 0)
                or (state.target.lifetime and state.target.lifetime > 0
                    and (state.target.health or 1) / state.target.lifetime or 0)
            local crossing = health > 0 and (health <= mark.furyMark.threshold + 0.00000001 and state.t
                or (rate > 0 and state.t + (health - mark.furyMark.threshold) / rate)) or nil
            if crossing and crossing <= mark.expires + 0.00001 and crossing <= untilTime + 0.00001 then
                nextTime, furyTime = crossing, crossing
            end
        end
        for key, effect in pairs(state.effects) do
            if effect.nextTick and effect.nextTick <= effect.expires + 0.00001
                and effect.nextTick <= untilTime + 0.00001
                and (not nextTime or effect.nextTick < nextTime
                    or (effect.nextTick == nextTime and nextKey and tostring(key) < tostring(nextKey))) then
                nextTime, nextKey, furyTime = effect.nextTick, key, nil
            end
        end
        for index, event in ipairs(state.pending) do
            if event.time <= untilTime + 0.00001 and (not nextTime or event.time < nextTime) then
            nextTime, nextKey, pendingIndex, furyTime = event.time, nil, index, nil
            end
        end
        if not nextTime then break end
        processed = processed + 1
        if eventBudget then
            if eventBudget.count >= eventBudget.limit then state.simTruncated = true; return end
            eventBudget.count = eventBudget.count + 1
        end
        advanceTime(state, math.max(state.t, nextTime))
        if furyTime then
            local rule = mark.furyMark
            state.effects["skill:fury:mark"] = nil
            applyAmount(state, rule.explosion, rule.multiplier or 1, rule.sourceId)
        elseif pendingIndex then
            local event = table.remove(state.pending, pendingIndex)
            local rule = event.component.storedBurst
            local alive = not L.Expired(state.target, state.t, state.targetDamage)
            local multiplier = rule and burstMultiplier(state, event, state.t) or event.multiplier
            if event.component.rallyEnd then multiplier = multiplier * 3 end
            if event.component.kind == "cleverPotion" then
                CombatCueBonuses.CleverPotion(state)
            elseif event.component.kind == "mendPulse" then
                CombatCueMend.Pulse(state, true, applyAmount)
            elseif event.component.kind == "nothingWastedDecay" then
                if CombatCuePassives.DecayNothingWasted(state) then syncMaxResources(state) end
            elseif event.component.kind == "frenzyTick" then
                CombatCueFrenzy.Tick(state)
            elseif event.component.kind == "wildfireTrigger" then
                CombatCuePassives.ResolveWildfire(state, event.component)
            elseif event.component.kind == "pillagerPulse" then
                CombatCueBonuses.PillagerPulse(state, event.component)
            elseif event.component.kind == "calculatedDefenseResolve" then
                CombatCuePassives.ResolveCalculatedDefense(state, event.component.serial)
            else
                applyEvent(state, event.component, multiplier, event.key, event.sourceId)
            end
            if state.channelFailed then return end
            if rule and rule.heal and alive and not state.dead then
                applyEvent(state, rule.heal, 1, "light:healing", event.sourceId)
            end
        else
            local effect = state.effects[nextKey]
            local ramp = (effect.component.rampPercent or 0) + 1
            if effect.component.statusPulse then
                -- The application occurs at cast time. Exclude the expiry boundary.
                if state.t < effect.expires - 0.00001 then
                    applyElementalPulse(state, effect.multiplier, effect.sourceId)
                end
            elseif effect.component.kind == "resource" then
                local tick = S.Copy(effect.component)
                tick.amount = (tick.amount or 0) * (effect.multiplier or 1)
                applyEvent(state, tick, 1, nextKey, effect.sourceId)
            else
                local before = state.damage
                local linear = math.min(effect.component.linearRampMax or 0,
                    (effect.component.linearRampStep or 0) * (effect.tickCount or 0))
                applyAmount(state, effect.component, (effect.multiplier or 1) * (effect.stackCount or 1)
                    * ramp ^ (effect.tickCount or 0) * (1 + linear), effect.sourceId)
                if effect.wildfireSource and state.damage > before then effect.wildfireHit = true end
                if effect.component.bastionUltimate and state.inCombat and not state.dead and state.pools.health
                    and state.pools.health.current >= state.pools.health.max - 0.00001 then
                    applyEvent(state, { kind = "resource", pool = "ultimate", amount = effect.component.bastionUltimate },
                        1, "passive:bastion-of-light:ultimate", effect.sourceId)
                end
                if effect.component.statusOnTick and state.damage > before then
                    local family = effect.component.statusOnTick
                    local chance = S.Clamp(effect.multiplier or 1, 0, 1)
                    local tick = D.StatusDot({ damageType = family })
                    if family == "bleed" and tick and chance > 0 then
                        applyStatus(state, { damageType = "bleed" }, chance, effect.sourceId)
                    elseif tick and chance > 0 then
                        CombatCueEffects.TrackStatus(state.effects, family, chance, state.t)
                        CombatCueEffects.StatusProc(state.effects, family, chance, state.t,
                            (state.stats.staffBonus or {}).frostStaff, state.tundrasMaw and state.tundrasMaw.duration)
                        triggerProcs(state, { damageType = family }, effect.sourceId, "status", nil, chance)
                        for _, old in pairs(state.effects) do
                            if old.statusFamily == family then old.multiplier = (old.multiplier or 1) * (1 - chance) end
                        end
                        state.statusSequence = (state.statusSequence or 0) + 1
                        applyAmount(state, tick, chance, "status:" .. family)
                        state.effects["status:" .. family .. ":" .. state.statusSequence] = {
                            statusFamily = family, expires = state.t + 4, nextTick = state.t + 2,
                            interval = 2, component = tick, multiplier = chance, sourceId = effect.sourceId,
                            appliedAt = state.t, projected = true }
                    end
                end
                if effect.component.thriveInChaos and not effect.thriveGranted and state.damage > before then
                    effect.thriveGranted = true
                    local key = "skill:thrive:power"
                    local prior = state.effects[key]
                    local count = math.max(1, math.min(6, state.areaCounts and state.areaCounts[effect.sourceId] or 1))
                    local stacks = math.min(6, count + (prior and prior.expires > state.t and prior.thriveStacks or 0))
                    state.effects[key] = { expires = state.t + 15, damageMultiplier = 1 + effect.component.thriveInChaos * stacks,
                        thriveStacks = stacks, trackName = "thrive in chaos", projected = true }
                end
                if effect.component.recordsDamageTick and state.damage > before then effect.lastDamageTick = state.t end
                if effect.component.skillDot and state.damage > before
                    and not L.Expired(state.target, state.t, state.targetDamage) then
                    local explosion = CombatCueBonuses.ProjectAzureblight(state)
                    if explosion then applyAmount(state, explosion, 1, "set:azureblight") end
                end
                local rune = state.procs and state.procs["set:runecarver"]
                if effect.component.skillDot and state.damage > before and ((effect.tickCount or 0) + 1) % 3 == 0
                    and rune and rune.activeBars and rune.activeBars[state.bar] then
                    applyAmount(state, rune.effects[1], 1, rune.key)
                end
            end
            effect.tickCount = (effect.tickCount or 0) + 1
            effect.nextTick = effect.nextTick + effect.interval
        end
    end
    if processed >= 256 then state.simTruncated = true; return end
    advanceTime(state, untilTime)
    for key, effect in pairs(state.effects) do
        if effect.expires < untilTime - 0.00001 then state.effects[key] = nil end
    end
    for id, effects in pairs(state.secondaryEffects) do
        for key, effect in pairs(effects) do
            if effect.expires <= untilTime then effects[key] = nil end
        end
        if not next(effects) then state.secondaryEffects[id] = nil end
    end
end

-- Restore only player-owned visible status DoTs. Tick phase is inferred
-- from the remaining duration and is subject to client verification.
function Sim.RestoreStatusDots(snapshot, names)
    if type(snapshot) ~= "table" or type(names) ~= "table" then return end
    snapshot.effects = snapshot.effects or {}
    for damageType, name in pairs({ fire = "burning", poison = "poisoned", bleed = "hemorrhaging" }) do
        local visible = names[name]
        if visible and visible.mine == true and S.Finite(visible.remaining)
            and visible.remaining > 0 and visible.remaining <= 4.05 then
            local present = false
            for _, effect in pairs(snapshot.effects) do
                if effect.statusFamily == damageType and effect.expires > 0 then present = true; break end
            end
            local tick = D.StatusDot({ damageType = damageType })
            if not present and tick then
                local remaining = math.min(4, visible.remaining)
                local phase = remaining % 2
                if phase < 0.00001 then phase = 2 end
                local effect = { statusFamily = damageType, expires = remaining, nextTick = phase,
                    interval = 2, component = tick, multiplier = 1, sourceId = "status:" .. damageType }
                if damageType == "bleed" then
                    local stacks = S.Finite(visible.stacks) and math.floor(visible.stacks) or 1
                    stacks = S.Clamp(stacks, 1, 3)
                    effect.hemorrhageMass, effect.hemorrhageStacks = 1, stacks
                    effect.multiplier = 1 + 0.25 * (stacks - 1)
                end
                snapshot.effects["status:" .. damageType .. ":observed"] = effect
            end
        end
    end
end

function Sim.New(snapshot, horizon)
    local state = S.Copy(snapshot)
    if state.target then state.target.flanking = state.assumeFlanking == true end
    state.t, state.horizon = snapshot.t or 0, horizon
    state.shieldEvidenceStart = state.t
    state.wardMasterBaseline = state.observedBracing
        and CombatCueMitigation.ShieldUntil(state, state.t) > state.t
        and ((state.stats.champion or {}).wardMaster or 0) or 0
    state.painsRefugeBaseline = CombatCueMitigation.PainsRefugeAt(
        (state.stats.champion or {}).painsRefuge, state.negativeEffects, state.t)
    if (state.offBalanceUntil or 0) > state.t and not state.offBalanceImmuneUntil then
        state.offBalanceImmuneUntil = state.offBalanceUntil + 15
    end
    state.effects, state.pending, state.stacks = state.effects or {}, state.pending or {}, state.stacks or {}
    CombatCuePassives.AdvanceSteadfast(state, state.t, state.t)
    state.damage, state.healing, state.utility, state.penalty = 0, 0, 0, 0
    state.prevented, state.weaveDamage, state.targetDamage, state.earlyDamage = 0, 0, 0, 0
    state.groupPrevented = 0
    state.secondaryDamage, state.secondaryEffects = {}, {}
    state.corpseExpiries = state.corpseExpiries or {}
    state.contributions, state.spent = {}, {}
    state.frenzyHealthSpent = 0
    state.breakdown, state.breakdownCount = {}, 0
    state.initialUltimate = state.pools.ultimate and state.pools.ultimate.current or 0
    state.naturalUltimate = 0
    state.cooldowns, state.sequence = state.cooldowns or {}, {}
    state.procCooldowns = state.procCooldowns or {}
    state.procProbability = state.procProbability or {}
    state.procOrder = {}
    for key in pairs(state.procs or {}) do state.procOrder[#state.procOrder + 1] = key end
    table.sort(state.procOrder)
    for _, ally in ipairs(state.groupPools or {}) do
        local effect = (ally.effects or {})["minor-toughness"]
        if effect and effect.expires > state.t then
            syncAllyToughness(ally, state.t)
            state.pending[#state.pending + 1] = { time = effect.expires,
                component = { kind = "groupToughnessExpire", index = ally.index } }
        end
    end
    for _, effect in pairs(state.effects) do
        if effect.maxResourceBonus or effect.maxHealthBonus or effect.maxMagickaBonus or effect.maxStaminaBonus or effect.nothingWastedBonus then
            state.hasMaxResourceBonus = true
            if effect.expires > state.t and not effect.nothingWastedBonus then state.pending[#state.pending + 1] = {
                time = effect.expires, component = { kind = "resourceMaxSync" } } end
        end
        if effect.reactiveHeal then scheduleReactiveExpiry(state, effect) end
        if effect.triggeredProc and effect.expires > state.t then registerTriggeredProc(state, effect.triggeredProc) end
    end
    for key, effect in pairs(state.effects) do
        if not effect.wildfireSource then CombatCuePassives.ScheduleWildfire(state, key, not effect.projected) end
    end
    state.stats = state.statsByBar and state.statsByBar[state.bar] or state.stats
    state.baseStats = state.stats
    if state.scion then
        local bonus = state.scion.bonus
        if state.statsByBar then
            local bars = {}
            for bar, stats in pairs(state.statsByBar) do bars[bar] = scionStats(stats, -bonus) end
            state.statsByBar, state.baseStats = bars, bars[state.bar] or scionStats(state.stats, -bonus)
        else state.baseStats = scionStats(state.stats, -bonus) end
        state.stats = scionStats(state.baseStats, bonus)
    end
    if state.goliath then
        local bonus = state.goliath.bonus
        local function withoutForm(stats)
            local base = transformedStats(stats, -bonus)
            return base
        end
        if state.statsByBar then
            local bars = {}
            for bar, stats in pairs(state.statsByBar) do bars[bar] = withoutForm(stats) end
            state.statsByBar = bars
            state.baseStats = bars[state.bar] or withoutForm(state.stats)
        else state.baseStats = withoutForm(state.stats) end
        state.stats = transformedStats(state.baseStats, bonus)
        if state.goliath.bash and state.manualBash then
            local nextAt = state.t + 60 / state.manualBash.perMinute
            if nextAt < state.goliath.expires then
                state.pending[#state.pending + 1] = { time = nextAt, component = { kind = "goliathBash" } }
            end
        end
    end
    if (state.stats.baselineMaxResourceBonus or 0) > 0 or (state.stats.baselineMaxHealthBonus or 0) > 0
        or (state.stats.baselineMaxMagickaBonus or 0) > 0 or (state.stats.baselineMaxStaminaBonus or 0) > 0 then state.hasMaxResourceBonus = true end
    syncMaxResources(state)
    state.trackChilled = state.stats and state.stats.conditionalSets and state.stats.conditionalSets.frostbite ~= nil
    for _, barStats in pairs(state.statsByBar or {}) do
        if barStats.conditionalSets and barStats.conditionalSets.frostbite then state.trackChilled = true; break end
    end
    if state.highland then state.highland.nextTick = nil end
    CombatCueBonuses.SyncHighland(state)
    return state
end

-- Project a successful manual weapon weave against the active charge pool.
local function projectCrystalWeapon(state, rate)
    local effect = state.effects["skill:crystal-weapon:charges"]
    local rule = effect and effect.weaponCharges
    if not rule or effect.expires <= state.t or rule.remaining <= 0 then return end
    local spent = math.min(rate, rule.remaining)
    local first = math.min(spent, rule.firstRemaining)
    local other = spent - first
    local function hit(amount, weight)
        if weight <= 0 then return end
        applyAmount(state, { kind = "direct", amount = amount, damageType = "physical", barScaling = true,
            applyConditionalChampion = true, hitProbability = rate }, weight, "crystal-weapon")
    end
    hit(rule.first, first)
    hit(rule.other, other)
    rule.firstRemaining, rule.remaining = rule.firstRemaining - first, rule.remaining - spent
    applyEvent(state, { kind = "debuff", key = "skill:crystal-weapon:armor", target = true,
        duration = rule.armorTime, armorReduction = rule.armor * rate }, 1, nil, "crystal-weapon")
    if rule.remaining <= 0.00001 then state.effects["skill:crystal-weapon:charges"] = nil end
end
local function grantDeathTouch(state, reward)
    if not reward then return end
    applyEvent(state, { kind = "resource", pool = "ultimate", amount = reward.ultimate }, 1, nil, "passive:malevolent-promise")
    local distance = state.target and state.target.distanceMeters
    if reward.glean and S.Finite(distance) and distance <= reward.glean then
        for _, pool in ipairs({ "magicka", "stamina" }) do
            applyEvent(state, { kind = "resource", pool = pool, amount = 666 }, 1, nil, "passive:death-gleaning")
        end
    end
end
function Sim.Cast(original, action, options)
    options = options or {}
    local state = S.CopyState(original)
    state.procConfidence = options.procConfidence or 0.8
    state.groupUltimateValue = math.max(0, math.min(10000, options.groupUltimateValue or 0))
    state.groupSlayerValue = math.max(0, math.min(100000, options.groupSlayerValue or 0))
    state.controlValue = options.controlValue or 0
    state.resourcePenalty, state.resourceReserve = options.resourcePenalty or 0, options.reserve or 0
    if state.dead then return nil, "incoming damage exceeds health", state end
    if action.portal and (not state.portalAllowed or state.portalUsed) then return nil, "portal traversal not assumed" end
    if action.controlReactive then
        local field = state.effects["skill:defensive-rune:field"]
        if field and field.expires > state.t then return nil, "defensive rune already active" end
        if state.controlUsed or state.target.controlImmune ~= false or (options.controlValue or 0) <= 0
            or not state.incoming or (state.incoming.directTargetRate or 0) <= 0 then
            return nil, "reactive control unavailable"
        end
    end
    if action.control then
        if action.control.npcOnly and state.target.kind ~= "npc" then return nil, "NPC control only" end
        if state.target.controlImmune ~= false then return nil, "target control susceptibility unknown or immune" end
        if action.control.facing and state.target.controlFacing ~= true then return nil, "target facing unknown or away" end
        if state.controlUsed or (state.controlUntil or 0) > state.t then return nil, "target control already forecast" end
        if (options.controlValue or 0) <= 0 then return nil, "control utility disabled" end
    end
    if action.resurrection and (not state.groupDeadCount or state.groupDeadCount < 1 or state.resurrectionUsed
        or state.resurrectionTargets == 0) then
        return nil, "no available resurrection target"
    end
    if action.siegeShield and (not state.incoming or (state.incoming.siegeFraction or 0) <= 0) then
        return nil, "no assumed incoming siege damage in the field"
    end
    if action.requiresStructure and not state.target.structure then return nil, "structure target not declared" end
    if state.target.structure and not action.requiresStructure and not S.SupportAction(action) then
        return nil, "attack against structure unverified"
    end
    if action.guardBond and (not CombatCuePatch51.ValidGuardPlan(state.guardPlan) or state.guardBond) then
        return nil, "guard target unavailable or already bonded"
    end
    if action.glyphic then
        if action.glyphic.combatOnly and not state.inCombat then return nil, "glyphic requires combat" end
        local field = state.effects["skill:glyphic:field"]
        if field and field.expires > state.t then return nil, "glyphic already active" end
    end
    if state.target.noTarget and not S.SupportAction(action) then return nil, "no hostile target" end
    if state.target.noTarget and action.frenzyToggle and not state.frenzy then return nil, "no hostile target" end
    if action.cleanse and not action.optionalCleanse and CombatCueCleanse.Count(state.cleanseEffects, state.t) == 0 then return nil, "no visible cleanse candidates" end
    local liveBlocked = #state.sequence == 0 and action.liveReady == false
    if liveBlocked and not action.resourceBlocked then return nil, "currently unavailable" end
    local swap = action.bar ~= state.bar and (options.swapTime or 0.8) or 0
    if swap > 0 and not options.allowSwap then return nil, "swap disabled" end
    local start = state.t + swap
    if start >= state.horizon - 0.00001 then return nil, "outside horizon" end
    if L.Expired(state.target, start, state.targetDamage) then return nil, "target expires" end
    if (action.mendLight or action.mendHeavy) and not state.mend then return nil, "Mend toggle inactive" end
    if state.mend and ((action.kind == "heavy" and not action.mendHeavy)
        or (action.kind == "light" and not action.mendLight)) then return nil, "weapon attack replaced by Mend" end
    if action.overloadHeavy and not state.overload then return nil, "overload inactive" end
    if action.kind == "heavy" and state.overload and not action.overloadHeavy then return nil, "weapon heavy replaced by overload" end
    if (action.requiresGoliathInactive or action.requiresScionInactive)
        and ((state.goliath and state.goliath.expires > start) or (state.scion and state.scion.expires > start)) then
        return nil, "transformation active"
    end
    if (state.cooldowns[action.key] or 0) > start then return nil, "cooldown" end
    Sim.Advance(state, start)
    if state.simTruncated then return nil, "event budget" end
    if state.dead then return nil, "incoming damage exceeds health", state end
    if L.Expired(state.target, start, state.targetDamage) then return nil, "target expires" end
    if action.vinesAlly then
        -- The player aims manually. Forecast the lowest observed living ally.
        local selected
        for _, ally in ipairs(state.groupPools or {}) do
            if ally.max > 0 and ally.current > 0 and (not selected or ally.current / ally.max < selected.current / selected.max
                or (ally.current / ally.max == selected.current / selected.max and (ally.index or 0) < (selected.index or 0))) then
                selected = ally
            end
        end
        if not selected then return nil, "no observable ally for targeted vines" end
        state.healTargets = state.healTargets or {}
        state.healTargets["skill:natures-grasp:target"] = { index = selected.index or 0, expires = start + 11 }
        local cooldown = "skill:natures-grasp:ultimate"
        if action.vinesAlly.burst and state.inCombat and selected.current / selected.max < 0.6
            and (state.cooldowns[cooldown] or 0) <= start then
            local ultimate = state.pools.ultimate
            if ultimate then ultimate.current = math.min(ultimate.max, ultimate.current + 10) end
            state.cooldowns[cooldown] = start + 4
        end
    end
    if action.requiresObservedPet then
        local observed = false
        for _, event in ipairs(state.pending) do
            if event.component and event.component.petFamily == action.requiresObservedPet
                and event.time >= start and event.time <= math.min(state.horizon, start + 20) then
                observed = true
                break
            end
        end
        if not observed or L.Health(state.target, start, state.targetDamage) <= 0.5 then
            return nil, "no observed eligible pet attacks"
        end
    end
    if action.vinesSelfTarget then
        local health = state.pools.health
        local selfTarget = health and health.max > 0
        if selfTarget then
            for _, ally in ipairs(state.groupPools or {}) do
                if ally.max > 0 and ally.current / ally.max < health.current / health.max then selfTarget = false; break end
            end
        end
        action = S.Copy(action)
        if not selfTarget then action.effects = {} else
            for _, effect in ipairs(action.effects or {}) do
                if effect.vinesTargetMark then
                    local rate = state.incoming and (state.incoming.directTargetRate or 0) or 0
                    local delay = rate > 0 and math.max(0.1, 1 / rate) or nil
                    if delay and delay < effect.duration then effect.delay = delay else effect.disabled = true end
                end
            end
            for i = #action.effects, 1, -1 do if action.effects[i].disabled then table.remove(action.effects, i) end end
        end
    end
    -- A marked target permits one free Flying Blade jump.
    local flyingMark = state.effects["skill:flying-blade:mark"]
    local consumeFlying = action.flyingBlade and flyingMark and flyingMark.sourceId == action.id and flyingMark.expires > start
    if consumeFlying then
        action = S.Copy(action)
        action.effects[1].amount, action.effects[1].onHitEffect = action.flyingBlade.jump, nil
        action.costs = {}
    end
    -- Budding Seeds reactivation consumes the existing field and blooms immediately.
    local seed = state.effects["skill:seed:bloom"]
    if action.seedBloom and seed and seed.sourceId == action.id and seed.expires > start then
        action = S.Copy(action)
        local bloom = action.effects[1]
        bloom.kind, bloom.duration, bloom.interval, bloom.firstTick = "heal", nil, nil, nil
        action.effects, action.costs = { bloom }, {}
    end
    local conditions = action.conditions or {}
    local healthPool = state.pools.health
    if conditions.playerHealthMax and healthPool and healthPool.max > 0
        and healthPool.current / healthPool.max > conditions.playerHealthMax then return nil, "health gate" end
    if conditions.window and conditions.window ~= "any" then
        local low = L.Health(state.target, start, state.targetDamage) <= (conditions.targetHealthMax or 0)
        local off = (state.offBalanceUntil or 0) > start
        if (conditions.window == "low" and not low) or (conditions.window == "offbalance" and not off)
            or (conditions.window == "either" and not (low or off)) then return nil, "combat window closed" end
    end
    state.bar = action.bar
    state.baseStats = state.statsByBar and state.statsByBar[action.bar] or state.baseStats
    state.stats = state.scion and scionStats(state.baseStats, state.scion.bonus)
        or (state.goliath and transformedStats(state.baseStats, state.goliath.bonus) or state.baseStats)
    if swap > 0 then CombatCueBonuses.SyncHighland(state) end
    if swap > 0 and state.statsByBar then
        -- Preserve the current pool fraction when a bar changes maximum stats.
        for key, fields in pairs({ health = "maxHealth", magicka = "maxMagicka", stamina = "maxStamina" }) do
            local pool, maximum = state.pools[key], state.stats[fields]
            if pool and maximum and maximum > 0 and pool.max > 0 then
                pool.current, pool.max = pool.current / pool.max * maximum, maximum
            end
        end
        if state.pools.magicka and state.stats.magickaRecovery then state.pools.magicka.regen = state.stats.magickaRecovery / 2 end
        if state.pools.stamina and state.stats.staminaRecovery then state.pools.stamina.regen = state.stats.staminaRecovery / 2 end
        if state.pools.health and state.stats.healthRecovery then state.pools.health.regen = state.stats.healthRecovery / 2 end
    end
    if swap > 0 then
        syncMaxResources(state)
        triggerProcs(state, {}, action.id or action.key, "swap")
    end
    local rate = math.max(0, math.min(1, (options.weaveRates and options.weaveRates[action.bar]) or options.weaveRate or 0))
    if state.randomState then rate = CombatCueProbability.Roll(state.randomState, rate) and 1 or 0 end
    if rate > 0 and not action.noWeave and (not state.target.noTarget or state.mend) then
        if state.mend then
            CombatCueMend.Pulse(state, false, applyAmount)
        else
        local weave = state.weaves and state.weaves[action.bar]
        local overload, ultimatePool = state.overload, state.pools.ultimate
        local allowWeaveProcs = not overload or (ultimatePool and ultimatePool.current + 0.00001 >= overload.cost)
        if state.ultimateAttempts and allowWeaveProcs then CombatCueUltimate.Attempt(state.ultimateAttempts, start, rate) end
        if overload then
            if not ultimatePool or ultimatePool.current + 0.00001 < overload.cost then
                state.overload = nil
            else
                local cost = overload.cost * rate
                ultimatePool.current = math.max(0, ultimatePool.current - cost)
                state.spent.ultimate = (state.spent.ultimate or 0) + cost
                triggerProcs(state, { pool = "ultimate" }, overload.id or "overload", "spend", cost)
                local before = state.damage
                applyAmount(state, { kind = "direct", amount = overload.light, damageType = "shock",
                    lightAttack = true, barScaling = true, classSkill = true, skillClassName = "sorcerer",
                    applyConditionalSets = true, applyWeaponChampion = true, hitProbability = rate }, rate, "overload-light")
                state.weaveDamage = state.weaveDamage + state.damage - before
                if overload.restore > 0 then
                    for _, pool in ipairs({ "magicka", "stamina" }) do
                        applyEvent(state, { kind = "resource", pool = pool, amount = overload.restore * rate }, 1, "overload-restore")
                    end
                end
                if ultimatePool.current <= 0.00001 then state.overload = nil end
            end
        elseif weave then
            local before = state.damage
            applyAmount(state, { kind = "direct", amount = weave.amount, damageType = weave.damageType, martialMelee = weave.martialMelee,
                lightAttack = true, applyConditionalSets = true, applyWeaponChampion = true, hitProbability = rate }, rate, "light-attack")
            state.weaveDamage = state.weaveDamage + state.damage - before
        end
        if allowWeaveProcs and not L.Expired(state.target, state.t, state.targetDamage) then
            projectCrystalWeapon(state, rate)
            CombatCueBonuses.ProjectRelequen(state, action.bar, rate)
            CombatCueBonuses.ProjectKjalnar(state, action.bar, rate)
                CombatCueBonuses.ProjectZens(state, action.bar, rate)
        end
        -- Expected successful attacks can build slotted Nightblade focus stacks
        -- even before enough damage samples exist to estimate the attack itself.
        if allowWeaveProcs then
            for _, rule in pairs(state.weaveMechanics or {}) do
                M.GenerateChance(state.stacks, rule.key, rate, rule.cap, start, options.procConfidence or 0.8, rule.duration)
            end
        end
        end
    end
    action = M.Variant(action, state.stacks, start)
    local corpseCleanse, corpseConsumed, corpseCount = 0, false, 0
    local touchReward, veilConsumed
    local resurrectionBlasts = 0
    if action.resurrection and action.resurrection.blast then
        -- Declared physical corpses are assumed to lie in the resurrection area.
        for _ = 1, action.resurrection.maximum do
            if not CombatCueCorpses.Consume(state.corpseExpiries, start) then break end
            resurrectionBlasts = resurrectionBlasts + 1
        end
        if resurrectionBlasts > 0 then corpseConsumed, corpseCount = true, resurrectionBlasts end
    end
    if action.corpseRestoration then
        local rule, count = action.corpseRestoration, 0
        local selfCorpse = state.selfCorpse
        for _ = 1, rule.maxCorpses do
            if CombatCueCorpses.Consume(state.corpseExpiries, start) then count = count + 1
            elseif selfCorpse and selfCorpse.expires > start and selfCorpse.readyAt <= start then
                count = count + 1; selfCorpse.readyAt = start + selfCorpse.cooldown
            elseif not touchReward then
                touchReward = CombatCuePassives.MalevolentConsume(state, start)
                if touchReward then count = count + 1 else break end
            else break end
        end
        action = S.Copy(action)
        if count > 0 then corpseConsumed, corpseCount = true, corpseCount + count end
        if count == 0 then table.remove(action.effects, 2)
        else action.effects[2].duration, corpseCleanse = rule.duration * count, rule.cleanse end
    end
    if action.corpseHarvest then
        local rule = action.corpseHarvest
        local count = CombatCueCorpses.Harvest(state.corpseExpiries, start)
        local selfCorpse = state.selfCorpse
        if selfCorpse and selfCorpse.expires > start and selfCorpse.readyAt <= start then
            count = count + 1
            selfCorpse.readyAt = start + selfCorpse.cooldown
        end
        -- Necrotic Potency reaches 12 meters around the player. A marked
        -- enemy contributes at most one corpse and must be within that radius.
        local distance = state.target and state.target.distanceMeters
        if S.Finite(distance) and distance <= 12 then
            touchReward = CombatCuePassives.MalevolentConsume(state, start)
            if touchReward then count = count + 1 end
        end
        -- A marked living ally is an alternative nearby target for this
        -- self-centered harvest. Count at most one mark when no corpse is known.
        if count == 0 and not touchReward then
            veilConsumed = CombatCuePassives.VeilConsumeNearby(state, start, 12)
            if veilConsumed then count = 1 end
        end
        if count == 0 then return nil, "no known corpse" end
        action = S.Copy(action)
        corpseConsumed, corpseCount = true, corpseCount + count
        action.effects[1].duration = rule.seconds * count
        action.effects[2].amount = rule.ultimate * count
        if rule.protection then action.effects[3].duration = rule.seconds * count end
    end
    if action.corpseRepentance then
        local count = CombatCueCorpses.Harvest(state.corpseExpiries, start)
        local selfCorpse = state.selfCorpse
        if selfCorpse and selfCorpse.expires > start and selfCorpse.readyAt <= start then
            count = count + 1
            selfCorpse.readyAt = start + selfCorpse.cooldown
        end
        if count == 0 then return nil, "no known corpse" end
        action = S.Copy(action)
        action.effects[1].amount = action.effects[1].amount * count
        action.effects[2].amount = action.effects[2].amount * count
    end
    if action.requiresCorpse then
        local first = action.effects and action.effects[1]
        local active = first and first.key and state.effects[first.key]
        if active and active.expires > start + 0.01 then return nil, "corpse link already active" end
        local selfCorpse = state.selfCorpse
        local found = action.consumesCorpse and CombatCueCorpses.Consume(state.corpseExpiries, start)
            or (not action.consumesCorpse and CombatCueCorpses.Has(state.corpseExpiries, start))
        if not found then
            if selfCorpse and selfCorpse.expires > start and selfCorpse.readyAt <= start then
                selfCorpse.readyAt = start + selfCorpse.cooldown
            else
                touchReward = CombatCuePassives.MalevolentConsume(state, start)
                if not touchReward then return nil, "no known corpse" end
            end
        end
        if action.consumesCorpse then corpseConsumed, corpseCount = true, corpseCount + 1 end
    end
    if action.corpseConsumer then
        local consumed = CombatCueCorpses.Consume(state.corpseExpiries, start)
        local selfCorpse = state.selfCorpse
        if not consumed and selfCorpse and selfCorpse.expires > start and selfCorpse.readyAt <= start then
            consumed = true
            selfCorpse.readyAt = start + selfCorpse.cooldown
        end
        if not consumed then
            touchReward = CombatCuePassives.MalevolentConsume(state, start)
            consumed = touchReward ~= nil
        end
        if consumed then
            corpseConsumed, corpseCount = true, corpseCount + 1
            action = S.Copy(action)
            action.effects[1].amount = (action.effects[1].amount or 0) * (1 + action.corpseConsumer)
        end
    end
    if action.corpseSecondHeal then
        local consumed = CombatCueCorpses.Consume(state.corpseExpiries, start)
        local selfCorpse = state.selfCorpse
        if not consumed and selfCorpse and selfCorpse.expires > start and selfCorpse.readyAt <= start then
            consumed = true
            selfCorpse.readyAt = start + selfCorpse.cooldown
        end
        if not consumed then
            touchReward = CombatCuePassives.MalevolentConsume(state, start)
            consumed = touchReward ~= nil
        end
        if consumed then corpseConsumed, corpseCount = true, corpseCount + 1 end
        if not consumed then
            action = S.Copy(action)
            table.remove(action.effects, 3)
        end
    end
    -- Empowerment is determined before paying Ultimate, at the cast boundary.
    local empower, ultimatePool = action.ultimateEmpower, state.pools.ultimate
    if empower and ultimatePool and ultimatePool.current >= empower.threshold then
        action = S.Copy(action)
        action.effects[1].amount = empower.amount
        action.effects[1].onHitEffect.duration = empower.duration
    end
    if not M.CanUse(state.stacks, action.requires, start) then return nil, "missing proc or stack" end
    if action.refreshWindow then
        for _, component in ipairs(action.effects or {}) do
            local active = component.key and state.effects[component.key]
            if active and active.expires - start > action.refreshWindow then return nil, "refresh window closed" end
        end
    end
    for _, component in ipairs(action.effects or {}) do
        local active = component.kind == "summon" and component.key and state.effects[component.key]
        if active and active.expires - start > (component.refreshWindow or 2) then
            return nil, "summon already active"
        end
    end
    local stackCount = action.stackScaling and M.Count(state.stacks, action.stackScaling.key, start) or 0
    local cruxBefore = M.Count(state.stacks, "name:crux", start)
    if action.tidalPerCrux then
        action = S.Copy(action)
        action.effects[1].tidalFraction = action.tidalPerCrux * cruxBefore
    end
    if action.wardHealPerCrux then
        action = S.Copy(action)
        action.effects[2].amount = action.effects[2].amount * cruxBefore
    end
    if action.cruxBlockPer then
        action = S.Copy(action)
        action.effects[2].blockBonus = action.effects[2].blockBonus + action.cruxBlockPer * cruxBefore
    end
    local cast = math.max(0, (action.cast or 0) + (action.castPerStack or 0) * stackCount)
    if action.overloadHeavy then
        local pool = state.pools.ultimate
        local ticks = pool and math.floor((pool.current + 0.00001) / state.overload.cost) or 0
        if ticks < 1 then return nil, "insufficient ultimate for overload heavy" end
        cast = math.min(cast, ticks)
    end
    local partialChannel = start + cast > state.horizon
    if partialChannel and not action.allowPartialChannel then return nil, "outside horizon" end
    local toggleOverload
    if action.overloadToggle then
        toggleOverload = not state.overload
        local weaveRate = (options.weaveRates and options.weaveRates[action.bar]) or options.weaveRate or 0
        if toggleOverload and weaveRate <= 0 and not options.overloadHeavyEnabled then return nil, "weave forecast disabled" end
        if toggleOverload and (not state.pools.ultimate or state.pools.ultimate.current < action.overloadToggle.cost) then
            return nil, "insufficient ultimate to enable overload"
        end
    end
    local costs = S.Copy(action.costs or {})
    if action.abilityCostIncrease then
        for pool, cost in pairs(costs) do costs[pool] = cost * (1 + action.abilityCostIncrease) end
    end
    if action.staminaAbilityCostDiscount and costs.stamina then
        costs.stamina = costs.stamina * (1 - action.staminaAbilityCostDiscount)
    end
    if action.magickaAbilityCostDiscount and costs.magicka then
        costs.magicka = costs.magicka * (1 - action.magickaAbilityCostDiscount)
    end
    local mistCost = state.effects["skill:mist:cost"]
    if action.mistForm and mistCost and mistCost.expires > start and costs.magicka then
        costs.magicka = costs.magicka * 1.33
    end
    if action.overloadToggle then costs.ultimate = nil end
    for key, value in pairs(costs) do
        costs[key] = value * math.max(0, (action.costMultiplier or 1) + (action.costPerStack or 0) * stackCount)
    end
    if action.stackCostReduction then
        local rule = action.stackCostReduction
        local reduction = M.Count(state.stacks, rule.key, start) * rule.fraction
        costs[rule.pool] = (costs[rule.pool] or 0) * (1 - S.Clamp(reduction, 0, 1))
    end
    -- Projected one-use reductions apply to the next matching paid ability.
    -- Live slot costs already include observable active reductions.
    local reductions = {}
    local oneUse, allReduction = {}, 0
    local reusable = state.effects["reusable-parts"]
    local useReusable = reusable and reusable.expires > state.t
        and CombatCuePassives.IsReusable(CombatCuePatch51.Family(action.id))
    if useReusable then
        for pool, cost in pairs(costs) do
            if pool ~= "ultimate" then costs[pool] = cost * (1 - S.Clamp(reusable.reusableReduction or 0, 0, 1)) end
        end
    end
    local ultimate = action.isUltimate or action.kind == "ultimate" or (costs.ultimate or 0) > 0
    for key, effect in pairs(state.effects) do
        local pool, reduction = effect.costPool, effect.costReduction
        if not ultimate and action.kind ~= "heavy" and action.kind ~= "light" and effect.projected and effect.consumeOnNonUltimate and effect.expires > state.t then
            oneUse[#oneUse + 1] = key
            allReduction = math.max(allReduction, S.Clamp(reduction or 0, 0, 1))
        end
        if effect.projected and effect.expires > state.t and pool and reduction and (costs[pool] or 0) > 0 then
            local old = reductions[pool]
            if not old or reduction > old.amount then reductions[pool] = { key = key, amount = reduction } end
        end
    end
    for pool, reduction in pairs(reductions) do costs[pool] = costs[pool] * (1 - S.Clamp(reduction.amount, 0, 1)) end
    local familyReduction = 0
    local family = CombatCuePatch51.Family(action.id)
    for _, effect in pairs(state.effects) do
        if effect.expires > state.t and effect.costOneHandShield and action.oneHandShield and not action.isUltimate then
            familyReduction = math.max(familyReduction, effect.costReduction or 0)
        end
        if effect.expires > state.t and effect.costFamilies and effect.costFamilies[family] then
            familyReduction = math.max(familyReduction, effect.costReduction or 0)
        end
    end
    if familyReduction > 0 then
        for pool, cost in pairs(costs) do if pool ~= "ultimate" then costs[pool] = cost * (1 - familyReduction) end end
    end
    if allReduction > 0 then
        for pool, cost in pairs(costs) do if pool ~= "ultimate" then costs[pool] = cost * (1 - allReduction) end end
    end
    local resentment = state.effects["skill:power-slam:resentment"]
    local useResentment = action.powerSlam and resentment and resentment.expires > start
    if useResentment then
        for pool, cost in pairs(costs) do if pool ~= "ultimate" then costs[pool] = cost * (1 - action.powerSlam.reduction) end end
    end
    local usePersistence = CombatCuePassives.PersistenceCost(state, action, costs)
    if not R.CanPay(state.pools, costs) then return nil, "insufficient resources", R.TimeToAfford(state.pools, costs) end
    -- A modeled cost can differ from the client's. Never recommend a slot the
    -- client reports unavailable, even when the model considers it affordable.
    if liveBlocked then return nil, "currently unavailable" end
    if useResentment then state.effects["skill:power-slam:resentment"] = nil end
    R.Pay(state.pools, costs)
    local triggeredContingency
    local armed = state.effects["skill:ulfsild:armed"]
    if not action.contingency and armed and armed.expires > start and armed.contingency
        and CombatCueDefinitions.PaidCost(costs) then
        triggeredContingency = armed.contingency
        state.effects["skill:ulfsild:armed"] = nil
    end
    CombatCuePassives.CutthroatCast(state, action)
    if usePersistence then state.effects["passive:persistence"] = nil end
    if CombatCuePassives.AbyssalEmergenceEligible(state, action, ultimate) then
        applyMechanics(state, { { key = "name:crux", generate = 3, cap = 3, duration = 30 } }, state.t)
        applyEvent(state, { kind = "buff", key = "passive:abyssal-emergence",
            duration = state.abyssalEmergence.duration, powerBonus = state.abyssalEmergence.power },
            1, nil, "passive:abyssal-emergence")
    end
    if action.elderDragonDuration then
        local buff = E.NamedBuff("minor brutality", action.elderDragonDuration)
        if buff then applyEvent(state, buff, 1, buff.key, action.id or action.key) end
    end
    -- The Storm Voice returns resources only on an ultimate cast and uses
    -- the actual Ultimate paid after cost modifiers, on the casting bar.
    if ultimate and (costs.ultimate or 0) > 0 and (state.stats.stormVoicePerUltimate or 0) > 0 then
        local restore = costs.ultimate * state.stats.stormVoicePerUltimate
        for _, name in ipairs({ "health", "magicka", "stamina" }) do
            CombatCuePassives.RestoreActiveResource(state, name, restore)
        end
    end
    CombatCuePassives.ScheduleBoomingVoice(state, ultimate, costs.ultimate)
    local leadDuration = CombatCuePassives.LeadFromFrontDuration(state, ultimate, costs.ultimate)
    if leadDuration then
        local buffs = { { name = "major berserk", duration = leadDuration }, { name = "major protection", duration = leadDuration } }
        applyHealBuffs(state, state.effects, buffs, state.t, 1, true)
        for _, ally in ipairs(state.groupPools or {}) do
            if not ally.projectedDead and ally.current > 0 and CombatCueState.Finite(ally.distanceMeters)
                and ally.distanceMeters <= state.leadFromFront.radius then
                ally.effects = ally.effects or {}
                applyHealBuffs(state, ally.effects, buffs, state.t, ally.current / math.max(1, ally.max), false)
            end
        end
    end
    if action.guardBond and not CombatCuePatch51.StartGuard(state, state.guardPlan, action.id, state.t) then
        return nil, "guard target unavailable"
    end
    if action.portal then state.portalUsed = true end
    if action.controlReactive then
        local rule = action.controlReactive
        local horizon = math.min(state.horizon, state.target.lifetime or math.huge) - state.t
        local expected = CombatCueMitigation.ExpectedControl(state.incoming.directRate or 0,
            state.incoming.directTargetRate, horizon, rule.stun, rule.delay)
        if expected <= 0 then return nil, "reactive control outside forecast" end
        state.utility = state.utility + expected * (options.controlValue or 0)
        state.contributions.control = (state.contributions.control or 0) + expected
        state.controlUsed = true
    end
    if action.control then
        local begins = state.t + action.control.delay
        local ending = math.min(state.horizon, begins + action.control.duration, state.target.lifetime or math.huge)
        if ending <= begins then return nil, "control outside forecast" end
        state.controlUntil, state.controlUsed = begins + action.control.duration, true
        local coverage = action.control.ground and math.max(0, math.min(1, options.groundLanding or 1)) or 1
        state.utility = state.utility + (ending - begins) * coverage * (options.controlValue or 0)
        state.contributions.control = (state.contributions.control or 0) + (ending - begins) * coverage
    end
    if action.resurrection then
        -- Ground placement at the selected fallen ally and acceptance are
        -- assumptions. Avoid spending twice on the same observed deaths.
        local count = math.min(action.resurrection.maximum, state.groupDeadCount, state.resurrectionTargets or 1)
        state.resurrectionUsed = true
        state.groupDeadCount = math.max(0, state.groupDeadCount - count)
        -- The base returned Health is an estimate. Master Ritualist increases
        -- that estimate for each successfully resurrected ally.
        local revivedHealth = (state.stats.maxHealth or 0) * 0.25 * count * (1 + (state.resurrectionHealthBonus or 0))
        state.utility = state.utility + revivedHealth
        state.contributions.resurrectionHealth = (state.contributions.resurrectionHealth or 0) + revivedHealth
        local restore = action.resurrection.restore * 0.5 * count
        for _, name in ipairs({ "magicka", "stamina" }) do
            CombatCuePassives.RestoreActiveResource(state, name, restore)
        end
        state.contributions.resurrection = (state.contributions.resurrection or 0) + count
        if resurrectionBlasts > 0 and state.target.noTarget ~= true
            and S.Finite(state.target.distanceMeters) and state.target.distanceMeters <= 12 then
            local blast = action.resurrection.blast
            for _ = 1, resurrectionBlasts do
                state.pending[#state.pending + 1] = { time = start + blast.delay, sourceId = blast.id,
                    component = { kind = "direct", amount = blast.amount, damageType = blast.damageType,
                        targetMode = "area", createsCorpse = 6, classSkill = true, skillClassName = "necromancer",
                        barScaling = true, castBar = action.bar, applyConditionalChampion = true,
                        applyConditionalSets = true, applyWeaponPassive = true,
                        onHitDebuff = blast.defile and { name = "major defile", duration = blast.defile } or nil } }
            end
        end
    end
    if action.mendToggle then
        local ok, reason = CombatCueMend.Toggle(state, action)
        if not ok then return nil, reason end
    end
    if action.mendLight then CombatCueMend.Pulse(state, false, applyAmount) end
    if action.mendHeavy then CombatCueMend.ScheduleHeavy(state, start) end
    if action.mistForm then state.effects["skill:mist:cost"] = { expires = state.t + 4 } end
    if action.frenzyToggle then
        local ok, refund = CombatCueFrenzy.Toggle(state, action)
        if not ok then return nil, refund end
        if refund > 0 then
            applyAmount(state, { kind = "heal", amount = refund, powerScaling = false, canCrit = false }, 1, action.id)
        end
    end
    if consumeFlying then state.effects["skill:flying-blade:mark"] = nil end
    action = CombatCuePatch51.ConsumeHeat(state, action)
    if action.wardRefundPerCrux and action.wardRefundPerCrux > 0 and state.pools.magicka then
        local pool = state.pools.magicka
        pool.current = math.min(pool.max, pool.current + (costs.magicka or 0) * action.wardRefundPerCrux * cruxBefore)
    end
    if useReusable then state.effects["reusable-parts"] = nil end
    for _, reduction in pairs(reductions) do state.effects[reduction.key] = nil end
    for _, key in ipairs(oneUse) do state.effects[key] = nil end
    if action.replacePending then
        local keys = {}
        for _, key in ipairs(action.replacePending) do keys[key] = true end
        for i = #state.pending, 1, -1 do
            if keys[state.pending[i].key] then table.remove(state.pending, i) end
        end
    end
    for _, key in ipairs(action.replaceEffects or {}) do state.effects[key] = nil end
    if action.exclusiveTargetMark then
        local function removeMark(effects)
            local mark = effects["skill:mark-target"]
            if mark then
                local breach = effects["major-breach"]
                if breach and breach.sourceId == mark.sourceId then effects["major-breach"] = nil end
                effects["skill:mark-target"] = nil
            end
        end
        removeMark(state.effects)
        for _, effects in pairs(state.secondaryEffects or {}) do removeMark(effects) end
    end
    for key, cost in pairs(costs) do
        state.spent[key] = (state.spent[key] or 0) + cost
        if cost > 0 then triggerProcs(state, { pool = key, ultimateAbility = ultimate },
            action.id or action.key, "spend", cost) end
    end
    -- These sets trigger on an ability cost. Recurring channel drains and ultimates are excluded.
    if not ultimate and not action.channelCost then
        for _, pool in ipairs({ "magicka", "stamina" }) do
            local cost = (action.costs or {})[pool] or 0
            if cost > 0 then triggerProcs(state, { pool = pool }, action.id or action.key, "ability-cost", cost) end
        end
    end
    local blood = state.stats.bloodMagic
    local paidBloodCost = (costs.health or 0) > 0 or (costs.magicka or 0) > 0 or (costs.stamina or 0) > 0
    local conservation = blood and blood.conservation
    if conservation and (costs.ultimate or 0) > 0 then paidBloodCost = true end
    local bloodEligible = blood and ((conservation and not action.channelCost) or (not conservation and action.skillLineId == blood.lineId))
    if bloodEligible and paidBloodCost then
        local health = state.pools.health
        if health and health.current < health.max then
            applyEvent(state, { kind = "heal", amount = blood.heal, healthScaleBaseline = blood.healthBaseline,
                canCrit = false, powerScaling = false, isProc = true }, 1, nil, "passive:blood-magic")
        elseif health then
            local magicka, stamina = state.pools.magicka, state.pools.stamina
            if magicka and stamina then
                local effect = { kind = "buff", key = "passive:blood-magic", duration = blood.duration }
                if magicka.max >= stamina.max then effect.maxMagickaBonus = blood.bonus else effect.maxStaminaBonus = blood.bonus end
                applyEvent(state, effect, 1, effect.key, "passive:blood-magic")
            end
        end
    end
    if bloodEligible and paidBloodCost and conservation then
        local magicka, stamina = state.pools.magicka, state.pools.stamina
        if magicka then applyEvent(state, { kind = "resource", pool = "magicka",
            amount = conservation.magicka * magicka.max / conservation.magickaBaseline }, 1, nil, "passive:conservation-of-energy") end
        if stamina then applyEvent(state, { kind = "resource", pool = "stamina",
            amount = conservation.stamina * stamina.max / conservation.staminaBaseline }, 1, nil, "passive:conservation-of-energy") end
    end
    if CombatCuePassives.Get().exploitation then
        for _, effect in ipairs(CombatCuePassives.ExploitationEffects(action, state.pools.magicka and state.pools.magicka.max,
            state.pools.stamina and state.pools.stamina.max)) do
            applyEvent(state, effect, 1, effect.key, "passive:exploitation")
        end
    end
    if touchReward then grantDeathTouch(state, touchReward) end
    local physicalCorpses = corpseCount - (touchReward and 1 or 0) - (veilConsumed and 1 or 0)
    if corpseConsumed and physicalCorpses > 0 then
        if CombatCuePassives.GrantNothingWasted(state, physicalCorpses) then syncMaxResources(state) end
        triggerProcs(state, {}, action.id or action.key, "corpse-consumed")
        grantDeathTouch(state, CombatCuePassives.MalevolentOnCorpse(state, start))
    end
    CombatCuePassives.ActivateCalculatedDefense(state, action, cast)
    if action.kind ~= "light" and action.kind ~= "heavy" then
        triggerProcs(state, { assaultSkill = action.assaultSkill, skillLineId = action.skillLineId, skillClassName = action.class }, action.id or action.key, "ability")
    end
    CombatCueBonuses.ActivateMerciless(state, action)
    local multiplier = M.Multiplier(state.stacks, action.stackScaling, start, state.target.kind)
    if action.cruxPassive and not action.cruxGenerates and cruxBefore > 0 then
        applyEvent(state, action.cruxPassive, 1, "fated-fortune", action.id)
    end
    -- Each armed projectile is a separate hit so procs and timing remain distinct.
    if action.stackVolley then
        local volley = action.stackVolley
        local count = math.min(volley.maximum, math.floor(M.Count(state.stacks, volley.key, start)))
        action = S.Copy(action)
        local hit = action.effects[1]
        action.effects = {}
        for i = 1, count do
            local projectile = S.Copy(hit)
            projectile.delay = (i - 1) * volley.interval
            action.effects[#action.effects + 1] = projectile
        end
    end
    if action.stackScaling and action.stackScaling.consumeAll then
        applyMechanics(state, { { key = action.stackScaling.key, consumeAll = true } }, start)
    end
    applyMechanics(state, action.mechanicsAtStart, start)
    state.lastHealRecipient = nil
    local runePrimed = false
    if action.runePrime then
        local rule = action.runePrime
        local previous = state.effects[rule.key]
        if not previous or previous.expires <= start then
            runePrimed = true
            state.effects[rule.key] = { expires = start + rule.delay + rule.lockout, projected = true, target = true }
        end
    end
    CombatCuePassives.LightWeaverStart(state, action, cast)
    local sacredEffects, sacredChannel = CombatCuePassives.SacredGroundEffects(action, CombatCuePassives.Get().sacredGround)
    if sacredEffects and sacredChannel then
        for _, effect in ipairs(sacredEffects) do applyEvent(state, effect, 1, effect.key, "passive:sacred-ground") end
        CombatCuePassives.SyncBastion(state)
        CombatCuePassives.ActivateDevoutGuardian(state)
    end
    if action.channelDamageTakenMultiplier and cast > 0 then
        state.effects["skill:channel:protection"] = { expires = start + cast, projected = true,
            damageTakenMultiplier = action.channelDamageTakenMultiplier }
    end
    if state.spellRechargeReduction and cast > 0 and action.kind ~= "light" and action.kind ~= "heavy"
        and not action.lightAttack and not action.heavyAttack then
        state.effects["racial:spell-recharge:cast"] = { expires = start + cast, projected = true,
            damageTakenMultiplier = 1 - state.spellRechargeReduction }
    end
    if action.channelCost then
        local interval = action.channelCost.interval
        local recurring = {}
        for pool, cost in pairs(costs) do
            if (pool == "magicka" or pool == "stamina") and cost > 0 then recurring[pool] = cost end
        end
        local payment = interval
        for _ = 1, 80 do
            if payment >= cast - 0.00001 then break end
            state.pending[#state.pending + 1] = { time = start + payment, sourceId = action.id or action.key,
                component = { kind = "channelPay", costs = S.Copy(recurring) } }
            payment = payment + interval
        end
    end
    if action.overloadHeavy then
        for tick = 1, cast do
            state.pending[#state.pending + 1] = { time = start + tick, sourceId = "overload-heavy",
                component = { kind = "overloadPulse" } }
        end
    end
    for _, component in ipairs(action.effects or {}) do
        if component.channelStart then applyEvent(state, component, 1, action.effectKey or action.key, action.id or action.key) end
        if component.kind == "channel" and component.interval and component.interval >= 0.1 then
            local hit = S.Copy(component)
            if action.classSkill then hit.classSkill = true end
            if action.class then hit.skillClassName = action.class end
            hit.kind, hit.statusEligible, hit.channelHit = component.channelHealing and "heal" or "direct", component.statusEligible == true, true
            if action.confidence then hit.uncertainty = 1 - S.Clamp(action.confidence, 0, 1) end
            if action.weaponSkill then hit.weaponSkill, hit.castBar = true, action.bar end
            if component.statBehavior == "snapshot" then hit.snapshotStats = S.Copy(state.stats) end
            if component.statBehavior == "offense-snapshot" then
                hit.offenseSnapshot = D.CaptureOffense(state.stats, E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks))
            end
            local duration = (component.duration or cast) + (component.durationPerStack or 0) * stackCount
            local tick = component.firstTick or component.interval
            for index = 1, 80 do
                if tick > duration + 0.00001 then break end
                local ramp = (component.rampPercent or 0) * (index - 1)
                if component.linearRampMax then ramp = math.min(ramp, component.linearRampMax) end
                local maximum = component.maximumWhen and state.effects[component.maximumWhen]
                if maximum and maximum.expires > start + tick then ramp = component.linearRampMax end
                local tickMultiplier = multiplier * (1 + ramp)
                state.pending[#state.pending + 1] = { time = start + tick, component = hit, multiplier = tickMultiplier,
                    sourceId = action.id or action.key }
                for pool, amount in pairs(component.channelResources or {}) do
                    state.pending[#state.pending + 1] = { time = start + tick, sourceId = action.id or action.key,
                        component = { kind = "resource", pool = pool, amount = amount } }
                end
                tick = tick + component.interval
            end
        end
    end
    Sim.Advance(state, math.min(start + cast, state.horizon))
    if state.simTruncated then return nil, "event budget" end
    if state.channelFailed then return nil, "insufficient channel resources" end
    if state.dead then return nil, "incoming damage exceeds health", state end
    if partialChannel then
        -- The channel occupies the remainder of the horizon. Completion effects
        -- cannot occur yet, and the optimizer cannot take another action.
        if action.cooldown then state.cooldowns[action.key] = start + action.cooldown end
        state.sequence[#state.sequence + 1] = action.key
        return state
    end
    if sacredEffects and not sacredChannel then
        for _, effect in ipairs(sacredEffects) do applyEvent(state, effect, 1, effect.key, "passive:sacred-ground") end
        CombatCuePassives.SyncBastion(state)
        CombatCuePassives.ActivateDevoutGuardian(state)
    end
    CombatCuePassives.ApplyAegisOfTheUnseen(state, action)
    CombatCuePassives.ApplyDaedricProtection(state, action)
    CombatCuePassives.ApplyDisdainHarm(state, action)
    local illuminate = CombatCuePassives.IlluminateBuff(action)
    if illuminate then
        applyEvent(state, illuminate, 1, illuminate.key, "passive:illuminate")
        CombatCuePassives.ApplyBrightHarbinger(state, illuminate)
    end
    local spearWall = CombatCuePassives.SpearWallDuration(action)
    if spearWall then
        for _, name in ipairs({ "minor berserk", "minor protection" }) do
            local buff = E.NamedBuff(name, spearWall)
            if buff then applyEvent(state, buff, 1, buff.key, "passive:spear-wall") end
        end
    end
    if action.rewind then
        local past = CombatCueState.ResourcesAt(state.rewindHistory, state.t - action.rewind)
        if not past then return nil, "four-second resource history unavailable" end
        local oldHealth = state.pools.health.current
        for _, pool in ipairs({ "health", "magicka", "stamina" }) do
            local row = state.pools[pool]
            row.current = math.min(row.max, math.max(0, past[pool]))
        end
        local delta = state.pools.health.current - oldHealth
        if delta > 0 then state.healing = state.healing + delta
        else state.rewindHealthLoss = (state.rewindHealthLoss or 0) - delta end
        CombatCueState.RecordResources(state.rewindHistory, state.t, state.pools)
    end
    if action.graveLordDuration then
        state.graveLordUntil = math.max(state.graveLordUntil or 0, state.t + action.graveLordDuration)
    end
    if action.selfCorpse then
        local ready = state.selfCorpse and state.selfCorpse.readyAt or state.t
        state.selfCorpse = { expires = state.t + action.selfCorpse.duration, readyAt = ready, cooldown = action.selfCorpse.cooldown }
    end
    if action.cleanse then
        local removed = CombatCueCleanse.Apply(state, action.cleanse)
        if removed > 0 then
            for pool, amount in pairs(action.cleanseRefund or {}) do
                applyEvent(state, { kind = "resource", pool = pool, amount = amount * removed }, 1, nil, action.id or action.key)
            end
            if action.cleanseHeal and state.pools.health then
                applyAmount(state, { kind = "heal", amount = state.pools.health.max * action.cleanseHeal * removed,
                    powerScaling = false, canCrit = false }, 1, action.id or action.key)
            end
            triggerProcs(state, {}, action.id or action.key, "cleanse", removed)
        end
    end
    if corpseCleanse > 0 then
        local removed = CombatCueCleanse.Apply(state, corpseCleanse)
        if removed > 0 then triggerProcs(state, {}, action.id or action.key, "cleanse", removed) end
    end
    local definitions = action.effects or {}
    if triggeredContingency then
        definitions = S.Copy(definitions)
        for index, effect in ipairs(triggeredContingency.effects) do
            if not state.target.noTarget or S.SupportAction({ effects = { effect } }) then
                local payload = S.Copy(effect)
                payload.contingencySourceId = triggeredContingency.sourceId
                payload.key = payload.key or ("skill:ulfsild:payload:" .. index)
                definitions[#definitions + 1] = payload
            end
        end
    end
    local castDamageStart = state.damage or 0
    for _, definition in ipairs(definitions) do
        local foreign = definition.contingencySourceId ~= nil
        local sourceId = definition.contingencySourceId or action.id or action.key
        local componentMultiplier = foreign and 1 or multiplier
        local component = definition
        if definition.stackBonusIfPresent and stackCount > 0 then
            component = S.Copy(definition)
            local field = definition.stackBonusField
            component[field] = (component[field] or 0) * (1 + definition.stackBonusIfPresent)
        end
        if action.classSkill and not foreign then
            component = S.Copy(component)
            component.classSkill = true
        end
        if definition.npcDelay and state.target.kind == "npc" then
            component = S.Copy(definition)
            component.delay = definition.npcDelay
        end
        if definition.onHitCostRefund then
            component = S.Copy(component)
            local pool = definition.onHitCostRefund
            if (costs[pool] or 0) > 0 then
                component.onHitResources = { { kind = "resource", pool = pool, amount = costs[pool] } }
            end
        end
        if definition.refundOnHeal then
            component = S.Copy(definition)
            local rule = component.refundOnHeal
            rule.amount = (costs[rule.pool] or 0) * rule.fraction
        end
        if CombatCuePatch51 and CombatCuePatch51.Family(action.id) == "wall" and definition.kind == "dot"
            and state.arenaBonuses then
            local castBonus = (state.arenaBonuses[action.bar] or {}).wall or 0
            local liveBonus = (state.arenaBonuses[state.tooltipBar] or {}).wall or 0
            component = S.Copy(definition)
            component.amount = math.max(0, (definition.amount or 0) + castBonus - liveBonus)
        end
        if action.weaponSkill and not foreign and not definition.scribedWeaponEnchant then
            component = S.Copy(component)
            component.weaponSkill, component.castBar = true, action.bar
            if component.kind == "dot" then
                local family = CombatCuePatch51 and CombatCuePatch51.Family(action.id)
                -- Ground weapon effects can trigger the casting bar's enchantment.
                -- Sticky single-target damage over time cannot.
                component.weaponEnchantEligible = family == "wall" or family == "volley" or family == "stampede"
            end
        end
        if definition.scribedWeaponEnchant then
            component = S.Copy(component)
            component.weaponSkill, component.castBar, component.weaponEnchantEligible = true, action.bar, true
        end
        if definition.onHitEffect and definition.onHitEffect.damageMultiplierPerStack then
            component = S.Copy(component)
            component.onHitEffect.damageMultiplier = (component.onHitEffect.damageMultiplier or 1)
                + component.onHitEffect.damageMultiplierPerStack * stackCount
        end
        if definition.onHitMechanic and action.cruxPassive and action.cruxOnHit then
            component = S.Copy(component)
            component.onHitCruxPassive = action.cruxPassive
        end
        if definition.damageMultiplierPerStack then
            component = S.Copy(definition)
            component.damageMultiplier = (definition.damageMultiplier or 1)
                + definition.damageMultiplierPerStack * stackCount
        end
        if action.critRatingByStack and not foreign then
            component = S.Copy(component)
            component.critRatingBonus = action.critRatingByStack[math.min(3, math.max(0, math.floor(stackCount))) + 1]
        end
        if definition.statBehavior == "snapshot" then
            component = S.Copy(component)
            component.snapshotStats = S.Copy(state.stats)
        elseif definition.statBehavior == "offense-snapshot" then
            component = S.Copy(component)
            component.offenseSnapshot = D.CaptureOffense(state.stats, E.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks))
        end
        if action.classSkill and not foreign and not component.classSkill then
            component = S.Copy(component)
            component.classSkill = true
        end
        if action.class and not foreign then
            component = S.Copy(component)
            component.skillClassName = action.class
        end
        if action.confidence and component.kind ~= "channel" and not foreign then
            component = S.Copy(component)
            component.uncertainty = 1 - S.Clamp(action.confidence, 0, 1)
        end
        -- The weapon condition is evaluated on the casting bar and retained
        -- by the resulting ground effect after a weapon swap.
        if component.destructionBonus and (state.stats.staffBonus or {}).destructionStaff then
            component = S.Copy(component)
            component.amount = (component.amount or 0) * (1 + component.destructionBonus)
        end
        local sacrifice = state.effects["skill:sacrifice:buff"]
        if component.createsCorpse and CombatCuePatch51.Family(action.id) == "skull"
            and sacrifice and sacrifice.expires > state.t and sacrifice.sacrificeArea then
            component = S.Copy(component)
            component.targetMode, component.maxTargets = "area", nil
        end
        local kind = component.kind
        if component.requiresEnemyHit and (state.damage or 0) <= castDamageStart then
            -- Delayed or unobserved hits cannot establish this immediate shield.
        elseif component.runeDetonation and not runePrimed then
            -- The existing rune remains primed until its detonation and lockout end.
        elseif kind == "channel" or component.channelStart then
            -- Channel ticks and start-time buffs were scheduled before advancing through the cast.
        elseif component.delay and component.delay > 0 then
            if component.replaceKey then
                for i = #state.pending, 1, -1 do
                    local previous = state.pending[i]
                    if previous.key == component.replaceKey then
                        if component.rallyEnd and previous.component.rallyEnd then
                            local started = previous.rallyStarted or (previous.time - previous.component.delay)
                            local elapsed = math.max(0, state.t - started)
                            local bonus = math.min(2, math.floor(elapsed / 2 + 0.00001) * 0.2)
                            applyAmount(state, previous.component, (1 + bonus) * (previous.multiplier or 1), previous.sourceId)
                        end
                        table.remove(state.pending, i)
                    end
                end
            end
            state.pending[#state.pending + 1] = { time = state.t + component.delay,
                component = component, multiplier = componentMultiplier, key = component.replaceKey,
                sourceId = sourceId, rallyStarted = component.rallyEnd and state.t or nil }
        elseif kind == "direct" or kind == "heal" then
            applyAmount(state, component, componentMultiplier, sourceId)
        elseif (kind == "dot" or kind == "hot" or kind == "summon" or kind == "resource") and component.interval and component.interval >= 0.1
            and component.duration and component.duration > 0 then
            local key = component.key or action.effectKey or action.key
            local old = state.effects[key]
            if key == "skill:regeneration:hot" then
                local targets = state.healTargets and state.healTargets[component.healTargetKey]
                for effectKey, effect in pairs(state.effects) do
                    if effect.observedRegeneration and targets and targets.indices
                        and targets.indices[effect.component.fixedGroupIndex] then state.effects[effectKey] = nil end
                end
            end
            local nextTick = state.t + (component.firstTick or component.interval)
            if component.preserveTick and old and old.nextTick and old.nextTick > state.t then nextTick = old.nextTick end
            local duration = CombatCueBonuses.ExtendedDuration(state, component, component.duration)
            if component.durationPerTarget then
                local count = state.areaCounts and state.areaCounts[sourceId] or 1
                duration = duration + component.durationPerTarget * math.max(1, math.min(8, count or 1))
            end
            if component.extendOnRefresh and old and old.expires > state.t then
                duration = math.min(component.maxDuration or duration, old.expires - state.t + component.extendOnRefresh)
            end
            local tick = S.Copy(component)
            if state.target.pvpForecast then CombatCuePvp.MarkDot(tick, component, state.t) end
            if kind == "hot" then tick.kind, tick.periodicHeal = "heal", true end
            if kind == "summon" then
                tick.kind = component.healingSummon and "heal" or "direct"
                tick.periodicHeal = component.healingSummon or nil
            end
            if kind == "dot" then
                tick.kind, tick.damageClass = "direct", tick.damageClass or "periodic"
                tick.skillDot = tick.damageClass == "periodic" and not tick.isProc and not tick.statusEffect and not tick.pet
            end
            state.effects[key] = { expires = state.t + duration, nextTick = nextTick,
                interval = component.interval, component = tick, multiplier = componentMultiplier, sourceId = sourceId,
                tickCount = component.preserveTick and old and old.expires > state.t and old.tickCount or nil,
                appliedAt = state.t, projected = true, trackName = component.trackName, namedBuff = component.namedBuff,
                target = component.target }
            if kind == "dot" then CombatCuePassives.ScheduleWildfire(state, key, false) end
            if kind == "summon" then CombatCuePassives.AttachUndeadRecovery(state.effects[key], key, action.id) end
            if component.statusPulse then applyElementalPulse(state, componentMultiplier, sourceId) end
        else
            applyEvent(state, component, componentMultiplier, component.key or action.effectKey or action.key, sourceId)
        end
    end
    if action.contingency then
        state.effects["skill:ulfsild:armed"] = { expires = state.t + 20, projected = true,
            contingency = S.Copy(action.contingency) }
    end
    if CombatCuePassives.BondWinterCast(state, action) then
        applyAmount(state, { kind = "heal", amount = state.bondWithNature.heal, powerScaling = false,
            isProc = true, bondWithNature = true }, 1, "passive:bond-with-nature")
    end
    CombatCuePassives.ScheduleBondWithNature(state, action)
    CombatCuePassives.ScheduleRebate(state, action)
    if action.cycleTrigger then
        local trigger = action.cycleTrigger
        for i = #state.pending, 1, -1 do
            if state.pending[i].key == trigger.key then table.remove(state.pending, i) end
        end
        state.pending[#state.pending + 1] = { time = state.t + trigger.delay, key = trigger.key,
            component = { kind = "buff", key = "cycle-unending", duration = trigger.rule.duration,
                cycleUnending = trigger.rule }, multiplier = 1 }
    end
    if action.reusableTrigger then
        local trigger = action.reusableTrigger
        for i = #state.pending, 1, -1 do
            if state.pending[i].key == trigger.key then table.remove(state.pending, i) end
        end
        state.pending[#state.pending + 1] = { time = state.t + trigger.delay, key = trigger.key,
            component = { kind = "buff", key = "reusable-parts", duration = 60,
                reusableReduction = trigger.reduction }, multiplier = 1 }
    end
    applyMechanics(state, action.mechanics, state.t)
    if action.venomCharge and state.inCombat then
        M.Apply(state.stacks, { { key = "counter:venom-skull", generate = 1, cap = 2 } }, state.t)
    end
    if action.fragmentGenerator and not ultimate and not action.fragmentProc then
        local rule = action.fragmentGenerator
        if state.randomState then
            if CombatCueProbability.Roll(state.randomState, rule.chance) then
                M.Apply(state.stacks, { { key = "proc:crystal-fragments", generate = 1, cap = 1,
                    duration = rule.duration } }, state.t)
            end
        else
            M.GenerateChance(state.stacks, "proc:crystal-fragments", rule.chance, 1, state.t, state.procConfidence or 0.8)
            state.stacks["proc:crystal-fragments"].expires = state.t + rule.duration
        end
    end
    if action.cruxPassive and action.cruxGenerates and not action.cruxOnHit
        and M.Count(state.stacks, "name:crux", state.t) > cruxBefore then
        applyEvent(state, action.cruxPassive, 1, "fated-fortune", action.id)
    end
    if action.overloadToggle then
        if toggleOverload then
            state.overload = S.Copy(action.overloadToggle)
            state.overload.id = action.id
        else state.overload = nil end
    end
    if action.cooldown then state.cooldowns[action.key] = start + action.cooldown end
    state.bar = action.bar
    state.sequence[#state.sequence + 1] = action.key
    state.utility = state.utility + (action.preference or 0)
    Sim.Advance(state, math.min(state.horizon, start + math.max(options.gcd or 1, cast)
        + math.max(0, options.inputDelay or 0)))
    if state.simTruncated then return nil, "event budget" end
    return state
end

-- Value a short tail of newly applied effects only. Existing effects are
-- already represented in every candidate's shared horizon.
-- Estimate the combined offensive value beyond the horizon. Existing effects
-- remain in the baseline so named buffs and debuffs receive credit only once.
local function terminalBuffValue(state, options, cap, sample)
    local horizon, ending = state.horizon, state.horizon + cap
    local baseline, boundaries, seen, found = {}, {}, {}, false
    local initial = options.lookaheadInitialEffects or {}
    local function offensive(effect)
        return effect.damageMultiplier or effect.powerMultiplier or effect.powerPercent or effect.powerBonus
            or effect.critBonus or effect.critChanceBonus or effect.armorReduction or effect.armorReductionPhysical
            or effect.armorReductionSpell or effect.targetCritBonus or effect.targetPowerBonus or effect.penetrationBonus
            or effect.classDamageBonus or effect.weaponAttackBonus
    end
    for key, effect in pairs(state.effects or {}) do
        if key ~= "set:zens:touch" and effect.projected and not effect.nextTick and effect.expires > horizon and offensive(effect) then
            found = true
            if initial[key] then baseline[key] = initial[key] end
            local at = math.min(ending, effect.expires)
            if not seen[at] then boundaries[#boundaries + 1], seen[at] = at, true end
        else baseline[key] = effect end
    end
    if not found then return 0 end
    if not seen[ending] then boundaries[#boundaries + 1] = ending end
    table.sort(boundaries)
    -- The usual case has only a few expirations. Bound work for custom builds.
    if #boundaries > 12 or L.Spread(state.target) > 0 then
        boundaries = {}
        for i = 1, 12 do boundaries[i] = horizon + cap * i / 12 end
    end
    local value, from = 0, horizon
    for _, at in ipairs(boundaries) do
        local midpoint = (from + at) / 2
        local life, health = L.Survival(state.target, midpoint, state.targetDamage)
        if at > from and life > 0 then
            local target = S.Copy(state.target)
            target.health, target.pvpTime = health, midpoint
            local before = D.Amount(sample, state.stats, target, E.Modifiers(baseline, midpoint, state.pools, state.bar, state.stacks))
            local after = D.Amount(sample, state.stats, target, E.Modifiers(state.effects, midpoint, state.pools, state.bar, state.stacks))
            local gain = math.max(0, after / math.max(1, before) - 1)
            local discount = math.max(0, 1 - (midpoint - horizon) / (cap + 0.001) * 0.5)
            value = value + gain * (at - from) * discount * life * (options.referenceDps or 0) * (options.damageWeight or 1)
        end
        from = at
    end
    return value
end
-- Estimate effective periodic healing in the tail against the original effects.
-- All ticks share virtual health pools so overlapping HoTs cannot heal the same deficit twice.
local function terminalHealing(state, options, cap)
    local weight = options.healingWeight or 0
    if weight <= 0 or cap <= 0 or state.dead then return 0 end
    local initial = options.lookaheadInitialEffects or {}
    local function evaluate(effects, projectedOnly)
        local events = {}
        for key, effect in pairs(effects or {}) do
            local c = effect.component
            if c and c.kind == "heal" and (not projectedOnly or effect.projected)
                and effect.nextTick and effect.interval and effect.interval >= 0.1 then
                local tick, interval = effect.nextTick, effect.interval
                if tick <= state.horizon + 0.00001 then
                    tick = tick + (math.floor((state.horizon + 0.00001 - tick) / interval) + 1) * interval
                end
                for _ = 1, 30 do
                    if tick > math.min(effect.expires, state.horizon + cap) + 0.00001 then break end
                    if #events >= 256 then return nil end
                    events[#events + 1] = { time = tick, key = tostring(key), effect = effect }
                    tick = tick + interval
                end
            end
        end
        if #events == 0 then return 0 end
        table.sort(events, function(a, b)
            if a.time == b.time then return a.key < b.key end
            return a.time < b.time
        end)
        local health = state.pools and state.pools.health and S.Copy(state.pools.health)
        local allies = S.Copy(state.groupPools or {})
        local locks, lastRecipient = S.Copy(state.healTargets or {}), state.lastHealRecipient
        local last, total = state.horizon, 0
        local function advance(to)
            local dt = math.max(0, to - last)
            if health then health.current = math.max(0, health.current - math.max(0, state.incoming and state.incoming.rate or 0) * dt) end
            for _, ally in ipairs(allies) do
                local rate = ally.damageRate or 0
                if rate > 0 then rate = math.min(ally.max * 0.5, rate + (ally.observedHealRate or 0)) end
                ally.current = math.max(0, ally.current - math.max(0, rate) * dt)
            end
            last = to
        end
        for _, event in ipairs(events) do
            advance(event.time)
            local effect, c = event.effect, event.effect.component
            local modifiers = E.Modifiers(state.effects, event.time, state.pools, state.bar, state.stacks)
            local hit = S.Copy(c)
            local multiplier = effect.multiplier or 1
            hit.amount = (hit.amount or 0) * multiplier
            if hit.scaling then for field, amount in pairs(hit.scaling) do hit.scaling[field] = amount * multiplier end end
            local recipients = {}
            local grouped = c.targetMode == "group" or c.targetMode == "lowest"
            local lock = c.healTargetKey and locks[c.healTargetKey]
            local function eligible(index)
                if c.excludePreviousHeal and lastRecipient == index then return false end
                if not c.useHealTarget then return true end
                if not lock or lock.expires <= event.time then return false end
                return c.healTargetSet and lock.indices and lock.indices[index] == true or (not c.healTargetSet and lock.index == index)
            end
            if health and health.max > 0 and health.current > 0 and health.current < health.max
                and not c.excludeSelf and eligible(-1) and (c.targetMode ~= "group" or c.selfHeal ~= false) then
                recipients[#recipients + 1] = { pool = health, index = -1, coverage = S.Clamp(c.selfCoverage or 1, 0, 1) }
            end
            if grouped then
                for _, ally in ipairs(allies) do
                    local coverage = S.GroupCoverage(ally, c)
                    if ally.max > 0 and ally.current > 0 and ally.current < ally.max and not ally.projectedDead
                        and coverage > 0 and eligible(ally.index or 0) and (not c.fixedGroupIndex or ally.index == c.fixedGroupIndex) then
                        recipients[#recipients + 1] = { pool = ally, index = ally.index or 0, coverage = coverage }
                    end
                end
            end
            table.sort(recipients, function(a, b)
                local x, y = a.pool.current / a.pool.max, b.pool.current / b.pool.max
                if x == y then return a.index < b.index end
                return x < y
            end)
            local limit = c.targetMode == "lowest" and math.max(1, math.floor(c.groupLimit or 1))
                or (c.targetMode == "group" and math.max(0, math.floor(c.groupLimit or 1)) + 1 or 1)
            local allyCount = 0
            local selected = {}
            for _, recipient in ipairs(recipients) do
                if limit <= 0 then break end
                local pool = recipient.pool
                if recipient.index == -1 or c.targetMode == "lowest" or allyCount < math.max(0, math.floor(c.groupLimit or 1)) then
                    if c.targetMode == "lowest" then
                        lastRecipient = recipient.index
                        selected[recipient.index] = true
                        if c.healTargetKey and not c.useHealTarget then
                            locks[c.healTargetKey] = { index = recipient.index, indices = selected,
                                expires = event.time + (c.healTargetDuration or 0) }
                        end
                    end
                    local mods = S.Copy(modifiers)
                    mods.healTargetHealth = pool.current / pool.max
                    local received, bonus = 1, 1
                    if recipient.index == -1 then
                        received = math.max(0, (mods.receivedMultiplier or 1) + (state.stats.armorHealingReceived or 0)
                            + (state.stats.slottedHealingReceived or 0) + (state.stats.setHealingReceived or 0)
                            + ((state.stats.champion or {}).healingReceived or 0) - (mods.draugrkinHealingPenalty or 0)
                            * (state.target.kind == "player" and 0.5 or 1))
                        bonus = 1 + (c.selfHealBonus or 0)
                    else
                        received = E.Modifiers(pool.effects or {}, event.time).receivedMultiplier or 1
                        local restoration = (state.stats.staffBonus or {}).restorationExpert
                        if restoration and pool.current / pool.max < restoration.threshold then bonus = 1 + restoration.bonus end
                        bonus = bonus * (1 + (c.allyHealingBonus or 0) * (c.allyNearFraction or 0))
                        allyCount = allyCount + 1
                    end
                    local amount = D.Amount(hit, hit.snapshotStats or state.stats, state.target, mods)
                        * S.Clamp(c.landingChance or 1, 0, 1) * received * bonus
                    local effective = math.min(math.max(0, pool.max - pool.current), math.max(0, amount)) * recipient.coverage
                    pool.current = pool.current + effective
                    local uncertainty = 1 - math.max(0, math.min(0.5, options.uncertaintyWeight or 0)) * S.Clamp(c.uncertainty or 0, 0, 1)
                    total = total + effective * weight * uncertainty * math.max(0, 1 - (event.time - state.horizon) / (cap + 0.001) * 0.5)
                    limit = limit - 1
                end
            end
        end
        return total
    end
    local current = evaluate(state.effects, options.lookaheadInitialEffects == nil)
    local original = evaluate(initial, false)
    if not current or not original then return 0 end
    return current - original
end
function Sim.Terminal(state, options)
    local cap = math.max(0, math.min(3, options.terminalSeconds or 3))
    local weight = math.max(0, math.min(0.4, options.terminalWeight or 0.25))
    local value = 0
    local terminalSample
    if cap > 0 and (options.referenceDps or 0) > 0 and options.lookaheadSample ~= false then
        terminalSample = type(options.lookaheadSample) == "table" and options.lookaheadSample
            or { kind = "direct", amount = 1000, damageType = "physical", canCrit = true }
        value = value + terminalBuffValue(state, options, cap, terminalSample)
    end
    local zen = state.effects["set:zens:touch"]
    if zen and zen.projected and zen.expires > state.horizon then
        local ending = state.horizon + cap
        local rate = state.target.externalRate or 0
        if rate > 0 then
            ending = math.min(ending, state.horizon
                + L.Health(state.target, state.horizon, state.targetDamage) / rate)
        end
        local seconds = E.ZenIntegral(state.effects, state.horizon, ending)
        value = value + seconds * ((options.referenceDps or 0) * (options.damageWeight or 1)
            + rate * (state.target.maxHealth or 0) * (options.utilityWeight or 1))
    end
    -- Delayed attacks may resolve just beyond the search horizon. Credit a
    -- bounded, discounted tail so long-fuse skills can compete with immediate hits.
    local function pendingDamage(component, time, sourceId)
        local life, health = L.Survival(state.target, time, state.targetDamage)
        if life <= 0 then return 0 end
        local hit, target = S.Copy(component), S.Copy(state.target)
        target.health = health
        target.pvpTime = time
        local count = hit.targetMode == "area" and (state.areaCounts and state.areaCounts[sourceId] or 1) or 1
        count = math.max(1, math.min(hit.maxTargets or 8, count or 1))
        if hit.targetCountBonus then
            local factor = 1 + math.min(count, hit.targetCountBonusCap or 8) * hit.targetCountBonus
            hit.amount = (hit.amount or 0) * factor
            for key, amount in pairs(hit.scaling or {}) do hit.scaling[key] = amount * factor end
        end
        local amount = D.Amount(hit, hit.snapshotStats or state.stats, target, E.Modifiers(state.effects, time, state.pools, state.bar, state.stacks))
        if count > 1 then
            local other = S.Copy(target)
            other.offBalance, other.pvpDefenses = false, nil
            amount = amount + (count - 1) * D.Amount(hit, hit.snapshotStats or state.stats, other,
                E.OtherTargetModifiers(state.effects, time, state.pools, state.bar))
        end
        return amount * S.Clamp(hit.landingChance or 1, 0, 1) * life
    end
    local function discount(time)
        return math.max(0, 1 - (time - state.horizon) / (cap + 0.001) * 0.5)
    end
    -- Compare periodic damage with the ticks that would have remained without
    -- the plan. A refresh replaces the old effect instead of adding a second DoT.
    local function periodicDamage(effect)
        if not effect or not effect.component or effect.component.kind ~= "direct"
            or not effect.nextTick or not effect.interval or effect.interval < 0.1 then return 0 end
        local tick, interval = effect.nextTick, effect.interval
        if tick <= state.horizon + 0.00001 then
            tick = tick + (math.floor((state.horizon + 0.00001 - tick) / interval) + 1) * interval
        end
        local total = 0
        for _ = 1, 30 do
            if tick > math.min(effect.expires, state.horizon + cap) + 0.00001 then break end
            local life, health = L.Survival(state.target, tick, state.targetDamage)
            if life > 0 then
                local target = S.Copy(state.target)
                target.health, target.pvpTime = health, tick
                local amount = D.Amount(effect.component, effect.component.snapshotStats or state.stats,
                    target, E.Modifiers(state.effects, tick, state.pools, state.bar, state.stacks))
                total = total + amount * (effect.multiplier or 1) * (effect.stackCount or 1)
                    * (options.damageWeight or 1) * discount(tick) * life
            end
            tick = tick + interval
        end
        return total
    end
    local initial = options.lookaheadInitialEffects or {}
    local compared = {}
    for key, effect in pairs(state.effects or {}) do
        if effect.projected and effect.component and effect.component.kind == "direct" then
            value = value + periodicDamage(effect) - periodicDamage(initial[key])
            compared[key] = true
        end
    end
    for key, original in pairs(initial) do
        if not compared[key] and (not state.effects[key] or not state.effects[key].component
            or state.effects[key].component.kind ~= "direct") then
            value = value - periodicDamage(original)
        end
    end
    value = value + terminalHealing(state, options, cap)
    -- Credit only the bounded, discounted portion of pending group Ultimate
    -- grants. A private preview preserves recipient caps across future pulses.
    if cap > 0 and (state.groupUltimateValue or 0) > 0 then
        local pulses = {}
        for _, event in ipairs(state.pending or {}) do
            if event.component and event.component.kind == "pillagerPulse"
                and event.time > state.horizon and event.time <= state.horizon + cap then
                pulses[#pulses + 1] = event
            end
        end
        table.sort(pulses, function(a, b) return a.time < b.time end)
        if #pulses > 0 then
            local preview = { groupPools = S.Copy(state.groupPools or {}), contributions = {}, utility = 0,
                groupUltimateValue = state.groupUltimateValue }
            for _, event in ipairs(pulses) do
                local prior = preview.utility
                CombatCueBonuses.PillagerPulse(preview, event.component)
                value = value + (preview.utility - prior) * (options.utilityWeight or 1) * discount(event.time)
            end
        end
    end
    for _, event in ipairs(state.pending or {}) do
        local component = event.component
        if component and not component.storedBurst and event.time > state.horizon and event.time <= state.horizon + cap then
            if component.kind == "direct" then
                value = value + pendingDamage(component, event.time, event.sourceId) * (event.multiplier or 1)
                    * (options.damageWeight or 1) * discount(event.time)
            elseif component.kind == "dot" and component.interval and component.interval >= 0.1 and component.duration then
                local tick = S.Copy(component)
                tick.kind, tick.damageClass = "direct", tick.damageClass or "periodic"
                if state.target.pvpForecast then CombatCuePvp.MarkDot(tick, component, event.time) end
                local at = event.time + (component.firstTick or component.interval)
                for _ = 1, 30 do
                    if at > math.min(event.time + component.duration, state.horizon + cap) + 0.00001 then break end
                    value = value + pendingDamage(tick, at, event.sourceId) * (event.multiplier or 1)
                        * (options.damageWeight or 1) * discount(at)
                    at = at + component.interval
                end
            end
        end
        if event.component.storedBurst and event.time > state.horizon and event.time <= state.horizon + cap
            and L.Survival(state.target, event.time, state.targetDamage) > 0 then
            local target = S.Copy(state.target)
            local life, health = L.Survival(state.target, event.time, state.targetDamage)
            target.health = health
            target.pvpTime = event.time
            local amount = D.Amount(event.component, event.component.snapshotStats or state.stats, target,
                E.Modifiers(state.effects, event.time, state.pools, state.bar, state.stacks))
            value = value + amount * burstMultiplier(state, event, event.time) * (options.damageWeight or 1)
                * life
                * math.max(0, 1 - (event.time - state.horizon) / (cap + 0.001) * 0.5)
        end
    end
    for _, effect in pairs(state.effects or {}) do
        if effect.projected and effect.expires > state.horizon then
            if effect.nextTick and effect.interval and effect.interval >= 0.1 and effect.component
                and effect.component.kind ~= "direct" and effect.component.kind ~= "heal" then
                local tick = effect.nextTick
                for _ = 1, 30 do
                    if tick > math.min(effect.expires, state.horizon + cap) + 0.00001 then break end
                    local life, health = L.Survival(state.target, tick, state.targetDamage)
                    if life > 0 then
                        local target = S.Copy(state.target)
                        target.health = health
                        target.pvpTime = tick
                        local survival = math.max(0, 1 - (tick - state.horizon) / (cap + 0.001) * 0.5)
                        local amount = D.Amount(effect.component, effect.component.snapshotStats or state.stats,
                            target, E.Modifiers(state.effects, tick, state.pools, state.bar, state.stacks))
                        local kind = effect.component.kind
                        local factor = kind == "resource" and 0 or (kind == "heal" and (options.healingWeight or 0) or (options.damageWeight or 1))
                        value = value + amount * (effect.multiplier or 1) * (effect.stackCount or 1) * factor * survival * life
                    end
                    tick = tick + effect.interval
                end
            elseif not terminalSample and (effect.damageMultiplier or effect.powerMultiplier or effect.powerBonus or effect.targetPowerBonus) then
                local base = math.max(state.stats.weaponDamage or 0, state.stats.spellDamage or 0)
                    + math.max(state.stats.maxMagicka or 0, state.stats.maxStamina or 0) / 10.5
                local mult = (effect.damageMultiplier or 1) * (effect.powerMultiplier or 1)
                    * (1 + ((effect.powerBonus or 0) + (effect.targetPowerBonus or 0)) / math.max(1, base))
                local seconds = math.min(cap, effect.expires - state.horizon)
                if effect.target and L.Expired(state.target, state.horizon + seconds, state.targetDamage) then seconds = 0 end
                value = value + math.max(0, mult - 1) * seconds * (options.referenceDps or 0)
            end
        end
    end
    return value * weight
end
function Sim.Score(state, options)
    local endState = S.CopyState(state)
    Sim.Advance(endState, endState.horizon)
    if endState.simTruncated then return -math.huge, endState end
    local uncertaintyCost = math.max(0, math.min(0.5, options.uncertaintyWeight or 0))
        * ((endState.uncertainDamage or 0) * (options.damageWeight or 1)
            + (endState.uncertainHealing or 0) * (options.healingWeight or 0))
    endState.uncertaintyCost = uncertaintyCost
    local ultimateValue = endState.pools.ultimate and
        (endState.pools.ultimate.current - (endState.initialUltimate or 0)) * (options.ultimateValue or 0) or 0
    endState.ultimateValue = ultimateValue
    local earlyValue = (endState.earlyDamage or 0) * math.max(0, math.min(0.5, options.earlyDamageWeight or 0))
        * (options.damageWeight or 1)
    endState.burstTimingValue = earlyValue
    return endState.damage * (options.damageWeight or 1) + earlyValue
        + (endState.healing + (endState.groupPrevented or 0)) * (options.healingWeight or 0)
        + (endState.prevented or 0) * (options.survivalWeight or 0)
        - (endState.rewindHealthLoss or 0) * (options.survivalWeight or 0)
    - (endState.frenzyHealthSpent or 0) * (options.survivalWeight or 0)
        - (endState.dead and (endState.stats.maxHealth or 10000) * (options.survivalWeight or 0) * 5 or 0)
        + endState.utility * (options.utilityWeight or 1) - endState.penalty - uncertaintyCost
        + ultimateValue + Sim.Terminal(endState, options), endState
end

-- Report the additive terms of an already scored projection. These values
-- explain the score and never introduce another penalty into the simulation.
function Sim.ScoreParts(projected, options, terminal)
    options = options or {}
    local survival = options.survivalWeight or 0
    return {
        damage = projected.damage * (options.damageWeight or 1),
        burstTiming = (projected.burstTimingValue or 0),
        healing = (projected.healing + (projected.groupPrevented or 0)) * (options.healingWeight or 0),
        survival = ((projected.prevented or 0) - (projected.rewindHealthLoss or 0)
            - (projected.frenzyHealthSpent or 0)) * survival,
        death = projected.dead and -(projected.stats.maxHealth or 10000) * survival * 5 or 0,
        utility = (projected.utility or 0) * (options.utilityWeight or 1),
        penalty = -(projected.penalty or 0),
        uncertainty = -(projected.uncertaintyCost or 0),
        ultimate = projected.ultimateValue or 0,
        terminal = terminal or 0,
    }
end

-- On-demand sampled comparison of fixed plans. Search continues to use
-- expected values, so sampling never changes the live highlight.
function Sim.Rollouts(snapshot, actions, plans, options, samples)
    samples = math.max(1, math.min(8, samples or 8))
    local byKey, rows = {}, {}
    for _, action in ipairs(actions or {}) do byKey[action.key] = action end
    for i = 1, math.min(2, #plans) do rows[i] = { n = 0, mean = 0, m2 = 0, invalid = 0, scores = {} } end
    Sim.BeginBudget(1800)
    local truncated = false
    for sample = 1, samples do
        for i, row in ipairs(rows) do
            local state = Sim.New(snapshot, math.max(1, math.min(8, options.horizon or 5)))
            state.randomState = { seed = (sample * 104729 * 7919) % 2147483647 }
            local valid = true
            for j = 1, math.min(8, #plans[i]) do
                local action = byKey[plans[i][j]]
                if not action then valid = false; break end
                local nextState = Sim.Cast(state, action, options)
                if not nextState then valid = false; break end
                state = nextState
            end
            if Sim.BudgetExceeded() then truncated = true; break end
            if valid then
                local score = Sim.Score(state, options)
                if Sim.BudgetExceeded() then truncated = true; break end
                if S.Finite(score) then
                    row.n = row.n + 1
                    local delta = score - row.mean
                    row.mean = row.mean + delta / row.n
                    row.m2 = row.m2 + delta * (score - row.mean)
                    row.scores[sample] = score
                else row.invalid = row.invalid + 1 end
            else row.invalid = row.invalid + 1 end
        end
        if truncated then break end
    end
    local budget = Sim.EndBudget()
    for _, row in ipairs(rows) do row.sd = row.n > 1 and math.sqrt(row.m2 / (row.n - 1)) or 0 end
    local paired = { n = 0, mean = 0, m2 = 0, firstWins = 0, secondWins = 0, ties = 0 }
    if rows[2] then
        for sample = 1, samples do
            if rows[1].scores[sample] and rows[2].scores[sample] then
                local diff = rows[1].scores[sample] - rows[2].scores[sample]
                if diff > 0.000001 then paired.firstWins = paired.firstWins + 1
                elseif diff < -0.000001 then paired.secondWins = paired.secondWins + 1
                else paired.ties = paired.ties + 1 end
                paired.n = paired.n + 1
                local delta = diff - paired.mean
                paired.mean = paired.mean + delta / paired.n
                paired.m2 = paired.m2 + delta * (diff - paired.mean)
            end
        end
    end
    paired.sd = paired.n > 1 and math.sqrt(paired.m2 / (paired.n - 1)) or 0
    if paired.n > 1 then paired.standardError = paired.sd / math.sqrt(paired.n) end
    return { rows = rows, paired = paired, truncated = truncated, events = budget and budget.count or 0 }
end
