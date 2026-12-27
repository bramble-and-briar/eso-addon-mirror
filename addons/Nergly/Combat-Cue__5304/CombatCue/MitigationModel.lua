-- Incoming damage is observed after mitigation. Forecasts are deliberately
-- relative to the armor and protection already present in that observation.
CombatCueMitigation = {}
local M = CombatCueMitigation
-- Manual defense forecasts use an explicit user-supplied charge rate. Trait
-- reductions come from the per-bar equipment ledger.
function M.DefenseCosts(ledger, statsByBar, blockBase, rollBase)
    local result = {}
    for bar, rows in pairs(ledger or {}) do
        local block, movement = 0, 0
        for _, row in ipairs(rows) do
            if row.stat == "blockCostReduction" then block = block + row.value end
            if row.stat == "movementCostReduction" then movement = movement + row.value end
        end
        block, movement = math.max(0, math.min(0.95, block)), math.max(0, math.min(0.95, movement))
        local staff = ((statsByBar or {})[bar] or {}).staffBonus or {}
        result[bar] = { pool = staff.frostStaff and staff.triFocus and "magicka" or "stamina",
            block = (blockBase or 1750) * (1 - block), roll = (rollBase or 4040) * (1 - movement),
            blockReduction = block, movementReduction = movement, movementMultiplier = 1 - movement }
    end
    return result
end
function M.RollCost(cost, priorRolls)
    return math.max(0, cost or 0) * (1 + 0.33 * math.max(0, math.min(5, math.floor(priorRolls or 0))))
end
-- The declared plan represents manually held block and a user-estimated
-- blockable share. No block benefit is assumed outside the funded window.
function M.BlockCost(state, block, time)
    local bonus = CombatCueEffects.Modifiers(state.effects or {}, time, state.pools, state.bar).blockCostReduction or 0
    return math.max(0, (block.block or 0) * (1 - CombatCueState.Clamp(bonus, 0, 1)))
end
function M.AutoBlockWindow(state, from, to)
    local ending = from
    for _, effect in pairs(state.effects or {}) do
        if effect.autoBlock and effect.expires and effect.expires > ending then ending = effect.expires end
    end
    return math.max(0, math.min(to, ending) - from)
end
function M.BlockWindow(state, from, to)
    local automatic = M.AutoBlockWindow(state, from, to)
    local manualFrom = from + automatic
    local plan = state.manualBlock
    local block = plan and plan.byBar and plan.byBar[state.bar]
    local pool = block and state.pools[block.pool]
    if not plan or not block or not pool or state.blockExhausted or plan.untilTime <= manualFrom then return automatic end
    local drain = M.BlockCost(state, block, manualFrom) * plan.rate
    local funded = drain > 0 and math.max(0, pool.current / drain) or math.huge
    return automatic + math.max(0, math.min(to - manualFrom, plan.untilTime - manualFrom, funded))
end
-- Bracing stacks accrue only during funded manual block. Automatic blocking
-- interrupts the held interval and cannot build Resolute Defense stacks.
function M.ResoluteBonus(state, from, to, window)
    local plan = state.resoluteDefense
    if not plan or window <= 0 then return 0 end
    local automatic = M.AutoBlockWindow(state, from, to)
    local manual = math.max(0, window - automatic)
    local elapsed = automatic > 0 and 0 or plan.held
    local area = 0
    while manual > 0.000001 do
        local stacks = math.min(plan.rule.cap, math.floor(elapsed + 0.000001))
        if stacks >= plan.rule.cap then area = area + manual * stacks; break end
        local interval = math.min(manual, stacks + 1 - elapsed)
        area, elapsed, manual = area + interval * stacks, elapsed + interval, manual - interval
    end
    return area * plan.rule.perSecond / window
end
-- Sprinting is a manually declared resource plan. Blocking takes priority
-- while held, and stamina recovery is suppressed during a funded sprint.
local function advanceSprint(state, from, to)
    local resources, plan = CombatCueResources, state.manualSprint
    local function advance(seconds, drain)
        if seconds <= 0 then return end
        local pool = state.pools.stamina
        local regen = pool and pool.regen
        if pool and drain then
            pool.regen = -drain
            state.spent = state.spent or {}
            state.spent.stamina = (state.spent.stamina or 0) + drain * seconds
        end
        if (state.resourcePenalty or 0) > 0 then
            state.penalty = state.penalty + state.resourcePenalty * resources.RiskIntegral(state.pools, state.resourceReserve, seconds)
        end
        resources.Advance(state.pools, seconds)
        if pool and drain then pool.regen = regen end
    end
    if not plan then advance(to - from); return end
    local automatic = M.AutoBlockWindow(state, from, to)
    if automatic > 0 then
        advance(automatic)
        from = from + automatic
    end
    local row = plan and plan.byBar and plan.byBar[state.bar]
    local pool = state.pools.stamina
    if plan and row and pool and not state.sprintExhausted and plan.untilTime > from then
        local duration = math.max(0, math.min(to, plan.untilTime) - from)
        local drain = plan.rate * row.movementMultiplier
        local funded = drain > 0 and math.max(0, pool.current / drain) or math.huge
        local held = math.min(duration, funded)
        advance(held, drain)
        if funded <= duration then state.sprintExhausted = true end
        advance(to - from - held)
    else advance(to - from) end
end
local function advanceResources(state, from, to)
    local resources, plan = CombatCueResources, state.manualBlock
    if not plan then
        if state.resoluteDefense then state.resoluteDefense.held = 0 end
        return advanceSprint(state, from, to)
    end
    local function advance(seconds, block)
        if seconds <= 0 then return end
        local pool = block and state.pools[block.pool]
        local regen = pool and pool.regen
        if pool then
            pool.regen = -M.BlockCost(state, block, from) * plan.rate
            state.spent = state.spent or {}
            state.spent[block.pool] = (state.spent[block.pool] or 0) - pool.regen * seconds
        end
        if (state.resourcePenalty or 0) > 0 then
            state.penalty = state.penalty + state.resourcePenalty * resources.RiskIntegral(state.pools, state.resourceReserve, seconds)
        end
        resources.Advance(state.pools, seconds)
        if pool then pool.regen = regen end
    end
    local automatic = M.AutoBlockWindow(state, from, to)
    if automatic > 0 then
        if state.resoluteDefense then state.resoluteDefense.held = 0 end
        advance(automatic, nil)
        from = from + automatic
    end
    local block = plan and plan.byBar and plan.byBar[state.bar]
    local active = block and not state.blockExhausted and math.max(0, math.min(to, plan.untilTime) - from) or 0
    if active > 0 then
        local pool = state.pools[block.pool]
        local drain = M.BlockCost(state, block, from) * plan.rate
        local untilEmpty = not pool and 0 or (drain > 0 and math.max(0, pool.current / drain) or math.huge)
        local held = math.min(active, untilEmpty)
        if state.persistenceRule and plan.rate > 0 and held > 0 then
            local prior = state.persistenceBlockProgress or 0
            local total = prior + held * plan.rate
            local hits = math.floor(total + 0.0000001)
            if hits > 0 then
                local hitAt = from + (hits - prior) / plan.rate
                CombatCuePassives.PersistenceBlock(state, hitAt)
            end
            state.persistenceBlockProgress = math.max(0, total - hits)
        end
        advance(held, block)
        if state.resoluteDefense then
            local defense, incoming = state.resoluteDefense, state.incoming or {}
            defense.held = math.min(defense.rule.cap, defense.held + held)
            local hitRate = incoming.rate and incoming.rate > 0 and (incoming.hitRate or incoming.directRate or 0) or 0
            local blockedRate = hitRate * (plan.blockableFraction or 0)
            local opportunities = math.min(blockedRate, plan.rate or 0, 4) * held
            local stamina = state.pools.stamina
            if stamina and opportunities > 0 then
                stamina.current = math.min(stamina.max, stamina.current + opportunities * defense.rule.chance * defense.rule.stamina)
            end
            if held < to - from - 0.000001 then defense.held = 0 end
        end
        if not pool or untilEmpty <= active then state.blockExhausted = true end
        advanceSprint(state, from + held, to)
    else
        if state.resoluteDefense then state.resoluteDefense.held = 0 end
        advanceSprint(state, from, to)
    end
end
-- Recovery buffs change the observed per-second rate only for their active
-- intervals. The baseline prevents an already visible buff being counted twice.
function M.AdvanceResources(state, from, to)
    if to <= from then return end
    local points, hasRecovery = { from, to }, (state.stats.elderDragonRecoveryMax or 0) > 0
    local baseline = state.stats.baselineResourceRecovery or {}
    local baselineFlat = state.stats.baselineFlatRecovery or {}
    for _, value in pairs(baseline) do if value > 0 then hasRecovery = true end end
    for _, value in pairs(baselineFlat) do if value > 0 then hasRecovery = true end end
    for _, effect in pairs(state.effects or {}) do
        if (effect.resourceRecovery or effect.flatRecovery) and not effect.target then
            hasRecovery = true
            if effect.expires > from and effect.expires < to then points[#points + 1] = effect.expires end
        end
    end
    if not hasRecovery then return advanceResources(state, from, to) end
    table.sort(points)
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        if b > a then
            local recovery, flat, saved = CombatCueEffects.Recovery(state.effects, a, state.bar), CombatCueEffects.FlatRecovery(state.effects, a, state.bar), {}
            for _, poolName in ipairs({ "health", "magicka", "stamina" }) do
                local pool = state.pools[poolName]
                if pool then
                    saved[poolName] = pool.regen or 0
                    local field = ({ health = "baselineOtherHealthRecoveryPercent", magicka = "baselineOtherMagickaRecoveryPercent",
                        stamina = "baselineOtherStaminaRecoveryPercent" })[poolName]
                    local other = state.stats[field] or 0
                    local unbuffed = saved[poolName] / math.max(0.01, 1 + other + (baseline[poolName] or 0))
                        - (baselineFlat[poolName] or 0) / 2
                    if poolName == "health" and (state.stats.elderDragonRecoveryMax or 0) > 0 and pool.max > 0 then
                        local missing = 1 - math.max(0, math.min(1, pool.current / pool.max))
                        unbuffed = unbuffed - (state.stats.baselineElderDragonRecovery or 0) / 2
                            + state.stats.elderDragonRecoveryMax * missing / 2
                    end
                    pool.regen = math.max(0, unbuffed + flat[poolName] / 2) * math.max(0.01, 1 + other + recovery[poolName])
                end
            end
            advanceResources(state, a, b)
            for poolName, regen in pairs(saved) do state.pools[poolName].regen = regen end
        end
    end
end
function M.Incoming(raw, armor, multiplier, shield)
    local _, mitigation = CombatCueDamage.Resistance(armor, 0, 0, "player")
    return math.max(0, raw * (1 - mitigation) * (multiplier or 1) - (shield or 0))
end
function M.Ratio(armor, bonus, baselineBonus, taken, baselineTaken, baselineArmor)
    local _, before = CombatCueDamage.Resistance(baselineArmor or armor or 0, 0, 0, "player")
    local _, after = CombatCueDamage.Resistance((armor or 0) - (baselineBonus or 0) + (bonus or 0), 0, 0, "player")
    return math.max(0, (1 - after) * (taken or 1) / math.max(0.01, (1 - before) * (baselineTaken or 1)))
end
function M.New() return { events = {}, blocks = {} } end
-- A blocked result is evidence of a block, but its hit value does not reveal
-- the original attack or stamina cost. Keep the observations separate.
function M.RecordBlock(store, time)
    if not CombatCueState.Finite(time) then return end
    local blocks = store.blocks
    blocks[#blocks + 1] = time
    while #blocks > 64 or (#blocks > 0 and time - blocks[1] > 6) do table.remove(blocks, 1) end
end
function M.BlockCount(store, now)
    local count = 0
    for _, time in ipairs(store.blocks or {}) do
        if now >= time and now - time <= 6 then count = count + 1 end
    end
    return count
end
function M.Record(store, time, amount, critical, monster, sourceId, direct, damageType, periodic)
    if not CombatCueState.Finite(time) or not CombatCueState.Finite(amount) or amount <= 0 then return end
    local events = store.events
    events[#events + 1] = { time = time, amount = amount, critical = critical == true, monster = monster == true,
        sourceId = sourceId, direct = direct == true, periodic = periodic == true, resistanceType = CombatCueDamage.ResistanceType(damageType) }
    while #events > 64 or (#events > 0 and time - events[1].time > 6) do table.remove(events, 1) end
end
function M.Rate(store, now, targetId)
    local total, critical, monster, targeted, first, last, count, direct, targetedDirect, targetedDirectAmount = 0, 0, 0, 0, nil, nil, 0, 0, 0, 0
    local physical, spell, targetedCritical, periodic = 0, 0, 0, 0
    for _, event in ipairs(store.events) do
        if now >= event.time and now - event.time <= 6 then
            first = first or event.time
            last = event.time
            total, count = total + event.amount, count + 1
            if event.periodic then periodic = periodic + event.amount end
            if event.critical then critical = critical + event.amount end
            if event.critical and targetId and event.sourceId == targetId then targetedCritical = targetedCritical + event.amount end
            if event.resistanceType == "physical" then physical = physical + event.amount end
            if event.resistanceType == "spell" then spell = spell + event.amount end
            if event.direct then direct = direct + 1 end
            if event.direct and targetId and event.sourceId == targetId then
                targetedDirect, targetedDirectAmount = targetedDirect + 1, targetedDirectAmount + event.amount
            end
            if event.monster then monster = monster + event.amount end
            if targetId and event.sourceId == targetId then targeted = targeted + event.amount end
        end
    end
    if not first or count < 2 or now - first < 2 then return nil end
    return total / math.min(6, now - first), total > 0 and critical / total or 0,
        total > 0 and monster / total or 0, math.max(0, now - last), total > 0 and targeted / total or 0,
        direct / math.min(6, now - first), targetedDirect / math.min(6, now - first), count / math.min(6, now - first),
        total > 0 and targetedDirectAmount / total or 0, physical / total, spell / total, targetedCritical / total, periodic / total
end
-- Keep the observed size distribution for effects that cap individual hits.
-- Expected stun seconds from the selected target's first direct hit.
-- Independent constant arrival rates are an approximation over the short horizon.
function M.ExpectedControl(totalRate, targetRate, horizon, stun, delay)
    if not CombatCueState.Finite(totalRate) or not CombatCueState.Finite(targetRate)
        or not CombatCueState.Finite(horizon) or not CombatCueState.Finite(stun)
        or not CombatCueState.Finite(delay) or totalRate < 0 or targetRate < 0
        or horizon < 0 or stun < 0 or delay < 0 then return 0 end
    if totalRate <= 0 or targetRate <= 0 or targetRate > totalRate or horizon <= delay then return 0 end
    local h = horizon - delay
    local expected
    if h <= stun then
        expected = h - (1 - math.exp(-totalRate * h)) / totalRate
    else
        expected = stun - (math.exp(-totalRate * (h - stun)) - math.exp(-totalRate * h)) / totalRate
    end
    return math.max(0, expected * targetRate / totalRate)
end
function M.HitAmounts(store, now)
    local amounts = {}
    for _, event in ipairs(store.events or {}) do
        if now >= event.time and now - event.time <= 6 then amounts[#amounts + 1] = event.amount end
    end
    return amounts
end
-- Compound-arrival stress estimates from the observed hit sizes. The bounds
-- describe assumptions for comparison and do not predict a specific attack.
function M.PressureScenarios(incoming, horizon)
    local S = CombatCueState
    if type(incoming) ~= "table" or not S.Finite(horizon) or horizon <= 0
        or not S.Finite(incoming.rate) or incoming.rate <= 0
        or not S.Finite(incoming.hitRate) or incoming.hitRate <= 0
        or type(incoming.hitAmounts) ~= "table" or #incoming.hitAmounts < 3 then return nil end
    local sum, squares, count = 0, 0, 0
    for _, amount in ipairs(incoming.hitAmounts) do
        if not S.Finite(amount) or amount <= 0 then return nil end
        sum, squares, count = sum + amount, squares + amount * amount, count + 1
    end
    local observedSeconds = count / incoming.hitRate
    local spread = math.min(0.8, math.sqrt(squares) / sum * math.sqrt(observedSeconds / horizon))
    if not S.Finite(spread) or spread <= 0 then return nil end
    return { { scale = 1 - spread }, { scale = 1 }, { scale = 1 + spread } }
end
-- Integrate a bounded persistence assumption for recent incoming pressure.
-- The floor preserves ongoing danger while older observations lose influence.
-- Block bonuses are treated as relative increases to the declared base.
function M.BlockMitigation(base, temporary, passive)
    return math.max(0, math.min(0.90, (base or 0.5) * (1 + (temporary or 0) + (passive or 0))))
end
function M.ForecastSeconds(incoming, start, seconds)
    local decay = incoming.forecastDecay
    if not decay or decay <= 0 then return seconds end
    local floor = math.max(0, math.min(1, incoming.forecastFloor or 0.65))
    local age = math.max(0, incoming.forecastAge or 0) + math.max(0, start or 0)
    return floor * seconds + (1 - floor) * decay * math.exp(-age / decay) * (1 - math.exp(-seconds / decay))
end
function M.ShieldUntil(state, time)
    local ending = time
    for _, shield in pairs(state.shields or {}) do
        if shield.amount > 0 and shield.expires > ending then ending = shield.expires end
    end
    return ending
end
-- Only an explicitly planned, funded manual brace counts. Automatic block
-- effects do not establish that the player is bracing.
function M.WardMasterWindow(state, from, to)
    if not state.manualBlock or to <= from then return 0 end
    local automatic = M.AutoBlockWindow(state, from, to)
    local held = M.BlockWindow(state, from, to) - automatic
    return math.max(0, math.min(held, M.ShieldUntil(state, from) - from - automatic))
end
-- Pain's Refuge depends on the number of visible negative effects. The
-- observation is already mitigated, so only changes from its baseline apply.
function M.PainsRefugeAt(rule, effects, time)
    if not rule then return 0 end
    local count = CombatCueCleanse.Count(effects, time)
    return math.min(rule.cap, math.floor(count / rule.count) * rule.per)
end
function M.PainsRefugeAverage(rule, effects, start, seconds)
    if not rule or seconds <= 0 then return 0 end
    local finish, endings = start + seconds, {}
    for _, effect in pairs(effects or {}) do
        if effect.expires > start then endings[#endings + 1] = math.min(finish, effect.expires) end
    end
    table.sort(endings)
    local total, cursor, count = 0, start, #endings
    for _, ending in ipairs(endings) do
        total = total + (ending - cursor) * math.min(rule.cap, math.floor(count / rule.count) * rule.per)
        cursor, count = ending, count - 1
    end
    return total / seconds
end
-- Apply a short segment with constant modifiers. Shield capacity is consumed
-- before health, and expired shields cannot absorb subsequent damage.
function M.Step(state, seconds, modifiers, preview)
    if not state.incoming or not state.incoming.rate or seconds <= 0 then return 0 end
    local raw = state.incoming.rate * M.ForecastSeconds(state.incoming, state.t or 0, seconds)
    local ratio = M.Ratio(state.stats.armor, modifiers.armorBonus, state.stats.baselineArmorBonus,
        modifiers.damageTakenMultiplier, state.stats.baselineTakenMultiplier, state.incoming.armor)
    -- Weight typed resistance changes by the observed damage mix. Unknown
    -- types retain the general armor estimate.
    local physical = math.max(0, math.min(1, state.incoming.physicalFraction or 0))
    local spell = math.max(0, math.min(1 - physical, state.incoming.spellFraction or 0))
    if physical > 0 or spell > 0 then
        local generalRatio = ratio
        local function typed(armor, baseline, bonus)
            if (bonus or 0) == 0 and (armor or state.stats.armor) == state.stats.armor
                and (baseline or state.incoming.armor) == state.incoming.armor then return generalRatio end
            return M.Ratio(armor or state.stats.armor, (modifiers.armorBonus or 0) + (bonus or 0),
                state.stats.baselineArmorBonus, modifiers.damageTakenMultiplier,
                state.stats.baselineTakenMultiplier, baseline or state.incoming.armor)
        end
        ratio = ratio * (1 - physical - spell)
            + physical * typed(state.stats.armorPhysical, state.incoming.armorPhysical, modifiers.armorBonusPhysical)
            + spell * typed(state.stats.armorSpell, state.incoming.armorSpell, modifiers.armorBonusSpell)
    end
    ratio = ratio * (state.stats.slottedDamageTakenRatio or 1)
    local plan = state.manualBlock or state.blockProfile
    if plan and (plan.blockableFraction or 0) > 0 then
        local held = M.BlockWindow(state, state.t or 0, (state.t or 0) + seconds)
        -- Interpret the tooltip as a relative increase to the declared base
        -- block mitigation. The client does not expose the blockable share.
        local passive = (state.stats.passiveBlockBonus or 0) + (modifiers.sacredGroundBlock or 0)
            + M.ResoluteBonus(state, state.t or 0, (state.t or 0) + seconds, held)
        local mitigation = M.BlockMitigation(plan.baseMitigation, modifiers.blockBonus, passive)
        if state.steadfast and held > 0 then
            local start = state.t or 0
            local stationary = math.max(0, start + held - math.max(start, state.moveUntil or 0))
            local enhanced = M.BlockMitigation(plan.baseMitigation, modifiers.blockBonus, passive + state.steadfast.rule.block)
            mitigation = mitigation + (enhanced - mitigation) * stationary / held
        end
        ratio = ratio * (1 - plan.blockableFraction * mitigation * held / seconds)
    end
    -- The mastery protects against direct attacks during its short dodge window.
    -- The direct share is estimated from observed periodic damage.
    local dodge = state.cutthroat
    if dodge and dodge.dodgeUntil > (state.t or 0) and (state.incoming.directRate or 0) > 0 then
        local window = math.min(seconds, dodge.dodgeUntil - (state.t or 0))
        local direct = 1 - math.max(0, math.min(1, state.incoming.periodicFraction or 1))
        ratio = ratio * (1 - direct * window / seconds)
    end
    -- Only the observed critical share responds to critical resistance. The
    -- attacker's critical bonus is unknown, so use a 1.5 baseline assumption.
    local fraction = math.max(0, math.min(1, state.incoming.criticalFraction or 0))
    local baseline = math.max(1, 1.5 - math.max(0, state.incoming.critResistance or 0) / 6600)
    local resistance = (state.stats.critResistance or state.incoming.critResistance or 0)
        + (modifiers.critResistanceBonus or 0) - (state.stats.baselineCritResistanceBonus or 0)
    local current = math.max(1, 1.5 - math.max(0, resistance) / 6600)
    ratio = ratio * (1 + fraction * (current / baseline - 1))
    -- Only positively identified monster damage responds to Aegis.
    local monsterFraction = math.max(0, math.min(1, state.incoming.monsterFraction or 0))
    local monsterNow = 1 + monsterFraction * ((modifiers.monsterTakenMultiplier or 1) - 1)
    local monsterBefore = 1 + monsterFraction * ((state.stats.baselineMonsterTakenMultiplier or 1) - 1)
    ratio = ratio * monsterNow / math.max(0.01, monsterBefore)
    local siegeFraction = math.max(0, math.min(1, state.incoming.siegeFraction or 0))
    local siegeNow = 1 - siegeFraction * (modifiers.siegeReduction or 0)
    local siegeBefore = 1 - siegeFraction * (state.incoming.siegeBaseline or 0)
    ratio = ratio * siegeNow / math.max(0.5, siegeBefore)
    local daedric = CombatCuePassives.DaedricProtectionAt(state.effects, state.t or 0)
    ratio = ratio * (1 - daedric) / math.max(0.01, 1 - (state.incoming.daedricBaseline or 0))
    -- Only observed periodic damage responds to Disdain Harm. The live
    -- baseline already includes the passive when a qualifying ability is active.
    local periodic = math.max(0, math.min(1, state.incoming.periodicFraction or 0))
    local disdain = CombatCuePassives.DisdainHarmAt(state.effects, state.t or 0)
    ratio = ratio * (1 - periodic + periodic * (1 - disdain) / math.max(0.01, 1 - (state.incoming.disdainBaseline or 0)))
    local ward = (state.stats.champion or {}).wardMaster or 0
    if ward > 0 then
        local window = M.WardMasterWindow(state, state.t or 0, (state.t or 0) + seconds)
        ratio = ratio * (1 - ward * window / seconds) / math.max(0.9, 1 - (state.wardMasterBaseline or 0))
    end
    local refuge = (state.stats.champion or {}).painsRefuge
    if refuge then
        local current = M.PainsRefugeAverage(refuge, state.negativeEffects, state.t or 0, seconds)
        ratio = ratio * (1 - current) / math.max(0.8, 1 - (state.painsRefugeBaseline or 0))
    end
    -- Undeath is already represented in observed incoming damage at the live
    -- health baseline. Estimate only the change as simulated health changes.
    local health = state.pools.health
    if state.stats.undeathMax and health and health.max > 0 then
        local missing = math.max(0, math.min(1, 1 - health.current / health.max))
        local reduction = math.max(0, math.min(0.5, state.stats.undeathMax * missing))
        ratio = ratio * (1 - reduction) / math.max(0.5, 1 - (state.stats.undeathBaseline or 0))
    end
    local crux = CombatCueMechanics.Count(state.stacks or {}, "name:crux", state.t or 0)
    local runicNow = math.min(0.3, crux * (state.stats.runicCruxMitigation or 0))
    ratio = ratio * (1 - runicNow) / math.max(0.7, 1 - (state.incoming.runicCruxBaseline or 0))
    -- Area damage share is a user estimate. Normalize against the live
    -- baseline so an already active Major Evasion is not counted twice.
    local areaFraction = math.max(0, math.min(1, state.incoming.areaFraction or 0))
    local areaNow = 1 + areaFraction * ((modifiers.areaTakenMultiplier or 1) - 1)
    local areaBefore = 1 + areaFraction * ((state.incoming.areaTakenBaseline or 1) - 1)
    ratio = ratio * areaNow / math.max(0.01, areaBefore)
    local projectileFraction = math.max(0, math.min(1, state.incoming.projectileFraction or 0))
    local guard = state.effects and state.effects["skill:mist:guard"]
    local coverage = 0
    local expectedProjectiles = (state.incoming.hitRate or 0) * projectileFraction * seconds
    if guard and guard.expires > (state.t or 0) and state.incoming.rate > 0 and expectedProjectiles > 0 then
        coverage = math.min(1, (guard.mistProjectiles or 0) / expectedProjectiles)
        if not preview then guard.mistProjectiles = math.max(0, (guard.mistProjectiles or 0) - expectedProjectiles * coverage) end
    end
    local projectileNow = 1 - projectileFraction + projectileFraction * (modifiers.projectileTakenMultiplier or 1) * (1 - coverage)
    local projectileBefore = 1 + projectileFraction * ((state.incoming.projectileTakenBaseline or 1) - 1)
    ratio = ratio * projectileNow / math.max(0.01, projectileBefore)
    -- Maim affects only damage from the selected attacker. Normalize against
    -- the observed baseline, including when an existing debuff expires.
    local targetFraction = math.max(0, math.min(1, state.incoming.targetFraction or 0))
    local maimBefore = math.max(0.01, 1 - (state.incoming.targetMaimBaseline or 0))
    local maimAfter = math.max(0.01, 1 - (modifiers.targetMaim or 0))
    ratio = ratio * (1 - targetFraction + targetFraction * maimAfter / maimBefore)
    -- Cowardice reduces the attacker's scaling power. Only the identified
    -- target's share responds, using the user's assumed combined scaling power.
    local enemyPower = math.max(1000, state.incoming.enemyScalingPower or 10000)
    local powerBefore = math.max(1, enemyPower - (state.incoming.targetPowerReductionBaseline or 0))
    local powerAfter = math.max(1, enemyPower - (modifiers.targetPowerReduction or 0))
    ratio = ratio * (1 - targetFraction + targetFraction * powerAfter / powerBefore)
    -- Infer the selected attacker's critical probability from its observed
    -- critical damage share. The attacker's critical multiplier is assumed.
    local critShare = state.incoming.targetCriticalFraction
    local chanceReduction = modifiers.targetCritChanceReduction or 0
    local damageReduction = modifiers.targetCritDamageReduction or 0
    local chanceBefore = state.incoming.targetCritChanceBaseline or 0
    local damageBefore = state.incoming.targetCritDamageBaseline or 0
    if targetFraction > 0 and critShare and (chanceReduction ~= chanceBefore or damageReduction ~= damageBefore) then
        local multiplier = math.max(1, 1.5 - math.max(0, state.incoming.critResistance or 0) / 6600 - damageBefore)
        local share = math.max(0, math.min(1, critShare / targetFraction))
        local probability = share / math.max(1, multiplier - (multiplier - 1) * share)
        local nextProbability = math.max(0, math.min(1, probability + chanceBefore - chanceReduction))
        local nextMultiplier = math.max(1, multiplier + damageBefore - damageReduction)
        local before = 1 + probability * (multiplier - 1)
        local after = 1 + nextProbability * (nextMultiplier - 1)
        ratio = ratio * (1 - targetFraction + targetFraction * after / before)
    end
    -- Only damage attributed to the selected attacker can use this estimate.
    local eye, fraction = state.stats.eyeExploitation, math.max(0, math.min(1, state.incoming.targetFraction or 0))
    if eye and fraction > 0 and state.target then
        local scale = eye.reduction * (state.target.kind == "player" and 0.5 or 1)
        local initial = math.max(0, math.min(1, state.target.health or 1))
        local current = CombatCueLifetime.Health(state.target, state.t, state.targetDamage)
        local before = 1 - scale * (1 - initial)
        local after = 1 - scale * (1 - current)
        ratio = ratio * (1 - fraction + fraction * after / math.max(0.01, before))
    end
    local hide = state.stats.greenKeepersHide
    if hide and fraction > 0 then
        local before = 1 - math.min(hide.cap, hide.perStatus * (state.incoming.statusCount or 0))
        local after = 1 - math.min(hide.cap, hide.perStatus * (modifiers.statusCount or 0))
        ratio = ratio * (1 - fraction + fraction * after / math.max(0.01, before))
    end
    local damage = raw * ratio
    local cap = modifiers.incomingHitCap
    local healthPool = state.pools.health
    local hits = state.incoming.hitAmounts
    if cap and healthPool and healthPool.max > 0 and hits and #hits > 0 then
        local before, after = 0, 0
        local limit = healthPool.max * cap
        for _, amount in ipairs(hits) do
            before = before + amount
            after = after + math.min(amount * ratio, limit)
        end
        if before > 0 then damage = raw * after / before end
    end
    if preview then return damage end
    local shields = {}
    for key, shield in pairs(state.shields or {}) do shields[#shields + 1] = { key = key, shield = shield } end
    table.sort(shields, function(a, b)
        if a.shield.expires == b.shield.expires then return tostring(a.key) < tostring(b.key) end
        return a.shield.expires < b.shield.expires
    end)
    for _, entry in ipairs(shields) do
        local shield = entry.shield
        if shield.expires > state.t then
            local fraction = shield.absorbFraction or 1
            if shield.projectileRule then fraction = fraction * (shield.projectileFraction or 0) end
            local absorbed = math.min(damage * fraction, shield.amount)
            shield.amount, damage = shield.amount - absorbed, damage - absorbed
            if shield.absorbExplosion or shield.projectileRule then shield.absorbed = (shield.absorbed or 0) + absorbed end
            if shield.reflectDirect then
                shield.reflectedPending = (shield.reflectedPending or 0)
                    + absorbed * shield.reflectDirect * math.max(0, math.min(1, state.incoming.directTargetFraction or 0))
            end
        end
    end
    for key, effect in pairs(state.effects or {}) do
        local shield = effect.aegisShield and state.shields and state.shields[effect.aegisShield]
        if shield and shield.amount <= 0 then state.effects[key] = nil end
    end
    state.prevented = (state.prevented or 0) + raw - damage
    if health then health.current = math.max(0, health.current - damage) end
end
-- Split at shield breaks that trigger an end effect or remove conditional armor.
-- Other shields are consumed in the same order as in Step.
function M.ShieldBreakTime(state, seconds, modifiers)
    if not state.shields or not state.incoming or (state.incoming.rate or 0) <= 0 then return nil end
    local shields, breakRelevant, armorShields = {}, false, {}
    local wardBreak = ((state.stats.champion or {}).wardMaster or 0) > 0 and state.manualBlock ~= nil
    for _, effect in pairs(state.effects or {}) do
        if effect.aegisShield and effect.expires > state.t then armorShields[effect.aegisShield] = true end
    end
    for key, shield in pairs(state.shields or {}) do
        if shield.expires > state.t and shield.amount > 0 then
            shields[#shields + 1] = { key = key, shield = shield }
            breakRelevant = breakRelevant or shield.absorbExplosion ~= nil or shield.endHeal ~= nil
                or shield.endResource ~= nil or armorShields[key] == true
        end
    end
    if (not breakRelevant and not wardBreak) or seconds <= 0 or #shields == 0 then return nil end
    table.sort(shields, function(a, b)
        if a.shield.expires == b.shield.expires then return tostring(a.key) < tostring(b.key) end
        return a.shield.expires < b.shield.expires
    end)
    local threshold, prior = 0, {}
    for index, entry in ipairs(shields) do
        local shield = entry.shield
        local relevant = shield.absorbExplosion or shield.endHeal or shield.endResource or armorShields[entry.key]
            or (wardBreak and index == #shields)
        local fraction = (shield.absorbFraction or 1) * (shield.projectileRule and (shield.projectileFraction or 0) or 1)
        if relevant and fraction > 0 then
            threshold = shield.amount / fraction
            break
        end
        prior[#prior + 1] = shield
    end
    if threshold <= 0 then return nil end
    -- Invert the preceding shields' absorption to find the input needed to
    -- break the first shield that has an end effect.
    for i = #prior, 1, -1 do
        local shield = prior[i]
        local fraction = shield.absorbFraction or 1
        if shield.projectileRule then fraction = fraction * (shield.projectileFraction or 0) end
        threshold = math.min(threshold + shield.amount, fraction < 1 and threshold / (1 - fraction) or math.huge)
    end
    if M.Step(state, seconds, modifiers, true) < threshold then return nil end
    local low, high = 0, seconds
    for _ = 1, 16 do
        local middle = (low + high) / 2
        if M.Step(state, middle, modifiers, true) >= threshold then high = middle else low = middle end
    end
    return high
end
