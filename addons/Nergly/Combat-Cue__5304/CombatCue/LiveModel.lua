CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- The only predictive module that reads ESO APIs. Missing data stays unknown.
CombatCue.Live = {}
local V, A = CombatCue.Live, CombatCue.Definitions
-- Slot cooldowns are reported in milliseconds. Global cooldowns can mask a
-- skill cooldown, so retain confirmed skill durations independently.
V.skillCooldowns = {}
function V.ResetSkillCooldowns() V.skillCooldowns = {} end
function V.ObserveSkillCooldown(identity, remaining, duration, global, now)
    if not identity or not CombatCue.State.Finite(now) then return 0, nil, "unknown" end
    local entry = V.skillCooldowns[identity]
    if not global and CombatCue.State.Finite(remaining) and remaining >= 0 then
        if remaining > 0 then
            entry = entry or {}
            entry.expires, entry.source = now + remaining / 1000, "slot"
            if CombatCue.State.Finite(duration) and duration >= remaining and duration > 0 then
                entry.duration = duration / 1000
            end
            V.skillCooldowns[identity] = entry
        elseif entry and (not entry.castAt or now - entry.castAt >= 0.2) then
            entry.expires, entry.source = nil, nil
        end
    end
    local left = entry and math.max(0, (entry.expires or now) - now) or 0
    return left, entry and entry.duration or nil, left > 0 and entry.source or "none"
end
function V.ObserveCooldownCast(identity, now)
    if not identity or not CombatCue.State.Finite(now) then return end
    local entry = V.skillCooldowns[identity] or {}
    entry.castAt = now
    if entry.duration then entry.expires, entry.source = now + entry.duration, "estimated" end
    V.skillCooldowns[identity] = entry
end
function V.RollbackCooldown(identity, at)
    local entry = identity and V.skillCooldowns[identity]
    if entry and entry.castAt == at and entry.source == "estimated" then
        entry.expires, entry.castAt, entry.source = nil, nil, nil
        return true
    end
    return false
end
function V.SampleCooldowns(active, other, first, last, now, abilityAt)
    local samples, observations, global = {}, {}, 0
    local function sampleBar(bar)
        if bar == nil or samples[bar] then return end
        samples[bar] = {}
        for slot = first, last do
            local id = abilityAt(slot, bar)
            if id then
                local remaining, duration, isGlobal = GetSlotCooldownInfo(slot, bar)
                local identity = V.Identity(slot, bar, id)
                local gcd = isGlobal and CombatCue.State.Finite(remaining) and math.max(0, remaining / 1000) or 0
                if bar == active then global = math.max(global, gcd) end
                local sample = { identity = identity, remaining = remaining, durationRaw = duration,
                    unknown = not CombatCue.State.Finite(remaining) or remaining < 0 or type(isGlobal) ~= "boolean",
                    isGlobal = isGlobal, global = gcd }
                samples[bar][slot] = sample
                if identity then
                    local previous = observations[identity]
                    -- A zero on another bar must not erase a positive cooldown.
                    local priority = sample.unknown and -1 or (not isGlobal and remaining > 0 and 2)
                        or (isGlobal and 1) or 0
                    if not previous or priority > previous.priority or (priority == 2 and previous.priority == 2
                        and remaining > previous.sample.remaining) then
                        observations[identity] = { sample = sample, priority = priority }
                    end
                end
            end
        end
    end
    sampleBar(active); sampleBar(other)
    -- At most the identities currently present on these two bars survive.
    for identity in pairs(V.skillCooldowns) do
        if not observations[identity] then V.skillCooldowns[identity] = nil end
    end
    for identity, observation in pairs(observations) do
        local sample = observation.sample
        if not sample.unknown then
            V.ObserveSkillCooldown(identity, sample.remaining, sample.durationRaw, sample.isGlobal, now)
        end
    end
    for _, bar in pairs(samples) do
        for _, sample in pairs(bar) do
            local entry = sample.identity and V.skillCooldowns[sample.identity]
            sample.skill = entry and math.max(0, (entry.expires or now) - now) or 0
            sample.duration, sample.source = entry and entry.duration, entry and entry.source or "none"
            if not sample.identity and not sample.isGlobal and CombatCue.State.Finite(sample.remaining) then
                sample.skill = math.max(0, sample.remaining / 1000)
            end
        end
    end
    return samples, global
end
-- Read actual current pools independently of IsSlotUsable. Unknown costs
-- cannot establish affordability. Health costs must leave the player alive.
function V.ReadResources()
    local pools = {}
    for _, pair in ipairs({ { "magicka", COMBAT_MECHANIC_FLAGS_MAGICKA },
        { "stamina", COMBAT_MECHANIC_FLAGS_STAMINA }, { "health", COMBAT_MECHANIC_FLAGS_HEALTH },
        { "ultimate", COMBAT_MECHANIC_FLAGS_ULTIMATE } }) do
        if pair[2] then pools[pair[1]] = GetUnitPower("player", pair[2]) end
    end
    return pools
end
-- Prices can be mirrored across all four queries. Resolve the payer first.
-- Only the model adapter may request a base-price estimate for missing data.
local costNames = { "magicka", "stamina", "health", "ultimate" }
local function prices(slot, bar, id, ultimate, rules, estimate)
    local base, mask, recurring
    if id then
        base, mask, recurring = GetAbilityBaseCostInfo(id, nil, "player")
    end
    local flags = { COMBAT_MECHANIC_FLAGS_MAGICKA, COMBAT_MECHANIC_FLAGS_STAMINA,
        COMBAT_MECHANIC_FLAGS_HEALTH, COMBAT_MECHANIC_FLAGS_ULTIMATE }
    local known = mask ~= nil
    if known and (not CombatCue.State.Finite(base) or base < 0 or not CombatCue.State.Finite(mask) or mask < 0 or mask % 1 ~= 0) then
        return nil, false, "invalid-mechanic"
    end
    local total, count, positive, raw, missing, conflict = 0, 0, 0, {}, nil, false
    local mirror, same, estimated = nil, true, false
    for i, pool in ipairs(costNames) do
        local flag = flags[i]
        if not CombatCue.State.Finite(flag) or flag <= 0 then return nil, false, "unknown-mechanic:" .. pool end
        local applies = known and math.floor(mask / flag) % 2 == 1
        local value = GetSlotAbilityCost(slot, flag, bar)
        if not CombatCue.State.Finite(value) or value < 0 then
            same = false
            if applies or not known then missing = missing or pool end
            value = nil
        elseif value > 0 then
            positive = positive + 1
            if mirror and mirror ~= value then same = false end
            mirror = value
            if known and not applies then conflict = true end
        end
        if applies then total, count = total + flag, count + 1 end
        if known and not applies then raw[pool] = 0 else raw[pool] = value end
    end
    if known and total ~= mask then return nil, false, "unsupported-mechanic" end
    if known and count == 0 and (base ~= 0 or positive > 0) then return nil, false, "unknown-mechanic" end
    if not known and (positive > 1 or id) then return nil, false, "unknown-mechanic" end
    if conflict and not (count == 1 and same and positive == 4) then
        return nil, false, "conflicting-costs"
    end
    if missing then
        if not estimate or recurring or count ~= 1 or not CombatCue.State.Finite(base) or base <= 0 then
            return nil, false, "unknown-cost:" .. missing
        end
        raw[missing] = CombatCue.Passives.EstimateBaseCost(base, missing, ultimate, rules)
        estimated = true
    end
    if ultimate and (raw.ultimate or 0) == 0 and (not known or base ~= 0 or positive > 0) then
        return nil, false, "unknown-cost:ultimate"
    end
    if known and CombatCue.State.Finite(base) and base > 0 and positive == 0 and not estimated
        and recurring then return nil, false, "unknown-recurring-cost" end
    return raw, estimated
end
function V.SlotResources(slot, category, pools, id, ultimate)
    local costs, _, why = prices(slot, category, id, ultimate)
    if not costs then return false, nil, why end
    for _, pool in ipairs(costNames) do
        local current, cost = pools and pools[pool], costs[pool]
        if cost > 0 and (not CombatCue.State.Finite(current) or current < cost
            or (pool == "health" and current <= cost)) then
            return false, costs, "insufficient:" .. pool
        end
    end
    return true, costs
end
-- Keep a forecast preview separate from an actionable button highlight.
function V.Decision(ctx, manual, swap, best, predicted, forecast, bar)
    local cue = swap or best
    local match = predicted and (manual or (cue and cue.id == predicted.id and cue.category == predicted.bar))
    local d = { mode = manual and "manual" or swap and "swap" or best and "ability" or "none",
        source = match and "forecast" or cue and "rules" or "unavailable" }
    if match and CombatCue.State.Finite(predicted.confidence) then d.confidence = predicted.confidence end
    if manual or swap then d.reason = manual or swap.reason; return d end
    local gcd = ctx.globalCooldown or 0
    if best then
        d.reason = best.reason
        if match then
            local labels = { execute = "Execute", dot = "Periodic damage", heal = "Survival",
                shield = "Protection", resource = "Recovery", buff = "Setup", debuff = "Debuff" }
            d.reason = (labels[best.kind] or "Forecast") .. " - " .. best.reason
        end
        if gcd > 0 then
            d.mode, d.title = "wait", string.format("Next in %.1fs", math.ceil(gcd * 10) / 10)
            d.reason = V.SlotName(best.slot, bar, "Ability") .. " after global cooldown"
        end
        return d
    end
    d.title = "No ready ability"
    if not ctx.hostile then d.reason = "No hostile target"
    elseif ctx.idle then d.source, d.title, d.reason = "idle", "Hold", "No modeled gain over waiting"
    elseif gcd > 0 then d.reason = string.format("Global cooldown %.1fs", math.ceil(gcd * 10) / 10)
    elseif ctx.shortage then d.reason = "Low " .. ctx.shortage .. " - consider recovery"
    elseif ctx.nextReady then d.reason = string.format("Skill cooldown %.1fs", math.ceil(ctx.nextReady * 10) / 10)
    elseif ctx.unknownTiming then d.reason = "Cooldown unavailable"
    elseif ctx.unknownCosts then d.reason = "Skill cost unknown"
    elseif ctx.blockedPool then d.reason = ctx.blockedPool
    elseif ctx.unusable then d.reason = "Skill conditions unmet"
    elseif forecast and forecast.truncated then d.reason = "Search limited - no ready alternative"
    else d.reason = "No eligible skill for this target" end
    return d
end
function V.SlotCostProbe(slot, category, id)
    local values = {}
    for _, pair in ipairs({ { "m", COMBAT_MECHANIC_FLAGS_MAGICKA },
        { "s", COMBAT_MECHANIC_FLAGS_STAMINA }, { "h", COMBAT_MECHANIC_FLAGS_HEALTH },
        { "u", COMBAT_MECHANIC_FLAGS_ULTIMATE } }) do
        local cost = pair[2] and GetSlotAbilityCost(slot, pair[2], category)
        values[#values + 1] = pair[1] .. "=" .. tostring(cost)
    end
    if id then
        local base, flags = GetAbilityBaseCostInfo(id, nil, "player")
        values[#values + 1] = "base=" .. tostring(base) .. " flags=" .. tostring(flags)
    end
    return table.concat(values, " ")
end
function V.NecroCastWindow(id, castMs, now, class)
    if class ~= "necromancer" or not id or not CombatCue.State.Finite(castMs)
        or castMs <= 0 or not CombatCue.State.Finite(now) then return nil end
    return { id = id, at = now, untilTime = now + castMs / 1000 }
end
-- An observed interrupt invalidates an unfinished cast's projected effects.
-- Completed casts and newer uses of the same skill are left untouched.
function V.InterruptCast(window, now, uses, bars, epochs)
    if type(window) ~= "table" or not CombatCue.State.Finite(now) or not CombatCue.State.Finite(window.at)
        or not CombatCue.State.Finite(window.untilTime) or not window.id or now < window.at
        or now > window.untilTime + 0.1 or uses[window.id] ~= window.at then return false end
    uses[window.id], bars[window.id], epochs[window.id] = nil, nil, nil
    return true
end
-- Only NPC names are stored. Player names and transient unit IDs never
-- become persistent encounter keys.
function V.EncounterIdentity(unit)
    if not DoesUnitExist(unit) or not IsUnitAttackable(unit)
        or IsUnitPlayer(unit) then return nil end
    local index = GetUnitZoneIndex(unit)
    if not CombatCue.State.Finite(index) or index <= 0 then index = GetUnitZoneIndex("player") end
    if not CombatCue.State.Finite(index) or index <= 0 then return nil end
    local zone, name = GetZoneId(index), GetUnitName(unit)
    if not CombatCue.State.EncounterArmorKey(zone, name) then return nil end
    return zone, name
end
function V.TargetArmor(settings, unit)
    local zone, name
    if type(settings.encounterArmor) == "table" and next(settings.encounterArmor) then
        zone, name = V.EncounterIdentity(unit)
    end
    return CombatCue.State.ResolveTargetArmor(settings, zone, name)
end
function V.ArmorKey(settings, unit)
    local zone, name
    if type(settings.encounterArmor) == "table" and next(settings.encounterArmor) then
        zone, name = V.EncounterIdentity(unit)
    end
    return CombatCue.State.TargetArmorKey(settings, zone, name)
end
function V.UnitWorldPosition(unit)
    -- ESOUI permits position data for the player and grouped players only.
    if unit ~= "player" and (type(unit) ~= "string" or not unit:match("^group%d+$")) then return nil end
    if IsUnitWorldMapPositionBreadcrumbed(unit) then return nil end
    local zone, x, y, z = GetUnitWorldPosition(unit)
    return { zone = zone, x = x, y = y, z = z }
end
-- Position samples are short-lived and zone-specific. Large jumps can be
-- teleports, which do not remove Sentinel's Eye stacks.
function V.MotionSample(previous, position, now)
    if not CombatCue.State.Finite(now) or not CombatCue.State.WorldDistance(position, position) then return nil, nil end
    local current = { position = CombatCue.State.Copy(position), time = now }
    if type(previous) ~= "table" or not CombatCue.State.Finite(previous.time) then return nil, current end
    local elapsed = now - previous.time
    if elapsed <= 0 or elapsed > 2.5 then return nil, current end
    if elapsed < 0.1 then return nil, previous end
    local distance = CombatCue.State.WorldDistance(previous.position, position)
    if not distance or distance / elapsed > 12 then return nil, current end
    return distance / elapsed >= 0.2 and "moving" or "stationary", current
end
local playerMotionSample
function V.PlayerMotion(now)
    local motion
    motion, playerMotionSample = V.MotionSample(playerMotionSample, V.UnitWorldPosition("player"), now)
    return motion
end
-- Keep witnessed offensive captures separate for each enemy and ability.
-- A new cast on one enemy must leave the other enemy's capture intact.
local offenseCapacity, offenseLifetime = 128, 60
local function offenseKey(id, target)
    if not CombatCue.State.Finite(id) or id <= 0 or not CombatCue.State.Finite(target) or target <= 0 then return nil end
    return tostring(target) .. ":" .. tostring(id)
end
function V.RecordOffense(store, id, target, now, snapshot)
    local key = offenseKey(id, target)
    if not key or not CombatCue.State.Finite(now) then return end
    store[key] = nil
    if not snapshot then return end
    local count, oldestKey, oldest = 0, nil, nil
    for k, entry in pairs(store) do
        if now < entry.time or now - entry.time > offenseLifetime then store[k] = nil
        else
            count = count + 1
            if not oldest or entry.time < oldest or (entry.time == oldest and k < oldestKey) then oldestKey, oldest = k, entry.time end
        end
    end
    if count >= offenseCapacity and oldestKey then store[oldestKey] = nil end
    store[key] = { time = now, snapshot = snapshot }
end
function V.OffenseFor(store, id, target, now)
    local key = offenseKey(id, target)
    local entry = key and store[key]
    if not entry or not CombatCue.State.Finite(now) then return nil end
    if now < entry.time or now - entry.time > offenseLifetime then store[key] = nil; return nil end
    return entry
end
-- Glyphic Health is not exposed reliably. Restore the last cast at its
-- initial strength unless the player supplies a current Health estimate.
function V.GlyphCast(used, now)
    local id, at
    for ability, time in pairs(used or {}) do
        if CombatCue.Patch51.Family(ability) == "glyphic" and CombatCue.State.Finite(time)
            and time <= now and now - time < 15 and (not at or time > at) then id, at = ability, time end
    end
    return id, at
end
function V.RestoreGlyph(snapshot, actions, used, now, observation)
    local id, at = V.GlyphCast(used, now)
    if not id then return false end
    local action
    for _, candidate in ipairs(actions or {}) do
        if candidate.id == id and candidate.glyphic then action = candidate; break end
    end
    if not action then return false end
    local field, hot, rule = action.effects[1], action.effects[2], action.glyphic
    local elapsed = math.max(0, now - at - (action.cast or 0))
    if elapsed >= field.duration then return false end
    local fraction = rule.initial
    if observation and observation.id == id and observation.at == at
        and CombatCue.State.Finite(observation.health) and observation.health >= 0 and observation.health <= 1 then
        fraction = observation.health
    end
    if fraction <= 0 then return false end
    snapshot.effects = snapshot.effects or {}
    local remaining = field.duration - elapsed
    -- Live stats already include any active glyphic power within range.
    snapshot.effects[field.key] = { expires = remaining, sourceId = id }
    local tick = CombatCue.State.Copy(hot)
    tick.kind, tick.amount = "heal", rule.heal * fraction
    local ticks = math.floor(elapsed / hot.interval)
    snapshot.effects[hot.key] = { expires = remaining, nextTick = math.max(0.001, (ticks + 1) * hot.interval - elapsed),
        interval = hot.interval, component = tick, multiplier = 1, sourceId = id, tickCount = ticks }
    if rule.tides and fraction == 1 and not snapshot.effects["major-protection"] then
        local protection = CombatCue.Effects.NamedBuff("major protection", remaining)
        protection.expires = remaining
        snapshot.effects["major-protection"] = protection
    end
    return true
end
function V.RestoreDefensiveRune(snapshot, actions, used, names, now)
    local visible = names and names["defensive rune"]
    if not visible or visible.mine ~= true or not CombatCue.State.Finite(visible.remaining) or visible.remaining <= 0 then return false end
    for _, action in ipairs(actions or {}) do
        local at = used and used[action.id]
        if action.controlReactive and CombatCue.State.Finite(at) and at <= now and now - at < action.controlReactive.duration then
            snapshot.effects = snapshot.effects or {}
            snapshot.effects["skill:defensive-rune:field"] = { expires = math.min(visible.remaining,
                action.controlReactive.duration - (now - at)), sourceId = action.id }
            return true
        end
    end
    return false
end
function V.GroupDeadCount(allyCount)
    if allyCount == 0 then return 0 end
    local dead, positions, unknown = 0, {}, 0
    for index = 1, math.min(allyCount + 1, 12) do
        local unit = GetGroupUnitTagByIndex(index)
        if unit and unit ~= "player" and (not AreUnitsEqual or not AreUnitsEqual(unit, "player"))
            and IsUnitOnline(unit) and IsUnitDead(unit) then
            dead = dead + 1
            local position = V.UnitWorldPosition(unit)
            if position and CombatCue.State.WorldDistance(position, position) then positions[#positions + 1] = position
            else unknown = unknown + 1 end
        end
    end
    return math.min(allyCount, dead), positions, unknown
end
-- Reactive effects are reconstructed from the cast and the observed incoming
-- direct hits. The log does not expose attacks against other group members.
function V.RestoreEclipse(component, action, used, now, snapshot, events, targetId, visible, bar)
    if not component.reactiveEclipse or not used or now < used then return nil end
    local duration = CombatCue.Bonuses.ExtendedDuration({ inCombat = snapshot.inCombat,
        procs = snapshot.procs, bar = bar }, component, component.duration)
    local remaining = duration - (now - used - (action.cast or 0))
    if visible and visible.mine == true and visible.remaining and visible.remaining > 0 then
        remaining = math.min(remaining, visible.remaining)
    end
    if remaining <= 0 then return nil end
    local rule = CombatCue.State.Copy(component.reactiveEclipse)
    rule.classSkill, rule.skillClassName = action.classSkill, action.class
    for _, hit in ipairs(rule.stages or {}) do
        hit.classSkill, hit.skillClassName = action.classSkill, action.class
    end
    local stage, last = 0, nil
    for _, event in ipairs(events or {}) do
        if event.direct and event.time >= used + (action.cast or 0) and event.time <= now
            and (rule.mode == "heal" or (targetId and event.sourceId == targetId))
            and (not last or event.time - last >= rule.cooldown) then
            stage, last = stage + 1, event.time
        end
    end
    return { expires = remaining, sourceId = action.id, trackName = component.trackName,
        target = component.target, reactiveEclipse = rule, eclipseStage = math.min(3, stage),
        nextEclipseAt = last and last + rule.cooldown > now and last + rule.cooldown - now or nil }
end
-- A recent Bursting Vines cast may have triggered its four-second
-- Ultimate cooldown. The target's health at the cast is not observable here.
function V.RestoreVinesCooldown(snapshot, actions, used, now)
    for _, action in ipairs(actions or {}) do
        local at = used and used[action.id]
        if action.vinesAlly and action.vinesAlly.burst and CombatCue.State.Finite(at)
            and at <= now and now - at < 4 then
            snapshot.cooldowns = snapshot.cooldowns or {}
            snapshot.cooldowns["skill:natures-grasp:ultimate"] = math.max(
                snapshot.cooldowns["skill:natures-grasp:ultimate"] or 0, 4 - (now - at))
        end
    end
end
function V.RestoreScion(snapshot, actions, used, now, names)
    local latest, at, remaining
    for _, action in ipairs(actions or {}) do
        local form = action.effects and action.effects[1] and action.effects[1].scion
        local visible = form and names and names[string.lower(action.name or "")]
        local cast = used and used[action.id]
        if form and visible and visible.mine == true and visible.remaining and visible.remaining > 0
            and (not latest or (cast or 0) > (at or 0)) then
            latest, at, remaining = action, cast, math.min(action.effects[1].duration, visible.remaining)
        end
    end
    if not latest or not snapshot.stats or (snapshot.stats.maxHealth or 0) <= 10000
        or (snapshot.stats.maxMagicka or 0) <= 10000 or (snapshot.stats.maxStamina or 0) <= 10000 then return false end
    local form = CombatCue.State.Copy(latest.effects[1].scion)
    form.expires = remaining
    snapshot.scion = form
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["skill:scion:form"] = { expires = remaining, sourceId = latest.id }
    snapshot.pending = snapshot.pending or {}
    snapshot.pending[#snapshot.pending + 1] = { time = remaining, sourceId = latest.id, component = { kind = "scionEnd" } }
    return true
end
function V.RestoreGoliath(snapshot, actions, used, now, names)
    if snapshot.scion then return false end
    local latest, at, remaining
    for _, action in ipairs(actions or {}) do
        local form = action.effects and action.effects[1] and action.effects[1].goliath
        local visible = form and names and names[string.lower(action.name or "")]
        local cast = used and used[action.id]
        if form and visible and visible.mine == true and visible.remaining and visible.remaining > 0
            and (not latest or (cast or 0) > (at or 0)) then
            latest, at, remaining = action, cast, math.min(action.effects[1].duration, visible.remaining)
        end
    end
    if not latest or not remaining or not snapshot.stats.maxHealth then return false end
    local form = CombatCue.State.Copy(latest.effects[1].goliath)
    if snapshot.stats.maxHealth <= form.bonus then return false end
    form.baseline, form.expires = snapshot.stats.maxHealth, remaining
    snapshot.goliath = form
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["skill:goliath:form"] = { expires = remaining, sourceId = latest.id }
    snapshot.pending = snapshot.pending or {}
    snapshot.pending[#snapshot.pending + 1] = { time = remaining, sourceId = latest.id, component = { kind = "goliathEnd" } }
    return true
end
function V.RestoreProjectileShield(component, id, used, now, snapshot, bar)
    if not component or not component.projectileRule or not used or now < used then return nil end
    local age = now - used
    local duration = CombatCue.Bonuses.ExtendedDuration({ inCombat = snapshot.inCombat,
        procs = snapshot.procs, bar = bar }, component, component.duration)
    if not duration or age >= duration then return nil end
    local incoming = snapshot.incoming or {}
    local share, rate = incoming.projectileFraction or 0, incoming.hitRate or 0
    local count = math.floor(age * rate * share)
    if count >= component.projectileRule.hits then return nil end
    local modifiers = CombatCue.Effects.Modifiers(snapshot.effects or {}, 0, snapshot.pools, snapshot.bar)
    local amount = CombatCue.Damage.Amount(component, snapshot.stats, snapshot.target, modifiers) * modifiers.receivedMultiplier
    local absorbed = math.min(amount, (incoming.rate or 0) * share * age)
    if amount <= absorbed then return nil end
    local shield = { amount = amount - absorbed, expires = duration - age, sourceId = id,
        projectileRule = CombatCue.State.Copy(component.projectileRule), projectileFraction = share,
        projectileHits = count, projectileCredited = absorbed, absorbed = absorbed }
    if share > 0 and rate > 0 then shield.nextProjectileAt = (count + 1) / (rate * share) - age end
    return shield
end
function V.RestoreVolcanicWard(component, id, used, now, snapshot, bar)
    local shield = V.RestoreSunShield(component, id, used, now, snapshot, bar)
    if not shield or not component.endHeal then return nil end
    shield.endHeal = CombatCue.State.Copy(component.endHeal)
    shield.nextHitReduction = component.nextHitReduction
    local rate = snapshot.incoming and (snapshot.incoming.hitRate or snapshot.incoming.directRate) or 0
    local age = now - used
    if rate > 0 then
        if age >= 1 / rate then shield.nextHitUsed = true
        else shield.nextHitAt = 1 / rate - age end
    end
    return shield
end
function V.RestoreDefensivePosture(component, id, used, now, snapshot, bar, visible)
    if not component or not used or not visible or visible.mine ~= true
        or not CombatCue.State.Finite(visible.remaining) or visible.remaining <= 0 then return nil end
    local shield = V.RestoreSunShield(component, id, used, now, snapshot, bar)
    if not shield then return nil end
    shield.expires = math.min(shield.expires, visible.remaining)
    local incoming = snapshot.incoming or {}
    local rate = (incoming.hitRate or 0) * (incoming.projectileFraction or 0)
    local pending
    if component.projectileHeal and rate > 0 then
        local time = 1 / rate - (now - used)
        if time > 0 and time < shield.expires then
            local heal = CombatCue.State.Copy(component.projectileHeal)
            heal.requiresShield = component.key
            pending = { time = time, sourceId = id, component = heal }
        end
    end
    return shield, pending
end
function V.RestoreSteadfastWard(component, id, used, now, snapshot, bar, visible)
    if not component or not used or not visible or visible.mine ~= true
        or not CombatCue.State.Finite(visible.remaining) or visible.remaining <= 0 then return nil end
    local shield = V.RestoreSunShield(component, id, used, now, snapshot, bar)
    if not shield then return nil end
    shield.expires = math.min(shield.expires, visible.remaining)
    local pending, age = {}, now - used
    if component.tidalFraction then
        for second = 1, math.floor(component.duration or 0) do
            local time = second - age
            if time > 0 and time <= shield.expires + 0.00001 then
                pending[#pending + 1] = { time = time, key = component.key, sourceId = id,
                    component = { kind = "shieldHeal", key = component.key, fraction = component.tidalFraction } }
            end
        end
    end
    return shield, pending
end
function V.RestoreChakram(component, id, used, now, snapshot, bar, observation)
    if not component or not used or not observation or now < used then return nil end
    local ward = CombatCue.State.Copy(component)
    if observation.recast and ward.recastMultiplier then ward.amount = ward.amount * ward.recastMultiplier end
    local shield = V.RestoreSunShield(ward, id, used, now, snapshot, bar)
    if not shield then return nil end
    local pending = {}
    local fraction = (observation.crux or 0) * (observation.tidalPerCrux or 0)
    if fraction > 0 then
        local age = now - used
        for second = 1, math.floor(component.duration or 0) do
            if second > age then
                pending[#pending + 1] = { time = second - age, key = component.key, sourceId = id,
                    component = { kind = "shieldHeal", key = component.key, fraction = fraction } }
            end
        end
    end
    return shield, pending
end
-- Portals are assumed to trigger on the selected target when they arm.
-- Keep recent casts separately so a second cast cannot erase the first pending hit.
local frozenCasts = {}
function V.ObserveFrozenCast(id, now, bar, epoch)
    if CombatCue.Patch51.Family(id) ~= "frozen-gate" then return end
    local recent = {}
    for _, cast in ipairs(frozenCasts) do
        if now >= cast.at and now - cast.at < 5.5 then recent[#recent + 1] = cast end
    end
    if #recent >= 8 then table.remove(recent, 1) end
    recent[#recent + 1] = { id = id, at = now, bar = bar, epoch = epoch }
    frozenCasts = recent
end
local fireRuneCast
function V.ObserveFireRuneCast(id, now, bar, epoch)
    if CombatCue.Patch51.Family(id) == "fire-rune" then fireRuneCast = { id = id, at = now, bar = bar, epoch = epoch } end
end
function V.ResetFireRuneCasts() fireRuneCast = nil end
function V.RestoreFireRune(snapshot, actions, epoch, names, now)
    local cast = fireRuneCast
    if not cast or cast.epoch ~= epoch or now < cast.at or now - cast.at >= 24 then return end
    local selected
    for _, action in ipairs(actions or {}) do
        if action.id == cast.id and action.bar == cast.bar and action.fireRune then selected = action; break end
    end
    if not selected then return end
    local age, arm = now - cast.at, selected.fireRune.arm
    if age < arm then
        snapshot.pending = snapshot.pending or {}
        for _, effect in ipairs(selected.effects) do
            local component = CombatCue.State.Copy(effect)
            component.classSkill, component.skillClassName, component.castBar = selected.classSkill, selected.class, selected.bar
            snapshot.pending[#snapshot.pending + 1] = { time = arm - age, key = component.replaceKey,
                sourceId = cast.id, component = component, multiplier = 1 }
        end
    elseif selected.effects[2] then
        local visible = names and names["scalding rune"]
        local dot = selected.effects[2]
        local elapsed = age - arm
        if not visible or not visible.mine or not CombatCue.State.Finite(visible.remaining)
            or visible.remaining <= 0 or elapsed >= dot.duration then return end
        local tick = CombatCue.State.Copy(dot)
        tick.kind, tick.damageClass, tick.skillDot = "direct", "periodic", true
        tick.classSkill, tick.skillClassName, tick.castBar = selected.classSkill, selected.class, selected.bar
        snapshot.effects = snapshot.effects or {}
        snapshot.effects[dot.key] = { expires = math.min(dot.duration - elapsed, visible.remaining),
            nextTick = dot.interval - (elapsed % dot.interval), interval = dot.interval,
            component = tick, sourceId = cast.id, multiplier = 1, target = true }
    end
end
function V.ResetFrozenCasts() frozenCasts = {} end
function V.RestoreFrozen(snapshot, actions, epoch, now)
    local byId = {}
    for _, action in ipairs(actions or {}) do
        if CombatCue.Patch51.Family(action.id) == "frozen-gate" then
            byId[tostring(action.id) .. ":" .. tostring(action.bar)] = action
        end
    end
    for _, cast in ipairs(frozenCasts) do
        local action = byId[tostring(cast.id) .. ":" .. tostring(cast.bar)]
        local age = now - cast.at
        local hit = action and action.effects and action.effects[1]
        if hit and cast.epoch == epoch and age >= 0 and age < 5.5 then
            local delay = hit.delay or 0
            if age < delay then
                local component = CombatCue.State.Copy(hit)
                component.classSkill, component.skillClassName = action.classSkill, action.class
                component.castBar = action.bar
                snapshot.pending = snapshot.pending or {}
                snapshot.pending[#snapshot.pending + 1] = { time = delay - age, component = component,
                    multiplier = 1, sourceId = cast.id }
            elseif hit.onHitDebuff and age < delay + hit.onHitDebuff.duration then
                snapshot.effects = snapshot.effects or {}
                CombatCue.Effects.TriggeredDebuff(snapshot.effects, hit.onHitDebuff.name, hit.onHitDebuff.duration,
                    hit.landingChance or 1, -(age - delay))
            end
        end
    end
end
-- Rebuild future assumed mine triggers from the most recent observed cast.
function V.RestoreMines(snapshot, actions, used, bars, epochs, epoch, now)
    local latest, at
    for _, action in ipairs(actions or {}) do
        local cast = used[action.id]
        if CombatCue.Patch51.Family(action.id) == "daedric-mine" and action.replacePending and cast
            and bars[action.id] == action.bar and now >= cast and (action.mineWard or epochs[action.id] == epoch)
            and (not at or cast > at) then latest, at = action, cast end
    end
    if not latest then return end
    local age = now - at
    if age > 15 then return end
    snapshot.pending, snapshot.effects, snapshot.shields = snapshot.pending or {}, snapshot.effects or {}, snapshot.shields or {}
    local last
    for _, effect in ipairs(latest.effects) do
        local delay = effect.delay or 0
        if delay > age then
            local component = CombatCue.State.Copy(effect)
            component.classSkill, component.skillClassName = latest.classSkill, latest.class
            snapshot.pending[#snapshot.pending + 1] = { time = delay - age, key = effect.replaceKey,
                component = component, multiplier = 1, sourceId = latest.id }
        else last = effect end
    end
    if last then
        local elapsed = age - (last.delay or 0)
        if elapsed < 2 then
            local key = latest.mineWard and "skill:daedric-ward:lockout" or "skill:daedric-mine:lockout"
            snapshot.effects[key] = { expires = 2 - elapsed, target = not latest.mineWard }
        end
        if latest.mineWard then
            local shield = V.RestoreSunShield(last, latest.id, at + (last.delay or 0), now, snapshot, latest.bar)
            if shield then snapshot.shields[last.key] = shield end
        end
    end
end
function V.RestoreSunShield(component, id, used, now, snapshot, bar)
    if not component or not used or now < used then return nil end
    local age = now - used
    local rate = snapshot.incoming and snapshot.incoming.rate
    if not rate and age > 0.25 then return nil end
    local duration = CombatCue.Bonuses.ExtendedDuration({ inCombat = snapshot.inCombat,
        procs = snapshot.procs, bar = bar }, component, component.duration)
    if not duration or age >= duration then return nil end
    local modifiers = CombatCue.Effects.Modifiers(snapshot.effects or {}, 0, snapshot.pools, snapshot.bar)
    local health = snapshot.pools and snapshot.pools.health
    if component.missingHealthShieldBonus and health and health.max > 0 then
        modifiers.healTargetHealth = health.current / health.max
    end
    local shieldStats = (snapshot.statsByBar or {})[bar] or snapshot.stats
    local amount = CombatCue.Damage.Amount(component, shieldStats, snapshot.target, modifiers) * modifiers.receivedMultiplier
    local count = math.max(1, math.min(8, (snapshot.areaCounts or {})[id] or 1))
    amount = amount * (1 + math.min(component.shieldBonusCap or 0, count * (component.shieldPerTarget or 0)))
    local absorbed = math.min(amount, (rate or 0) * age * (component.absorbFraction or 1))
    if amount <= absorbed then return nil end
    local shield = { amount = amount - absorbed, expires = duration - age, sourceId = id,
        absorbExplosion = component.absorbExplosion, absorbExplosionDuration = component.absorbExplosionDuration,
        absorbFraction = component.absorbFraction, absorbed = component.absorbExplosion and absorbed or nil,
        endResource = CombatCue.State.Copy(component.endResource) }
    local pending = component.absorbExplosion and { time = duration - age, sourceId = id,
        component = { kind = "shieldExplosion", key = component.key } } or nil
    return shield, pending
end
-- Rebuild the delayed Shielded Assault ward or the Bone Shield ward.
function V.RestoreReactiveWard(component, id, used, now, snapshot, bar)
    if not component or not CombatCue.State.Finite(used) or not CombatCue.State.Finite(now) or now < used then return nil end
    local start = used + (component.delay or 0)
    if now < start then
        return nil, { time = start - now, sourceId = id, component = CombatCue.State.Copy(component) }
    end
    local shield = V.RestoreSunShield(component, id, start, now, snapshot, bar)
    if shield then shield.reflectDirect = component.reflectDirect end
    return shield
end
-- Shield capacity is not exposed reliably. Reconstruct only recent casts with
-- observed pressure, and conservatively charge that pressure to this shield.
function V.RestoreWard(component, used, now, snapshot, bar, events)
    if not component or not component.wardRetaliation or not used or now < used then return nil end
    local age = now - used
    local rate = snapshot.incoming and snapshot.incoming.rate
    if not rate and age > 0.25 then return nil end
    local duration = CombatCue.Bonuses.ExtendedDuration({ inCombat = snapshot.inCombat,
        procs = snapshot.procs, bar = bar }, component, component.duration)
    local phase = component.wardPhase
    local modifiers = CombatCue.Effects.Modifiers(snapshot.effects or {}, 0, snapshot.pools, snapshot.bar)
    local amount = CombatCue.Damage.Amount(component, snapshot.stats, snapshot.target, modifiers) * modifiers.receivedMultiplier
    amount = amount - (rate or 0) * math.min(age, duration)
    if amount <= 0 then return nil end
    local shield = { amount = amount, expires = duration - age, sourceId = component.wardSourceId }
    local directSeen = not events
    for _, event in ipairs(events or {}) do
        if event.time >= used and event.time <= now and event.direct then directSeen = true; break end
    end
    if not directSeen and age <= 6 then shield.wardRetaliation = CombatCue.State.Copy(component.wardRetaliation) end
    if age < duration then
        local pending = phase and { time = duration - age, key = "ward:phase", sourceId = component.wardSourceId,
            component = { kind = "wardPhase", key = component.key, phase = CombatCue.State.Copy(phase) } } or nil
        return shield, pending
    end
    if not phase then return nil end
    local phaseDuration = CombatCue.Bonuses.ExtendedDuration({ inCombat = snapshot.inCombat,
        procs = snapshot.procs, bar = bar }, { kind = "shield" }, phase.duration)
    local elapsed = age - duration
    if elapsed >= phaseDuration then return nil end
    local nextShield = { kind = "shield", amount = phase.amount, healthScaleBaseline = phase.healthScaleBaseline }
    shield.amount = CombatCue.Damage.Amount(nextShield, snapshot.stats, snapshot.target, modifiers)
        * modifiers.receivedMultiplier - (rate or 0) * elapsed
    if shield.amount <= 0 then return nil end
    shield.expires = phaseDuration - elapsed
    return shield
end
-- Ground effects may not appear as a target buff. Reconstruct their remaining
-- ticks from a recorded cast, with uncertain placement and interruption.
function V.RestoreGround(component, id, bar, used, now, cast, weaponSkill, corpseBonus, staffBonus)
    if not (CombatCue.Patch51.IsGround(id, component) or CombatCue.Patch51.IsCorpseLink(id, component)
        or CombatCue.Patch51.IsCastTargetDot(id, component) or CombatCue.Patch51.IsCastSelfHot(id, component)) or not used
        or not component.duration or not component.interval or component.interval < 0.1 then return nil end
    local delay = CombatCue.Patch51.Family(id) == "meteor" and (component.delay or 0) or 0
    local untilCast = math.max(0, used + (cast or 0) + delay - now)
    local elapsed = math.max(0, now - used - (cast or 0) - delay)
    if elapsed >= component.duration then return nil end
    local first, interval = component.firstTick or component.interval, component.interval
    local ticks = elapsed >= first and math.floor((elapsed - first) / interval) + 1 or 0
    local tick = CombatCue.State.Copy(component)
    if tick.destructionBonus and staffBonus and staffBonus.destructionStaff then
        tick.amount = (tick.amount or 0) * (1 + tick.destructionBonus)
    end
    if corpseBonus and CombatCue.Patch51.Family(id) == "boneyard" and CombatCue.Corpses.WasConsumed(id, used) then
        tick.amount = (tick.amount or 0) * (1 + corpseBonus)
    end
    if component.kind == "hot" then
        tick.kind, tick.periodicHeal = "heal", true
    elseif component.kind ~= "resource" then
        tick.kind, tick.damageClass = "direct", tick.damageClass or "periodic"
        tick.skillDot = tick.damageClass == "periodic" and not tick.isProc and not tick.statusEffect and not tick.pet
    end
    tick.weaponSkill, tick.castBar, tick.weaponEnchantEligible = weaponSkill, bar, weaponSkill and true or nil
    return { expires = component.duration - elapsed + untilCast,
        nextTick = math.max(0.001, first + ticks * interval - elapsed + untilCast),
        interval = interval, component = tick, sourceId = id, tickCount = ticks }
end
-- Reconstruct the pulse phase only after an observed player-owned breach.
-- Cast ownership and target epoch are checked by the caller.
function V.RestoreElementalPulse(component, id, used, now, cast, visible)
    if not component or not component.statusPulse or not used or now < used
        or not visible or visible.mine ~= true or not CombatCue.State.Finite(visible.remaining)
        or visible.remaining <= 0 then return nil end
    local untilCast = math.max(0, used + (cast or 0) - now)
    local elapsed = math.max(0, now - used - (cast or 0))
    if elapsed >= component.duration then return nil end
    local interval = component.interval
    local tick = math.floor(elapsed / interval) + 1
    local componentCopy = CombatCue.State.Copy(component)
    componentCopy.kind = "direct"
    return { expires = math.min(component.duration - elapsed + untilCast, visible.remaining),
        nextTick = tick * interval - elapsed + untilCast, interval = interval,
        component = componentCopy, multiplier = 1, sourceId = id, target = true, projected = true }
end
-- Resolve purchased restoration morphs through the skill API. Cache only
-- within the caller's model cache, which is invalidated when the build changes.
function V.LifeGiverModels(cache)
        local ids, families = {}, { { 28536, "regeneration" }, { 37243, "restoration-blessing" }, { 37232, "steadfast-ward" } }
    for _, entry in ipairs(families) do
        local base = entry[1]
        local skillType, line, index = GetSpecificSkillAbilityKeysByAbilityId(base)
        if not skillType or not line or not index then return nil end
        local _, _, _, _, _, purchased = GetSkillAbilityInfo(skillType, line, index)
        local id = purchased and GetSkillAbilityId(skillType, line, index, false) or base
        if not id or CombatCue.Patch51.Family(id) ~= entry[2] then return nil end
        ids[#ids + 1] = id
    end
    local key = "life-giver-models:" .. table.concat(ids, "/")
    if cache and cache[key] ~= nil then return cache[key] or nil end
    local models = {}
    for i, entry in ipairs(families) do
        local id = ids[i]
        local description = V.Description(id)
        local durationMs = GetAbilityDuration(id, nil, "player")
        local duration = durationMs and durationMs / 1000 or nil
        local model = CombatCue.Patch51.Build(id, description, 0, false, duration)
        if not model then if cache then cache[key] = false end; return nil end
        models[entry[2]] = { id = id, model = model, name = GetAbilityName(id, "player") }
    end
    if cache then cache[key] = models end
    return models
end
function V.RestoreRegeneration(component, id, used, now, cast, visible)
    if CombatCue.Patch51.Family(id) ~= "regeneration" or not visible or visible.mine ~= true
        or not visible.remaining or visible.remaining <= 0 or not used or not component.interval then return nil end
    local elapsed = now - used - (cast or 0)
    if elapsed < 0 or elapsed >= component.duration then return nil end
    local interval = component.interval
    local ticks = math.floor(elapsed / interval)
    local tick = CombatCue.State.Copy(component)
    tick.kind, tick.targetMode, tick.healTargetKey, tick.healTargetDuration = "heal", nil, nil, nil
    tick.useHealTarget, tick.healTargetSet, tick.groupLimit = nil, nil, nil
    return { expires = math.min(visible.remaining, component.duration - elapsed),
        nextTick = (ticks + 1) * interval - elapsed, interval = interval, component = tick, sourceId = id }
end
-- Restore only player-owned Regeneration visible on a specific group member.
-- Each recipient retains its own expiry and cannot transfer to another ally.
function V.RestoreGroupRegeneration(snapshot, actions, lastUse, lastUseBar, now, namesByIndex)
    if not snapshot or not snapshot.effects or not CombatCue.State.Finite(now) then return end
    local latest = {}
    for _, action in ipairs(actions or {}) do
        local id, used = action.id, lastUse and lastUse[action.id]
        if CombatCue.Patch51.Family(id) == "regeneration" and CombatCue.State.Finite(used)
            and used <= now and lastUseBar and lastUseBar[id] == action.bar and type(action.name) == "string" then
            for _, component in ipairs(action.effects or {}) do
                if component.kind == "hot" then
                    for index, names in pairs(namesByIndex or {}) do
                        local visible = names[string.lower(action.name)]
                        if type(index) == "number" and index >= 1 and index <= 12 and index == math.floor(index)
                            and visible and visible.mine == true and CombatCue.State.Finite(visible.remaining)
                            and (not latest[index] or used > latest[index].used) then
                            local restored = V.RestoreRegeneration(component, id, used, now, action.cast, visible)
                            if restored then latest[index] = { used = used, effect = restored, action = action, component = component } end
                        end
                    end
                end
            end
        end
    end
    for index, row in pairs(latest) do
        local effect, tick = row.effect, row.effect.component
        tick.targetMode, tick.fixedGroupIndex, tick.selfHeal = "group", index, false
        tick.groupLimit, tick.groupCoverage, tick.barScaling = 1, 1, row.component.barScaling
        tick.classSkill, tick.skillClassName = row.action.classSkill, row.action.class
        effect.observedRegeneration = true
        snapshot.effects["skill:regeneration:observed:" .. index] = effect
        -- Recent net loss already includes existing healing. Estimate the
        -- corresponding gross pressure so restoring the HoT does not count it twice.
        for _, ally in ipairs(snapshot.groupPools or {}) do
            if ally.index == index and (ally.damageRate or 0) > 0 and snapshot.stats and snapshot.target then
                local modifiers = CombatCue.Effects.Modifiers(snapshot.effects, 0, snapshot.pools, snapshot.bar)
                modifiers.healTargetHealth = ally.current / ally.max
                local received = CombatCue.Effects.Modifiers(ally.effects or {}, 0).receivedMultiplier
                local amount = CombatCue.Damage.Amount(tick, snapshot.stats, snapshot.target, modifiers) * received
                ally.observedHealRate = math.min(ally.max * 0.5, amount / effect.interval)
                break
            end
        end
    end
end
function V.RestoreCorpseHeal(component, id, used, now, cast, count)
    local family = CombatCue.Patch51.Family(id)
    if (family ~= "corpse-harvest" and family ~= "corpse-restoration") or component.kind ~= "hot"
        or not used or not count or count <= 0 then return nil end
    local elapsed = math.max(0, now - used - (cast or 0))
    local duration = component.duration * count
    if elapsed >= duration then return nil end
    local tick = CombatCue.State.Copy(component)
    tick.kind = "heal"
    local ticks = math.floor(elapsed / component.interval)
    return { expires = duration - elapsed, nextTick = (ticks + 1) * component.interval - elapsed,
        interval = component.interval, component = tick, sourceId = id, tickCount = ticks }
end
V.RestoreHarvest = V.RestoreCorpseHeal
function V.RestoreSummon(component, id, used, now, cast)
    if component.kind ~= "summon" or not used or not component.duration
        or not component.interval or component.interval < 0.1 then return nil end
    local untilCast = math.max(0, used + (cast or 0) - now)
    local elapsed = math.max(0, now - used - (cast or 0))
    if elapsed >= component.duration then return nil end
    local first, interval = component.firstTick or component.interval, component.interval
    local ticks = elapsed >= first and math.floor((elapsed - first) / interval) + 1 or 0
    local tick = CombatCue.State.Copy(component)
    tick.kind = component.healingSummon and "heal" or "direct"
    return { expires = component.duration - elapsed + untilCast,
        nextTick = math.max(0.001, first + ticks * interval - elapsed + untilCast),
        interval = interval, component = tick, sourceId = id, tickCount = ticks }
end
function V.RestoreNetch(component, id, used, now, cast)
    if component.kind ~= "resource" or not component.projectOnly or not used or not component.duration
        or not component.interval or component.interval < 0.1 then return nil end
    local untilCast = math.max(0, used + (cast or 0) - now)
    local elapsed = math.max(0, now - used - (cast or 0))
    if elapsed >= component.duration then return nil end
    local interval = component.interval
    local ticks = math.floor(elapsed / interval)
    return { expires = component.duration - elapsed + untilCast,
        nextTick = math.max(0.001, interval * (ticks + 1) - elapsed + untilCast),
        interval = interval, component = CombatCue.State.Copy(component), sourceId = id, tickCount = ticks }
end
function V.RestoreCore(component, id, used, now, cast)
    if not used or not component.duration or not component.interval or component.interval < 0.1
        or (component.kind ~= "resource" and component.kind ~= "hot") then return nil end
    local untilCast = math.max(0, used + (cast or 0) - now)
    local elapsed = math.max(0, now - used - (cast or 0))
    if elapsed >= component.duration - 0.00001 then return nil end
    local first, interval = component.firstTick or component.interval, component.interval
    local ticks = elapsed >= first and math.floor((elapsed - first) / interval) + 1 or 0
    local tick = CombatCue.State.Copy(component)
    if tick.kind == "hot" then tick.kind, tick.periodicHeal = "heal", true end
    return { expires = component.duration - elapsed + untilCast,
        nextTick = math.max(0.001, first + ticks * interval - elapsed + untilCast),
        interval = interval, component = tick, sourceId = id, tickCount = ticks }
end
function V.RestoreEarthspike(component, id, used, now, cast)
    if not used or not component.duration or not component.interval or component.interval < 0.1 then return nil end
    local untilCast = math.max(0, used + (cast or 0) - now)
    local elapsed = math.max(0, now - used - (cast or 0))
    if elapsed >= component.duration then return nil end
    local ticks = math.floor(elapsed / component.interval)
    local tick = CombatCue.State.Copy(component)
    tick.kind, tick.damageClass, tick.skillDot = "direct", "periodic", true
    return { expires = component.duration - elapsed + untilCast, nextTick = component.interval * (ticks + 1) - elapsed + untilCast,
        interval = component.interval, component = tick, sourceId = id, tickCount = ticks, target = true, multiplier = 1 }
end
-- Some slotted passive icons report zero stacks. Keep the observed cast/attack
-- count when the icon has no explicit stack count.
function V.MergeSlottedStacks(stacks, key, effect, rule)
    if not rule then
        stacks[key] = { count = effect.stacks, expires = effect.remaining }
    elseif effect.reportedStacks and effect.reportedStacks > 0 and effect.remaining > 0 then
        stacks[key] = { count = math.min(rule.cap, effect.reportedStacks), expires = effect.remaining }
    end
end
local slotFingerprint
function V.InvalidateSlots() slotFingerprint = nil end
function V.WeaponBar(category)
    return category == (HOTBAR_CATEGORY_PRIMARY or 1) or category == (HOTBAR_CATEGORY_BACKUP or 2)
end
function V.BarsFor(category)
    if category and not V.WeaponBar(category) then return { category } end
    return { HOTBAR_CATEGORY_PRIMARY or 1, HOTBAR_CATEGORY_BACKUP or 2 }
end
function V.SlotFingerprint()
    if slotFingerprint then return slotFingerprint end
    local parts = { "slots" }
    do
        local active = GetActiveHotbarCategory()
        for _, bar in ipairs(V.BarsFor(active)) do
            -- The constants are zero-based. GetSlotBoundId takes the Lua slot index.
            for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
                local id = GetSlotBoundId(slot, bar)
                local kind = GetSlotType(slot, bar)
                local key = tostring(id)
                if kind == ACTION_TYPE_CRAFTED_ABILITY then
                    local p, s, t = GetCraftedAbilityActiveScriptIds(id)
                    key = table.concat({ id, p or 0, s or 0, t or 0 }, ":")
                end
                parts[#parts + 1] = tostring(bar) .. "/" .. slot .. "=" .. key
            end
        end
    end
    slotFingerprint = table.concat(parts, "|")
    return slotFingerprint
end
local function stat(id)
    if not id then return 0 end
    return GetPlayerStat(id, STAT_BONUS_OPTION_APPLY_BONUS)
end
local function critical(id)
    if not id then return 0 end
    return math.max(0, math.min(1, GetCriticalStrikeChance((stat(id))) / 100))
end
local function pool(flag, regen)
    if not flag then return { current = 0, max = 0, regen = 0 } end
    local current, maximum, effective = GetUnitPower("player", flag)
    maximum = effective and effective > 0 and effective or maximum or 0
    return { current = current or 0, max = maximum, regen = stat(regen) / 2 }
end
-- A loadout identity for validation reports excludes transient live stats
-- and target effects. The full forecast fingerprint remains context-sensitive.
function V.BuildFingerprint(gear, passives)
    local parts = { "101051", "model:" .. tostring(CombatCue.Patch51.schemaVersion),
        "abilities:" .. tostring(A.revision), "sets:" .. tostring(CombatCue.Bonuses.revision),
        gear.fingerprint or "gear-unknown", passives.fingerprint or "passives-unknown", V.SlotFingerprint() }
    parts[#parts + 1] = "class:" .. tostring(GetUnitClassId("player"))
    parts[#parts + 1] = "race:" .. tostring(GetUnitRaceId("player"))
    do
        for _, name in ipairs({ "ATTRIBUTE_HEALTH", "ATTRIBUTE_MAGICKA", "ATTRIBUTE_STAMINA" }) do
            local attribute = _G[name]
            if attribute then parts[#parts + 1] = name .. ":" .. tostring(GetAttributeSpentPoints(attribute)) end
        end
    end
    do
        local indices = { GetUnitActiveMundusStoneBuffIndices("player") }
        local stones = {}
        for i = 1, #indices do
            if type(indices[i]) == "number" and indices[i] > 0 then
                local _, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", indices[i])
                if id then stones[#stones + 1] = tostring(id) end
            end
        end
        table.sort(stones)
        parts[#parts + 1] = "mundus:" .. table.concat(stones, ",")
    end
    for _, row in ipairs(CombatCue.Bonuses.ChampionRows()) do
        parts[#parts + 1] = "cp:" .. tostring(row.id) .. ":" .. tostring(row.points)
    end
    for _, row in ipairs(CombatCue.Bonuses.ChampionPassives()) do
        parts[#parts + 1] = "cp-passive:" .. tostring(row.id) .. ":" .. tostring(row.points)
    end
    return table.concat(parts, "/")
end
function V.Snapshot(petActive, permanentPetActive)
    local pools = {
        health = pool(COMBAT_MECHANIC_FLAGS_HEALTH, STAT_HEALTH_REGEN_COMBAT),
        magicka = pool(COMBAT_MECHANIC_FLAGS_MAGICKA, STAT_MAGICKA_REGEN_COMBAT),
        stamina = pool(COMBAT_MECHANIC_FLAGS_STAMINA, STAT_STAMINA_REGEN_COMBAT),
        ultimate = pool(COMBAT_MECHANIC_FLAGS_ULTIMATE, nil),
    }
    local critMultiplier, liveCritical = 1.5, false
    if ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE then
        local _, _, percent = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
        if percent and percent >= 0 and percent <= 200 then critMultiplier, liveCritical = 1 + percent / 100, true end
    end
    local unifiedPower = STAT_WEAPON_AND_SPELL_DAMAGE and stat(STAT_WEAPON_AND_SPELL_DAMAGE)
    local unifiedPen = STAT_OFFENSIVE_PENETRATION and stat(STAT_OFFENSIVE_PENETRATION)
    -- The ESO character sheet converts the strike ratings with
    -- GetCriticalStrikeChance. Prefer those documented rating fields.
    local physicalCrit = critical(STAT_CRITICAL_STRIKE or STAT_CRITICAL_CHANCE)
    local spellCrit = critical(STAT_SPELL_CRITICAL or STAT_CRITICAL_STRIKE or STAT_CRITICAL_CHANCE)
    local stats = { maxHealth = pools.health.max, maxMagicka = pools.magicka.max, maxStamina = pools.stamina.max,
        armor = stat(STAT_ARMOR_RATING or STAT_PHYSICAL_RESIST),
        critResistance = stat(STAT_CRITICAL_RESISTANCE),
        weaponDamage = unifiedPower or stat(STAT_POWER), spellDamage = unifiedPower or stat(STAT_SPELL_POWER),
        physicalPen = unifiedPen or stat(STAT_PHYSICAL_PENETRATION), spellPen = unifiedPen or stat(STAT_SPELL_PENETRATION),
        physicalCrit = physicalCrit, spellCrit = spellCrit,
        critMultiplier = critMultiplier, healthRecovery = pools.health.regen * 2, magickaRecovery = pools.magicka.regen * 2,
        staminaRecovery = pools.stamina.regen * 2 }
    stats.armorPhysical = STAT_PHYSICAL_RESIST and stat(STAT_PHYSICAL_RESIST) or stats.armor
    stats.armorSpell = STAT_SPELL_RESIST and stat(STAT_SPELL_RESIST) or stats.armor
    stats.provenance = { maxHealth = "ESO unit power", maxMagicka = "ESO unit power", maxStamina = "ESO unit power",
        armor = (STAT_ARMOR_RATING or STAT_PHYSICAL_RESIST) and "ESO player stat" or "unknown",
        critResistance = STAT_CRITICAL_RESISTANCE and "ESO player stat" or "unknown",
        weaponDamage = (STAT_WEAPON_AND_SPELL_DAMAGE or STAT_POWER) and "ESO player stat" or "unknown",
        spellDamage = (STAT_WEAPON_AND_SPELL_DAMAGE or STAT_SPELL_POWER) and "ESO player stat" or "unknown",
        physicalPen = (STAT_OFFENSIVE_PENETRATION or STAT_PHYSICAL_PENETRATION) and "ESO player stat" or "unknown",
        spellPen = (STAT_OFFENSIVE_PENETRATION or STAT_SPELL_PENETRATION) and "ESO player stat" or "unknown",
        physicalCrit = (STAT_CRITICAL_STRIKE or STAT_CRITICAL_CHANCE) and "ESO strike rating" or "unknown",
        spellCrit = (STAT_SPELL_CRITICAL or STAT_CRITICAL_STRIKE or STAT_CRITICAL_CHANCE) and "ESO strike rating" or "unknown",
        critMultiplier = ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE
            and "ESO advanced stat or fallback" or "assumed 1.5" }
    stats.champion = CombatCue.Bonuses.Champion()
    local passives = CombatCue.Passives.Get()
    CombatCue.Passives.GlacialPresenceStats(stats)
    if passives.elderDragon and pools.health.max > 0 then
        stats.elderDragonRecoveryMax = passives.elderDragon.recovery
        stats.baselineElderDragonRecovery = passives.elderDragon.recovery * (1 - pools.health.current / pools.health.max)
    end
    stats.rapidRot = passives.rapidRot
    stats.worldInRuin, stats.amplitudeStep = passives.worldInRuin, passives.amplitudeStep
    stats.frostDamageBonus = passives.piercingCold and passives.piercingCold.frost or nil
    stats.energized = passives.energized
    stats.eyeExploitation = passives.eyeExploitation
    stats.wildAdaptation = passives.wildAdaptation
    stats.greenKeepersHide = passives.greenKeepersHide
    local graveLordUntil = CombatCue.Passives.GraveLordRemaining(GetGameTimeMilliseconds() / 1000)
    if passives.dismember then
        stats.dismemberPen = passives.dismember.penetration
        stats.dismemberBaseline = graveLordUntil > 0 and stats.dismemberPen or 0
    end
    if passives.undeathMax and pools.health.max > 0 then
        stats.undeathMax = passives.undeathMax
        stats.undeathBaseline = passives.undeathMax * (1 - pools.health.current / pools.health.max)
    end
    local masteryCritical = passives.advancedCritical
    if masteryCritical and not liveCritical then critMultiplier = critMultiplier + masteryCritical.bonus end
    stats.critMultiplier = critMultiplier
    -- The advanced stat is assumed to include slotted Fighting Finesse.
    stats.liveCritIncludesFinesse = liveCritical
    stats.critCap = 2.25 + (masteryCritical and masteryCritical.cap or 0)
    stats.masteryCritPvpAdjustment = masteryCritical and (masteryCritical.bonus - masteryCritical.pvpBonus) or 0
    local fingerprint = table.concat({ 101051, "model:" .. tostring(CombatCue.Patch51.schemaVersion),
        "abilities:" .. tostring(A.revision), "sets:" .. tostring(CombatCue.Bonuses.revision),
        stats.maxHealth, stats.maxMagicka, stats.maxStamina,
        stats.weaponDamage, stats.spellDamage, stats.physicalPen, stats.spellPen,
        stats.physicalCrit, stats.spellCrit, stats.critMultiplier, stats.armor, stats.armorPhysical, stats.armorSpell,
        stats.critResistance, stats.champion.direct or 0,
        stats.champion.periodic or 0, stats.champion.single or 0, stats.champion.area or 0,
        stats.champion.finesse or 0, stats.champion.wrathful or 0, stats.champion.rejuvenator or 0,
        stats.champion.mighty or 0, stats.champion.warMage or 0,
        stats.champion.healingDirect or 0, stats.champion.healingSingle or 0, stats.champion.healingPeriodic or 0,
        stats.champion.healingArea or 0, stats.champion.exploiter or 0, stats.champion.weaponAttacks or 0,
        stats.champion.forceOfNature or 0, stats.champion.battleMastery or 0, stats.champion.flawlessRitual or 0,
        stats.champion.blessed or 0, stats.champion.bastion or 0,
        stats.champion.painsRefuge and stats.champion.painsRefuge.per or 0,
        passives.fingerprint, V.SlotFingerprint() }, "/")
    for _, row in ipairs(CombatCue.Bonuses.ChampionRows()) do
        fingerprint = fingerprint .. "/cp:" .. tostring(row.id) .. ":" .. tostring(row.points)
    end
    for _, row in ipairs(CombatCue.Bonuses.ChampionPassives()) do
        fingerprint = fingerprint .. "/cp-passive:" .. tostring(row.id) .. ":" .. tostring(row.points)
    end
    local gear = CombatCue.Equipment.Get()
    local buildFingerprint = V.BuildFingerprint(gear, passives)
    local english = string.lower(GetCVar("language.2")) == "en"
    local active = GetActiveHotbarCategory()
    stats.deathKnell = CombatCue.Passives.SlottedDeathKnell(active)
    stats.nearDeath = CombatCue.Passives.SlottedNearDeath(active)
    local armorData = gear.bars and (gear.bars[active] or gear.bars[HOTBAR_CATEGORY_PRIMARY or 1])
    local armorBonuses = CombatCue.Passives.ArmorBonuses(armorData)
    stats.armorHealingReceived = armorBonuses.armorHealingReceived or 0
    local constitution = CombatCue.Passives.Constitution(armorData, GetGameTimeMilliseconds() / 1000)
    if not V.WeaponBar(active) then
        -- Transformation bars use live stats. Weapon-bar deltas and set triggers
        -- cannot be assigned reliably to the special category.
        stats.livePowerBaseline = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
            + math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
        stats.liveWeaponPowerBaseline = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
        return { pools = pools, stats = stats, petActive = petActive, permanentPetActive = permanentPetActive, constitution = constitution, graveLordUntil = graveLordUntil,
            statsByBar = { [active] = CombatCue.State.Copy(stats) },
            ledger = CombatCue.Build.Ledger(gear, english), specialBar = true, buildFingerprint = buildFingerprint,
            fingerprint = fingerprint .. "/special:" .. tostring(active) .. "/" .. gear.fingerprint }
    end
    local bars, ledger = CombatCue.Build.PerBar(stats, active, gear, english, petActive, permanentPetActive)
    for bar, barStats in pairs(bars) do
        barStats.deathKnell = CombatCue.Passives.SlottedDeathKnell(bar)
        barStats.nearDeath = CombatCue.Passives.SlottedNearDeath(bar)
        barStats.staffBonus = CombatCue.Passives.WeaponBonuses(gear, bar)
        barStats.conditionalSets = CombatCue.Build.ConditionalSets(gear, bar, english)
    end
    local activeStats = bars[active] or {}
    for _, key in ipairs({ "staffBonus", "conditionalSets", "bloodthirsty", "bloodthirstyThreshold",
        "statusChanceBonus", "statusDamageBonus", "mendingMax", "flankingCrit", "livePowerBaseline", "liveWeaponPowerBaseline", "decisiveChance", "stormVoicePerUltimate",
        "fanBurningChance", "fanBurningDamage" }) do stats[key] = activeStats[key] end
    return { pools = pools, stats = stats, statsByBar = bars, ledger = ledger, petActive = petActive, permanentPetActive = permanentPetActive, constitution = constitution, graveLordUntil = graveLordUntil,
        buildFingerprint = buildFingerprint,
        fingerprint = fingerprint .. "/" .. gear.fingerprint }
end
function V.StatLines(snapshot, bar)
    local stats = bar == "live" and snapshot.stats or snapshot.statsByBar and snapshot.statsByBar[bar]
    if not stats then return { "Stat data unavailable for this bar." } end
    local lines = { bar == "live" and "Live ESO statistics" or "Estimated bar statistics" }
    for _, key in ipairs({ "weaponDamage", "spellDamage", "physicalPen", "spellPen", "physicalCrit", "spellCrit",
        "critMultiplier", "armor", "maxHealth", "maxMagicka", "maxStamina", "magickaRecovery", "staminaRecovery",
        "bloodthirsty", "statusChanceBonus", "statusDamageBonus" }) do
        local origin = stats.provenance and stats.provenance[key] or (bar == "live" and "ESO API or fallback" or "live baseline")
        lines[#lines + 1] = key .. " = " .. tostring(stats[key] or "unknown") .. " · " .. origin
    end
    return lines
end
function V.EffectFingerprint(effects)
    local parts = {}
    for id, effect in pairs(effects and effects.ids or {}) do
        if type(id) == "number" and id > 0 then
            parts[#parts + 1] = tostring(id) .. ":" .. tostring(effect.stacks or 1)
        end
    end
    table.sort(parts)
    return table.concat(parts, ",")
end
function V.ContextFingerprint(target, targetEffects, playerEffects)
    local parts = { tostring(target.kind or "?"), tostring(target.armor or "unknown"), tostring(target.critResistance or "unknown"),
        tostring(math.floor((target.health or 1) * 10)) }
    parts[#parts + 1] = "typed-armor=" .. tostring(target.armorPhysical or "unknown") .. "/" .. tostring(target.armorSpell or "unknown")
    parts[#parts + 1] = "shield-evidence=" .. tostring(math.floor((target.shieldEvidenceFor or 0) * 10))
    for _, name in ipairs({ "major breach", "minor breach", "major vulnerability", "minor vulnerability", "off balance" }) do
        if targetEffects and targetEffects.names and targetEffects.names[name] then parts[#parts + 1] = name end
    end
    parts[#parts + 1] = "target-effects=" .. V.EffectFingerprint(targetEffects)
    parts[#parts + 1] = "player-effects=" .. V.EffectFingerprint(playerEffects)
    return table.concat(parts, ":")
end
-- Empty slots can return an empty string, which is truthy in Lua.
function V.SlotName(slot, category, fallback)
    local name = GetSlotName(slot, category)
    if name == "" then return fallback end
    return name
end
function V.Identity(slot, category, id)
    local slotType = GetSlotType(slot, category)
    if type(slotType) ~= "number" then V.scribingStatus = "Invalid slot type"; return nil end
    if slotType ~= ACTION_TYPE_CRAFTED_ABILITY then return tostring(id), nil end
    local crafted = GetSlotBoundId(slot, category)
    if type(crafted) ~= "number" or crafted <= 0 then
        V.scribingStatus = "Invalid crafted slot"; return nil
    end
    local ok, p, s, t = pcall(GetCraftedAbilityActiveScriptIds, crafted)
    local function valid(value) return type(value) == "number" and value >= 0 and value < math.huge end
    if not ok or not valid(p) or not valid(s) or not valid(t) then
        V.scribingStatus = "Invalid active script data"; return nil
    end
    return table.concat({ id, p, s, t }, ":"), { crafted, p, s, t }
end
local function activeScriptsMatch(scripts, id)
    local ok, p, s, t = pcall(GetCraftedAbilityActiveScriptIds, scripts[1])
    local got, ability = pcall(GetAbilityIdForCraftedAbilityId, scripts[1])
    return ok and got and p == scripts[2] and s == scripts[3] and t == scripts[4] and ability == id
end
local function overrideMatches(id, p, s, t)
    local ok, a, b, c, d = pcall(GetCraftedAbilityScriptSelectionOverride)
    if not ok then return false end
    if not id or id == 0 then return a == nil or a == 0 end
    return a == id and b == p and c == s and d == t
end
local function restoreOverride(id, p, s, t)
    local ok = pcall(ResetCraftedAbilityScriptSelectionOverride)
    if id and id > 0 then
        local putBack = pcall(SetCraftedAbilityScriptSelectionOverride, id, p, s, t)
        ok = ok and putBack
    end
    return ok and overrideMatches(id, p, s, t)
end
local function withScripts(scripts, fn, ...)
    if not scripts then return fn(...) end
    local id = select(1, ...)
    local got, oldId, p, s, t = pcall(GetCraftedAbilityScriptSelectionOverride)
    if not got or (oldId ~= nil and (type(oldId) ~= "number" or oldId < 0 or oldId ~= oldId))
        or (type(oldId) == "number" and oldId > 0
            and (type(p) ~= "number" or type(s) ~= "number" or type(t) ~= "number")) then
        V.scribingStatus = "Cannot read script override"; return nil
    end
    -- Slotted scripts already match in normal play. Avoid touching the
    -- selection override when the live tooltip can be read directly.
    if (not oldId or oldId == 0) and activeScriptsMatch(scripts, id) then
        local ok, first, second = pcall(fn, ...)
        V.scribingStatus = ok and "Active combination" or "Script tooltip query failed"
        if ok then return first, second end
        return nil
    end
    local setOk = pcall(SetCraftedAbilityScriptSelectionOverride, scripts[1], scripts[2], scripts[3], scripts[4])
    if not setOk or not overrideMatches(scripts[1], scripts[2], scripts[3], scripts[4]) then
        local restored = restoreOverride(oldId, p, s, t)
        V.scribingStatus = restored and "Script override failed" or "Script override restoration failed"
        return nil
    end
    local representative = id
    local representativeOk, value = pcall(GetCraftedAbilityRepresentativeAbilityId, scripts[1], "player")
    if representativeOk and type(value) == "number" and value > 0 then representative = value end
    local unit = select(3, ...)
    local ok, first, second = pcall(fn, representative or id, nil, unit or "player")
    local restored = restoreOverride(oldId, p, s, t)
    V.scribingStatus = not restored and "Script override restoration failed" or
        (ok and "Script selection restored" or "Script tooltip query failed")
    if ok and restored then return first, second end
end
function V.Description(id, scripts)
    return withScripts(scripts, GetAbilityDescription, id, nil, "player") or ""
end
function V.BlastbonesSummon()
    local id = 117690
    do
        local skillType, line, index = GetSpecificSkillAbilityKeysByAbilityId(id)
        if skillType and line and index then
            local _, _, _, _, _, purchased = GetSkillAbilityInfo(skillType, line, index)
            local current = purchased and GetSkillAbilityId(skillType, line, index, false)
            if current and CombatCue.Patch51.Family(current) == "blastbones" then id = current end
        end
    end
    return CombatCue.Patch51.BlastbonesSummon(id, V.Description(id))
end
function V.Definition(id, key, scripts, info)
    if not key then return nil end
    local channeled, ms = false, 0
    channeled, ms = withScripts(scripts, GetAbilityCastInfo, id, nil, "player")
    local english = string.lower(GetCVar("language.2")) == "en"
    local description = english and V.Description(id, scripts) or ""
    if CombatCue.Patch51.Family(id) == "wall" then
        local duration = withScripts(scripts, GetAbilityDuration, id, nil, "player")
        if duration and duration > 0 then info.duration = duration / 1000 end
    end
    return A.Resolve(id, key, info, description, (ms or 0) / 1000, channeled, english, scripts ~= nil)
end
function V.Costs(slot, category, id, ultimate, rules)
    return prices(slot, category, id, ultimate, rules, true)
end
-- Observe manual slot uses. Unknown cost data discards the armed estimate
-- because the cast may already have consumed it.
function V.ObserveContingencyCast(slot, category, id, now)
    if A.IsContingency(id) then
        V.contingency = nil
        local identity, scripts = V.Identity(slot, category, id)
        local model
        if identity and scripts then
            model = V.Definition(id, identity, scripts, { kind = "spammable" })
        end
        V.contingency = A.ObserveContingency(V.contingency, id, model, nil, now)
    elseif V.contingency then
        local ultimate = IsAbilityUltimate(id)
        local previous = V.contingency
        V.contingency = nil
        local costs = V.Costs(slot, category, id, ultimate, {})
        V.contingency = A.ObserveContingency(previous, id, nil, costs, now)
    end
end
local types = { physical = DAMAGE_TYPE_PHYSICAL, poison = DAMAGE_TYPE_POISON, disease = DAMAGE_TYPE_DISEASE,
    bleed = DAMAGE_TYPE_BLEED, fire = DAMAGE_TYPE_FIRE, cold = DAMAGE_TYPE_COLD,
    shock = DAMAGE_TYPE_SHOCK, magic = DAMAGE_TYPE_MAGIC }
function V.DamageTypeId(name) return types[name] end
function V.DamageTypeName(id)
    if not id then return nil end
    for name, value in pairs(types) do if value == id then return name end end
end

-- Describe why the predictor did or did not supply the current decision.
function V.ForecastStatus(predictive, compatible, pvpAllowed, failure, prediction, decision)
    if not predictive then return "disabled", "predictive-disabled" end
    if not compatible then return "rejected", "client-incompatible" end
    if not pvpAllowed then return "rejected", "pvp-policy" end
    if failure then return "failed", failure end
    if not prediction then return "pending", "awaiting-search" end
    if decision and decision.source == "forecast" then
        return prediction.truncated and "partial" or "active", nil
    end
    if decision and decision.source == "idle" then return "idle", "no-modeled-gain" end
    if prediction.fallback then return "fallback", prediction.fallbackCode or "decision-override" end
    if not prediction.first then return "fallback", "no-first-action" end
    return "fallback", "rules-selected"
end

-- A failed live snapshot leaves the rule-based advisor available for this tick.
function V.TrySnapshot(...)
    local ok, snapshot = pcall(V.Snapshot, ...)
    if not ok then return nil, "snapshot-error", tostring(snapshot) end
    if type(snapshot) ~= "table" then return nil, "snapshot-error", "Snapshot returned no data" end
    if type(snapshot.fingerprint) ~= "string" or type(snapshot.stats) ~= "table"
        or type(snapshot.pools) ~= "table" then
        return nil, "invalid-snapshot", "Snapshot is missing its fingerprint, stats or resource pools"
    end
    return snapshot
end
