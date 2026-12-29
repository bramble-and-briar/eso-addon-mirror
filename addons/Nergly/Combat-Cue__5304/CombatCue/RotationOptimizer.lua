CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Receding-horizon beam search. Only the first action is presented to the player.
CombatCue.Optimizer = {}
local O, S, Sim, E = CombatCue.Optimizer, CombatCue.State, CombatCue.Simulator, CombatCue.Effects
-- Resource ordering is safe only for declarative models without resource-dependent
-- bonuses or selection of the lowest pool. Unknown or complex models use exact keys.
function O.ResourceDominanceSafe(snapshot, actions, options)
    options = options or {}
    if snapshot.rewindHistory or snapshot.randomState or snapshot.manualBlock or snapshot.manualSprint or snapshot.manualBash or snapshot.overload or snapshot.frenzy or snapshot.mend or options.resourceDominance == false then return false end
    for _, action in ipairs(actions or {}) do if action.overloadToggle or action.frenzyToggle or action.mendToggle or action.mendLight or action.mendHeavy then return false end end
    for _, field in ipairs({ "damageWeight", "healingWeight", "survivalWeight", "utilityWeight",
        "resourcePenalty", "uncertaintyWeight" }) do
        if options[field] and options[field] < 0 then return false end
    end
    local seen, count = {}, 0
    local function safe(value, depth)
        if type(value) ~= "table" then
            local kind = type(value)
            return kind == "nil" or kind == "number" or kind == "string" or kind == "boolean"
        end
        if seen[value] then return true end
        count = count + 1
        if count > 20000 or depth > 16 then return false end
        seen[value] = true
        for key, item in pairs(value) do
            if key == "resourceScaledMonster" or key == "resourceScaledPower" or (key == "pool" and item == "lowest")
                or not safe(item, depth + 1) then return false end
        end
        return true
    end
    return safe(snapshot.effects, 0) and safe(snapshot.pending, 0) and safe(snapshot.procs, 0) and safe(actions, 0)
end
function O.ResourceDominates(a, b)
    local epsilon, strict = 0.000001, false
    for _, pool in ipairs({ "magicka", "stamina" }) do
        local x, y = a.pools[pool], b.pools[pool]
        if (x == nil) ~= (y == nil) then return false end
        if x then
            local delta = x.current - y.current
            if delta < -epsilon then return false end
            if delta > epsilon then strict = true end
        end
    end
    for _, field in ipairs({ "damage", "healing", "prevented", "utility", "earlyDamage" }) do
        local delta = (a[field] or 0) - (b[field] or 0)
        if delta < -epsilon then return false end
        if delta > epsilon then strict = true end
    end
    for _, field in ipairs({ "penalty", "uncertainDamage", "uncertainHealing" }) do
        local delta = (a[field] or 0) - (b[field] or 0)
        if delta > epsilon then return false end
        if delta < -epsilon then strict = true end
    end
    return strict
end
-- Estimate a conservative opportunity value from the slotted ultimates.
-- This lets short forecasts value stored Ultimate beyond the current horizon.
local function ultimateValue(snapshot, actions, options)
    if not options.referenceDps or options.referenceDps <= 0 then return 0 end
    local best = 0
    for _, action in ipairs(actions) do
        local cost = action.costs and action.costs.ultimate or 0
        if cost > 0 then
            local value = 0
            for _, component in ipairs(action.effects or {}) do
                local kind = component.kind
                local healing = kind == "heal" or kind == "hot"
                if healing or kind == "direct" or kind == "dot" or kind == "channel" or kind == "summon" then
                    local hit = S.Copy(component)
                    if kind == "hot" then hit.kind = "heal" end
                    local count = 1
                    if kind == "dot" or kind == "hot" or kind == "channel" or kind == "summon" then
                        count = math.min(80, math.floor(math.min(component.duration or 0, math.max(1, math.min(8, options.horizon or 5)))
                            / math.max(0.1, component.interval or 1)))
                    end
                    value = value + CombatCue.Damage.Amount(hit, snapshot.stats, snapshot.target, {})
                        * count * (healing and (options.healingWeight or 0) or (options.damageWeight or 1))
                end
            end
            best = math.max(best, value / cost)
        end
    end
    return math.min(options.referenceDps * 0.1, best * 0.5)
end
local function mechanicValues(snapshot, actions)
    local values, estimates, baseline = {}, {}, 1
    local overload = snapshot.overload
    if not overload then
        for _, action in ipairs(actions) do
            if action.overloadToggle then overload = action.overloadToggle; break end
        end
    end
    for _, action in ipairs(actions) do
        local value = 0
        if action.overloadHeavy and overload then
            local pool = snapshot.pools and snapshot.pools.ultimate
            local ticks = math.min(action.cast or 1, math.floor((pool and pool.current or 0) / overload.cost))
            value = CombatCue.Damage.Amount({ kind = "direct", amount = overload.heavy, damageType = "shock",
                heavyAttack = true, barScaling = true, classSkill = true, skillClassName = "sorcerer" },
                snapshot.stats, snapshot.target, {}) * math.max(0, ticks)
        end
        for _, component in ipairs(action.effects or {}) do
            if component.kind == "direct" or component.kind == "dot" or component.kind == "channel" or component.kind == "summon" then
                local hits = (component.kind == "dot" or component.kind == "channel" or component.kind == "summon")
                    and math.min(80, math.floor((component.duration or 0) / math.max(0.1, component.interval or 1))) or 1
                value = value + CombatCue.Damage.Amount(component, snapshot.stats, snapshot.target, {}) * hits
            end
        end
        if action.stackVolley then value = value * action.stackVolley.maximum end
        estimates[action.key] = value
        if not action.requires and not action.stackScaling then baseline = math.max(baseline, value) end
    end
    for _, action in ipairs(actions) do
        if CombatCue.Patch51.IsVenom(action.id) and action.variants and action.variants[1] then
            local bonus = 0
            for _, component in ipairs(action.variants[1].effects or {}) do
                if component.kind == "direct" then
                    bonus = bonus + CombatCue.Damage.Amount(component, snapshot.stats, snapshot.target, {})
                end
            end
            local key = "counter:venom-skull"
            values[key] = math.max(values[key] or 0, math.max(0, bonus - estimates[action.key]) / 2)
        end
        for _, requirement in ipairs(action.requires or {}) do
            local gain = math.max(0, estimates[action.key] - baseline) / math.max(1, requirement.count or 1)
            values[requirement.key] = math.max(values[requirement.key] or 0, gain)
        end
        local scaling = action.stackScaling
        if scaling then
            values[scaling.key] = math.max(values[scaling.key] or 0, estimates[action.key] * (scaling.perStack or 0))
        end
    end
    return values, estimates
end
-- Cheap bounded estimate for ordering the first beam. Score only hits inside the
-- forecast and its discounted tail. Replaced periodic effects lose their future
-- ticks, and projected target health controls survival and execute scaling.
-- All priority estimates share the cast timeline with Sim.Cast.
local function startDelay(snapshot, action, options)
    local swap = action.bar ~= snapshot.bar and (options.swapTime or 0.8) or 0
    if action.kind == "light" or action.kind == "heavy" then return swap end
    return math.max(swap, snapshot.globalCooldown or 0)
end
function O.RootDamageEstimate(snapshot, action, options)
    options = options or {}
    local now, target = snapshot.t or 0, snapshot.target or {}
    local horizon = math.max(1, math.min(8, options.horizon or 5))
    local cap = math.max(0, math.min(3, options.terminalSeconds or 3))
    local tailWeight = math.max(0, math.min(0.4, options.terminalWeight or 0.25))
    local start = now + startDelay(snapshot, action, options)
    local applied = start + math.max(0, action.cast or 0)
    local lifeModel, damage = CombatCue.Lifetime, CombatCue.Damage
    local replaced, total = {}, 0
    local function hitValue(hit, at, multiplier)
        if at > horizon + cap + 0.00001 then return 0 end
        local life, health = lifeModel.Survival(target, at, snapshot.targetDamage or 0)
        if life <= 0 then return 0 end
        local projected = S.Copy(target)
        projected.health, projected.pvpTime = health, at
        local discount = at > horizon and tailWeight * math.max(0, 1 - (at - horizon) / (cap + 0.001) * 0.5) or 1
        return damage.Amount(hit, hit.snapshotStats or snapshot.stats, projected, {}) * life
            * S.Clamp(hit.landingChance or 1, 0, 1) * (multiplier or 1) * discount
    end
    -- At most twelve representative ticks per component keep ordering bounded
    -- even for unusually fast tick intervals.
    local function ticks(hit, first, interval, last, multiplier, ramp, rampMax)
        if not interval or interval < 0.1 or not first or not last then return 0 end
        local count = math.max(0, math.floor((math.min(last, horizon + cap) - first + 0.00001) / interval) + 1)
        local sum, samples = 0, math.min(12, count)
        for i = 1, samples do
            local lo = math.floor((i - 1) * count / samples)
            local hi = math.floor(i * count / samples) - 1
            local index = math.floor((lo + hi) / 2)
            local extra = (ramp or 0) * index
            if rampMax then extra = math.min(extra, rampMax) end
            sum = sum + hitValue(hit, first + index * interval, (multiplier or 1) * (1 + extra)) * (hi - lo + 1)
        end
        return sum
    end
    for _, component in ipairs(action.effects or {}) do
        local kind = component.kind
        if kind == "direct" then
            total = total + hitValue(component, applied + math.max(0, component.delay or 0))
        elseif kind == "channel" and component.interval and not component.channelHealing then
            local first = start + (component.firstTick or component.interval)
            local hit = S.Copy(component)
            hit.kind, hit.channelHit = "direct", true
            total = total + ticks(hit, first, component.interval, start + (component.duration or action.cast or 0),
                1, component.rampPercent, component.linearRampMax)
        elseif (kind == "dot" or (kind == "summon" and not component.healingSummon))
            and component.interval and component.duration then
            local hit = S.Copy(component)
            hit.kind = "direct"
            if kind == "dot" then hit.damageClass = hit.damageClass or "periodic" end
            local begins = applied + math.max(0, component.delay or 0)
            local key = component.key or action.effectKey or action.key
            local old = (snapshot.effects or {})[key]
            local first = begins + (component.firstTick or component.interval)
            if component.preserveTick and old and old.nextTick and old.nextTick > begins then first = old.nextTick end
            total = total + ticks(hit, first, component.interval, begins + component.duration,
                1, component.rampPercent, component.linearRampMax)
            if old and not replaced[key] and old.component and old.component.kind == "direct"
                and old.nextTick and old.interval and old.interval >= 0.1 and old.expires then
                replaced[key] = true
                local nextTick = old.nextTick
                if nextTick <= begins + 0.00001 then
                    nextTick = nextTick + (math.floor((begins + 0.00001 - nextTick) / old.interval) + 1) * old.interval
                end
                total = total - ticks(old.component, nextTick, old.interval, old.expires,
                    (old.multiplier or 1) * (old.stackCount or 1))
            end
        end
    end
    return total
end
-- Estimate effective self healing for initial ordering. Group and targeted
-- heals retain their separate estimate because recipient selection is uncertain.
function O.RootSelfHealEstimate(snapshot, action, effect, options)
    local pool = snapshot.pools and snapshot.pools.health
    if not pool or not pool.max or pool.max <= 0 or effect.excludeSelf
        or (effect.targetMode and effect.targetMode ~= "self") then return nil end
    if effect.kind ~= "heal" and effect.kind ~= "hot" then return nil end
    options = options or {}
    local now = snapshot.t or 0
    local horizon = math.max(1, math.min(8, options.horizon or 5))
    local start = now + startDelay(snapshot, action, options)
    local applied = start + math.max(0, action.cast or 0) + math.max(0, effect.delay or 0)
    local health, cursor, effective = pool.current, now, 0
    local incoming = snapshot.incoming or {}
    local shields = {}
    for key, shield in pairs(snapshot.shields or {}) do
        if shield.amount and shield.amount > 0 and shield.expires and shield.expires > now then
            shields[#shields + 1] = { key = tostring(key), amount = shield.amount, expires = shield.expires,
                fraction = (shield.absorbFraction or 1) * (shield.projectileRule and (shield.projectileFraction or 0) or 1) }
        end
    end
    table.sort(shields, function(a, b)
        if a.expires == b.expires then return a.key < b.key end
        return a.expires < b.expires
    end)
    local function advance(at)
        while cursor < at - 0.00001 and health > 0 do
            local ending = at
            for i = 1, math.min(32, #shields) do
                local shield = shields[i]
                if shield.amount > 0 and shield.expires > cursor then ending = math.min(ending, shield.expires) end
            end
            local seconds = ending - cursor
            local damage = math.max(0, incoming.rate or 0) * CombatCue.Mitigation.ForecastSeconds(incoming, cursor, seconds)
            for i = 1, math.min(32, #shields) do
                local shield = shields[i]
                if shield.expires > cursor and shield.amount > 0 then
                    local absorbed = math.min(shield.amount, damage * S.Clamp(shield.fraction, 0, 1))
                    shield.amount, damage = shield.amount - absorbed, damage - absorbed
                end
            end
            health = math.min(pool.max, math.max(0, health + (pool.regen or 0) * seconds - damage))
            cursor = ending
        end
    end
    local hit = S.Copy(effect)
    hit.kind = "heal"
    local amount = CombatCue.Damage.Amount(hit, snapshot.stats, snapshot.target, {})
    local function heal(at)
        if at > horizon + 0.00001 then return end
        advance(at)
        if health <= 0 then return end
        local restored = math.min(math.max(0, pool.max - health), math.max(0, amount))
        effective, health = effective + restored, health + restored
    end
    if effect.kind == "heal" then heal(applied)
    elseif effect.interval and effect.interval >= 0.1 and effect.duration then
        local tick = applied + (effect.firstTick or effect.interval)
        for _ = 1, 30 do
            if tick > applied + effect.duration + 0.00001 or tick > horizon + 0.00001 then break end
            heal(tick)
            tick = tick + effect.interval
        end
    end
    return effective
end
-- Estimate the marginal self-shield absorption within the forecast. Existing
-- shields are consumed in expiry order, and a recast replaces its own shield.
function O.RootSelfShieldEstimate(snapshot, action, effect, options)
    if effect.kind ~= "shield" or effect.groupShield or effect.targetedShield
        or (effect.targetMode and effect.targetMode ~= "self") or not effect.duration then return nil end
    options = options or {}
    local now = snapshot.t or 0
    local horizon = math.max(1, math.min(8, options.horizon or 5))
    local applied = now + startDelay(snapshot, action, options)
        + math.max(0, action.cast or 0) + math.max(0, effect.delay or 0)
    local incoming = snapshot.incoming or {}
    if applied >= horizon or (incoming.rate or 0) <= 0 then return 0 end
    if effect.requiresEnemyHit then
        if snapshot.target.noTarget then return 0 end
        local immediateHit = false
        for _, preceding in ipairs(action.effects or {}) do
            if preceding == effect then break end
            if preceding.kind == "direct" and (preceding.delay or 0) <= 0 and (preceding.landingChance or 1) > 0 then
                immediateHit = true
            end
        end
        if not immediateHit then return 0 end
    end
    local key = tostring(effect.key or action.effectKey or action.key)
    local existing = {}
    for id, shield in pairs(snapshot.shields or {}) do
        if shield.amount and shield.amount > 0 and shield.expires and shield.expires > now then
            existing[#existing + 1] = { key = tostring(id), amount = shield.amount, expires = shield.expires,
                fraction = (shield.absorbFraction or 1) * (shield.projectileRule and (shield.projectileFraction or 0) or 1) }
        end
    end
    local function ordered(a, b)
        if a.expires == b.expires then return a.key < b.key end
        return a.expires < b.expires
    end
    table.sort(existing, ordered)
    local amount = math.max(0, CombatCue.Damage.Amount(effect, snapshot.stats, snapshot.target, {}))
    if effect.shieldPerAdditionalTarget then
        local count = math.max(1, math.min(8, (snapshot.areaCounts or {})[action.id or action.key] or 1))
        amount = amount * (1 + (count - 1) * effect.shieldPerAdditionalTarget)
    end
    local function absorption(cast)
        local shields = {}
        for i = 1, math.min(32, #existing) do shields[i] = S.Copy(existing[i]) end
        local cursor, absorbed, added = now, 0, false
        while cursor < horizon - 0.00001 do
            if cast and not added and cursor >= applied - 0.00001 then
                for i = #shields, 1, -1 do
                    if shields[i].key == key then table.remove(shields, i) end
                end
                shields[#shields + 1] = { key = key, amount = amount, expires = applied + effect.duration,
                    fraction = (effect.absorbFraction or 1) * (effect.projectileRule and (effect.projectileFraction or 0) or 1) }
                table.sort(shields, ordered)
                added = true
            end
            local ending = horizon
            if cast and not added and applied > cursor then ending = math.min(ending, applied) end
            for _, shield in ipairs(shields) do
                if shield.amount > 0 and shield.expires > cursor then ending = math.min(ending, shield.expires) end
            end
            local damage = math.max(0, incoming.rate or 0)
                * CombatCue.Mitigation.ForecastSeconds(incoming, cursor, ending - cursor)
            for _, shield in ipairs(shields) do
                if shield.expires > cursor and shield.amount > 0 then
                    local used = math.min(shield.amount, damage * S.Clamp(shield.fraction, 0, 1))
                    shield.amount, damage, absorbed = shield.amount - used, damage - used, absorbed + used
                end
            end
            cursor = ending
        end
        return absorbed
    end
    return absorption(true) - absorption(false)
end
-- Order initial candidates before spending the clock budget. The full simulator
-- still determines their scores; this estimate only decides which are tried first.
local function rootOrder(snapshot, actions, estimates, options)
    local ranked = {}
    local stats = snapshot.stats or {}
    local sample = (options.referenceDps or 0) > 0 and options.lookaheadSample or nil
    local now = snapshot.t or 0
    local initial = snapshot.effects or {}
    local baseline = sample and CombatCue.Damage.Amount(sample, stats, snapshot.target,
        E.Modifiers(initial, now, snapshot.pools, snapshot.bar))
    local powerBase = math.max(1, math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
        + math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5)
    for index, action in ipairs(actions) do
        local damage = (action.stackVolley or action.overloadHeavy) and (estimates[action.key] or 0)
            or O.RootDamageEstimate(snapshot, action, options)
        local value = damage * (options.damageWeight or 1)
        local projected, duration
        if action.rewind then
            local past = S.ResourcesAt(snapshot.rewindHistory, (snapshot.t or 0) - action.rewind)
            if past then
                local health = snapshot.pools and snapshot.pools.health
                value = value + (health and (past.health - health.current) or 0) * (options.healingWeight or 0)
            end
        end
        if action.stackVolley then
            local volley = action.stackVolley
            local count = CombatCue.Mechanics.Count(snapshot.stacks or {}, volley.key, snapshot.t or 0)
            value = value * math.min(volley.maximum, math.floor(count)) / volley.maximum
        end
        for _, effect in ipairs(action.effects or {}) do
            if effect.kind == "heal" or effect.kind == "hot" or effect.kind == "shield" then
                local ticks = effect.kind == "hot" and math.max(1, math.floor(math.min(effect.duration or 0,
                    options.horizon or 5) / math.max(0.1, effect.interval or 1))) or 1
                local weight = effect.kind == "shield" and (options.survivalWeight or 0) or (options.healingWeight or 0)
                local hit = effect
                if effect.kind == "hot" then hit = S.Copy(effect); hit.kind = "heal" end
                if weight ~= 0 then
                    local effective = effect.kind == "shield" and O.RootSelfShieldEstimate(snapshot, action, effect, options)
                        or O.RootSelfHealEstimate(snapshot, action, effect, options)
                    value = value + (effective or (CombatCue.Damage.Amount(hit, snapshot.stats, snapshot.target, {}) * ticks)) * weight
                end
            elseif effect.kind == "buff" or effect.kind == "debuff" then
                if sample and baseline and baseline > 0 and (effect.duration or 0) > 0 then
                    if not projected then
                        projected = {}
                        for key, existing in pairs(initial) do projected[key] = existing end
                    end
                    local copy = S.Copy(effect)
                    copy.expires = now + effect.duration
                    local key = copy.key or ("root-effect:" .. index)
                    if not projected[key] or not E.Active(projected[key], now) or projected[key].expires < copy.expires then
                        projected[key] = copy
                    end
                    duration = math.max(duration or 0, effect.duration)
                else
                    local gain = math.max(0, (effect.damageMultiplier or 1) - 1)
                        + math.max(0, (effect.powerMultiplier or 1) - 1)
                        + math.max(0, effect.critBonus or 0) * 0.5
                        + math.max(0, effect.targetCritBonus or 0) * 0.5
                        + math.max(0, effect.powerBonus or 0) / powerBase
                        + math.max(0, effect.armorReduction or 0) / 33000
                    value = value + gain * (options.referenceDps or 0) * math.min(effect.duration or 0, options.horizon or 5)
                end
            end
        end
        if projected then
            local after = CombatCue.Damage.Amount(sample, stats, snapshot.target,
                E.Modifiers(projected, now, snapshot.pools, snapshot.bar))
            local gain = math.max(0, after / baseline - 1)
            value = value + gain * (options.referenceDps or 0) * math.min(duration, options.horizon or 5)
                * (options.damageWeight or 1)
        end
        if action.bar ~= snapshot.bar then value = value / (1 + (options.swapTime or 0.8)) end
        if action.overloadHeavy and not snapshot.overload then value = -math.huge end
        local ready = now + startDelay(snapshot, action, options)
        local cooldowns = snapshot.cooldowns or {}
        if action.liveReady == false or (cooldowns[action.key] or 0) > ready + 0.00001
            or (action.cooldownKey and (cooldowns[action.cooldownKey] or 0) > ready + 0.00001) then
            value = -math.huge
        end
        ranked[#ranked + 1] = { action = action, value = value, index = index }
    end
    table.sort(ranked, function(a, b)
        if a.value == b.value then return a.index < b.index end
        return a.value > b.value
    end)
    local ordered = {}
    for _, row in ipairs(ranked) do ordered[#ordered + 1] = row.action end
    return ordered
end
-- Pick a representative repeatable hit for marginal buff valuation.
local function lookaheadSample(snapshot, actions)
    local best, bestValue
    for _, action in ipairs(actions) do
        if not action.stackVolley and not (action.costs and (action.costs.ultimate or 0) > 0) then
            for _, component in ipairs(action.effects or {}) do
                if component.kind == "direct" or component.kind == "dot" or component.kind == "channel" then
                    local hit = S.Copy(component)
                    if hit.kind == "channel" then hit.kind, hit.channelHit = "direct", true end
                    local count = (component.kind == "dot" or component.kind == "channel")
                        and math.max(1, math.floor((component.duration or 0) / math.max(0.1, component.interval or 1))) or 1
                    local value = CombatCue.Damage.Amount(hit, snapshot.stats, snapshot.target, {}) * math.min(20, count)
                        / math.max(1, action.cast or 0, (component.duration or 0) * 0.25)
                    if value > (bestValue or 0) then best, bestValue = hit, value end
                end
            end
        end
    end
    return best
end
local function rank(state, options)
    local score, projected = Sim.Score(state, options)
    -- Keep useful buffs in the beam before follow-up attacks are simulated.
    -- Compare the combined modifiers so named effects and caps count once.
    local bonus = 0
    if options.lookaheadSample and (options.referenceDps or 0) > 0 and state.t < state.horizon then
        local baseline, expiry = {}, state.t
        for key, effect in pairs(state.effects) do
            if effect.projected and E.Active(effect, state.t) and (effect.damageMultiplier or effect.powerMultiplier
                or effect.powerPercent or effect.powerBonus or effect.critBonus or effect.critChanceBonus
                or effect.armorReduction or effect.armorReductionPhysical or effect.armorReductionSpell or effect.targetCritBonus
                or effect.petDamageMultiplier or effect.monsterDamageBonus) then
                expiry = math.max(expiry, effect.expires)
                local original = options.lookaheadInitialEffects and options.lookaheadInitialEffects[key]
                if original and E.Active(original, state.t) then baseline[key] = original end
            else baseline[key] = effect end
        end
        if expiry > state.t then
            local hit = options.lookaheadSample
            local before = CombatCue.Damage.Amount(hit, state.stats, state.target, E.Modifiers(baseline, state.t, state.pools, state.bar))
            local after = CombatCue.Damage.Amount(hit, state.stats, state.target, E.Modifiers(state.effects, state.t, state.pools, state.bar))
            local gain = math.max(0, after / math.max(1, before) - 1)
            bonus = gain * math.min(expiry - state.t, state.horizon - state.t) * options.referenceDps * 0.5
                * (options.damageWeight or 1)
        end
    end
    if state.horizon - state.t >= 0.5 then
        for key, value in pairs(options.mechanicValues or {}) do
            bonus = bonus + CombatCue.Mechanics.Count(state.stacks, key, state.t) * value * 0.8
        end
    end
    return score, score + bonus, projected
end
function O.Search(snapshot, actions, options)
    options = options or {}
    local function invalidOptions(reason)
        return { sequence = {}, alternatives = {}, rejected = {}, score = 0, nodes = 0, events = 0,
            durationMs = 0, truncated = false, invalidOptions = reason }
    end
    if type(options) ~= "table" then return invalidOptions("options are invalid") end
    -- Derived values belong to this search. Callers may reuse their options for
    -- later snapshots, different bars, or a comparison at another budget.
    local supplied = options
    options = {}
    for key, value in pairs(supplied) do options[key] = value end
    for _, key in ipairs({ "horizon", "width", "maxNodes", "depth", "maxEvents", "budgetMs", "swapTime",
        "procConfidence", "gcd", "inputDelay", "weaveRate", "damageWeight", "healingWeight",
        "survivalWeight", "utilityWeight", "resourcePenalty", "reserve", "referenceDps", "terminalSeconds", "terminalWeight",
        "uncertaintyWeight", "ultimateValue", "earlyDamageWeight", "scenarioRisk", "controlValue", "groupSlayerValue" }) do
        if options[key] ~= nil and not S.Finite(options[key]) then return invalidOptions("invalid " .. key) end
    end
    if options.ultimateValue and options.ultimateValue < 0 then return invalidOptions("invalid ultimateValue") end
    if options.earlyDamageWeight and (options.earlyDamageWeight < 0 or options.earlyDamageWeight > 0.5) then
        return invalidOptions("invalid earlyDamageWeight")
    end
    if options.controlValue and options.controlValue < 0 then return invalidOptions("invalid controlValue") end
    if options.groupSlayerValue and (options.groupSlayerValue < 0 or options.groupSlayerValue > 100000) then
        return invalidOptions("invalid groupSlayerValue")
    end
    if options.scenarioRisk and (options.scenarioRisk < 0 or options.scenarioRisk > 0.5) then
        return invalidOptions("invalid scenarioRisk")
    end
    if options.clock ~= nil and type(options.clock) ~= "function" then return invalidOptions("invalid clock") end
    if options.weaveRates ~= nil then
        if type(options.weaveRates) ~= "table" then return invalidOptions("invalid weaveRates") end
        for _, rate in pairs(options.weaveRates) do
            if not S.Finite(rate) then return invalidOptions("invalid weave rate") end
        end
    end
    local clock = options.clock
    local started = clock and clock() or 0
    local valid, issue = S.ValidateSnapshot(snapshot)
    if not valid or type(actions) ~= "table" then
        return { sequence = {}, alternatives = {}, rejected = {}, score = 0, nodes = 0, events = 0,
            durationMs = 0, truncated = false, invalidSnapshot = issue or "actions are missing" }
    end
    local cleanActions, rejected, seen, resourceWaits = {}, {}, {}, {}
    for index, action in ipairs(actions) do
        local ok, why = S.ValidateAction(action)
        local key = type(action) == "table" and action.key or nil
        key = (type(key) == "string" or type(key) == "number") and key or ("action:" .. index)
        if not ok then rejected[key] = why
        elseif seen[key] then rejected[key] = "duplicate action key"
        elseif #cleanActions >= 64 then rejected[key] = "candidate limit"
        else cleanActions[#cleanActions + 1], seen[key] = action, true end
    end
    actions = cleanActions
    local estimates
    options.mechanicValues, estimates = mechanicValues(snapshot, actions)
    if options.lookaheadSample ~= false then options.lookaheadSample = lookaheadSample(snapshot, actions) end
    local roots = clock and rootOrder(snapshot, actions, estimates, options) or actions
    options.lookaheadInitialEffects = snapshot.effects
    options.ultimateValue = options.ultimateValue or ultimateValue(snapshot, actions, options)
    local horizon = math.max(1, math.min(8, options.horizon or 5))
    local scenarioEnabled = (options.scenarioRisk or 0) > 0 and O.HasArmorScenarios(snapshot)
    local totalBudget = options.budgetMs or 3
    local searchBudget = scenarioEnabled and clock and (totalBudget * 0.65) or totalBudget
    local width = math.max(1, math.min(12, options.width or 6))
    local maxNodes = math.max(1, math.min(500, options.maxNodes or 180))
    local maxDepth = math.max(1, math.min(8, options.depth or 7))
    Sim.BeginBudget(options.maxEvents or 12000)
    local beam = { Sim.New(snapshot, horizon) }
    local idleScore
    if options.compareIdle then
        local score, idle = Sim.Score(beam[1], options)
        if not idle.simTruncated then idleScore = score end
    end
    local best, bestScore, alternatives, nodes, truncated, deduplicated, rootEvaluated = nil, -math.huge, {}, 0, false, 0, 0
    local transpositions, dominated, resourceDominated = {}, 0, 0
    local resourceSafe = options.deduplicate ~= false and options.dominance ~= false
        and O.ResourceDominanceSafe(snapshot, actions, options)
    local function better(score, state, previousScore, previous)
        return score > previousScore + 0.000001 or (previous and math.abs(score - previousScore) <= 0.000001
            and (state.earlyDamage or 0) > (previous.earlyDamage or 0) + 0.000001)
    end
    for depth = 1, maxDepth do
        local nextBeam = {}
        for _, state in ipairs(beam) do
            for _, action in ipairs(depth == 1 and roots or actions) do
                if nodes >= maxNodes or Sim.BudgetExceeded()
                    or (clock and (best or nodes >= 8) and clock() - started >= searchBudget) then
                    truncated = true
                    break
                end
                nodes = nodes + 1
                if depth == 1 then rootEvaluated = rootEvaluated + 1 end
                local child, why, resourceWait = Sim.Cast(state, action, options)
                if child and child.dead then child, why = nil, "health exhausted" end
                if child then
                    local score, priority, projected = rank(child, options)
                    if projected.simTruncated then truncated = true; break end
                    child.rank, child.prefixScore = priority, score
                    nextBeam[#nextBeam + 1] = child
                    local first = child.sequence[1]
                    if not alternatives[first] or better(score, child, alternatives[first].score, alternatives[first]) then
                        local forecasts = {}
                        local terminal = Sim.Terminal(projected, options)
                        for _, pool in ipairs({ "magicka", "stamina" }) do
                            local forecast = CombatCue.Resources.ProjectedForecast(snapshot.pools[pool], projected.pools[pool],
                                options.reserve, projected.horizon - (snapshot.t or 0), projected.spent[pool] or 0)
                            if forecast then forecasts[pool] = forecast end
                        end
                        local spentPercent = 0
                        local elapsed = math.max(0.1, projected.horizon - (snapshot.t or 0))
                        for _, pool in ipairs({ "magicka", "stamina" }) do
                            local maximum = snapshot.pools[pool] and snapshot.pools[pool].max or 0
                            if maximum > 0 then spentPercent = spentPercent + (projected.spent[pool] or 0) / maximum * 100 end
                        end
                        alternatives[first] = { score = score, sequence = S.Copy(child.sequence),
                            earlyDamage = child.earlyDamage,
                            damage = projected.damage, healing = projected.healing,
                            uncertaintyCost = projected.uncertaintyCost,
                            ultimateValue = projected.ultimateValue,
                            naturalUltimate = projected.naturalUltimate,
                            utility = projected.utility, penalty = projected.penalty, prevented = projected.prevented,
                            groupPrevented = projected.groupPrevented,
                            weaveDamage = projected.weaveDamage, contributions = projected.contributions,
                            breakdown = projected.breakdown,
                            resourceForecasts = forecasts,
                            damagePerSecond = projected.damage / elapsed,
                            damagePerResourcePercent = spentPercent > 0 and projected.damage / spentPercent or nil,
                            spent = projected.spent, pools = projected.pools, terminal = terminal,
                            scoreParts = Sim.ScoreParts(projected, options, terminal) }
                    end
                    if better(score, child, bestScore, best) then best, bestScore = child, score end
                elseif depth == 1 then
                    rejected[action.key] = why
                    if why == "insufficient resources" and resourceWait then resourceWaits[action.key] = resourceWait end
                end
            end
            if truncated then break end
        end
        if truncated or #nextBeam == 0 then break end
        table.sort(nextBeam, function(a, b)
            if math.abs(a.rank - b.rank) <= 0.000001 then
                if a.earlyDamage ~= b.earlyDamage then return a.earlyDamage > b.earlyDamage end
                return table.concat(a.sequence, ",") < table.concat(b.sequence, ",")
            end
            return a.rank > b.rank
        end)
        beam = {}
        -- Preserve some first-action diversity in the bounded search.
        local counts, futureSeen, resourceFrontier = {}, {}, {}
        for _, state in ipairs(nextBeam) do
            local first = state.sequence[1]
            if (counts[first] or 0) < math.max(1, math.ceil(width / 2)) then
                local relaxed = resourceSafe and S.FutureKey(state, true) or nil
                local key
                if relaxed then
                    local magicka, stamina = state.pools.magicka, state.pools.stamina
                    key = relaxed .. "/m" .. (magicka and string.format("%.17g", magicka.current) or "-")
                        .. "/s" .. (stamina and string.format("%.17g", stamina.current) or "-")
                elseif options.deduplicate ~= false and not resourceSafe then key = S.FutureKey(state) end
                if key then key = type(first) .. ":" .. tostring(first) .. "/" .. tostring(state.procs) .. "/" .. key end
                local prior = key and options.dominance ~= false and transpositions[key]
                local dominatedPrefix = prior and prior.depth < depth and
                    (prior.score > state.prefixScore + 0.000001 or
                    (math.abs(prior.score - state.prefixScore) <= 0.000001
                        and (prior.earlyDamage or 0) >= (state.earlyDamage or 0) - 0.000001))
                local resourceKey = relaxed
                if resourceKey then resourceKey = type(first) .. ":" .. tostring(first) .. "/" .. tostring(state.procs) .. "/" .. resourceKey end
                local resourceLost = false
                for _, existing in ipairs(resourceKey and resourceFrontier[resourceKey] or {}) do
                    if O.ResourceDominates(existing, state) then resourceLost = true; break end
                end
                if key and futureSeen[key] then deduplicated = deduplicated + 1
                elseif dominatedPrefix then dominated = dominated + 1
                elseif resourceLost then resourceDominated = resourceDominated + 1
                else
                    if key then futureSeen[key] = true end
                    beam[#beam + 1] = state
                    if resourceKey then
                        resourceFrontier[resourceKey] = resourceFrontier[resourceKey] or {}
                        table.insert(resourceFrontier[resourceKey], state)
                    end
                    if key and options.dominance ~= false then
                        -- Only retain states admitted to the beam. An earlier depth has
                        -- at least as many remaining actions for the same exact future.
                        transpositions[key] = { score = state.prefixScore, earlyDamage = state.earlyDamage, depth = depth }
                    end
                    counts[first] = (counts[first] or 0) + 1
                    if #beam >= width then break end
                end
            end
        end
    end
    local budget = Sim.EndBudget()
    local result = { idleScore = idleScore, first = best and best.sequence[1], sequence = best and best.sequence or {}, resourceWaits = resourceWaits,
        score = best and bestScore or 0, alternatives = alternatives, rejected = rejected,
        nodes = nodes, events = budget and budget.count or 0, deduplicated = deduplicated, dominated = dominated,
        resourceDominated = resourceDominated,
        rootEvaluated = rootEvaluated, rootTotal = #actions,
        durationMs = clock and clock() - started or 0,
        truncated = truncated or (budget and budget.count >= budget.limit) }
    if scenarioEnabled and result.first then
        local deadline = clock and (started + totalBudget) or nil
        local report = O.CompareScenarios(snapshot, actions, result, options, deadline)
        result.scenario = report
        result.events = result.events + report.events
        if report.complete and report.first and report.first ~= result.first then
            local selected = alternatives[report.first]
            result.meanFirst, result.first, result.sequence, result.score =
                result.first, report.first, selected.sequence, selected.score
        end
        result.durationMs = clock and clock() - started or 0
    end
    return result
end

-- Scenario weights describe assumptions, not measured probabilities.
function O.HasArmorScenarios(snapshot)
    local target = snapshot and snapshot.target
    if not target or target.armor ~= nil or type(target.armorScenarios) ~= "table"
        or #target.armorScenarios > 4 then return false end
    local count = 0
    for _, row in ipairs(target.armorScenarios) do
        if type(row) ~= "table" or not S.Finite(row.armor) or row.armor < 0
            or (row.weight ~= nil and (not S.Finite(row.weight) or row.weight < 0)) then return false end
        if (row.weight or 1) > 0 then count = count + 1 end
    end
    return count >= 2 and count <= 4
end

-- Replay the best explored plan for up to three distinct first actions.
-- A partial comparison never changes the recommendation.
function O.CompareScenarios(snapshot, actions, result, options, deadline, kind)
    options = options or {}
    local report = { complete = false, events = 0, candidates = {}, count = 0 }
    local function fail(reason) report.reason = reason; return report end
    local survival, incoming, recovery = kind == "survival", kind == "incoming", kind == "recovery"
    local scenarios = {}
    if survival then
        local target = snapshot and snapshot.target
        local uncertainty = target and CombatCue.Lifetime.Spread(target)
        if not S.Finite(uncertainty) or uncertainty <= 0 then return fail("No target survival uncertainty estimate.") end
        local rate
        if target.maxHealth and target.maxHealth > 0 then rate = target.externalRate
        elseif target.lifetime and target.lifetime > 0 then rate = (target.health or 1) / target.lifetime end
        if not S.Finite(rate) or rate <= 0 then return fail("No positive target health-loss rate estimate.") end
        uncertainty = math.min(0.9, uncertainty)
        -- Three equal-weight midpoint samples of the same uniform rate range
        -- used by Lifetime.Survival. These are assumptions, not measured odds.
        for _, offset in ipairs({ -2 / 3, 0, 2 / 3 }) do
            scenarios[#scenarios + 1] = { rate = rate * (1 + offset * uncertainty) }
        end
    elseif incoming then
        scenarios = CombatCue.Mitigation.PressureScenarios(snapshot and snapshot.incoming,
            math.max(1, math.min(8, options.horizon or 5)))
        if not scenarios then return fail("Insufficient incoming hit observations.") end
    elseif recovery then
        local available = false
        for _, name in ipairs({ "health", "magicka", "stamina" }) do
            local pool = snapshot and snapshot.pools and snapshot.pools[name]
            if pool and S.Finite(pool.regen) and pool.regen > 0 and S.Finite(pool.max) and pool.max > 0 then
                available = true
            end
        end
        if not available then return fail("No positive recovery estimate.") end
        local period = CombatCue.Resources.RecoveryPeriod
        for _, fraction in ipairs({ 1 / 6, 1 / 2, 5 / 6 }) do
            scenarios[#scenarios + 1] = { tickIn = period * fraction }
        end
    elseif not O.HasArmorScenarios(snapshot) then return fail("No valid uncertain armor scenarios.") end
    local risk = options.scenarioRisk or 0
    if not S.Finite(risk) or risk < 0 or risk > 0.5 then return fail("Invalid scenario risk.") end
    local plans, byKey = {}, {}
    for _, action in ipairs(actions or {}) do byKey[action.key] = action end
    for key, plan in pairs(result and result.alternatives or {}) do
        if S.Finite(plan.score) and type(plan.sequence) == "table" and #plan.sequence > 0 then
            plans[#plans + 1] = { key = key, plan = plan }
        end
    end
    table.sort(plans, function(a, b)
        if a.key == b.key then return false end
        if a.plan.score ~= b.plan.score then return a.plan.score > b.plan.score end
        if a.key == result.first then return true end
        if b.key == result.first then return false end
        return tostring(a.key) < tostring(b.key)
    end)
    if #plans < 2 then return fail("Fewer than two explored plans.") end
    if not survival and not incoming and not recovery then
        for _, row in ipairs(snapshot.target.armorScenarios) do
            if (row.weight or 1) > 0 then scenarios[#scenarios + 1] = row end
        end
    end
    local clock = options.clock
    local function expired() return deadline and clock and clock() >= deadline end
    local replayOptions = {}
    for key, value in pairs(options) do replayOptions[key] = value end
    replayOptions.ultimateValue = replayOptions.ultimateValue or ultimateValue(snapshot, actions, replayOptions)
    local horizon = math.max(1, math.min(8, options.horizon or 5))
    Sim.BeginBudget(2400)
    local failure, best, bestValue
    for i = 1, math.min(3, #plans) do
        local plan = plans[i]
        local row = { mean = 0, worst = math.huge, scores = {} }
        local weight = 0
        for _, scenario in ipairs(scenarios) do
            if expired() or Sim.BudgetExceeded() then failure = "Scenario budget exhausted."; break end
            local copy = S.Copy(snapshot)
            if survival then
                if copy.target.maxHealth and copy.target.maxHealth > 0 then copy.target.externalRate = scenario.rate
                else copy.target.lifetime = (copy.target.health or 1) / scenario.rate end
                -- Each replay uses one rate, so do not weight survival again.
                copy.target.lifetimeUncertainty = 0
                copy.target.externalRateUncertainty = 0
            elseif incoming then
                for _, field in ipairs({ "rate", "directRate", "directTargetRate", "hitRate" }) do
                    if copy.incoming[field] then copy.incoming[field] = copy.incoming[field] * scenario.scale end
                end
            elseif recovery then
                for _, name in ipairs({ "health", "magicka", "stamina" }) do
                    if copy.pools[name] then copy.pools[name].tickIn = scenario.tickIn end
                end
            else
                copy.target.armor, copy.target.armorScenarios = scenario.armor, nil
                -- Observed secondary enemies inherit the same unknown-armor
                -- assumption. Keep their explicit typed overrides intact.
                for _, rows in pairs(copy.areaTargets or {}) do
                    for _, target in ipairs(rows) do
                        if target.armorScenarios then target.armor, target.armorScenarios = scenario.armor, nil end
                    end
                end
            end
            local state = Sim.New(copy, horizon)
            if #plan.plan.sequence > 8 then failure = "Plan exceeds replay limit."; break end
            for _, key in ipairs(plan.plan.sequence) do
                if expired() or Sim.BudgetExceeded() or not byKey[key] then
                    failure = "Scenario replay unavailable."; break
                end
                local nextState, reason, failedState = Sim.Cast(state, byKey[key], replayOptions)
                if survival and not nextState and reason == "target expires" then break end
                if recovery and not nextState and reason == "insufficient resources" then
                    row.shortened = (row.shortened or 0) + 1
                    break
                end
                if (incoming or recovery) and not nextState and reason == "incoming damage exceeds health" and failedState then
                    state = failedState; break
                end
                if (incoming or recovery) and nextState and nextState.dead then state = nextState; break end
                if not nextState or nextState.dead then failure = "Scenario plan became unavailable."; break end
                state = nextState
            end
            if failure then break end
            local score, projected = Sim.Score(state, replayOptions)
            if not S.Finite(score) or projected.simTruncated or expired() or Sim.BudgetExceeded() then
                failure = "Scenario budget exhausted."; break
            end
            local w = scenario.weight or 1
            row.mean, weight = row.mean + score * w, weight + w
            row.worst = math.min(row.worst, score)
            row.scores[#row.scores + 1] = { armor = scenario.armor, rate = scenario.rate,
                scale = scenario.scale, tickIn = scenario.tickIn, weight = w, score = score }
        end
        if failure then break end
        row.mean = row.mean / weight
        row.adjusted = row.mean - risk * (row.mean - row.worst)
        report.candidates[plan.key], report.count = row, report.count + 1
        if not bestValue or row.adjusted > bestValue + 0.000001 then
            best, bestValue = plan.key, row.adjusted
        end
    end
    local budget = Sim.EndBudget()
    report.events = budget and budget.count or 0
    if failure then return fail(failure) end
    report.complete, report.first, report.risk = true, best, risk
    return report
end

function O.CompareSurvival(snapshot, actions, result, options, deadline)
    return O.CompareScenarios(snapshot, actions, result, options, deadline, "survival")
end
function O.CompareIncoming(snapshot, actions, result, options, deadline)
    return O.CompareScenarios(snapshot, actions, result, options, deadline, "incoming")
end
function O.CompareRecovery(snapshot, actions, result, options, deadline)
    return O.CompareScenarios(snapshot, actions, result, options, deadline, "recovery")
end

-- An on-demand comparison uses the same snapshot and horizon for both runs.
-- The wider search remains bounded and is not a proof of global optimality.
function O.CompareBudgets(snapshot, actions, options)
    local fast = S.Copy(options or {})
    fast.budgetMs = math.min(4, fast.budgetMs or 4)
    fast.maxNodes = math.min(140, fast.maxNodes or 140)
    fast.maxEvents = math.min(12000, fast.maxEvents or 12000)
    fast.width = math.min(5, fast.width or 5)
    fast.depth = math.min(7, fast.depth or 7)
    local expanded = S.Copy(fast)
    expanded.budgetMs, expanded.maxNodes, expanded.maxEvents = 12, 500, 30000
    expanded.width, expanded.depth = 10, 8
    local conservative = S.Copy(fast)
    conservative.width, conservative.maxNodes, conservative.maxEvents = 3, 70, 6000
    conservative.budgetMs, conservative.depth = 2, 5
    local narrow = O.Search(snapshot, actions, conservative)
    local first = O.Search(snapshot, actions, fast)
    local second = O.Search(snapshot, actions, expanded)
    return { conservative = narrow, fast = first, expanded = second, difference = second.score - first.score,
        changed = first.first ~= second.first, limited = first.truncated or second.truncated
            or not first.first or not second.first }
end

-- Search failures must leave the manual advisor available. Keep the failure
-- category separate from the optional detail for the development recorder.
function O.TrySearch(snapshot, actions, options)
    local ok, result = pcall(O.Search, snapshot, actions, options)
    if not ok then return nil, "simulation-error", tostring(result) end
    if type(result) ~= "table" then return nil, "simulation-error", "Search returned no result" end
    if result.invalidSnapshot then return nil, "invalid-snapshot", tostring(result.invalidSnapshot) end
    if result.invalidOptions then return nil, "invalid-options", tostring(result.invalidOptions) end
    return result
end
