-- Purchased passives and ability lines are read independently of the base class.
-- Static bonuses are already present in the live stat baseline.
CombatCuePassives = {}
local P, cache = CombatCuePassives, nil
local cutthroatObserved = {}
local veilObserved = { readyAt = 0, marks = {} }
local constitutionAt
local racialAt = {}
local rechargeCastUntil
local burningObservation, graveLordUntil
local landslideObservation
local combustionAt
local peakAt
local mountainAt
local implacableAt
local fateRealignedAt
local castUltimateAt = {}
local natureGiftAt, bountifulHarvestAt
local circumventedAt
local corpseConsumptionAt
local devoutGuardianAt
local inkScribeProgress = 0
function P.ResetCutthroat()
    cutthroatObserved = {}
end
function P.ObserveCutthroat(id, kind, now)
    if not P.Get().cutthroat or not CombatCueState.Finite(id) or id <= 0
        or (kind ~= "npc" and kind ~= "player") or not CombatCueState.Finite(now) then return end
    local rule = P.Get().cutthroat
    local count, oldest, oldestTime = 0, nil, math.huge
    for key, expires in pairs(cutthroatObserved) do
        if expires <= now then cutthroatObserved[key] = nil
        else
            count = count + 1
            if expires < oldestTime then oldest, oldestTime = key, expires end
        end
    end
    if not cutthroatObserved[id] and count >= 16 and oldest then cutthroatObserved[oldest] = nil end
    cutthroatObserved[id] = now + (kind == "npc" and rule.monsterDuration or rule.duration)
end
function P.RestoreCutthroat(snapshot, id, now)
    local expires = cutthroatObserved[id]
    if not snapshot.cutthroat or not expires or expires <= now or snapshot.effects["cutthroat's-focus"] then return end
    local effect = CombatCueEffects.NamedDebuff("cutthroat's focus", expires - now)
    if effect then effect.expires = expires - now; snapshot.effects[effect.key] = effect end
end
function P.CutthroatRule(id, description)
    if id ~= 263606 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local dodge = tonumber(text:match("dodge attacks for%s+([%d%.]+)%s+seconds"))
    local bonus, duration, monster = text:match("increasing their damage taken by%s+(%d+)%% for%s+(%d+)%s+seconds, increasing to%s+(%d+)%s+seconds")
    bonus, duration, monster = tonumber(bonus), tonumber(duration), tonumber(monster)
    if not text:find("activating a nightblade ability while bracing", 1, true)
        or not text:find("whenever you dodge an attack", 1, true)
        or dodge ~= 0.3 or bonus ~= 5 or duration ~= 5 or monster ~= 20 then return nil end
    return { dodge = dodge, bonus = bonus / 100, duration = duration, monsterDuration = monster }
end
function P.ConfigureCutthroat(snapshot, rule)
    if rule then snapshot.cutthroat = { rule = rule, dodgeUntil = 0 } end
end
-- Bracing must be manually funded at the cast boundary. Automatic block and
-- an exhausted plan cannot activate this dodge window.
function P.CutthroatCast(state, action)
    local plan, mitigation = state.cutthroat, CombatCueMitigation
    if not plan or action.class ~= "nightblade" or not state.manualBlock
        or mitigation.AutoBlockWindow(state, state.t, state.t + 0.0001) > 0
        or mitigation.BlockWindow(state, state.t, state.t + 0.0001) <= 0 then return end
    plan.dodgeUntil = math.max(plan.dodgeUntil, state.t + plan.rule.dodge)
    local target, incoming = state.target, state.incoming
    local rate = incoming and incoming.directTargetRate or 0
    if not target or target.noTarget or rate <= 0 then return end
    local duration = target.kind == "npc" and plan.rule.monsterDuration or plan.rule.duration
    local chance = 1 - math.exp(-rate * plan.rule.dodge)
    local effects, key = state.effects, "cutthroat's-focus"
    local prior = effects[key]
    if prior and prior.expires > state.t then
        CombatCueEffects.TriggeredDebuff(effects, "cutthroat's focus", prior.expires - state.t, 1, state.t)
        effects[key] = nil
    end
    CombatCueEffects.TriggeredDebuff(effects, "cutthroat's focus", duration, chance, state.t)
end

function P.VeilRule(id, description)
    if id ~= 263554 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local threshold = tonumber(text:match("directly healing a target below%s+(%d+)%% health"))
    local duration = tonumber(text:match("within%s+(%d+)%s+seconds"))
    local cooldown = text:find("up to once every second", 1, true) and 1 or tonumber(text:match("can occur once every%s+(%d+)%s+second"))
    local bonus = tonumber(text:match("duration of major vulnerability you apply by%s+(%d+)%%"))
    if not text:find("while you are in combat", 1, true) or not text:find("corpse consuming ability against them", 1, true)
        or threshold ~= 66 or duration ~= 10 or cooldown ~= 1 or bonus ~= 50 then return nil end
    return { threshold = threshold / 100, duration = duration, cooldown = cooldown, bonus = bonus / 100 }
end
function P.ConfigureVeil(snapshot, rule)
    if rule then snapshot.veil = { rule = rule, readyAt = 0, marks = {} } end
end
-- Only direct, effective healing can mark a living recipient. Group indices
-- identify recipients within this forecast and are never persisted.
function P.VeilHeal(state, component, index, fraction, effective)
    local plan = state.veil
    if not plan or not state.inCombat or component.isProc or component.periodicHeal or component.channelHit
        or not effective or effective <= 0 or not index or fraction > plan.rule.threshold
        or state.t + 0.00001 < plan.readyAt then return end
    plan.marks[index] = state.t + plan.rule.duration
    plan.readyAt = state.t + plan.rule.cooldown
end
function P.VeilConsumeNearby(state, at, radius)
    local plan = state.veil
    if not plan then return false end
    local selected, nearest
    for index, expires in pairs(plan.marks) do
        if expires <= at then
            plan.marks[index] = nil
        else
            local distance, alive
            if index == -1 then
                local health = state.pools.health
                distance, alive = 0, health and health.current > 0 and not state.dead
            else
                for _, ally in ipairs(state.groupPools or {}) do
                    if ally.index == index then
                        distance, alive = ally.distanceMeters, ally.current > 0 and not ally.projectedDead
                        break
                    end
                end
            end
            if alive and CombatCueState.Finite(distance) and distance <= radius
                and (not nearest or distance < nearest or (distance == nearest and index < selected)) then
                selected, nearest = index, distance
            end
        end
    end
    if selected == nil then return false end
    plan.marks[selected] = nil
    return true
end
function P.ResetVeil()
    veilObserved = { readyAt = 0, marks = {} }
end
-- The combat event is delivered after healing. Reconstruct the prior Health
-- from the observed effective heal and retain identities across forecasts.
function P.ObserveVeil(index, identity, current, maximum, amount, now)
    local rule = P.Get().veil
    local finite = CombatCueState.Finite
    if not rule or not finite(index) or index % 1 ~= 0 or (index ~= -1 and (index < 1 or index > 12))
        or type(identity) ~= "string" or identity == "" or not finite(current) or not finite(maximum)
        or maximum <= 0 or not finite(amount) or amount <= 0 or not finite(now)
        or math.max(0, current - amount) / maximum > rule.threshold or now < veilObserved.readyAt then return end
    veilObserved.marks[index] = { identity = identity, expires = now + rule.duration }
    veilObserved.readyAt = now + rule.cooldown
end
function P.RestoreVeil(snapshot, rule, now, identities)
    P.ConfigureVeil(snapshot, rule)
    if not snapshot.veil or not CombatCueState.Finite(now) then return end
    snapshot.veil.readyAt = math.max(0, veilObserved.readyAt - now)
    for index, mark in pairs(veilObserved.marks) do
        if mark.expires > now and identities and identities[index] == mark.identity then
            snapshot.veil.marks[index] = mark.expires - now
        else
            veilObserved.marks[index] = nil
        end
    end
end
function P.ObserveVeilHarvest(now, group, identities)
    local snapshot = { pools = { health = { current = 1 } }, groupPools = group }
    P.RestoreVeil(snapshot, P.Get().veil, now, identities)
    if not snapshot.veil or not P.VeilConsumeNearby(snapshot, 0, 12) then return end
    for index in pairs(veilObserved.marks) do
        if not snapshot.veil.marks[index] then veilObserved.marks[index] = nil end
    end
end
function P.VeilDuration(state, name, duration)
    local plan = state.veil
    if plan and name == "major vulnerability" and CombatCueState.Finite(duration) and duration > 0 then
        return math.min(60, duration * (1 + plan.rule.bonus))
    end
    return duration
end

function P.MalevolentRule(id, description)
    if id ~= 263465 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local duration = tonumber(text:match("death's touch for%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("can occur once every%s+([%d%.]+)%s+seconds"))
    if not text:find("upgrades rank 2 of corpse consumption", 1, true)
        or not text:find("consuming or replacing this effect", 1, true)
        or not text:find("rank 2 of death gleaning", 1, true) or duration ~= 6 or cooldown ~= 2 then return nil end
    return { duration = duration, cooldown = cooldown }
end
function P.ConfigureMalevolent(snapshot, rule, corpse, gleaning, visible)
    if not rule or not corpse or corpse.id ~= 116285 or corpse.amount ~= 10 then return end
    local plan = { rule = rule, readyAt = 0, markUntil = 0, ultimate = 5,
        glean = gleaning and gleaning.amount == 666 and gleaning.distance or nil }
    if visible and visible.mine == true and CombatCueState.Finite(visible.remaining)
        and visible.remaining > 0 and visible.remaining <= rule.duration then
        plan.markUntil = visible.remaining
        plan.readyAt = math.max(0, rule.cooldown - (rule.duration - visible.remaining))
    end
    snapshot.malevolent = plan
end
local function malevolentTarget(state, at)
    return state.target and state.target.kind == "npc" and not state.target.noTarget
        and not CombatCueLifetime.Expired(state.target, at, state.targetDamage)
end
function P.MalevolentOnCorpse(state, at)
    local plan = state.malevolent
    if not plan or at + 0.00001 < plan.readyAt or not malevolentTarget(state, at) then return nil end
    local reward = plan.markUntil > at and { ultimate = plan.ultimate, glean = plan.glean } or nil
    plan.markUntil, plan.readyAt = at + plan.rule.duration, at + plan.rule.cooldown
    return reward
end
function P.MalevolentConsume(state, at)
    local plan = state.malevolent
    if not plan or plan.markUntil <= at or not malevolentTarget(state, at) then return nil end
    plan.markUntil = 0
    return { ultimate = plan.ultimate, glean = plan.glean }
end
function P.SteadfastRule(id, description)
    if id ~= 263589 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local block = tonumber(text:match("amount of damage you can block by%s+([%d%.]+)%% while stationary"))
    if not text:find("sacred ground now activates and refreshes itself while bracing", 1, true) or block ~= 20 then return nil end
    return { block = block / 100 }
end
function P.ConfigureSteadfast(snapshot, rule, ground)
    if rule then snapshot.steadfast = { rule = rule, ground = ground } end
end
-- Bracing is a declared, funded manual block. Automatic shields do not activate
-- Sacred Ground. Its normal linger continues after the last funded interval.
function P.AdvanceSteadfast(state, from, to)
    local plan = state.steadfast
    if not plan or not plan.ground or not state.manualBlock then return end
    local mitigation = CombatCueMitigation
    local ending = math.max(from + 0.00001, to)
    if mitigation.AutoBlockWindow(state, from, ending) > 0 then return end
    local held = mitigation.BlockWindow(state, from, ending)
    if held <= 0 then return end
    local ground = plan.ground
    local expires = from + held + ground.linger
    local mending = CombatCueEffects.NamedBuff("minor mending", ground.linger)
    mending.key, mending.expires, mending.healingDoneBonus = "passive:steadfast:mending", expires, ground.healing
    local old = state.effects[mending.key]
    if not old or old.expires < expires then state.effects[mending.key] = mending end
    local key = "passive:steadfast:ground"
    old = state.effects[key]
    if not old or old.expires < expires then state.effects[key] = { expires = expires, sacredGroundBlock = ground.block } end
end
function P.EruditeRule(id, description)
    if id ~= 263412 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local duration = tonumber(text:match("major vitality to you and your group for%s+([%d%.]+)%s+seconds"))
    local ultimate = tonumber(text:match("gain%s+(%d+)%s+ultimate for every crux"))
    local cooldown = tonumber(text:match("can occur once every%s+([%d%.]+)%s+seconds"))
    if not text:find("upgrades fatewoven armor", 1, true) or not text:find("minor cowardice on your attacker", 1, true)
        or duration ~= 4 or ultimate ~= 1 or cooldown ~= 2 then return nil end
    return { duration = duration, ultimate = ultimate, cooldown = cooldown }
end
function P.ConfigureErudite(snapshot, rule)
    if rule then snapshot.erudite = { rule = rule, readyAt = 0 } end
end
-- Called only by a witnessed or projected Fatewoven Armor damage reaction.
function P.EruditeTrigger(state, at)
    local plan = state.erudite
    if not plan or at + 0.00001 < plan.readyAt then return nil end
    plan.readyAt = at + plan.rule.cooldown
    return plan.rule, CombatCueMechanics.Count(state.stacks, "name:crux", at) * plan.rule.ultimate
end
function P.WildfireRule(id, description)
    if id ~= 259224 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("when your dragonknight damage over time effects end", 1, true) then return nil end
    local duration = tonumber(text:match("damage over%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("stacks up to%s+(%d+)%s+times"))
    local bonus = tonumber(text:match("increases in damage%s+([%d%.]+)%% per stack"))
    local hits = CombatCueDefinitions.Hits(description)
    if duration ~= 12 or cap ~= 12 or bonus ~= 25 or not hits or #hits ~= 1
        or hits[1].damageType ~= "fire" or hits[1].amount <= 0 then return nil end
    return { amount = hits[1].amount, duration = duration, cap = cap, bonus = bonus / 100, interval = 2 }
end
function P.WildfireSource(id)
    if type(id) ~= "number" or not CombatCuePatch51 then return false end
    local family = CombatCuePatch51.Family(id)
    local base = id % 10000000
    return family == "searing" or family == "dragonfire" or CombatCuePatch51.IsShatterspike(id)
        or base == 20252 or base == 32114 or base == 32119 or base == 32123
end
function P.ConfigureWildfire(snapshot, rule, visible)
    if not rule then return end
    snapshot.wildfire = { rule = rule }
    if not visible or visible.mine ~= true or not CombatCueState.Finite(visible.remaining)
        or visible.remaining <= 0 or visible.remaining > rule.duration then return end
    local count = math.max(1, math.min(rule.cap, math.floor(visible.stacks or 1)))
    snapshot.effects = snapshot.effects or {}
    local elapsed = rule.duration - visible.remaining
    snapshot.effects["passive:wildfire:dot"] = { expires = visible.remaining,
        nextTick = rule.interval - elapsed % rule.interval, interval = rule.interval, stackCount = 1 + (count - 1) * rule.bonus,
        wildfireStacks = count, component = { kind = "direct", damageClass = "periodic", damageType = "fire",
            amount = rule.amount / (rule.duration / rule.interval), isProc = true, procSource = "passive",
            barScaling = true, statusEligible = true }, sourceId = "passive:wildfire" }
end
function P.ScheduleWildfire(state, key, restored)
    local effect = state.effects and state.effects[key]
    if not state.wildfire or not effect or not effect.component or not effect.component.skillDot
        or not P.WildfireSource(effect.sourceId) or effect.expires <= state.t then return end
    for i = #state.pending, 1, -1 do
        local event = state.pending[i]
        if event.component.kind == "wildfireTrigger" and event.component.effectKey == key then table.remove(state.pending, i) end
    end
    effect.wildfireSource, effect.wildfireHit = true, restored == true
    state.pending[#state.pending + 1] = { time = effect.expires, component = { kind = "wildfireTrigger",
        effectKey = key, expires = effect.expires, sourceId = effect.sourceId } }
end
function P.AddWildfire(state, rule, source)
    if not rule or not state.target or CombatCueLifetime.Expired(state.target, state.t, state.targetDamage) then return end
    local key = "passive:wildfire:dot"
    local old = state.effects[key]
    local active = old and old.expires > state.t
    local count = math.min(rule.cap, (active and old.wildfireStacks or 0) + 1)
    state.effects[key] = { expires = state.t + rule.duration,
        nextTick = active and old.nextTick and old.nextTick > state.t and old.nextTick or state.t + rule.interval,
        interval = rule.interval, stackCount = 1 + (count - 1) * rule.bonus, wildfireStacks = count,
        component = { kind = "direct", damageClass = "periodic", damageType = "fire",
            amount = rule.amount / (rule.duration / rule.interval), isProc = true, procSource = source or "passive",
            barScaling = true, statusEligible = true }, sourceId = key, projected = true }
end
function P.ResolveWildfire(state, event)
    local effect = state.effects[event.effectKey]
    if not state.wildfire or not effect or not effect.wildfireSource or not effect.wildfireHit
        or effect.sourceId ~= event.sourceId or math.abs(effect.expires - event.expires) > 0.00001 then return end
    if effect.pyrebrand then
        local key = "set:pyrebrand:wildfire"
        local proc = state.procs and state.procs["set:pyrebrand"]
        if not proc or not proc.pyrebrandRule or state.t < (state.procCooldowns[key] or 0) then return end
        state.procCooldowns[key] = state.t + proc.pyrebrandRule.cooldown
    end
    P.AddWildfire(state, state.wildfire.rule, "passive")
end
function P.ResoluteDefenseRule(id, description)
    if id ~= 263220 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("each second you remain bracing", 1, true)
        or not text:find("once every block cost", 1, true) then return nil end
    local per = tonumber(text:match("damage you block by%s+([%d%.]+)%%"))
    local cap = tonumber(text:match("up to%s+(%d+)%s+times"))
    local chance, stamina = text:match("([%d%.]+)%% chance to restore%s+([%d,]+)%s+stamina")
    stamina = stamina and tonumber((stamina:gsub(",", "")))
    if per ~= 6 or cap ~= 5 or tonumber(chance) ~= 20 or stamina ~= 500 then return nil end
    return { perSecond = per / 100, cap = cap, chance = tonumber(chance) / 100, stamina = stamina }
end
function P.ConfigureResoluteDefense(snapshot, rule)
    if rule then snapshot.resoluteDefense = { rule = rule, held = 0 } end
end
function P.ResetInkScribe() inkScribeProgress = 0 end
function P.ObserveInkScribe(hit, overflow, inCombat)
    local rule = P.Get().inkScribe
    if not rule or not inCombat or not CombatCueState.Finite(hit) or hit < 0 then return end
    if not CombatCueState.Finite(overflow) or overflow < 0 then overflow = 0 end
    local amount = math.min(10000000, hit + overflow)
    inkScribeProgress = (inkScribeProgress + amount) % rule.threshold
end
function P.ConfigureInkScribe(snapshot, rule)
    if rule then snapshot.inkScribe = { rule = rule, progress = inkScribeProgress } end
end
function P.InkScribeRule(id, description)
    if id ~= 263416 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("while in combat, when you heal or overheal a total of", 1, true)
        or not text:find("generate a crux", 1, true) or not text:find("you and your group members major force", 1, true) then return nil end
    local raw = text:match("total of%s+([%d,]+)%s+health")
    local threshold = raw and tonumber((raw:gsub(",", "")))
    local duration = tonumber(text:match("major force for%s+([%d%.]+)%s+seconds"))
    if threshold ~= 100000 or duration ~= 10 then return nil end
    return { threshold = threshold, duration = duration }
end
function P.ResetBurning() burningObservation = nil end
function P.ResetObservations()
    rechargeCastUntil = nil
    P.ResetCutthroat()
    P.ResetVeil()
    constitutionAt, racialAt, burningObservation, graveLordUntil, landslideObservation, combustionAt, peakAt, mountainAt = nil, {}, nil, nil, nil, nil, nil, nil
    implacableAt, fateRealignedAt, inkScribeProgress = nil, nil, 0
    castUltimateAt = {}
    natureGiftAt, bountifulHarvestAt, circumventedAt, corpseConsumptionAt, devoutGuardianAt = nil, nil, nil, nil, nil
end
function P.MountainGiantRule(id, description, lineId)
    if (id ~= 29475 and id ~= 45009) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("dealing damage with a fully%-charged heavy attack also applies off balance") then return nil end
    local amount = tonumber(text:match("restores%s+(%d+)%s+stamina"))
    local cooldown = tonumber(text:match("stamina restore can occur once every%s+([%d%.]+)%s+seconds"))
    if id == 45009 and (not amount or amount <= 0 or amount > 5000 or not cooldown or cooldown < 0.1 or cooldown > 10) then return nil end
    if id == 29475 then amount, cooldown = 0, 0 end
    return { lineId = lineId, amount = amount or 0, cooldown = cooldown or 0 }
end
function P.DragonknightStaticRule(id, description)
    local stat, pattern, percent
    if id == 29451 or id == 45029 then
        stat, pattern, percent = "healingTaken", "increases your healing taken by%s+([%d%.]+)%%", true
    elseif id == 29468 or id == 44996 then
        stat, pattern = "armor", "increases your armor by%s+([%d,]+)"
    else return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local raw = text:match(pattern)
    local value = raw and tonumber((raw:gsub(",", "")))
    if not value or value <= 0 or value > (percent and 100 or 10000) then return nil end
    return { sourceId = id, stat = stat, value = percent and value / 100 or value }
end
function P.ObserveMountainGiant(name, now)
    if string.lower(name or "") == "mountain giant" and CombatCueState.Finite(now) and P.Get().mountainGiant then
        mountainAt = now
    end
end
function P.HasSlottedLine(lineId, bar)
    if not lineId or not GetSlotBoundId or not GetSlotType or not GetSpecificSkillAbilityKeysByAbilityId
        or not GetSkillLineId or not ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or not ACTION_BAR_ULTIMATE_SLOT_INDEX then return false end
    for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
        local id = GetSlotBoundId(slot, bar)
        if id and id > 0 and GetSlotType(slot, bar) ~= ACTION_TYPE_CRAFTED_ABILITY then
            local kind, line = GetSpecificSkillAbilityKeysByAbilityId(id)
            if kind and line and GetSkillLineId(kind, line) == lineId then return true end
        end
    end
    return false
end
function P.BlessingRule(id, description, lineId)
    if (id ~= 29473 and id ~= 45001) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("earthen heart ability in combat you generate%s+(%d+)%s+ultimate"))
    local cooldown = tonumber(text:match("this effect can occur once every%s+(%d+)%s+seconds"))
    local critical = tonumber(text:match("increases your critical damage by%s+(%d+)%%"))
    if not amount or amount < 1 or amount > 10 or not cooldown or cooldown < 1 or cooldown > 30
        or not critical or critical < 1 or critical > 30 then return nil end
    return { lineId = lineId, amount = amount, cooldown = cooldown, critical = critical / 100 }
end
local castUltimateNames = {
    [45216] = "prism", [31744] = "prism",
    [45145] = "transfer", [36587] = "transfer",
    [86063] = "savage beast", [86062] = "savage beast",
}
function P.CastUltimateRule(id, description, lineId)
    local name = castUltimateNames[id]
    if not name or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("casting .- ability while.-in combat generates%s+(%d+)%s+ultimate"))
    local cooldown = tonumber(text:match("this effect can occur once every%s+([%d%.]+)%s+seconds"))
    if not amount or amount < 1 or amount > 10 or not cooldown or cooldown < 1 or cooldown > 30 then return nil end
    return { id = id, name = name, lineId = lineId, amount = amount, cooldown = cooldown }
end
function P.ShareTheSpoilsRule(id, description)
    if id ~= 263607 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("upgrades rank 2 of transfer", 1, true)
        or not text:find("doubles the ultimate you gain", 1, true) then return nil end
    local resources, ultimate = text:match("group members%s+(%d+)%s+magicka and stamina,%s+(%d+)%s+ultimate")
    if tonumber(resources) ~= 250 or tonumber(ultimate) ~= 2 then return nil end
    return { resources = 250, ultimate = 2 }
end
function P.ApplyShareTheSpoils(state, rule)
    for _, ally in ipairs(state.groupPools or {}) do
        if not ally.projectedDead and ally.current > 0 then
            for _, pool in ipairs({ "magicka", "stamina", "ultimate" }) do
                local amount = pool == "ultimate" and rule.ultimate or rule.resources
                local observed = ally[pool]
                if observed and observed.current and observed.max then
                    amount = math.min(amount, math.max(0, observed.max - observed.current))
                    observed.current = observed.current + amount
                end
                local field = "projected" .. pool:sub(1, 1):upper() .. pool:sub(2)
                ally[field] = (ally[field] or 0) + amount
                local contribution = "group" .. pool:sub(1, 1):upper() .. pool:sub(2)
                state.contributions[contribution] = (state.contributions[contribution] or 0) + amount
                if pool == "ultimate" then state.utility = (state.utility or 0) + amount * (state.groupUltimateValue or 0) end
            end
        end
    end
end
function P.ObserveCastUltimate(name, now)
    local key = string.lower(name or "")
    if not CombatCueState.Finite(now) then return end
    for _, rule in ipairs(P.Get().castUltimate or {}) do
        if rule.name == key then castUltimateAt[key] = now; return end
    end
end
function P.ObservePeak(name, now)
    if string.lower(name or "") == "blessing at the peak" and CombatCueState.Finite(now) and P.Get().blessing then
        peakAt = now
    end
end
-- Update 51 returns both resources on a Burning application. Read the
-- purchased rank's tooltip so a subclassed Ardent Flame line works too.
function P.CombustionRule(id, description)
    if id ~= 29424 and id ~= 45011 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("when you apply burning.-restore%s+([%d]+)%s+magicka and stamina"))
    local cooldown = tonumber(text:match("this effect can occur once every%s+([%d%.]+)%s+second"))
    if not amount or amount <= 0 or amount > 2000 or not cooldown or cooldown < 1 or cooldown > 10 then return nil end
    return { amount = amount, cooldown = cooldown }
end
function P.FanTheFlamesRule(id, description)
    if id ~= 29439 and id ~= 45023 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("number of dragonknight abilities slotted", 1, true) then return nil end
    local chance, damage = text:match("chances of applying the burning status effect by%s+([%d%.]+)%% and its damage done by%s+([%d%.]+)%%")
    chance, damage = tonumber(chance), tonumber(damage)
    local expectedChance, expectedDamage, chancePer, damagePer = 25, 12, 5, 2
    if id == 45023 then expectedChance, expectedDamage, chancePer, damagePer = 50, 25, 10, 5 end
    if chance ~= expectedChance or damage ~= expectedDamage then return nil end
    return { id = id, chance = chance / 100, damage = damage / 100,
        chancePer = chancePer / 100, damagePer = damagePer / 100 }
end
function P.TraumaticBurnsRule(id, description, lineId)
    if (id ~= 29430 and id ~= 45012) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local bonus = tonumber(text:match("direct damage with an ardent flame ability causes the target to take%s+([%d%.]+)%% increased flame damage"))
    local duration = tonumber(text:match("movement speed by%s+[%d%.]+%% for%s+([%d%.]+)%s+seconds"))
    if not bonus or bonus <= 0 or bonus > 30 or not duration or duration < 1 or duration > 30 then return nil end
    return { lineId = lineId, bonus = bonus / 100, duration = duration }
end
function P.RestoreTraumaticBurns(snapshot, names)
    local rule = P.Get().traumaticBurns
    snapshot.traumaticBurns = rule
    local visible = names and names["traumatic burns"]
    if visible and CombatCueState.Finite(visible.remaining) and visible.remaining > 0 then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["passive:traumatic-burns"] = { target = true, trackName = "traumatic burns",
            expires = math.min(rule and rule.duration or 5, visible.remaining),
            damageTakenByType = { fire = rule and rule.bonus or 0.05 } }
    end
end
function P.StormVoiceRule(id, description)
    if id ~= 29462 and id ~= 44953 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local health, magicka, stamina = text:match("restore%s+([%d]+)%s+health,%s+([%d]+)%s+magicka, and%s+([%d]+)%s+stamina for every ultimate spent")
    local per = tonumber(text:match("each dragonknight ability slotted increases this value by%s+([%d]+)"))
    health, magicka, stamina = tonumber(health), tonumber(magicka), tonumber(stamina)
    if not health or health ~= magicka or health ~= stamina or health <= 0 or health > 50
        or not per or per <= 0 or per > 20 then return nil end
    return { id = id, base = health, per = per }
end
function P.ElderDragonRule(id, description)
    if id ~= 29460 and id ~= 44951 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local duration = tonumber(text:match("activating a draconic power ability grants you and group members minor brutality for%s+([%d%.]+)%s+seconds"))
    local recovery = tonumber(text:match("increases your health recovery by up to%s+([%d]+)%s*,%s*based on your missing health"))
    if not duration or duration < 1 or duration > 60 or not recovery or recovery <= 0 or recovery > 2000 then return nil end
    return { duration = duration, recovery = recovery }
end
function P.ElderDragonDuration(lineName)
    local rule = P.Get().elderDragon
    return rule and string.lower(lineName or "") == "draconic power" and rule.duration or nil
end
function P.ObserveCombustion(name, now)
    if string.lower(name or "") == "combustion" and CombatCueState.Finite(now) and P.Get().combustion then
        combustionAt = now
    end
end
function P.RestoreCombustion(snapshot, now)
    local rule = P.Get().combustion
    if rule then
        local bars = {}
        for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY or 1, HOTBAR_CATEGORY_BACKUP or 2 }) do
            if P.HasSlottedLine(rule.lineId, bar) then bars[bar] = true end
        end
        snapshot.combustion = { amount = rule.amount, cooldown = rule.cooldown,
            readyAt = combustionAt and math.max(0, combustionAt + rule.cooldown - now) or 0, activeBars = bars }
    end
end
local costPassiveIds = {
    [31396] = { "powerStone", 8 }, [45196] = { "powerStone", 15 },
    [31386] = { "unholyKnowledge", 3 }, [45176] = { "unholyKnowledge", 6 },
    [31721] = { "restoringSpirit", 2 }, [45212] = { "restoringSpirit", 5 },
}
function P.CostPassiveRule(id, description)
    local entry = costPassiveIds[id]
    if not entry then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local amount = tonumber(text:match("by%s+(%d+)%%"))
    local kind = entry[1]
    local scope = kind == "powerStone" and text:find("cost of your ultimate abilities", 1, true)
        or kind == "unholyKnowledge" and text:find("costs of your non core combat abilities", 1, true)
        or kind == "restoringSpirit" and text:find("ultimate costs of your abilities", 1, true)
    if not scope or not amount or amount ~= entry[2] then return nil end
    return kind, amount / 100
end
-- Used only when the slot-cost API cannot supply the relevant cost.
-- Live slot costs already include these passives.
function P.EstimateBaseCost(base, pool, ultimate, rules)
    local amount = base
    rules = rules or {}
    if ultimate then amount = amount * (1 - (rules.powerStone or 0)) end
    if pool ~= "ultimate" then amount = amount * (1 - (rules.unholyKnowledge or 0)) end
    return amount * (1 - (rules.restoringSpirit or 0))
end
function P.MasterRitualistRule(id, description, lineId)
    if (id ~= 31747 and id ~= 45202) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local speed = tonumber(text:match("increases resurrection speed by%s+(%d+)%%"))
    local health = tonumber(text:match("resurrected allies return with%s+(%d+)%% more health"))
    local gem = tonumber(text:match("(%d+)%% chance to fill an empty soul gem"))
    local rankTwo = id == 45202
    if speed ~= (rankTwo and 20 or 10) or health ~= (rankTwo and 100 or 50) or gem ~= 50 then return nil end
    return { speed = speed / 100, health = health / 100, gemChance = gem / 100 }
end
function P.ConfigureMasterRitualist(snapshot)
    local rule = P.Get().masterRitualist
    if rule then snapshot.resurrectionHealthBonus = rule.health end
end
function P.LightWeaverRule(id, description, lineId)
    if (id ~= 31760 and id ~= 45208) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local ultimate = tonumber(text:match("grant them%s+(%d+)%s+ultimate"))
    local threshold = tonumber(text:match("ally under%s+(%d+)%% health"))
    local duration = tonumber(text:match("automatically block all attacks at no cost for%s+(%d+)%s+seconds"))
    local cooldown = tonumber(text:match("once every%s+(%d+)%s+seconds"))
    if ultimate ~= (id == 31760 and 1 or 2) or threshold ~= 50 or duration ~= 2
        or cooldown ~= (id == 31760 and 30 or 15)
        or not text:find("with a restoring light ability", 1, true)
        or not text:find("with a cast or channel time while in combat", 1, true) then return nil end
    return { lineId = lineId, ultimate = ultimate, threshold = threshold / 100, duration = duration, cooldown = cooldown }
end
local lightWeaverAt
function P.LightWeaverStart(state, action, cast)
    local rule = P.Get().lightWeaver
    if not rule or not state.inCombat or not action or action.kind == "light" or action.kind == "heavy"
        or not CombatCueState.Finite(cast) or cast <= 0 or state.t < (state.lightWeaverReadyAt or 0) then return false end
    state.effects["passive:light-weaver:block"] = { expires = state.t + rule.duration, autoBlock = true, projected = true }
    state.lightWeaverReadyAt = state.t + rule.cooldown
    return true
end
function P.ObserveLightWeaverCast(now, inCombat, channeled, castMs)
    local rule = P.Get().lightWeaver
    if not rule or not inCombat or not CombatCueState.Finite(now)
        or not channeled and (not CombatCueState.Finite(castMs) or castMs <= 0)
        or lightWeaverAt and now < lightWeaverAt + rule.cooldown then return false end
    lightWeaverAt = now
    return true
end
function P.RestoreLightWeaver(snapshot, now)
    local rule = P.Get().lightWeaver
    if not rule or not lightWeaverAt or not CombatCueState.Finite(now) or now < lightWeaverAt then return end
    local age = now - lightWeaverAt
    snapshot.lightWeaverReadyAt = math.max(0, rule.cooldown - age)
    if age < rule.duration then
        snapshot.effects["passive:light-weaver:block"] = { expires = rule.duration - age, autoBlock = true, projected = true }
    end
end
function P.LightWeaverAllyHeal(state, component, ally, before, effective, coverage)
    local rule = P.Get().lightWeaver
    if not rule or component.kind ~= "heal" or component.isProc or component.skillLineId ~= rule.lineId
        or not ally or not ally.max or ally.max <= 0 or before / ally.max >= rule.threshold
        or effective <= 0 or coverage <= 0 then return 0 end
    local amount = rule.ultimate * CombatCueState.Clamp(coverage, 0, 1)
    if ally.ultimate and ally.ultimate.max and ally.ultimate.current then
        amount = math.min(amount, math.max(0, ally.ultimate.max - ally.ultimate.current))
        ally.ultimate.current = ally.ultimate.current + amount
    end
    ally.projectedUltimate = (ally.projectedUltimate or 0) + amount
    state.contributions.groupUltimate = (state.contributions.groupUltimate or 0) + amount
    state.utility = (state.utility or 0) + amount * (state.groupUltimateValue or 0)
    return amount
end
function P.AegisOfTheUnseenRule(id, description, lineId)
    if (id ~= 184918 and id ~= 184923) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local armor = tonumber(((text:match("increase your armor by%s+([%d,]+)") or ""):gsub(",", "")))
    if armor ~= (id == 184918 and 1636 or 3271)
        or not text:find("while a beneficial soldier of apocrypha ability is active on you", 1, true) then return nil end
    return { lineId = lineId, armor = armor }
end
-- Self buffs qualify while active. A shield must still have capacity.
function P.AegisOfTheUnseenWindow(action, rule)
    if not rule or not action or action.skillLineId ~= rule.lineId or action.source ~= "update51 template" then return nil end
    local family = CombatCuePatch51.Family(action.id)
    for _, effect in ipairs(action.effects or {}) do
        local eligible = (family == "fatewoven-armor" and effect.key == "skill:fatewoven:armor")
            or (family == "runic-defense" and effect.key == "skill:runic-defense:protection")
            or (family == "gibbering-shield" and effect.key == "skill:gibbering:shield")
            or (family == "runespite-ward" and effect.key == "skill:runespite:ward" and not effect.wardPhase)
        if eligible and CombatCueState.Finite(effect.duration) and effect.duration > 0 and effect.duration <= 60 then
            return effect.duration, effect.kind == "shield" and effect.key or nil, family
        end
    end
    return nil
end
function P.ApplyAegisOfTheUnseen(state, action)
    local rule = P.Get().aegisOfTheUnseen
    local duration, shield, family = P.AegisOfTheUnseenWindow(action, rule)
    if not duration then return end
    state.effects["passive:aegis-of-the-unseen:" .. family] = { expires = state.t + duration,
        aegisArmor = rule.armor, aegisShield = shield }
end
function P.RestoreAegisOfTheUnseen(snapshot, actions, uses, now, names)
    local restored = false
    local rule = P.Get().aegisOfTheUnseen
    if not rule or not CombatCueState.Finite(now) then return end
    for _, action in ipairs(actions or {}) do
        local duration, shield, family = P.AegisOfTheUnseenWindow(action, rule)
        if duration then
            local visible = names and names[string.lower(action.name or "")]
            local used = uses and uses[action.id]
            local remaining = visible and CombatCueState.Finite(visible.remaining) and visible.remaining
                or (CombatCueState.Finite(used) and now >= used and duration - (now - used)) or 0
            local key = "passive:aegis-of-the-unseen:" .. family
            if remaining > 0 and (not snapshot.effects[key] or snapshot.effects[key].expires < math.min(duration, remaining)) then
                snapshot.effects[key] = { expires = math.min(duration, remaining), aegisArmor = rule.armor, aegisShield = shield }
                restored = true
            end
        end
    end
    return restored
end
function P.SacredGroundRule(id, description, lineId)
    if (id ~= 31757 and id ~= 45207) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local linger = tonumber(text:match("for up to%s+([%d%.]+)%s+seconds after leaving"))
    local healing = tonumber(text:match("increasing your healing done by%s+([%d%.]+)%%"))
    local block = tonumber(text:match("amount of damage you can block by%s+([%d%.]+)%%"))
    if linger ~= (id == 31757 and 2 or 4) or healing ~= 8 or block ~= 10
        or not text:find("your own cleansing ritual, rune focus, or rite of passage", 1, true)
        or not text:find("minor mending", 1, true) then return nil end
    return { lineId = lineId, linger = linger, healing = healing / 100, block = block / 100 }
end
-- Area position is a declared assumption. Only the three named abilities qualify.
function P.SacredGroundWindow(action, rule)
    if not rule or not action or action.source ~= "update51 template" then return nil end
    local family = CombatCuePatch51.Family(action.id)
    if P.Get().bastionOfLight then
        local keys = { nova = "skill:nova:ground", shards = "shards:ground", sweep = "skill:sweep:pulse", solar = "skill:solar-barrage:dot" }
        local key = keys[family]
        local requiresPosition = family == "nova" or family == "shards"
        if key and (not requiresPosition or action.sacredGroundInside) then
            for _, effect in ipairs(action.effects or {}) do
                local duration = effect.duration
                if effect.key == key and CombatCueState.Finite(duration) and duration > 0 and duration <= 60 then
                    return duration, false, requiresPosition and rule.linger or 0
                end
            end
        end
    end
    if not action.sacredGroundInside or action.skillLineId ~= rule.lineId then return nil end
    local duration
    for _, effect in ipairs(action.effects or {}) do
        if (family == "rune-focus" and effect.key == "skill:rune-focus:heal")
            or (family == "cleansing-ritual" and effect.key == "skill:cleansing-ritual:ground")
            or (family == "rite-of-passage" and effect.kind == "channel" and effect.channelHealing) then
            local value = effect.duration
            if CombatCueState.Finite(value) and value > 0 and value <= 60 then duration = value end
        end
    end
    if not duration then return nil end
    return duration, family == "rite-of-passage"
end
function P.SacredGroundEffects(action, rule)
    local duration, channel, extra = P.SacredGroundWindow(action, rule)
    if not duration then return nil end
    local total = duration + (extra or rule.linger)
    local mending = CombatCueEffects.NamedBuff("minor mending", total)
    mending.healingDoneBonus = rule.healing
    return { mending, { kind = "buff", key = "passive:sacred-ground:block", duration = total,
        sacredGroundBlock = rule.block } }, channel
end
function P.RestoreSacredGround(snapshot, actions, uses, now, inside, runeInside)
    local rule = P.Get().sacredGround
    if not rule or not CombatCueState.Finite(now) then return end
    for _, original in ipairs(actions or {}) do
        local family = CombatCuePatch51.Family(original.id)
        local selfActive = P.Get().bastionOfLight and (family == "sweep" or family == "solar")
        if inside or (family == "rune-focus" and runeInside) or selfActive then
            local action = CombatCueState.Copy(original)
            action.sacredGroundInside = true
            local effects = P.SacredGroundEffects(action, rule)
            local used = uses and uses[action.id]
            if effects and CombatCueState.Finite(used) and now >= used then
                for _, effect in ipairs(effects) do
                    local remaining = effect.duration - (now - used)
                    local prior = snapshot.effects[effect.key]
                    if remaining > 0 and (not prior or (prior.expires or 0) < remaining) then
                        effect.expires = remaining
                        snapshot.effects[effect.key] = effect
                    end
                end
            end
        end
    end
end
function P.DaedricProtectionRule(id, description, lineId)
    if (id ~= 31417 and id ~= 45200) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local percent = tonumber(text:match("reduce your damage taken by%s+([%d%.]+)%%"))
    if percent ~= (id == 31417 and 2 or 5)
        or not text:find("while you have a daedric summoning ability active", 1, true) then return nil end
    return { lineId = lineId, reduction = percent / 100 }
end
-- These modeled abilities have a bounded active window. Permanent pets and
-- unobserved summon deaths require separate evidence.
function P.DaedricProtectionWindow(action, rule)
    if not rule or not action or action.skillLineId ~= rule.lineId
        or action.source ~= "update51 template" then return nil end
    local family = CombatCuePatch51.Family(action.id)
    if family ~= "bound-armor" and family ~= "atronach" and family ~= "curse" then return nil end
    local duration = 0
    for _, effect in ipairs(action.effects or {}) do
        local value = 0
        if family == "curse" then value = effect.delay or 0
        elseif effect.kind == "summon" or effect.kind == "buff" then value = effect.duration or 0 end
        if CombatCueState.Finite(value) and value > duration and value <= 60 then duration = value end
    end
    return duration > 0 and duration or nil, family
end
function P.ApplyDaedricProtection(state, action)
    local rule = P.Get().daedricProtection
    local duration, family = P.DaedricProtectionWindow(action, rule)
    if not duration then return end
    state.effects["passive:daedric-protection:" .. family] = {
        expires = state.t + duration, daedricProtection = rule.reduction }
end
local daedricProtectionKeys = { "passive:daedric-protection:bound-armor", "passive:daedric-protection:atronach",
    "passive:daedric-protection:curse" }
function P.DaedricProtectionAt(effects, time)
    if not effects then return 0 end
    local reduction = 0
    for _, key in ipairs(daedricProtectionKeys) do
        local effect = effects[key]
        if effect and effect.expires > time then reduction = math.max(reduction, effect.daedricProtection or 0) end
    end
    return reduction
end
function P.RestoreDaedricProtection(snapshot, actions, uses, now, names)
    local rule = P.Get().daedricProtection
    if not rule or not CombatCueState.Finite(now) then return end
    for _, action in ipairs(actions or {}) do
        local duration, family = P.DaedricProtectionWindow(action, rule)
        if duration then
            local visible = names and names[string.lower(action.name or "")]
            local used = uses and uses[action.id]
            local remaining = visible and CombatCueState.Finite(visible.remaining) and visible.remaining
                or (CombatCueState.Finite(used) and now >= used and duration - (now - used)) or 0
            local key = "passive:daedric-protection:" .. family
            if remaining > 0 and (not snapshot.effects[key] or snapshot.effects[key].expires < math.min(duration, remaining)) then
                snapshot.effects[key] = { expires = math.min(duration, remaining), daedricProtection = rule.reduction }
            end
        end
    end
end
function P.DisdainHarmRule(id, description, lineId)
    if (id ~= 116239 and id ~= 116240) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("damage over time abilities", 1, true)
        or not text:find("while you have a bone tyrant ability active", 1, true) then return nil end
    local percent = tonumber(text:match("abilities by%s+([%d%.]+)%%"))
    if percent ~= (id == 116239 and 7 or 15) then return nil end
    return { lineId = lineId, reduction = percent / 100 }
end
-- Restrict activation to timed Bone Tyrant abilities with a modeled duration.
-- Instant attacks and corpse-dependent channels do not establish a fixed window.
function P.BoneTyrantDuration(action, rule)
    if not rule or not action or action.skillLineId ~= rule.lineId
        or action.source ~= "update51 template" then return nil end
    local family = CombatCuePatch51.Family(action.id)
    if family ~= "bone-armor" and family ~= "totem" and family ~= "goliath" then return nil end
    local duration = 0
    for _, effect in ipairs(action.effects or {}) do
        if effect.kind == "buff" and not effect.target and CombatCueState.Finite(effect.duration)
            and effect.duration > duration and effect.duration <= 60 then duration = effect.duration end
    end
    return duration > 0 and duration or nil
end
function P.ApplyDisdainHarm(state, action)
    local rule = P.Get().disdainHarm
    local duration = P.BoneTyrantDuration(action, rule)
    if not duration then return end
    local key = "passive:disdain-harm"
    local prior = state.effects[key]
    state.effects[key] = { expires = math.max(prior and prior.expires or 0, state.t + duration),
        disdainHarm = rule.reduction }
end
function P.DisdainHarmAt(effects, time)
    local effect = effects and effects["passive:disdain-harm"]
    return effect and effect.expires > time and (effect.disdainHarm or 0) or 0
end
function P.RestoreDisdainHarm(snapshot, actions, uses, now, names)
    local rule = P.Get().disdainHarm
    if not rule or not CombatCueState.Finite(now) then return end
    for _, action in ipairs(actions or {}) do
        local duration = P.BoneTyrantDuration(action, rule)
        if duration then
            local visible = names and names[string.lower(action.name or "")]
            local used = uses and uses[action.id]
            local remaining = visible and CombatCueState.Finite(visible.remaining) and visible.remaining
                or (CombatCueState.Finite(used) and now >= used and duration - (now - used)) or 0
            if remaining > 0 then
                local key = "passive:disdain-harm"
                local prior = snapshot.effects[key]
                snapshot.effects[key] = { expires = math.max(prior and prior.expires or 0, math.min(duration, remaining)),
                    disdainHarm = rule.reduction }
            end
        end
    end
end
function P.DarkVeilRule(id, description, lineId)
    if (id ~= 36552 and id ~= 45115) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("does not apply to shadow cloak", 1, true) then return nil end
    local seconds = tonumber(text:match("shadow abilities by%s+([%d%.]+)%s+second"))
    if seconds ~= (id == 36552 and 1 or 2) then return nil end
    return { lineId = lineId, seconds = seconds }
end
-- Only extend known unmodified components. Live tooltips can already include
-- the passive, and independent effects such as Minor Maim keep their own duration.
function P.ApplyDarkVeil(action, rule)
    if not rule or action.darkVeilApplied or action.source ~= "update51 template"
        or action.skillLineId ~= rule.lineId then return end
    local family = CombatCuePatch51.Family(action.id)
    local id = action.id % 10000000
    local blurBase = ({ [33375] = 17, [35907] = 18, [35908] = 19, [35909] = 20,
        [35414] = 20, [35910] = 20, [35913] = 20, [35916] = 20,
        [35419] = 20, [35920] = 20, [35922] = 20, [35924] = 20 })[id]
    local veilBase = ({ [25411] = 10, [37686] = 11, [37691] = 12, [37696] = 13,
        [36493] = 13, [37734] = 13, [37739] = 13, [37744] = 13,
        [36485] = 13, [37701] = 13, [37707] = 13, [37713] = 13 })[id]
    for _, effect in ipairs(action.effects or {}) do
        local duration = effect.duration
        local baseline = family == "path" and
                ((effect.key == "skill:path:damage" or effect.key == "skill:path:healing") and duration == 10
                or (effect.trackName == "major expedition" or effect.trackName == "minor endurance"
                    or effect.trackName == "minor intellect") and duration == 14)
            or family == "summon-shade" and effect.key == "summon:shade" and duration == 20
            or family == "blur" and blurBase and duration == blurBase
                and (effect.trackName == "major evasion" or effect.trackName == "minor resolve")
            or family == "veil-of-blades" and veilBase and
                (effect.key == "skill:veil-of-blades:ground" and duration == veilBase
                or effect.trackName == "major protection" and
                    (duration == veilBase or
                    ((id == 36493 or id == 37734 or id == 37739 or id == 37744) and duration == 10)))
        if baseline then effect.duration = duration + rule.seconds end
    end
    action.darkVeilApplied = true
end
function P.EnduringRaysRule(id, description)
    if id ~= 31739 and id ~= 45214 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("sun fire, eclipse, solar flare, and nova abilities", 1, true) then return nil end
    local seconds = tonumber(text:match("abilities by%s+([%d%.]+)%s+second"))
    if seconds ~= (id == 31739 and 1 or 2) then return nil end
    return { id = id, seconds = seconds }
end
-- Some live tooltips already include the passive. Only extend a component
-- whose duration matches the unmodified Update 51 baseline.
function P.ApplyEnduringRays(action, rule)
    if not rule or action.enduringRaysApplied or action.source ~= "update51 template" then return end
    local family = CombatCuePatch51.Family(action.id)
    if family ~= "sunfire" and family ~= "solar" and family ~= "nova" and family ~= "eclipse" then return end
    for _, effect in ipairs(action.effects or {}) do
        local duration = effect.duration
        local baseline = family == "eclipse" and effect.key == "skill:eclipse:reactive" and (duration == 4 or duration == 10)
            or family == "nova" and effect.key == "skill:nova:ground" and duration == 8
            or family == "sunfire" and (effect.kind == "dot" or effect.trackName == "major savagery")
                and (duration == 20 or duration == 30)
            or family == "solar" and (effect.key == "skill:solar:class" or effect.key == "skill:solar-barrage:dot"
                or effect.trackName == "empower") and (duration == 10 or duration == 20)
        if baseline then effect.duration = duration + rule.seconds end
    end
    action.enduringRaysApplied = true
end
function P.LandslideRule(id, description)
    if id ~= 29463 and id ~= 44984 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local percent = tonumber(text:match("damage done by%s+([%d%.]+)%% per stack"))
    local cap = tonumber(text:match("up to%s+(%d+)%s+times"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local decay = tonumber(text:match("every%s+([%d%.]+)%s+seconds you fail to generate"))
    if not percent or percent <= 0 or percent > 5 or cap ~= 12 or not cooldown
        or cooldown < 4 or cooldown > 5 or decay ~= 6 then return nil end
    return { id = id, perStack = percent / 100, cap = cap, cooldown = cooldown, decay = decay }
end
function P.LandslideAt(rule, time)
    if not rule or not rule.lastGain then return 0 end
    return math.max(0, (rule.count or 0) - math.floor(math.max(0, time - rule.lastGain + 0.00001) / rule.decay))
end
function P.LandslideHit(rule, time, extra)
    if not rule then return false end
    local last
    if extra then last = rule.lastExtra else last = rule.lastRegular end
    local cooldown = extra and 10 or rule.cooldown
    if last and time - last < cooldown - 0.00001 then return false end
    rule.count = math.min(rule.cap, P.LandslideAt(rule, time) + 1)
    rule.lastGain = time
    if extra then rule.lastExtra = time else rule.lastRegular = time end
    return true
end
function P.ObserveLandslide(now, extra)
    local rule = P.Get().landslide
    if not rule then return end
    if not landslideObservation or landslideObservation.id ~= rule.id then
        landslideObservation = CombatCueState.Copy(rule)
    end
    P.LandslideHit(landslideObservation, now)
    if extra then P.LandslideHit(landslideObservation, now, true) end
end
function P.LandslideEffect(now)
    local passives = P.Get()
    if not passives.landslide then return nil end
    local rule = CombatCueState.Copy(passives.landslide)
    if landslideObservation and landslideObservation.id == rule.id and landslideObservation.lastGain then
        rule.count = landslideObservation.count
        rule.lastGain = landslideObservation.lastGain - now
        rule.lastRegular = landslideObservation.lastRegular and landslideObservation.lastRegular - now
        rule.lastExtra = landslideObservation.lastExtra and landslideObservation.lastExtra - now
    end
    rule.mastery = passives.landslideMastery == true
    return { expires = 3600, landslide = rule }
end
local racialKinds = {
    [35993] = "recharge", [45273] = "recharge", [45274] = "recharge",
    [36546] = "adrenaline", [45313] = "adrenaline", [45315] = "adrenaline",
    [84668] = "rage", [84670] = "rage", [84672] = "rage",
}
local racialNames = { recharge = "spell recharge", adrenaline = "adrenaline rush", rage = "unflinching rage" }
local slottedRules = {
    [86068] = { stat = "critDamage", pattern = "critical damage by%s+([%d%.]+)%% for each animal companion ability slotted", percent = true },
    [86069] = { stat = "critDamage", pattern = "critical damage by%s+([%d%.]+)%% for each animal companion ability slotted", percent = true },
    [184885] = { stat = "pen", pattern = "physical and spell penetration by%s+([%d,]+) per herald of the tome ability slotted" },
    [184887] = { stat = "pen", pattern = "physical and spell penetration by%s+([%d,]+) per herald of the tome ability slotted" },
    [36532] = { stat = "slottedHealthPercent", pattern = "max health by%s+([%d%.]+)%% for each shadow ability slotted", percent = true },
    [45084] = { stat = "slottedHealthPercent", pattern = "max health by%s+([%d%.]+)%% for each shadow ability slotted", percent = true },
    [36603] = { stat = "slottedHealingDonePercent", pattern = "healing done by%s+([%d%.]+)%% for each siphoning ability slotted", percent = true },
    [45155] = { stat = "slottedHealingDonePercent", pattern = "healing done by%s+([%d%.]+)%% for each siphoning ability slotted", percent = true },
    [116269] = { stat = "slottedHealingReceivedPercent", pattern = "healing received by%s+([%d%.]+)%% for each bone tyrant ability slotted", percent = true },
    [116270] = { stat = "slottedHealingReceivedPercent", pattern = "healing received by%s+([%d%.]+)%% for each bone tyrant ability slotted", percent = true },
    [85876] = { stat = "slottedGreenBalanceHealing", pattern = "healing done with green balance abilities by%s+([%d%.]+)%% for each green balance ability slotted", percent = true },
    [85877] = { stat = "slottedGreenBalanceHealing", pattern = "healing done with green balance abilities by%s+([%d%.]+)%% for each green balance ability slotted", percent = true },
}
-- Pound of Flesh is a probabilistic heal and missing-Stamina return.
function P.BastionOfLightRule(id, description)
    if id ~= 263585 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("sacred ground is now applied", 1, true) or not text:find("nova and spear shards", 1, true)
        or not text:find("radial sweep and solar barrage", 1, true) or not text:find("at full health after being healed", 1, true) then return nil end
    local heal, interval = text:match("while sacred ground is active, you heal for%s+([%d,]+)%s+health every%s+([%d%.]+)%s+second")
    local ultimate = tonumber(text:match("you also gain%s+(%d+)%s+ultimate"))
    heal = heal and tonumber((heal:gsub(",", "")))
    if not heal or heal < 1 or heal > 100000 or tonumber(interval) ~= 1 or ultimate ~= 2 then return nil end
    return { heal = heal, interval = 1, ultimate = ultimate }
end
function P.SyncBastion(state)
    local rule = P.Get().bastionOfLight
    local ground = state.effects and state.effects["passive:sacred-ground:block"]
    local now = state.t or 0
    if not rule or not ground or not ground.expires or ground.expires <= now then return end
    local key = "passive:bastion-of-light:heal"
    local prior = state.effects[key]
    if prior and prior.expires > now then
        prior.expires = math.max(prior.expires, ground.expires)
        return
    end
    state.effects[key] = { expires = ground.expires, nextTick = now + rule.interval, interval = rule.interval,
        component = { kind = "heal", amount = rule.heal, isProc = true, bastionUltimate = rule.ultimate },
        multiplier = 1, projected = true, sourceId = "passive:bastion-of-light" }
end
function P.DevoutGuardianRule(id, description)
    if id ~= 263586 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("while sacred ground is active", 1, true) or not text:find("if the shield breaks", 1, true) then return nil end
    local duration, cooldown = text:match("damage shield for%s+([%d%.]+)%s+seconds, up to once every%s+([%d%.]+)%s+seconds")
    local recovery = tonumber(text:match("provides%s+([%d,]+)%s+health, magicka, and stamina recovery"))
    local ultimate = tonumber(text:match("if the shield breaks, you gain%s+([%d,]+)%s+ultimate"))
    if tonumber(duration) ~= 6 or tonumber(cooldown) ~= 6 or recovery ~= 300 or ultimate ~= 10 then return nil end
    -- The official Class Mastery notes give the shield as 20% of maximum Health.
    if not text:find("shield absorbs up to", 1, true) then return nil end
    return { id = id, duration = 6, cooldown = 6, healthFraction = 0.20, recovery = recovery, ultimate = ultimate }
end
function P.CalculatedDefenseRule(id, description)
    if id ~= 263873 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("sorcerer ability or an ability with a cast time", 1, true)
        or not text:find("based off your max health", 1, true)
        or not text:find("if the shield does not break", 1, true) then return nil end
    local duration, amount = text:match("damage shield for%s+([%d%.]+)%s+seconds that can absorb%s+([%d,]+)%s+damage")
    local power, buffDuration = text:match("([%d%.]+)%% weapon and spell damage for%s+([%d%.]+)%s+seconds")
    amount = amount and tonumber((amount:gsub(",", "")))
    if tonumber(duration) ~= 0.5 or not amount or amount < 1 or amount > 100000
        or tonumber(power) ~= 6 or tonumber(buffDuration) ~= 20 then return nil end
    return { amount = amount, duration = 0.5, power = 0.06, buffDuration = 20 }
end
function P.SphereOfInfluenceRule(id, description)
    if id ~= 263874 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("casting a damage shield on yourself or an ally", 1, true)
        or not text:find("higher of your max health or max magicka", 1, true) then return nil end
    local amount, duration = text:match("absorbs up to%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
    local recovery, recoveryDuration = text:match("and%s+([%d,]+)%s+health, magicka, and stamina recovery for%s+([%d%.]+)%s+seconds")
    local cap = tonumber(text:match("capped at%s+([%d%.]+)%% of the target's max health"))
    amount, duration, recovery, recoveryDuration = amount and tonumber((amount:gsub(",", ""))), tonumber(duration),
        recovery and tonumber((recovery:gsub(",", ""))), tonumber(recoveryDuration)
    if not amount or amount < 1 or amount > 100000 or duration ~= 4 or recovery ~= 225 or recoveryDuration ~= 12 or cap ~= 25 then return nil end
    return { amount = amount, duration = duration, recovery = recovery, recoveryDuration = recoveryDuration, cap = cap / 100 }
end
function P.ConfigureSphereOfInfluence(snapshot, rule, visible)
    local pools = snapshot and snapshot.pools
    if not rule or not pools or not pools.health or not pools.magicka then return end
    local baseline = math.max(pools.health.max or 0, pools.magicka.max or 0)
    if baseline > 0 then
        snapshot.sphereOfInfluence = { rule = rule, baseline = baseline }
        if visible and CombatCueState.Finite(visible.remaining) and visible.remaining > 0 and snapshot.effects then
            snapshot.effects["passive:sphere-of-influence:recovery"] = {
                expires = math.min(rule.recoveryDuration, visible.remaining),
                flatRecovery = { health = rule.recovery, magicka = rule.recovery, stamina = rule.recovery } }
        end
    end
end
function P.SphereOfInfluenceAmount(state, targetMax, uncapped)
    local plan, pools = state.sphereOfInfluence, state.pools
    if not plan or not targetMax or targetMax <= 0 or not pools or not pools.health or not pools.magicka then return nil end
    local scale = math.max(pools.health.max, pools.magicka.max) / plan.baseline
    local amount = plan.rule.amount * scale
    return uncapped and amount or math.min(amount, targetMax * plan.rule.cap)
end
function P.GrantSphereOfInfluenceRecovery(state, ally)
    local plan = state.sphereOfInfluence
    if not plan then return end
    local effects = ally and (ally.effects or {}) or state.effects
    if ally then ally.effects = effects end
    local r = plan.rule
    effects["passive:sphere-of-influence:recovery"] = { expires = state.t + r.recoveryDuration,
        flatRecovery = { health = r.recovery, magicka = r.recovery, stamina = r.recovery } }
end
function P.StaticReverberationRule(id, description)
    if id ~= 263872 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("when you deal damage with a sorcerer ability", 1, true)
        or not text:find("divided by 1 plus every permanent pet you have active", 1, true) then return nil end
    local base = tonumber(text:match("have a%s+([%d%.]+)%% chance"))
    local increment = tonumber(text:match("increases by%s+([%d%.]+)%% for every"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if base ~= 20 or increment ~= 1 or cooldown ~= 0.1 or not hits or #hits ~= 1
        or hits[1].damageType ~= "shock" or hits[1].amount <= 0 then return nil end
    return { base = base / 100, missingMultiplier = increment, cooldown = cooldown, amount = hits[1].amount }
end
function P.ConfigureCalculatedDefense(snapshot, rule, visible)
    local health = snapshot.pools and snapshot.pools.health
    if not rule or not health or not health.max or health.max <= 0 then return end
    snapshot.calculatedDefense = { rule = rule, healthBaseline = health.max, serial = 0 }
    -- A remaining duration longer than the shield identifies the power buff.
    if visible and CombatCueState.Finite(visible.remaining) and visible.remaining > rule.duration then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["passive:calculated-defense:power"] = { expires = math.min(rule.buffDuration, visible.remaining), timedPowerPercent = rule.power }
        local seen = {}
        local function baseline(stats)
            if stats and not seen[stats] then
                stats.baselineTimedPowerPercent = math.max(stats.baselineTimedPowerPercent or 0, rule.power)
                seen[stats] = true
            end
        end
        baseline(snapshot.stats)
        for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
    end
end
function P.ActivateCalculatedDefense(state, action, cast)
    local plan = state.calculatedDefense
    if not plan or state.dead or action.kind == "light" or action.kind == "heavy"
        or (action.class ~= "sorcerer" and (cast or 0) <= 0) then return end
    local health = state.pools and state.pools.health
    if not health or health.max <= 0 then return end
    local rule, key = plan.rule, "passive:calculated-defense:shield"
    local amount = rule.amount * health.max / plan.healthBaseline
    local mods = CombatCueEffects.Modifiers(state.effects, state.t, state.pools, state.bar, state.stacks)
    amount = CombatCueDamage.Amount({ kind = "shield", amount = amount, powerScaling = false }, state.stats, state.target, mods)
    plan.serial = (plan.serial or 0) + 1
    state.shields = state.shields or {}
    state.shields[key] = { amount = amount, expires = state.t + rule.duration, sourceId = key }
    state.pending[#state.pending + 1] = { time = state.t + rule.duration, sourceId = key, key = key, multiplier = 1,
        component = { kind = "calculatedDefenseResolve", serial = plan.serial } }
end
function P.ResolveCalculatedDefense(state, serial)
    local plan, key = state.calculatedDefense, "passive:calculated-defense:shield"
    local shield = state.shields and state.shields[key]
    if not plan or serial ~= plan.serial or not shield then return end
    state.shields[key] = nil
    if state.dead or shield.amount <= 0 then return end
    local rule = plan.rule
    state.effects["passive:calculated-defense:power"] = { expires = state.t + rule.buffDuration, timedPowerPercent = rule.power }
    for _, ally in ipairs(state.groupPools or {}) do
        if not ally.projectedDead and ally.current > 0 then
            ally.effects = ally.effects or {}
            ally.effects["passive:calculated-defense:power"] = { expires = state.t + rule.buffDuration, timedPowerPercent = rule.power }
        end
    end
end
function P.ObserveDevoutGuardian(name, now)
    if string.lower(name or "") == "devout guardian" and CombatCueState.Finite(now) and P.Get().devoutGuardian then
        devoutGuardianAt = now
    end
end
function P.ConfigureDevoutGuardian(snapshot, rule, visible, now)
    if not rule then return end
    local readyAt = CombatCueState.Finite(now) and devoutGuardianAt and math.max(0, devoutGuardianAt + rule.cooldown - now) or 0
    snapshot.devoutGuardian = { rule = rule, readyAt = readyAt }
    if visible and not visible.indefinite and CombatCueState.Finite(visible.remaining) and visible.remaining > 0 then
        local remaining = math.min(rule.duration, visible.remaining)
        snapshot.devoutGuardian.readyAt = math.max(snapshot.devoutGuardian.readyAt, remaining)
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["passive:devout-guardian:recovery"] = { expires = remaining,
            flatRecovery = { health = rule.recovery, magicka = rule.recovery, stamina = rule.recovery } }
        -- The client does not expose the remaining capacity of this individual shield.
    end
end
function P.ActivateDevoutGuardian(state)
    local plan, ground = state.devoutGuardian, state.effects and state.effects["passive:sacred-ground:block"]
    local health = state.pools and state.pools.health
    if not plan or state.dead or not ground or ground.expires <= state.t + 0.00001
        or plan.readyAt > state.t + 0.00001 or not health or health.max <= 0 then return false end
    local rule, key = plan.rule, "passive:devout-guardian:shield"
    state.shields = state.shields or {}
    state.shields[key] = { amount = health.max * rule.healthFraction, expires = state.t + rule.duration,
        sourceId = rule.id, endResourceOnlyOnBreak = true,
        endResource = { kind = "resource", pool = "ultimate", amount = rule.ultimate } }
    state.effects["passive:devout-guardian:recovery"] = { expires = state.t + rule.duration, aegisShield = key,
        flatRecovery = { health = rule.recovery, magicka = rule.recovery, stamina = rule.recovery } }
    plan.readyAt = state.t + rule.cooldown
    return true
end
function P.DevoutGuardianNext(state)
    local plan, ground = state.devoutGuardian, state.effects and state.effects["passive:sacred-ground:block"]
    if plan and not state.dead and ground and plan.readyAt > state.t + 0.00001 and plan.readyAt < ground.expires then
        return plan.readyAt
    end
end
function P.PoundOfFleshRule(id, description)
    if id ~= 263549 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local chance, heal, stamina = text:match("when you take damage you have a%s+([%d%.]+)%% chance to heal%s+([%d,]+)%s+health and restore%s+([%d%.]+)%% of your missing stamina")
    local perMissing = tonumber(text:match("chance increases by%s+([%d%.]+)%% for every missing health percent"))
    if not text:find("up to once per second", 1, true) or not text:find("healing is based off your max health", 1, true) then return nil end
    chance, heal, stamina = tonumber(chance), heal and tonumber((heal:gsub(",", ""))), tonumber(stamina)
    if chance ~= 10 or not heal or heal <= 0 or heal > 100000 or stamina ~= 5 or perMissing ~= 1 then return nil end
    return { id = id, chance = chance / 100, perMissing = perMissing, heal = heal,
        stamina = stamina / 100, cooldown = 1 }
end
function P.ConfigurePoundOfFlesh(snapshot, rule)
    -- Refresh the displayed heal at the same time as the Health baseline.
    if rule and GetAbilityDescription then
        rule = P.PoundOfFleshRule(rule.id, GetAbilityDescription(rule.id, nil, "player"))
    end
    if rule and snapshot.stats and (snapshot.stats.maxHealth or 0) > 0 then
        snapshot.poundOfFlesh = { rule = rule, healthBaseline = snapshot.stats.maxHealth }
    end
end
-- Approximate the expected rate of a proc with a one-second lockout. Damage
-- must be observed before this is called. Lethal damage is resolved first.
function P.PoundOfFleshExpected(rule, healthRatio, hitRate, dt)
    if not rule or not CombatCueState.Finite(healthRatio) or not CombatCueState.Finite(hitRate)
        or not CombatCueState.Finite(dt) or hitRate <= 0 or dt <= 0 then return 0 end
    local chance = CombatCueState.Clamp(rule.chance + (1 - CombatCueState.Clamp(healthRatio, 0, 1)) * rule.perMissing, 0, 1)
    local rate = hitRate * chance
    return dt * rate / (1 + rate * rule.cooldown)
end
function P.IntricateRuneformsRule(id, description, lineId)
    if (id ~= 185187 and id ~= 185195) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    -- The skill tooltip can omit the slot requirement shown by the skill UI.
    -- The passive ID and its own line establish the Curative Runeforms scope.
    if not text:find("your status as illuminatus reduces the cost and increases the strength of your damage shields by", 1, true) then return nil end
    local value = tonumber(text:match("strength of your damage shields by%s+([%d%.]+)%%"))
    if value ~= (id == 185187 and 5 or 10) then return nil end
    return { id = id, lineId = lineId, value = value / 100 }
end
function P.SlottedRule(id, description, lineId)
    local rule = slottedRules[id]
    if not rule or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local raw = text:match(rule.pattern)
    local value = raw and tonumber((raw:gsub(",", "")))
    if not value or value <= 0 or value > (rule.percent and 100 or 10000) then return nil end
    return { id = id, scope = lineId, stat = rule.stat, value = rule.percent and value / 100 or value }
end
function P.RacialRule(id, description)
    local kind = racialKinds[id]
    if not kind then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount, cooldown
    local function numeric(raw) return raw and tonumber((raw:gsub(",", ""))) end
    if kind == "recharge" and text:find("when you activate an ability", 1, true)
        and text:find("based on whichever is lowest", 1, true) then
        amount = numeric(text:match("restore%s+([%d,]+)%s+magicka or stamina"))
    elseif kind == "adrenaline" and text:find("when you deal damage", 1, true) then
        amount = numeric(text:match("restore%s+([%d,]+)%s+stamina"))
    elseif kind == "rage" and text:find("when you deal damage", 1, true) then
        amount = numeric(text:match("heal for%s+([%d,]+)%s+health"))
    end
    cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not amount or amount <= 0 or not cooldown or cooldown < 1 then return nil end
    local castReduction
    if kind == "recharge" then
        local percent = tonumber(text:match("when you are using an ability with a channel or cast time, you take%s+([%d%.]+)%% less damage"))
        if percent and percent > 0 and percent <= 10 then castReduction = percent / 100 end
    end
    return { kind = kind, amount = amount, cooldown = cooldown, castReduction = castReduction }
end
-- Slot-use timing is an estimate. Clear it on a new action or an observed interrupt.
function P.ObserveRechargeCast(now, castMs)
    rechargeCastUntil = nil
    if not CombatCueState.Finite(now) or not CombatCueState.Finite(castMs) or castMs <= 0 or castMs > 30000 then return end
    for _, rule in ipairs(P.Get().racialRules or {}) do
        if rule.kind == "recharge" and rule.castReduction then rechargeCastUntil = now + castMs / 1000 end
    end
end
function P.RechargeCastEffect(now)
    if not rechargeCastUntil or rechargeCastUntil <= now then return nil end
    for _, rule in ipairs(P.Get().racialRules or {}) do
        if rule.kind == "recharge" and rule.castReduction then
            return { expires = rechargeCastUntil - now, damageTakenMultiplier = 1 - rule.castReduction, projected = true }
        end
    end
end
function P.RechargeCastReduction()
    for _, rule in ipairs(P.Get().racialRules or {}) do
        if rule.kind == "recharge" then return rule.castReduction end
    end
end
function P.ObserveRacial(name, now)
    if not name then return end
    name = string.lower(name)
    for kind, label in pairs(racialNames) do if name == label then racialAt[kind] = now end end
end
-- Slot activation provides a conservative cooldown estimate even when a full
-- resource pool produces no observable energize event.
function P.ObserveRechargeActivation(now)
    if not CombatCueState.Finite(now) then return end
    for _, rule in ipairs(P.Get().racialRules or {}) do
        if rule.kind == "recharge" and (not racialAt.recharge or now >= racialAt.recharge + rule.cooldown) then
            racialAt.recharge = now
        end
    end
end
function P.RacialProcs(now)
    local procs = {}
    for _, rule in ipairs(P.Get().racialRules or {}) do
        local key = "racial:" .. rule.kind
        local effect = rule.kind == "rage" and { kind = "heal", amount = rule.amount, canCrit = false, isProc = true }
            or { kind = "resource", amount = rule.amount, pool = rule.kind == "recharge" and "lowest" or "stamina" }
        procs[key] = { key = key, name = racialNames[rule.kind], cooldown = rule.cooldown,
            readyAt = math.max(0, (racialAt[rule.kind] or -math.huge) + rule.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = rule.kind == "recharge" and "ability" or "damage" }, effects = { effect } }
    end
    return procs
end
-- Executioner refunds both resources when the modeled target dies from our damage.
function P.ExecutionerRule(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local seconds, amount = text:match("when an enemy dies within%s+(%d+)%s+seconds of being damaged by you, you restore%s+([%d,]+)%s+magicka and stamina")
    seconds, amount = tonumber(seconds), amount and tonumber((amount:gsub(",", "")))
    if not seconds or seconds < 1 or seconds > 10 or not amount or amount <= 0 then return nil end
    return { seconds = seconds, amount = amount }
end
function P.DeathGleaningRule(id, description)
    if id ~= 116235 and id ~= 116230 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local distance, amount = text:match("whenever an enemy you are in combat with dies within%s+(%d+)%s+meters of you, restore%s+(%d+)%s+magicka and stamina")
    distance, amount = tonumber(distance), tonumber(amount)
    if not distance or distance < 1 or distance > 50 or not amount or amount < 1 or amount > 2000 then return nil end
    return { distance = distance, amount = amount }
end
function P.CombatProcs(now, gear)
    local procs = P.RacialProcs(now)
    local gift = P.Get().naturesGift
    if gift then
        local key = "passive:natures-gift"
        procs[key] = { key = key, name = "Nature's Gift", cooldown = gift.cooldown,
            readyAt = math.max(0, (natureGiftAt or -math.huge) + gift.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "overheal", skillLineId = gift.lineId },
            effects = { { kind = "resource", pool = "magicka", amount = gift.magicka },
                { kind = "resource", pool = "stamina", amount = gift.stamina } } }
    end
    local harvest = P.Get().bountifulHarvest
    if harvest and gift and gift.id == 85879 then
        local key = "passive:bountiful-harvest"
        procs[key] = { key = key, cooldown = harvest.cooldown, bountifulHarvest = harvest,
            readyAt = math.max(0, (bountifulHarvestAt or -math.huge) + harvest.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "overheal", skillLineId = gift.lineId },
            effects = { { kind = "resource", pool = "magicka", amount = harvest.amount },
                { kind = "resource", pool = "stamina", amount = harvest.amount } } }
    end
    for _, rule in ipairs(P.Get().castUltimate or {}) do
        local key = "passive:" .. rule.name:gsub(" ", "-")
        local share = rule.id == 45145 and P.Get().shareTheSpoils or nil
        procs[key] = { key = key, name = rule.name, cooldown = rule.cooldown,
            shareTheSpoils = share,
            readyAt = math.max(0, (castUltimateAt[rule.name] or -math.huge) + rule.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "ability", skillLineId = rule.lineId, inCombat = true },
            effects = { { kind = "resource", pool = "ultimate", amount = rule.amount * (share and 2 or 1) } } }
    end
    local corpse = P.Get().corpseConsumption
    if corpse then
        local key = "passive:corpse-consumption"
        procs[key] = { key = key, name = "Corpse Consumption", cooldown = corpse.cooldown,
            readyAt = math.max(0, (corpseConsumptionAt or -math.huge) + corpse.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "corpse-consumed" },
            effects = { { kind = "resource", pool = "ultimate", amount = corpse.amount } } }
    end
    local growth = P.Get().acceleratedGrowth
    if growth then
        local key = "passive:accelerated-growth"
        procs[key] = { key = key, name = "Accelerated Growth", cooldown = 0, readyAt = 0,
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "low-heal", skillLineId = growth.lineId, threshold = growth.threshold },
            effects = { CombatCueEffects.NamedBuff("major mending", growth.duration) } }
    end
    local fate = P.Get().circumventedFate
    if fate then
        local key = "passive:circumvented-fate"
        procs[key] = { key = key, name = "Circumvented Fate", cooldown = fate.cooldown,
            readyAt = math.max(0, (circumventedAt or -math.huge) + fate.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "ability", skillClass = "arcanist" },
            effects = { CombatCueEffects.NamedBuff("minor evasion", fate.duration) } }
    end
    local shadow = P.Get().shadowBarrier
    local shadowDuration = shadow and P.ShadowBarrierDuration(shadow, gear)
    if shadowDuration then
        local key = "passive:shadow-barrier"
        procs[key] = { key = key, name = "Shadow Barrier", cooldown = 0, readyAt = 0,
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "ability", skillLineId = shadow.lineId },
            effects = { CombatCueEffects.NamedBuff("major resolve", shadowDuration) } }
    end
    local hemorrhage = P.Get().hemorrhage
    if hemorrhage then
        for _, event in ipairs({ "damage", "heal" }) do
            local key = "passive:hemorrhage:" .. event
            procs[key] = { key = key, name = "Hemorrhage", cooldown = 0, readyAt = 0,
                activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
                trigger = { event = event, critical = true },
                effects = { CombatCueEffects.NamedBuff("minor savagery", hemorrhage.duration) } }
        end
        local nocturnal = P.Get().nocturnalInspiration
        if nocturnal and P.Get().hemorrhageId == 45060 then
            local key = "passive:nocturnal-inspiration"
            procs[key] = { key = key, name = "Nocturnal Inspiration", cooldown = nocturnal.cooldown, readyAt = 0,
                expectedResource = true, activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
                trigger = { event = "damage", critical = true, criticalAny = true, weaponCritChance = true, inCombat = true },
                effects = { { kind = "resource", pool = "ultimate", amount = nocturnal.ultimate, expectedResource = true } } }
        end
    end
    local reverberation = P.Get().staticReverberation
    if reverberation then
        local key = "passive:static-reverberation"
        procs[key] = { key = key, name = "Static Reverberation", cooldown = reverberation.cooldown, readyAt = 0,
            staticReverberation = reverberation,
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "damage", skillClass = "sorcerer", classAbility = true },
            effects = { { kind = "direct", amount = reverberation.amount, damageType = "shock", targetMode = "single",
                barScaling = true, isProc = true, procSource = "passive", statusEligible = true } } }
    end
    local mountain = P.Get().mountainGiant
    if mountain then
        local bars = {}
        for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY or 1, HOTBAR_CATEGORY_BACKUP or 2 }) do
            if P.HasSlottedLine(mountain.lineId, bar) then bars[bar] = true end
        end
        local key = "passive:mountain-giant"
        procs[key] = { key = key, name = "Mountain Giant", cooldown = mountain.cooldown,
            readyAt = math.max(0, (mountainAt or -math.huge) + mountain.cooldown - now), activeBars = bars,
            expectedResource = true, trigger = { event = "mountain-heavy" },
            effects = { { kind = "resource", pool = "stamina", amount = mountain.amount, expectedResource = true } } }
    end
    local peak = P.Get().blessing
    if peak then
        local key = "passive:blessing-at-the-peak"
        procs[key] = { key = key, name = "Blessing at the Peak", cooldown = peak.cooldown,
            readyAt = math.max(0, (peakAt or -math.huge) + peak.cooldown - now),
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "ability", skillLineId = peak.lineId, onSkillDamage = true, inCombat = true },
            effects = { { kind = "resource", pool = "ultimate", amount = peak.amount } } }
    end
    local rule = P.Get().executioner
    if rule then
        local key = "passive:executioner"
        procs[key] = { key = key, name = "Executioner", cooldown = 0, readyAt = 0,
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "kill" }, effects = {
                { kind = "resource", pool = "magicka", amount = rule.amount },
                { kind = "resource", pool = "stamina", amount = rule.amount },
            } }
    end
    local gleaning = P.Get().deathGleaning
    if gleaning then
        local key = "passive:death-gleaning"
        procs[key] = { key = key, name = "Death Gleaning", cooldown = 0, readyAt = 0,
            activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
            trigger = { event = "kill", inCombat = true, maxDistance = gleaning.distance },
            effects = { { kind = "resource", pool = "magicka", amount = gleaning.amount },
                { kind = "resource", pool = "stamina", amount = gleaning.amount } } }
    end
    return procs
end
function P.UndeathRule(id, description)
    if id ~= 33093 and id ~= 33090 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local maximum = tonumber(text:match("reduces your damage taken by up to%s+([%d%.]+)%% based on your missing health"))
    return maximum and maximum > 0 and maximum <= 50 and maximum / 100 or nil
end
function P.ObserveConstitution(name, now)
    if name and string.lower(name) == "constitution" then constitutionAt = now end
end
function P.ConstitutionRule(id, description)
    if id ~= 29769 and id ~= 45526 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("restore%s+([%d]+)%s+magicka and stamina when you take damage for each piece of heavy armor"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not amount or amount <= 0 or not cooldown or cooldown < 1 then return nil end
    return { perPiece = amount, cooldown = cooldown }
end
local armorRules = {
    [29686] = { armor = "medium", stat = "armorPowerPercent", phrase = "weapon and spell damage" },
    [45572] = { armor = "medium", stat = "armorPowerPercent", phrase = "weapon and spell damage" },
    [29743] = { armor = "medium", stat = "armorCritPercent", phrase = "critical damage and healing done" },
    [45564] = { armor = "medium", stat = "armorCritPercent", phrase = "critical damage and healing done" },
    [29687] = { armor = "medium", stat = "armorStaminaRecovery", phrase = "stamina recovery" },
    [45565] = { armor = "medium", stat = "armorStaminaRecovery", phrase = "stamina recovery" },
    [29665] = { armor = "light", stat = "armorMagickaRecovery", phrase = "magicka recovery" },
    [45557] = { armor = "light", stat = "armorMagickaRecovery", phrase = "magicka recovery" },
    [29668] = { armor = "light", stat = "armorCritRating", phrase = "weapon and spell critical rating", flat = true },
    [45561] = { armor = "light", stat = "armorCritRating", phrase = "weapon and spell critical rating", flat = true },
    [29667] = { armor = "light", stat = "armorPenetration", phrase = "physical and spell penetration", flat = true },
    [45562] = { armor = "light", stat = "armorPenetration", phrase = "physical and spell penetration", flat = true },
    [29825] = { armor = "heavy", stat = "armorResistance", phrase = "physical and spell resistance", flat = true },
    [45533] = { armor = "heavy", stat = "armorResistance", phrase = "physical and spell resistance", flat = true },
    [29769] = { armor = "heavy", stat = "armorHealthRecovery", phrase = "health recovery" },
    [45526] = { armor = "heavy", stat = "armorHealthRecovery", phrase = "health recovery" },
    [29804] = { armor = "heavy", stat = "armorHealthPercent", phrase = "max health" },
    [45546] = { armor = "heavy", stat = "armorHealthPercent", phrase = "max health" },
    [29791] = { armor = "heavy", stat = "armorHealingReceived", phrase = "healing received" },
    [45529] = { armor = "heavy", stat = "armorHealingReceived", phrase = "healing received" },
}
function P.ArmorRule(id, description)
    local rule = armorRules[id]
    if not rule then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find(rule.phrase, 1, true) then return nil end
    local tail = text:sub((text:find(rule.phrase, 1, true)) + #rule.phrase)
    local value = rule.flat and tonumber(tail:match("by%s+([%d,]+)") and
        (tail:match("by%s+([%d,]+)"):gsub(",", ""))) or tonumber(tail:match("by%s+([%d%.]+)%%"))
    if not value or not tail:find("each piece", 1, true) and not tail:find("per piece", 1, true)
        and not tail:find("every", 1, true) then return nil end
    local per = tonumber(tail:match("every%s+(%d+)%s+pieces")) or 1
    if per < 1 or per > 7 then return nil end
    return { armor = rule.armor, stat = rule.stat, value = rule.flat and value or value / 100, per = per }
end
function P.ArmorLedger(barData)
    local counts = { light = 0, medium = 0, heavy = 0 }
    for _, item in ipairs(barData and barData.items or {}) do
        if not item.bar then
            local kind = ARMORTYPE_LIGHT and item.armorType == ARMORTYPE_LIGHT and "light"
                or ARMORTYPE_MEDIUM and item.armorType == ARMORTYPE_MEDIUM and "medium"
                or ARMORTYPE_HEAVY and item.armorType == ARMORTYPE_HEAVY and "heavy"
            if kind then counts[kind] = counts[kind] + 1 end
        end
    end
    local rows = {}
    local passives = P.Get()
    for _, entry in ipairs(passives.armorRules or {}) do
        local rule = entry.rule
        local pieces = math.floor(counts[rule.armor] / rule.per)
        if pieces > 0 then rows[#rows + 1] = { sourceId = entry.id, stat = rule.stat,
            value = pieces * rule.value, slot = rule.armor .. " armor (" .. counts[rule.armor] .. ")" } end
    end
    if passives.constitution and counts.heavy > 0 then
        rows[#rows + 1] = { sourceId = passives.constitutionId, stat = "constitutionResource",
            value = passives.constitution.perPiece * counts.heavy, slot = "heavy armor (" .. counts.heavy .. ")" }
    end
    if passives.undauntedMettle then
        local types = 0
        for _, count in pairs(counts) do if count > 0 then types = types + 1 end end
        if types > 0 then
            for _, stat in ipairs({ "maxHealthPercent", "maxMagickaPercent", "maxStaminaPercent" }) do
                rows[#rows + 1] = { sourceId = passives.undauntedMettleId, stat = stat,
                    value = types * passives.undauntedMettle, slot = "armor types equipped (" .. types .. ")" }
            end
        end
    end
    return rows
end
function P.ArmorBonuses(barData)
    local result = {}
    for _, row in ipairs(P.ArmorLedger(barData)) do result[row.stat] = (result[row.stat] or 0) + row.value end
    return result
end
function P.Constitution(barData, now)
    local rule = P.Get().constitution
    if not rule or not ARMORTYPE_HEAVY then return nil end
    local count = 0
    for _, item in ipairs(barData and barData.items or {}) do
        if not item.bar and item.armorType == ARMORTYPE_HEAVY then count = count + 1 end
    end
    if count == 0 then return nil end
    return { amount = rule.perPiece * count, cooldown = rule.cooldown,
        nextAt = math.max(0.5, constitutionAt and constitutionAt + rule.cooldown - now or 0.5) }
end
function P.Invalidate()
    P.ResetCutthroat()
    P.ResetVeil()
    cache, burningObservation, combustionAt, peakAt, mountainAt, implacableAt, fateRealignedAt = nil, nil, nil, nil, nil, nil, nil
    castUltimateAt = {}
    natureGiftAt, bountifulHarvestAt, circumventedAt, corpseConsumptionAt, devoutGuardianAt = nil, nil, nil, nil, nil
end
-- Skill-line ownership also identifies subclassed abilities. The player's
-- primary class is insufficient for effects that apply to all class skills.
local classNames = { [1] = "dragonknight", [2] = "sorcerer", [3] = "nightblade",
    [4] = "warden", [5] = "necromancer", [6] = "templar", [117] = "arcanist" }
function P.SkillClass(id)
    if not id or not GetSpecificSkillAbilityKeysByAbilityId or not SKILL_TYPE_CLASS then return nil, false end
    local kind, line = GetSpecificSkillAbilityKeysByAbilityId(id)
    if kind ~= SKILL_TYPE_CLASS or not line then return nil, false end
    local classId = GetSkillLineClassId and GetSkillLineClassId(kind, line)
    return classNames[classId], true
end
-- Use the same class resolution for live events and planned actions.
function P.ResolveClass(id, fallback)
    local class, isClass = P.SkillClass(id)
    class = class or CombatCuePatch51.Class(id) or fallback
    return class, isClass or class ~= nil
end
function P.RestorationRule(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount, threshold = text:match("increases your healing by%s+([%d%.]+)%% on allies under%s+([%d%.]+)%% health")
    amount, threshold = tonumber(amount), tonumber(threshold)
    if not amount or amount <= 0 or amount > 100 or not threshold or threshold <= 0 or threshold > 100 then return nil end
    return { bonus = amount / 100, threshold = threshold / 100 }
end
function P.BurningRule(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local duration = tonumber(text:match("stack of burning light for%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("after reaching%s+(%d+)%s+stacks"))
    local interval = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
        or (text:find("once every half second", 1, true) and 0.5)
    local hits = CombatCueDefinitions.Hits(description)
    if not duration or duration <= 0 or duration > 10 or not cap or cap < 2 or cap > 10
        or not interval or interval < 0.1 or interval > duration or not hits or #hits ~= 1 then return nil end
    return { duration = duration, cap = cap, interval = interval, amount = hits[1].amount, damageType = hits[1].damageType }
end
function P.JudgmentsBrandRule(id, description)
    if id ~= 263588 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("when rank 2 of burning light deals damage", 1, true)
        or not text:find("halved against players", 1, true) then return nil end
    local amount, duration = text:match("templar abilities gain%s+([%d,]+)%s+damage done for%s+([%d%.]+)%s+seconds")
    amount, duration = amount and tonumber((amount:gsub(",", ""))), tonumber(duration)
    if not amount or amount < 1 or amount > 10000 or not duration or duration < 0.1 or duration > 30 then return nil end
    return { amount = amount, duration = duration }
end
function P.ObserveBurning(name, now)
    local rule = P.Get().burningLight
    if not rule or string.lower(name or "") == "burning light" then return end
    local entry = burningObservation or { count = 0, ready = 0, expires = 0 }
    if now < entry.ready then return end
    if now >= entry.expires then entry.count = 0 end
    entry.count, entry.ready, entry.expires = entry.count + 1, now + rule.interval, now + rule.duration
    if entry.count >= rule.cap then entry.count = 0 end
    burningObservation = entry
end
function P.RestoreBurning(snapshot, now, visibleBrand)
    local rule = P.Get().burningLight
    if not rule then return end
    snapshot.burningLight = rule
    local brand = P.Get().burningLightId == 44730 and P.Get().judgmentsBrand or nil
    snapshot.judgmentsBrand = brand
    if brand and visibleBrand and CombatCueState.Finite(visibleBrand.remaining) and visibleBrand.remaining > 0 then
        snapshot.effects = snapshot.effects or {}
        snapshot.effects["passive:judgments-brand"] = { expires = math.min(brand.duration, visibleBrand.remaining), templarFlatDamage = brand.amount }
    end
    local entry = burningObservation
    if entry then
        snapshot.burningReady = math.max(0, entry.ready - now)
        if entry.expires > now and entry.count > 0 then
            snapshot.stacks["passive:burning-light"] = { count = entry.count, expires = entry.expires - now }
        end
    end
end
-- Only non-proc modeled damage can generate projected stacks.
function P.ProjectBurning(state, chance, sourceId)
    local rule = state.burningLight
    if not rule or chance <= 0 or state.t < (state.burningReady or 0) then return end
    local key = "passive:burning-light"
    CombatCueMechanics.GenerateChance(state.stacks, key, chance, rule.cap, state.t, state.procConfidence or 0.8)
    state.stacks[key].expires = state.t + rule.duration
    state.burningReady = state.t + rule.interval
    if CombatCueMechanics.Count(state.stacks, key, state.t) >= rule.cap then
        CombatCueMechanics.Apply(state.stacks, { { key = key, consumeAll = true } }, state.t)
        state.pending[#state.pending + 1] = { time = state.t, key = key, sourceId = key, multiplier = 1,
            component = { kind = "direct", amount = rule.amount, damageType = rule.damageType, damageClass = "direct",
                targetMode = "single", barScaling = true, isProc = true, procSource = "passive" } }
    end
end
local staticNames = {
        ["weapon and spell damage"] = { flat = "weaponDamage", percent = "powerPercent" },
        ["physical and spell resistance"] = { flat = "armor" },
        ["offensive penetration"] = { flat = "pen" }, ["critical resistance"] = { flat = "critResistance" },
        ["weapon and spell critical"] = { flat = "critRating" },
        ["critical chance rating"] = { flat = "critRating" },
        ["max health"] = { flat = "maxHealth", percent = "maxHealthPercent" },
        ["max magicka"] = { flat = "maxMagicka", percent = "maxMagickaPercent" },
        ["max stamina"] = { flat = "maxStamina", percent = "maxStaminaPercent" },
        ["max magicka and stamina"] = { flat = "maxMagickaStamina", percent = "maxMagickaStaminaPercent" },
        ["max magicka and max stamina"] = { flat = "maxMagickaStamina", percent = "maxMagickaStaminaPercent" },
        ["magicka recovery"] = { flat = "magickaRecovery", percent = "magickaRecoveryPercent" },
        ["stamina recovery"] = { flat = "staminaRecovery", percent = "staminaRecoveryPercent" },
    ["health recovery"] = { flat = "healthRecovery", percent = "healthRecoveryPercent" },
        ["healing done"] = { percent = "healingDone" }, ["healing received"] = { percent = "healingTaken" },
        ["healing taken"] = { percent = "healingTaken" },
        ["critical damage and healing"] = { percent = "critDamage" },
}
-- Recognize only a complete unconditional sentence. Weapon and armor passives
-- are excluded at the call site because their tooltips can imply equipment.
function P.StaticRule(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local label, raw, suffix = text:match("^%s*increases your ([%a%s]+) by%s+([%d,%.]+)(%%?)%.?%s*$")
    local rule = label and staticNames[label]
    local value = raw and tonumber((raw:gsub(",", "")))
    local stat = rule and (suffix == "%" and rule.percent or (suffix == "" and rule.flat))
    if not stat or not value or value <= 0 or (suffix == "%" and value > 100) then return nil end
    return { stat = stat, value = suffix == "%" and value / 100 or value }
end
-- These passives affect several recovery stats at once. Match the complete
-- stat list and unit so a changed tooltip cannot silently affect one pool.
local recoveryRules = {
    [45103] = "health, stamina, and magicka recovery", [36549] = "health, stamina, and magicka recovery",
    [45188] = "health, magicka, and stamina recovery", [31419] = "health, magicka, and stamina recovery",
    [86067] = "magicka and stamina recovery", [86066] = "magicka and stamina recovery",
    [185239] = "magicka and stamina recovery", [185238] = "magicka and stamina recovery",
}
function P.RecoveryRule(id, description)
    local expected = recoveryRules[id]
    if not expected then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local label, raw, suffix = text:match("increases your ([%a%s,]+) by%s+([%d,%.]+)(%%?)%.?%s*$")
    local flat = id == 45188 or id == 31419
    local value = raw and tonumber((raw:gsub(",", "")))
    if label ~= expected or not value or value <= 0 or value > (flat and 1000 or 100)
        or suffix ~= (flat and "" or "%") then return nil end
    local unit = flat and "Recovery" or "RecoveryPercent"
    local rows = {
        { sourceId = id, stat = "magicka" .. unit, value = flat and value or value / 100 },
        { sourceId = id, stat = "stamina" .. unit, value = flat and value or value / 100 },
    }
    if expected:find("health", 1, true) then
        rows[#rows + 1] = { sourceId = id, stat = "health" .. unit, value = flat and value or value / 100 }
    end
    return rows
end
function P.PsychicLesionRule(id, description)
    if id ~= 184873 and id ~= 184870 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local damage, chance = text:match("increasing damage dealt by status effects by%s+([%d%.]+)%% and status effect chance by%s+([%d%.]+)%%")
    damage, chance = tonumber(damage), tonumber(chance)
    if not damage or damage <= 0 or damage > 100 or not chance or chance <= 0 or chance > 100 then return nil end
    return { { sourceId = id, stat = "statusDamageBonus", value = damage / 100 },
        { sourceId = id, stat = "statusChanceBonus", value = chance / 100 } }
end
function P.HideousClarityRule(id, description)
    if id ~= 185243 and id ~= 185240 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("when you generate crux, you restore%s+(%d+)%s+magicka and stamina"))
    if not amount or amount <= 0 or amount > 1000 then return nil end
    return amount
end
function P.HemorrhageRule(id, description)
    if id ~= 45060 and id ~= 36641 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local critical = tonumber(text:match("increases your critical damage by%s+([%d%.]+)%%"))
    local duration = tonumber(text:match("minor savagery.-for%s+([%d%.]+)%s+seconds"))
    if not critical or critical <= 0 or critical > 30 or not duration or duration < 1 or duration > 60 then return nil end
    return { critical = critical / 100, duration = duration }
end
function P.NocturnalInspirationRule(id, description)
    if id ~= 263603 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("upgrades rank 2 of hemorrhage", 1, true)
        or not text:find("chance is equal to your weapon critical chance", 1, true)
        or not text:find("while in combat", 1, true) then return nil end
    local ultimate = tonumber(text:match("generate%s+(%d+)%s+ultimate"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if ultimate ~= 2 or cooldown ~= 0.3 then return nil end
    return { ultimate = ultimate, cooldown = cooldown }
end
function P.MasterAssassinRule(id, description)
    if id ~= 45038 and id ~= 36616 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local rating, percent = text:match("critical chance rating against enemies you are flanking by%s+([%d,]+), increasing your chance to critically strike by%s+|?([%d%.]+)%%")
    rating, percent = rating and tonumber((rating:gsub(",", ""))), tonumber(percent)
    if not rating or rating < 1 or rating > 10000 or not percent or percent <= 0 or percent > 30 then return nil end
    return { rating = rating, chance = percent / 100 }
end
function P.PiercingSpearRule(id, description)
    if id ~= 44046 and id ~= 31698 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local critical = tonumber(text:match("increases your critical damage by%s+([%d%.]+)%%"))
    local blocking = tonumber(text:match("damage done to blocking players by%s+([%d%.]+)%%"))
    if not critical or critical <= 0 or critical > 30 or not blocking or blocking <= 0 or blocking > 30 then return nil end
    return { critical = critical / 100, blocking = blocking / 100 }
end
function P.EnergizedRule(id, description)
    if id ~= 45190 and id ~= 31421 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local bonus = tonumber(text:match("increases your physical and shock damage by%s+([%d%.]+)%%"))
    return bonus and bonus > 0 and bonus <= 30 and bonus / 100 or nil
end
function P.GlacialObstinanceRule(id, description, winterLineId)
    if id ~= 263521 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local power, duration = text:match("grant%s+([%d%.]+)%% weapon and spell damage for%s+([%d%.]+)%s+seconds if you are at full health after the heal")
    power, duration = tonumber(power), tonumber(duration)
    if power ~= 15 or duration ~= 10 then return nil end
    return { power = power / 100, duration = duration, winterLineId = winterLineId }
end

function P.WinterEmbraceLine()
    if not GetSpecificSkillAbilityKeysByAbilityId or not GetSkillLineId then return nil end
    -- Crystallized Shield is a Winter's Embrace ability.
    local skillType, line = GetSpecificSkillAbilityKeysByAbilityId(86135)
    return skillType and line and GetSkillLineId(skillType, line) or nil
end

function P.RestoreGlacialObstinance(snapshot, rule, bond, visible)
    if not rule or not bond then return end
    snapshot.glacialObstinance = rule
    if not visible or visible.indefinite or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0 then return end
    snapshot.effects["passive:glacial-obstinance"] = { expires = visible.remaining, timedPowerPercent = rule.power }
    local seen = {}
    local function baseline(stats)
        if stats and not seen[stats] then
            stats.baselineTimedPowerPercent = math.max(stats.baselineTimedPowerPercent or 0, rule.power)
            seen[stats] = true
        end
    end
    baseline(snapshot.stats)
    for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
end

function P.BondPower(state)
    local rule, health = state.glacialObstinance, state.pools.health
    if not rule or not health or health.max <= 0 or health.current < health.max - 0.00001 then return nil end
    return { kind = "buff", key = "passive:glacial-obstinance", duration = rule.duration, timedPowerPercent = rule.power }
end

function P.BondWinterCast(state, action)
    local rule = state.glacialObstinance
    return rule and state.bondWithNature and rule.winterLineId and action.skillLineId == rule.winterLineId
end

function P.TundrasMawRule(id, description)
    if id ~= 263519 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local duration, critical = text:match("upgrades chilled to also apply major brittle for%s+([%d%.]+)%s+seconds, increasing their critical damage taken by%s+([%d%.]+)%%")
    duration, critical = tonumber(duration), tonumber(critical)
    if duration ~= 2.1 or critical ~= 20 then return nil end
    return { duration = duration }
end

function P.GlacialPresenceRule(id, description)
    if id ~= 86192 and id ~= 86191 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local chance = tonumber(text:match("chance to apply the chilled status effect by%s+([%d%.]+)%%"))
    local rawDamage = text:match("increases its damage by%s+([%d,]+)")
        or text:match("increases its damage done by%s+([%d,]+)")
    local damage = rawDamage and tonumber((rawDamage:gsub(",", "")))
    if not chance or chance <= 0 or chance > 1000 or not damage or damage <= 0 or damage > 5000
        or not text:find("scales off the higher of your weapon or spell damage", 1, true) then return nil end
    return { chance = chance / 100, damage = damage }
end
-- The passive tooltip is read with the current live sheet. Preserve its
-- initial power so later snapshots and alternate bars can rescale the flat bonus.
function P.GlacialPresenceStats(stats)
    local rule = P.Get().glacialPresence
    local power = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
    if not rule or power <= 0 then return end
    rule.powerBaseline = rule.powerBaseline or power
    stats.glacialChilledChance = rule.chance
    stats.glacialChilledDamage = rule.damage * power / rule.powerBaseline
    stats.glacialChilledPowerBaseline = power
end
function P.NaturesGiftRule(id, description, lineId)
    if (id ~= 85879 and id ~= 85878) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local magicka, stamina = text:match("when you overheal yourself or an ally with a green balance ability, you gain%s+(%d+)%s+magicka and%s+(%d+)%s+stamina")
    local cooldown = tonumber(text:match("up to once every%s+([%d%.]+)%s+second"))
    magicka, stamina = tonumber(magicka), tonumber(stamina)
    if not magicka or not stamina or magicka <= 0 or magicka > 2000 or stamina <= 0 or stamina > 2000
        or not cooldown or cooldown < 1 or cooldown > 30 then return nil end
    return { id = id, lineId = lineId, magicka = magicka, stamina = stamina, cooldown = cooldown }
end
function P.BountifulHarvestRule(id, description)
    if id ~= 263523 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local duration, amount, cooldown = text:match("upgrades rank 2 of nature's gift to grant you and your group members major heroism for%s+([%d%.]+)%s+seconds and an additional%s+([%d]+)%s+magicka and stamina, up to once every%s+([%d%.]+)%s+seconds")
    duration, amount, cooldown = tonumber(duration), tonumber(amount), tonumber(cooldown)
    if duration ~= 3 or amount ~= 125 or cooldown ~= 2 then return nil end
    return { duration = duration, amount = amount, cooldown = cooldown }
end

function P.ApplyBountifulHarvest(state, rule)
    local hero = CombatCueDefinitions.Heroism("major heroism", rule.duration)
    local function grant(effects, player)
        local prior = effects[hero.key]
        effects[hero.key] = { expires = math.max(state.t + rule.duration, prior and prior.expires or 0),
            trackName = "major heroism", namedBuff = true, projected = true, interval = hero.interval,
            nextTick = player and (prior and prior.nextTick and prior.nextTick > state.t and prior.nextTick or state.t + hero.interval) or nil,
            component = player and hero or nil, multiplier = 1 }
    end
    grant(state.effects, true)
    for _, ally in ipairs(state.groupPools or {}) do
        if not ally.projectedDead and ally.current > 0 then
            ally.effects = ally.effects or {}
            grant(ally.effects, false)
        end
    end
end

function P.ObserveBountifulHarvest(name, now)
    if string.lower(name or "") == "bountiful harvest" and CombatCueState.Finite(now) and P.Get().bountifulHarvest then
        bountifulHarvestAt = now
    end
end

function P.ObserveNaturesGift(name, now)
    if string.lower(name or "") == "nature's gift" and CombatCueState.Finite(now) and P.Get().naturesGift then
        natureGiftAt = now
    end
end
function P.ShadowBarrierRule(id, description, lineId)
    if (id ~= 45071 and id ~= 18866) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local base = tonumber(text:match("casting a shadow ability grants you major resolve for%s+([%d%.]+)%s+seconds"))
    local per = tonumber(text:match("duration is increased by%s+([%d%.]+)%s+seconds for each piece of heavy armor equipped"))
    if not base or base < 1 or base > 30 or not per or per <= 0 or per > 5 then return nil end
    return { lineId = lineId, base = base, per = per }
end
function P.ShadowBarrierDuration(rule, gear)
    if not rule or not gear or not ARMORTYPE_HEAVY then return nil end
    for _, bar in pairs(gear.bars or {}) do
        local count = 0
        for _, item in ipairs(bar.items or {}) do
            if not item.bar and item.armorType == ARMORTYPE_HEAVY then count = count + 1 end
        end
        return rule.base + math.min(7, count) * rule.per
    end
    return nil
end
function P.BloodMagicRule(id, description, lineId)
    if (id ~= 31383 and id ~= 45172) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local raw = text:match("cast a dark magic ability with a cost, you heal for%s+([%d,]+)%s+health")
    local heal = raw and tonumber((raw:gsub(",", "")))
    local bonus, duration = text:match("higher of your max magicka or stamina is increased by%s+([%d%.]+)%%%s+for%s+([%d%.]+)%s+seconds")
    bonus, duration = tonumber(bonus), tonumber(duration)
    if not heal or heal <= 0 or heal > 10000 or not bonus or bonus <= 0 or bonus > 20
        or not duration or duration < 1 or duration > 30 then return nil end
    return { lineId = lineId, heal = heal, bonus = bonus / 100, duration = duration }
end
function P.ExploitationRule(id, description, lineId)
    if (id ~= 31389 and id ~= 45181) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local pen, duration = text:match("grants you and your group%s+([%d,]+)%s+offensive penetration for%s+([%d%.]+)%s+seconds")
    pen, duration = tonumber(((pen or ""):gsub(",", ""))), tonumber(duration)
    if not text:find("dark magic skill", 1, true) or not pen or pen <= 0 or pen > 10000
        or not duration or duration < 1 or duration > 60 then return nil end
    return { lineId = lineId, penetration = pen, duration = duration, rank2 = id == 45181 }
end
function P.FontRule(id, description)
    if id ~= 263871 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("upgrades rank 2 of exploitation", 1, true)
        or not text:find("any sorcerer ability", 1, true) then return nil end
    local duration = tonumber(text:match("weapon and spell damage by%s+[%d%.]+%%%s+for%s+([%d%.]+)%s+seconds"))
    local percent, divisor = text:match("increases by%s+([%d%.]+)%% for every%s+([%d,]+)%s+max magicka or stamina")
    percent, divisor = tonumber(percent), tonumber(((divisor or ""):gsub(",", "")))
    if not duration or duration < 1 or duration > 60 or not percent or percent <= 0 or percent > 5
        or not divisor or divisor < 500 or divisor > 10000 then return nil end
    return { duration = duration, percent = percent / 100, divisor = divisor }
end
function P.FontPercent(rule, magicka, stamina)
    if not rule then return 0 end
    return math.min(1, math.max(magicka or 0, stamina or 0) / rule.divisor * rule.percent)
end
function P.ExploitationEffects(action, magicka, stamina)
    local passives = P.Get()
    local rule, font = passives.exploitation, passives.fontOfPower
    if not rule or not action or action.kind == "light" or action.kind == "heavy" then return {} end
    local upgraded = font and rule.rank2
    local classCast = upgraded and action.class == "sorcerer" and action.classSkill
    if action.skillLineId ~= rule.lineId and not classCast then return {} end
    local effects = { { kind = "buff", key = "passive:exploitation", duration = rule.duration,
        penetrationBonus = rule.penetration } }
    if upgraded then effects[#effects + 1] = { kind = "buff", key = "passive:font-of-power",
        duration = font.duration, timedPowerPercent = P.FontPercent(font, magicka, stamina) } end
    return effects
end
function P.RestoreExploitation(snapshot, names)
    local passives = P.Get()
    local rule, font = passives.exploitation, passives.fontOfPower
    if not rule or not names then return end
    local exploitation = names["exploitation"]
    if exploitation and exploitation.remaining > 0 then
        snapshot.effects["passive:exploitation"] = { expires = exploitation.remaining, penetrationBonus = rule.penetration }
    end
    local visible = names["font of power"]
    if font and rule.rank2 and visible and visible.remaining > 0 then
        local percent = P.FontPercent(font, snapshot.stats.maxMagicka, snapshot.stats.maxStamina)
        snapshot.effects["passive:font-of-power"] = { expires = visible.remaining, timedPowerPercent = percent }
        snapshot.stats.baselineTimedPowerPercent = percent
        for _, stats in pairs(snapshot.statsByBar or {}) do stats.baselineTimedPowerPercent = percent end
    end
end
function P.ConservationRule(id, description)
    if id ~= 263870 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("upgrades rank 2 of blood magic", 1, true)
        or not text:find("excluding cost per tick abilities", 1, true) then return nil end
    local magicka, stamina = text:match("restores%s+([%d,]+)%s+magicka and%s+([%d,]+)%s+stamina")
    magicka, stamina = tonumber(((magicka or ""):gsub(",", ""))), tonumber(((stamina or ""):gsub(",", "")))
    if not magicka or not stamina or magicka <= 0 or stamina <= 0 or magicka > 5000 or stamina > 5000 then return nil end
    return { magicka = magicka, stamina = stamina }
end
function P.BloodMagicStats(stats, live)
    local rule = P.Get().bloodMagic
    if not rule or not live.maxHealth or live.maxHealth <= 0 then return end
    rule.healthBaseline = rule.healthBaseline or live.maxHealth
    stats.bloodMagic = { lineId = rule.lineId, heal = rule.heal, bonus = rule.bonus,
        duration = rule.duration, healthBaseline = rule.healthBaseline }
    local upgrade = P.Get().conservationOfEnergy
    if upgrade and P.Get().bloodMagicRank2 and (live.maxMagicka or 0) > 0 and (live.maxStamina or 0) > 0 then
        upgrade.magickaBaseline = upgrade.magickaBaseline or live.maxMagicka
        upgrade.staminaBaseline = upgrade.staminaBaseline or live.maxStamina
        stats.bloodMagic.conservation = { magicka = upgrade.magicka, stamina = upgrade.stamina,
            magickaBaseline = upgrade.magickaBaseline, staminaBaseline = upgrade.staminaBaseline }
    end
end
function P.RestoreBloodMagic(snapshot, names)
    local rule = P.Get().bloodMagic
    local visible = names and names["blood magic"]
    if not rule or not visible or not visible.remaining or visible.remaining <= 0 then return end
    local pool = (snapshot.stats.maxMagicka or 0) >= (snapshot.stats.maxStamina or 0) and "Magicka" or "Stamina"
    snapshot.effects["passive:blood-magic"] = { expires = visible.remaining, ["max" .. pool .. "Bonus"] = rule.bonus }
    snapshot.stats["baselineMax" .. pool .. "Bonus"] = rule.bonus
    for _, stats in pairs(snapshot.statsByBar or {}) do stats["baselineMax" .. pool .. "Bonus"] = rule.bonus end
end
function P.SummonerRule(id, description)
    if id ~= 31412 and id ~= 45199 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local resources = tonumber(text:match("increases your magicka and stamina by%s+([%d%.]+)%%"))
    local health = tonumber(text:match("increases your max health by%s+([%d%.]+)%% if you have a permanent summoned combat pet active")
        or text:match("increases your max health%s+([%d%.]+)%% if you have a permanent summoned combat pet active"))
    if not resources or resources <= 0 or resources > 20 or not health or health <= 0 or health > 20 then return nil end
    return { resources = resources / 100, health = health / 100 }
end
function P.LastGaspRule(id, description)
    if id ~= 116271 and id ~= 116272 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local raw = text:match("^%s*increases? your max health by%s+([%d,]+)%.?%s*$")
    local amount = raw and tonumber((raw:gsub(",", "")))
    return amount and amount > 0 and amount <= 10000 and amount or nil
end
function P.MaturationRule(id, description)
    if id ~= 85880 and id ~= 85881 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local bonus, duration = text:match("target minor toughness, increasing their max health by%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds")
    bonus, duration = tonumber(bonus), tonumber(duration)
    if not bonus or bonus ~= 10 or not duration or duration < 1 or duration > 30 then return nil end
    return duration
end
-- Nothing Wasted triggers for every consumed corpse, independently of the
-- Ultimate grant's cooldown. Model shared expiration and two-stack decay.
function P.NothingWastedRule(id, description)
    if id ~= 263448 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("upgrades rank 2 of corpse consumption", 1, true)
        or not text:find("stacks decay two at a time", 1, true) then return nil end
    local duration, health, power, cap = text:match("nothing wasted for%s+([%d%.]+)%s+seconds, which increases your max health by%s+([%d%.]+)%% and weapon and spell damage by%s+([%d%.]+)%% per stack, up to%s+([%d]+)%s+times")
    duration, health, power, cap = tonumber(duration), tonumber(health), tonumber(power), tonumber(cap)
    if duration ~= 12 or health ~= 2 or power ~= 2 or cap ~= 10 then return nil end
    return { duration = duration, perStack = health / 100, cap = cap, decay = 2 }
end

local function scheduleNothingWasted(state, nextDecay)
    state.pending = state.pending or {}
    for i = #state.pending, 1, -1 do
        if state.pending[i].key == "passive:nothing-wasted:decay" then table.remove(state.pending, i) end
    end
    if nextDecay then
        state.pending[#state.pending + 1] = { time = nextDecay, key = "passive:nothing-wasted:decay",
            component = { kind = "nothingWastedDecay" }, multiplier = 1 }
    end
end
local function setNothingWasted(state, count, nextDecay)
    local plan = state.nothingWasted
    plan.count, plan.nextDecay = count, nextDecay
    if count > 0 then
        state.effects["passive:nothing-wasted"] = { expires = nextDecay, nothingWastedBonus = count * plan.rule.perStack }
        state.hasMaxResourceBonus = true
    else
        state.effects["passive:nothing-wasted"] = nil
    end
    scheduleNothingWasted(state, count > 0 and nextDecay or nil)
end
function P.GrantNothingWasted(state, count)
    local plan = state.nothingWasted
    if not plan or not CombatCueState.Finite(count) or count <= 0 then return false end
    local current = plan.nextDecay and plan.nextDecay > state.t and plan.count or 0
    setNothingWasted(state, math.min(plan.rule.cap, current + math.floor(count)), state.t + plan.rule.duration)
    return true
end
function P.DecayNothingWasted(state)
    local plan = state.nothingWasted
    if not plan or not plan.nextDecay or state.t + 0.00001 < plan.nextDecay then return false end
    local count = math.max(0, plan.count - plan.rule.decay)
    setNothingWasted(state, count, count > 0 and state.t + plan.rule.duration or nil)
    return true
end
function P.RestoreNothingWasted(snapshot, rule, corpse, visible)
    if not rule or not corpse or corpse.id ~= 116285 then return end
    snapshot.nothingWasted = { rule = rule, count = 0 }
    if not visible or visible.indefinite or not CombatCueState.Finite(visible.remaining)
        or visible.remaining <= 0 or not CombatCueState.Finite(visible.stacks) then return end
    local count = math.min(rule.cap, math.floor(visible.stacks))
    if count <= 0 then return end
    setNothingWasted(snapshot, count, math.min(rule.duration, visible.remaining))
    local bonus, seen = count * rule.perStack, {}
    local function baseline(stats)
        if not stats or seen[stats] then return end
        seen[stats] = true
        stats.baselineMaxHealthBonus = (stats.baselineMaxHealthBonus or 0) + bonus
        stats.baselineTimedPowerPercent = (stats.baselineTimedPowerPercent or 0) + bonus
    end
    baseline(snapshot.stats)
    for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
end

function P.CorpseConsumptionRule(id, description)
    if id ~= 116284 and id ~= 116285 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("when you consume a corpse, you generate%s+(%d+)%s+ultimate"))
    local cooldown = tonumber(text:match("this effect can occur once every%s+([%d%.]+)%s+seconds"))
    if not amount or amount < 1 or amount > 50 or not cooldown or cooldown < 1 or cooldown > 60 then return nil end
    return { id = id, amount = amount, cooldown = cooldown }
end
function P.ObserveCorpseConsumption(name, now)
    if string.lower(name or "") == "corpse consumption" and CombatCueState.Finite(now) and P.Get().corpseConsumption then
        corpseConsumptionAt = now
    end
end
function P.AcceleratedGrowthRule(id, description, lineId)
    if (id ~= 85882 and id ~= 85883) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local threshold = tonumber(text:match("heal yourself or an ally under%s+([%d%.]+)%% health with a green balance ability"))
    local duration = tonumber(text:match("major mending.-for%s+([%d%.]+)%s+seconds"))
    local bonus = tonumber(text:match("increasing your healing done by%s+([%d%.]+)%%"))
    if not threshold or threshold <= 0 or threshold >= 100 or not duration or duration <= 0 or duration > 30 or bonus ~= 16 then return nil end
    return { lineId = lineId, threshold = threshold / 100, duration = duration }
end
function P.CircumventedFateRule(id, description)
    if id ~= 184930 and id ~= 184932 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local duration = tonumber(text:match("granting you and your group members minor evasion for%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("this effect can occur once every%s+([%d%.]+)%s+seconds"))
    if not duration or duration < 1 or duration > 30 or not cooldown or cooldown < 1 or cooldown > 30 then return nil end
    return { duration = duration, cooldown = cooldown }
end
function P.ObserveClassCast(id, now)
    local rule = P.Get().circumventedFate
    if not rule or not CombatCueState.Finite(now) then return end
    local class, isClass = P.SkillClass(id)
    if isClass and class == "arcanist" and (not circumventedAt or now >= circumventedAt + rule.cooldown) then
        circumventedAt = now
    end
end
-- A single recovery bonus is shared across the active Necromancer summons.
function P.UndeadConfederateRule(id, description)
    if id ~= 116282 and id ~= 116283 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("while you have a sacrificial bones, skeletal mage, or spirit mender active", 1, true) then return nil end
    local raw = text:match("health, magicka, and stamina recovery is increased by%s+([%d,]+)")
    local amount = raw and tonumber((raw:gsub(",", "")))
    return amount and amount > 0 and amount <= 1000 and amount or nil
end
function P.AttachUndeadRecovery(effect, key, id)
    if not effect or type(id) ~= "number" or (key ~= "summon:necromancer"
        and key ~= "summon:spirit-mender" and key ~= "skill:sacrifice:buff") then return end
    local amount = P.Get().undeadConfederate
    if not amount then return end
    local family = CombatCuePatch51.Family(id)
    if (key == "summon:necromancer" and family == "skeletal-mage")
        or (key == "summon:spirit-mender" and family == "spirit-mender")
        or (key == "skill:sacrifice:buff" and family == "sacrifice") then
        effect.flatRecovery = { health = amount, magicka = amount, stamina = amount }
        effect.flatRecoveryGroup = "undead-confederate"
    end
end
function P.WellspringRule(id, description, lineId)
    if (id ~= 185033 and id ~= 185036) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local raw = text:match("health, magicka, and stamina recovery by%s+([%d,]+)%s+for each soldier of apocrypha ability slotted")
    local amount = raw and tonumber((raw:gsub(",", "")))
    if not amount or amount <= 0 or amount > 1000 then return nil end
    return { id = id, lineId = lineId, amount = amount }
end
function P.HealingTidesRule(id, description)
    if id ~= 185185 and id ~= 185186 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("healing done by%s+([%d%.]+)%% for each active crux"))
    return amount and amount > 0 and amount <= 10 and amount / 100 or nil
end
function P.BalancedWarriorRule(id, description)
    if id ~= 31565 and id ~= 44732 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if not text:find("armor for each templar ability slotted", 1, true)
        or not text:find("weapon and spell damage based on your total armor", 1, true) then return nil end
    local rank = id == 44732 and 2 or 1
    return { id = id, armorPer = 0.01 * rank, armorScale = 0.002 * rank, slotPower = 37.5 * rank }
end
function P.IlluminateRule(id, description, lineId)
    if (id ~= 31743 and id ~= 45215) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local armor, duration = text:match("casting a dawn's wrath ability grants you and your group%s+([%d,]+)%s+armor for%s+([%d%.]+)%s+seconds")
    armor, duration = tonumber(((armor or ""):gsub(",", ""))), tonumber(duration)
    if not armor or armor <= 0 or armor > 10000 or not duration or duration <= 0 or duration > 60 then return nil end
    return { id = id, lineId = lineId, armor = armor, duration = duration }
end
function P.BrightHarbingerRule(id, description)
    if id ~= 263587 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("upgrades rank 2 of illuminate", 1, true) or not text:find("doubles for you", 1, true) then return nil end
    local power = tonumber(text:match("([%d]+)%s+weapon and spell damage to allies"))
    if power ~= 300 then return nil end
    return { allyPower = power, playerPower = power * 2 }
end
function P.ApplyBrightHarbinger(state, illuminate)
    local rule = P.Get().brightHarbinger
    local base = P.Get().illuminate
    if not rule or not base or base.id ~= 45215 or not illuminate then return end
    state.effects["passive:bright-harbinger"] = { expires = state.t + base.duration, powerBonus = rule.playerPower }
    for _, ally in ipairs(state.groupPools or {}) do
        if not ally.projectedDead and ally.current > 0 then
            ally.effects = ally.effects or {}
            ally.effects["passive:bright-harbinger"] = { expires = state.t + base.duration, powerBonus = rule.allyPower }
        end
    end
end
function P.IlluminateBuff(action)
    local rule = P.Get().illuminate
    if not rule or not action or action.skillLineId ~= rule.lineId then return nil end
    return { kind = "buff", key = "skill:illuminate:armor", duration = rule.duration, armorBonus = rule.armor }
end
function P.RestoreIlluminate(snapshot, names)
    local rule = P.Get().illuminate
    local visible = names and names["illuminate"]
    if not rule or not visible or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0 then return false end
    snapshot.effects["skill:illuminate:armor"] = { expires = math.min(rule.duration, visible.remaining), armorBonus = rule.armor }
    local bright = P.Get().brightHarbinger
    if bright and rule.id == 45215 then
        snapshot.effects["passive:bright-harbinger"] = { expires = math.min(rule.duration, visible.remaining), powerBonus = bright.playerPower }
    end
    return true
end
function P.SpearWallRule(id, description, lineId)
    if (id ~= 31708 and id ~= 44721) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local duration = tonumber(text:match("gain minor berserk and minor protection for%s+([%d%.]+)%s+seconds"))
    if not duration or duration <= 0 or duration > 30 then return nil end
    return { lineId = lineId, duration = duration }
end
function P.SpearWallDuration(action)
    local rule = P.Get().spearWall
    if rule and action and action.skillLineId == rule.lineId then return rule.duration end
    return nil
end
function P.BurnishedScalesRule(id, description)
    if id ~= 29455 and id ~= 44922 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local percent = tonumber(text:match("increases the amount of damage you block by%s+([%d%.]+)%%"))
    return percent and percent > 0 and percent <= 30 and percent / 100 or nil
end
function P.BlockBonus()
    local passives = P.Get()
    return (passives.burnishedScales or 0) + (passives.piercingCold and passives.piercingCold.block or 0)
end
function P.CurativeCurseRule(id, description)
    if id ~= 116286 and id ~= 116287 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local percent = tonumber(text:match("while you have a negative effect on you, your healing done is increased by%s+([%d%.]+)%%"))
    return percent and percent > 0 and percent <= 30 and percent / 100 or nil
end
function P.MendingRule(id, description)
    if id ~= 45206 and id ~= 31751 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local maximum = tonumber(text:match("increases your healing done by up to%s+([%d%.]+)%%, in proportion to the severity of the target's wounds"))
    return maximum and maximum > 0 and maximum <= 30 and maximum / 100 or nil
end
function P.FateRealignedRule(id, description)
    if id ~= 263398 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local cooldown = tonumber(text:match("up to once every%s+([%d%.]+)%s+seconds"))
    local power, duration = text:match("you gain%s+([%d,]+)%s+weapon and spell damage for%s+([%d%.]+)%s+seconds")
    power, duration = tonumber(((power or ""):gsub(",", ""))), tonumber(duration)
    if not text:find("upgrades rank 2 of implacable outcome to generate maximum crux", 1, true)
        or not cooldown or cooldown < 1 or cooldown > 60 or not power or power < 1 or power > 2000
        or not duration or duration < 1 or duration > 60 then return nil end
    return { cooldown = cooldown, power = power, duration = duration }
end

function P.ObserveFateRealigned(name, now)
    if string.lower(name or "") == "fate realigned" and CombatCueState.Finite(now) and P.Get().fateRealigned then
        fateRealignedAt = now
    end
end

function P.RestoreFateRealigned(snapshot, visible, now, rule)
    if not rule or not CombatCueState.Finite(now) then return end
    local observedAt = fateRealignedAt
    if visible and not visible.indefinite and CombatCueState.Finite(visible.remaining) and visible.remaining > 0 then
        local remaining = math.min(rule.duration, visible.remaining)
        local inferred = now - (rule.duration - remaining)
        observedAt = math.max(observedAt or -math.huge, inferred)
        snapshot.effects["passive:fate-realigned"] = { expires = remaining, powerBonus = rule.power }
        local seen = {}
        local function baseline(stats)
            if stats and not seen[stats] then
                stats.baselinePowerBonus = (stats.baselinePowerBonus or 0) + rule.power
                seen[stats] = true
            end
        end
        baseline(snapshot.stats)
        for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
    end
    snapshot.fateRealigned = { cooldown = rule.cooldown, power = rule.power, duration = rule.duration,
        readyAt = math.max(0, (observedAt or -math.huge) + rule.cooldown - now) }
end

function P.BoomingVoiceRule(id, description)
    if id ~= 240268 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount, duration, delay = text:match("activating rank 2 of the storm voice now also grants%s+([%d%.]+)%s+health, magicka, and stamina recovery for every ultimate spent for%s+([%d%.]+)%s+seconds after a delay of%s+([%d%.]+)%s+seconds")
    amount, duration, delay = tonumber(amount), tonumber(duration), tonumber(delay)
    if amount ~= 5 or duration ~= 10 or delay ~= 15 then return nil end
    return { perUltimate = amount, duration = duration, delay = delay }
end

function P.BoomingVoiceEffect(rule, paid)
    if not rule or not CombatCueState.Finite(paid) or paid <= 0 then return nil end
    local amount = rule.perUltimate * paid
    return { kind = "buff", key = "passive:booming-voice", duration = rule.duration,
        flatRecovery = { health = amount, magicka = amount, stamina = amount } }
end

function P.QueueBoomingVoice(state, rule, paid, time)
    local effect = P.BoomingVoiceEffect(rule, paid)
    if not effect or not CombatCueState.Finite(time) then return end
    state.pending = state.pending or {}
    state.pending[#state.pending + 1] = { time = time, key = effect.key, sourceId = "passive:booming-voice",
        component = effect, multiplier = 1 }
end

function P.ScheduleBoomingVoice(state, ultimate, paid)
    if not state.boomingVoice or not ultimate then return end
    P.QueueBoomingVoice(state, state.boomingVoice, paid, state.t + state.boomingVoice.delay)
end

function P.RestoreBoomingVoice(snapshot, actions, uses, bars, now, visible, rule, storm)
    if not rule or not storm or storm.id ~= 44953 or not CombatCueState.Finite(now) then return end
    snapshot.boomingVoice = rule
    local seen, active, latest = {}, nil, -math.huge
    for _, action in ipairs(actions or {}) do
        local used = uses and uses[action.id]
        local paid = action.costs and action.costs.ultimate
        if action.id and not seen[action.id] and action.isUltimate and bars and bars[action.id] == action.bar
            and CombatCueState.Finite(used) and used <= now and CombatCueState.Finite(paid) and paid > 0 then
            seen[action.id] = true
            local activation = used + (action.cast or 0) + rule.delay
            if activation > now then
                P.QueueBoomingVoice(snapshot, rule, paid, activation - now)
            elseif activation + rule.duration > now and activation > latest then
                active, latest = paid, activation
            end
        end
    end
    if not active or not visible or visible.indefinite or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0 then return end
    local effect = P.BoomingVoiceEffect(rule, active)
    snapshot.effects[effect.key] = { expires = math.min(rule.duration, visible.remaining), flatRecovery = effect.flatRecovery }
    local seenStats = {}
    local function baseline(stats)
        if not stats or seenStats[stats] then return end
        seenStats[stats] = true
        -- Bars may share the live baseline table after SyncBaselines.
        stats.baselineFlatRecovery = CombatCueState.Copy(stats.baselineFlatRecovery or {})
        for pool, amount in pairs(effect.flatRecovery) do
            stats.baselineFlatRecovery[pool] = (stats.baselineFlatRecovery[pool] or 0) + amount
        end
    end
    baseline(snapshot.stats)
    for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
end

function P.LeadFromFrontRule(id, description)
    if id ~= 263247 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local radius, duration, spent = text:match("activating rank 2 of the storm voice grants you and group members within%s+([%d%.]+)%s+meters of you major berserk and protection for%s+([%d%.]+)%s+second per%s+([%d%.]+)%s+ultimate spent")
    radius, duration, spent = tonumber(radius), tonumber(duration), tonumber(spent)
    if radius ~= 28 or duration ~= 1 or spent ~= 15 then return nil end
    return { radius = radius, duration = duration, spent = spent }
end

function P.LeadFromFrontDuration(state, ultimate, paid)
    local rule = state.leadFromFront
    if not rule or not state.stormVoiceRankTwo or not ultimate or not CombatCueState.Finite(paid) or paid <= 0 then return nil end
    return paid / rule.spent * rule.duration
end

function P.RestoreLeadFromFront(snapshot, rule, storm)
    if not rule or not storm or storm.id ~= 44953 then return end
    snapshot.leadFromFront, snapshot.stormVoiceRankTwo = rule, true
end

function P.AbyssalEmergenceRule(id, description)
    if id ~= 263316 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local power, duration = text:match("activating an arcanist ultimate immediately generates maximum crux and grants you%s+([%d,]+)%s+weapon and spell damage for%s+([%d%.]+)%s+seconds")
    power, duration = tonumber(((power or ""):gsub(",", ""))), tonumber(duration)
    if not power or power <= 0 or power > 2000 or not duration or duration < 1 or duration > 30 then return nil end
    return { power = power, duration = duration }
end

function P.AbyssalEmergenceEligible(state, action, ultimate)
    return state.abyssalEmergence ~= nil and ultimate == true and action.class == "arcanist"
end

function P.RestoreAbyssalEmergence(snapshot, visible, rule)
    if not rule then return end
    snapshot.abyssalEmergence = rule
    if not visible or visible.indefinite or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0 then return end
    snapshot.effects["passive:abyssal-emergence"] = { expires = visible.remaining, powerBonus = rule.power }
    local seen = {}
    local function baseline(stats)
        if stats and not seen[stats] then
            stats.baselinePowerBonus = (stats.baselinePowerBonus or 0) + rule.power
            seen[stats] = true
        end
    end
    baseline(snapshot.stats)
    for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
end

function P.CatalystRule(id, description)
    if id ~= 36560 and id ~= 45135 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("after drinking a potion you gain%s+([%d]+)%s+ultimate"))
    if amount ~= (id == 36560 and 11 or 22) then return nil end
    return { ultimate = amount }
end

-- This plan represents a single manually declared potion use.
function P.RestoreCatalyst(snapshot, plan, now, rule)
    if not rule or not plan or not CombatCueState.Finite(plan.time) or not CombatCueState.Finite(now) then return end
    local delay = plan.time - now
    if delay <= 0 or delay > 15 then return end
    snapshot.pending = snapshot.pending or {}
    snapshot.pending[#snapshot.pending + 1] = { time = delay, key = "passive:catalyst",
        sourceId = "passive:catalyst", multiplier = 1,
        component = { kind = "resource", pool = "ultimate", amount = rule.ultimate } }
end

function P.HarnessedQuintessenceRule(id, description)
    if id ~= 184857 and id ~= 184858 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local power, duration = text:match("when you restore magicka or stamina, your weapon and spell damage increase by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds")
    power, duration = tonumber(((power or ""):gsub(",", ""))), tonumber(duration)
    if not power or power <= 0 or power > 2000 or not duration or duration < 1 or duration > 30 then return nil end
    return { power = power, duration = duration }
end

function P.HarnessedQuintessenceTrigger(state, pool, restored, at)
    local rule = state.harnessedQuintessence
    if not rule or (pool ~= "magicka" and pool ~= "stamina") or not restored or restored <= 0 then return false end
    state.effects["passive:harnessed-quintessence"] = {
        expires = (at or state.t) + rule.duration, powerBonus = rule.power, projected = true }
    return true
end

-- Active restores can trigger Harnessed Quintessence. Recovery ticks bypass
-- this helper. Fractional expected procs do not establish a certain buff.
function P.RestoreActiveResource(state, name, amount, certainty, at)
    local pool = state.pools[name]
    if not pool then return 0 end
    local before = pool.current
    pool.current = CombatCueState.Clamp(before + (amount or 0), 0, pool.max)
    local restored = pool.current - before
    if not certainty or certainty >= 0.999 then P.HarnessedQuintessenceTrigger(state, name, restored, at) end
    return restored
end

function P.RestoreHarnessedQuintessence(snapshot, visible, rule)
    if not rule then return end
    snapshot.harnessedQuintessence = rule
    if not visible or visible.indefinite or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0 then return end
    snapshot.effects["passive:harnessed-quintessence"] = {
        expires = visible.remaining, powerBonus = rule.power }
    -- The visible bonus is already in the character sheet. Subtract it from
    -- the modeled modifier delta after expiration on every bar.
    local seen = {}
    local function baseline(stats)
        if stats and not seen[stats] then
            stats.baselinePowerBonus = (stats.baselinePowerBonus or 0) + rule.power
            seen[stats] = true
        end
    end
    baseline(snapshot.stats)
    for _, stats in pairs(snapshot.statsByBar or {}) do baseline(stats) end
end

function P.RebateRule(id, description, lineId)
    if (id ~= 31398 and id ~= 45198) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(((text:match("you restore%s+([%d,]+)%s+magicka or stamina when one of your non%-ultimate daedric summoning abilities end") or ""):gsub(",", "")))
    if not amount or amount < 1 or amount > 10000 or not text:find("dictated by the ability's cost", 1, true) then return nil end
    return { lineId = lineId, amount = amount }
end

-- Curse and Prey have an explicit final detonation in the current model.
-- Other Daedric Summoning endings need separate evidence.
function P.RebateWindow(action, rule)
    if not rule or not action or action.isUltimate or action.kind == "ultimate" or action.skillLineId ~= rule.lineId then return nil end
    local family = CombatCuePatch51.Family(action.id)
    if family ~= "curse" and family ~= "daedric-prey" then return nil end
    local duration = 0
    for _, effect in ipairs(action.effects or {}) do
        if effect.kind == "direct" and (effect.replaceKey == "daedric-curse:first" or effect.replaceKey == "daedric-curse:second") then
            duration = math.max(duration, effect.delay or 0)
        end
    end
    return duration > 0 and duration or nil
end

function P.RebatePool(action)
    local costs = action and action.costs or {}
    local magicka, stamina = (costs.magicka or 0) > 0, (costs.stamina or 0) > 0
    if magicka == stamina then return nil end
    return magicka and "magicka" or "stamina"
end

function P.QueueRebate(state, time, pool, rule)
    local key = "passive:rebate:curse"
    state.pending = state.pending or {}
    for i = #state.pending, 1, -1 do
        if state.pending[i].key == key then table.remove(state.pending, i) end
    end
    if not pool or not rule or not CombatCueState.Finite(time) or time <= (state.t or 0) then return end
    state.pending[#state.pending + 1] = { time = time, key = key, sourceId = "passive:rebate", multiplier = 1,
        component = { kind = "resource", pool = pool, amount = rule.amount } }
end

function P.ScheduleRebate(state, action)
    local duration = P.RebateWindow(action, state.rebate)
    if duration then P.QueueRebate(state, state.t + duration, P.RebatePool(action), state.rebate) end
end

function P.RestoreRebate(snapshot, actions, uses, epochs, epoch, now, rule)
    if not rule then return end
    snapshot.rebate = rule
    local latest, selected, duration
    for _, action in ipairs(actions or {}) do
        local window, used = P.RebateWindow(action, rule), uses and uses[action.id]
        if window and CombatCueState.Finite(used) and now >= used and epochs and epochs[action.id] == epoch
            and (not latest or used > latest) then latest, selected, duration = used, action, window end
    end
    if selected and latest + (selected.cast or 0) + duration > now then
        P.QueueRebate(snapshot, latest + (selected.cast or 0) + duration - now, P.RebatePool(selected), rule)
    end
end

function P.BondWithNatureRule(id, description, lineId)
    if (id ~= 86064 and id ~= 86065) or not lineId or lineId <= 0 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber((((text:match("anytime one of your animal companion skills end, you are healed for%s+([%d,]+)%s+health") or text:match("when one of your animal companion skills end, you are healed for%s+([%d,]+)%s+health")) or ""):gsub(",", "")))
    if not amount or amount < 100 or amount > 20000 then return nil end
    return { lineId = lineId, heal = amount }
end

-- Use the longest known component duration. Instant effects have no established
-- end event here, so they do not receive a speculative heal.
function P.BondWindow(action, rule)
    if not rule or not action or not action.id or action.skillLineId ~= rule.lineId then return nil end
    local duration = 0
    for _, effect in ipairs(action.effects or {}) do
        if effect.duration and effect.duration > 0 then
            duration = math.max(duration, (effect.delay or 0) + effect.duration)
        elseif effect.delay and effect.delay > 0 then
            duration = math.max(duration, effect.delay)
        end
    end
    return duration > 0 and duration or nil
end

function P.QueueBondWithNature(state, id, time, rule)
    if not rule or not id or not CombatCueState.Finite(time) or time <= (state.t or 0) then return end
    local key = "passive:bond-with-nature:" .. tostring(id)
    for i = #(state.pending or {}), 1, -1 do
        if state.pending[i].key == key then table.remove(state.pending, i) end
    end
    state.pending = state.pending or {}
    state.pending[#state.pending + 1] = { time = time, key = key, sourceId = "passive:bond-with-nature",
        component = { kind = "heal", amount = rule.heal, powerScaling = false, isProc = true, bondWithNature = true }, multiplier = 1 }
end

function P.ScheduleBondWithNature(state, action)
    local duration = P.BondWindow(action, state.bondWithNature)
    if duration then P.QueueBondWithNature(state, action.id, state.t + duration, state.bondWithNature) end
end

function P.RestoreBondWithNature(snapshot, actions, rule)
    if not rule then return end
    snapshot.bondWithNature = rule
    for _, action in ipairs(actions or {}) do
        if P.BondWindow(action, rule) then
            local ending = 0
            for _, effect in pairs(snapshot.effects or {}) do
                if effect.sourceId == action.id and effect.expires then ending = math.max(ending, effect.expires) end
            end
            if ending > 0 then P.QueueBondWithNature(snapshot, action.id, ending, rule) end
        end
    end
end

-- Icy Aura requires a confirmed melee assumption because combat events do
-- not identify the range of an incoming hit. Each observed hit has its own
-- expiry. Future hits use the selected attacker's measured direct-hit rate.
function P.IcyAuraRule(id, description)
    if id ~= 86193 and id ~= 86194 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    if not text:find("direct damage from an enemy in melee range", 1, true)
        or not text:find("major maim", 1, true) then return nil end
    local duration = tonumber(text:match("bite of winter to them for%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("up to%s+([%d]+)%s+stacks"))
    local maim = tonumber(text:match("major maim for%s+([%d%.]+)%s+seconds"))
    local reduction = tonumber(text:match("damage done by%s+([%d%.]+)%%"))
    local expected = id == 86193 and 1.5 or 3
    if duration ~= expected or maim ~= expected or cap ~= 5 or reduction ~= 10 then return nil end
    return { duration = duration, cap = cap, maim = maim }
end

function P.PlanIcyAura(snapshot, rule, events, now, targetId, melee)
    local rate = snapshot.incoming and snapshot.incoming.directTargetRate or 0
    if not rule or not melee or not CombatCueState.Finite(targetId) or targetId <= 0 or not CombatCueState.Finite(now)
        or not CombatCueState.Finite(rate) or rate <= 0 then return end
    local hits, last = {}, nil
    for _, event in ipairs(events or {}) do
        if event.direct and event.sourceId == targetId and CombatCueState.Finite(event.time)
            and event.time <= now and now - event.time < rule.duration then
            hits[#hits + 1] = event.time - now
            last = math.max(last or -math.huge, event.time - now)
        end
    end
    local interval = math.max(0.25, 1 / rate)
    snapshot.icyAura = { rule = rule, hits = hits, interval = interval,
        nextAt = math.max(0.001, interval + (last or 0)) }
end

function P.IcyAuraNext(state)
    return state.icyAura and state.icyAura.nextAt
end

function P.TriggerIcyAura(state, now)
    local plan = state.icyAura
    if not plan or now + 0.00001 < plan.nextAt then return end
    local hits = {}
    for _, at in ipairs(plan.hits) do
        if now - at < plan.rule.duration then hits[#hits + 1] = at end
    end
    hits[#hits + 1] = now
    while #hits > plan.rule.cap do table.remove(hits, 1) end
    plan.hits, plan.nextAt = hits, now + plan.interval
    if #hits == plan.rule.cap then
        local maim = CombatCueEffects.NamedDebuff("major maim", plan.rule.maim)
        maim.expires = now + plan.rule.maim
        state.effects["passive:icy-aura:maim"] = maim
    end
end

function P.PersistenceRule(id, description)
    if id ~= 31378 and id ~= 45165 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("after blocking an attack, your next health, magicka, or stamina ability costs%s+([%d%.]+)%% less"))
    local expected = id == 31378 and 9 or 18
    if amount ~= expected then return nil end
    return { reduction = amount / 100 }
end

-- Only paid non-ultimate abilities can use the modeled reduction.
function P.PersistenceEligible(action, costs)
    if not action or action.isUltimate or action.kind == "ultimate" or action.kind == "heavy" or action.kind == "light"
        or (costs.ultimate or 0) > 0 then return false end
    return (costs.health or 0) > 0 or (costs.magicka or 0) > 0 or (costs.stamina or 0) > 0
end

function P.NormalizePersistenceCost(action, visible, rule)
    if not rule or not visible or visible.indefinite or not CombatCueState.Finite(visible.remaining)
        or visible.remaining <= 0 or not P.PersistenceEligible(action, action.costs or {}) then return end
    for _, pool in ipairs({ "health", "magicka", "stamina" }) do
        if action.costs[pool] then action.costs[pool] = action.costs[pool] / (1 - rule.reduction) end
    end
end

function P.RestorePersistence(snapshot, visible, rule)
    if not rule then return end
    snapshot.persistenceRule = rule
    -- Historical four-second window is an estimate for future declared blocks.
    -- Prefer a measured duration whenever the current effect exposes one.
    snapshot.persistenceDuration = 4
    if visible and not visible.indefinite and CombatCueState.Finite(visible.remaining) and visible.remaining > 0 then
        if CombatCueState.Finite(visible.duration) and visible.duration >= 0.1 and visible.duration <= 30 then
            snapshot.persistenceDuration = visible.duration
        end
        snapshot.effects["passive:persistence"] = { expires = visible.remaining, projected = true }
    end
end

function P.PersistenceBlock(state, hitAt)
    if not state.persistenceRule then return end
    local expires = hitAt + (state.persistenceDuration or 4)
    if expires > state.t then state.effects["passive:persistence"] = { expires = expires, projected = true } end
end

function P.PersistenceCost(state, action, costs)
    local effect = state.effects["passive:persistence"]
    local rule = state.persistenceRule
    if not rule or not effect or effect.expires <= state.t or not P.PersistenceEligible(action, costs) then return false end
    for _, pool in ipairs({ "health", "magicka", "stamina" }) do
        if costs[pool] then costs[pool] = costs[pool] * (1 - rule.reduction) end
    end
    return true
end

function P.ImplacableOutcomeRule(id, description)
    if id ~= 185058 and id ~= 185050 then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local amount = tonumber(text:match("when you consume crux, gain%s+(%d+)%s+ultimate"))
    local cooldown = tonumber(text:match("this effect can occur once every%s+([%d%.]+)%s+seconds"))
    if not amount or amount < 1 or amount > 10 or not cooldown or cooldown < 1 or cooldown > 30 then return nil end
    return { amount = amount, cooldown = cooldown }
end
function P.ObserveImplacableOutcome(name, now)
    if string.lower(name or "") == "implacable outcome" and CombatCueState.Finite(now) and P.Get().implacableOutcome then
        implacableAt = now
    end
end
function P.RestoreImplacableOutcome(snapshot, now)
    local rule = P.Get().implacableOutcome
    if rule then
        snapshot.implacableOutcome = { amount = rule.amount, cooldown = rule.cooldown,
            readyAt = math.max(0, (implacableAt or -math.huge) + rule.cooldown - now) }
    end
end
function P.StaticLedger()
    return P.Get().staticPassives or {}
end
function P.Get()
    if cache then return cache end
    local result = { purchased = {}, lines = {}, fingerprint = "passives" }
    cache = result
    if not GetNumSkillTypes or not GetNumSkillLines or not GetNumSkillAbilities
        or not GetSkillAbilityInfo or not GetSkillAbilityId then return result end
    local fingerprint = { "passives" }
    for skillType = 1, GetNumSkillTypes() do
        for line = 1, GetNumSkillLines(skillType) do
            local active
            if GetSkillLineDynamicInfo then local rank, advised; rank, advised, active = GetSkillLineDynamicInfo(skillType, line) end
            for index = 1, GetNumSkillAbilities(skillType, line) do
                -- Crafted skills do not contain passives. Some clients have had unsafe
                -- GetSkillAbilityInfo behavior for crafted entries.
                if not IsCraftedAbilitySkill or not IsCraftedAbilitySkill(skillType, line, index) then
                local name, _, _, passive, _, purchased, _, rank = GetSkillAbilityInfo(skillType, line, index)
                if purchased then
                    local id = GetSkillAbilityId(skillType, line, index, false)
                    if id and id > 0 then
                        result.lines[id] = { skillType = skillType, line = line, active = active ~= false }
                        if passive then
                            -- Resolve the purchased passive rank before reading its tooltip.
                            if rank and rank > 0 and GetSpecificSkillAbilityKeysByAbilityId and GetSpecificSkillAbilityInfo then
                                local _, _, _, morph = GetSpecificSkillAbilityKeysByAbilityId(id)
                                local ranked = GetSpecificSkillAbilityInfo(skillType, line, index, morph or 0, rank)
                                if ranked and ranked > 0 then id = ranked end
                            end
                            local row = { id = id, name = name, rank = rank, active = active ~= false }
                            if row.active and (id == 30948 or id == 45500) then
                                result.triFocus, row.modeled = true, true
                            end
                            result.purchased[#result.purchased + 1] = row
                            fingerprint[#fingerprint + 1] = tostring(id) .. ":" .. tostring(rank) .. ":" .. tostring(row.active)
                            if row.active and (racialKinds[id] or recoveryRules[id] or castUltimateNames[id] or id == 184873 or id == 184870
                                or id == 263606 or id == 263554 or id == 263465 or id == 263589 or id == 263412 or id == 259224 or id == 263220 or id == 263416 or id == 263874 or id == 263872 or id == 263873 or id == 263607 or id == 263603 or id == 263588 or id == 263585 or id == 263586 or id == 263549 or id == 185187 or id == 185195 or id == 263448 or id == 263523 or id == 240268 or id == 263521 or id == 263519 or id == 263247 or id == 263398 or id == 263316 or id == 36560 or id == 45135 or id == 184857 or id == 184858 or id == 31398 or id == 45198 or id == 86064 or id == 86065 or id == 31378 or id == 45165 or id == 263870 or id == 31389 or id == 45181 or id == 263871 or id == 31383 or id == 45172 or id == 31412 or id == 45199 or id == 31565 or id == 44732 or id == 31743 or id == 45215 or id == 31708 or id == 44721 or id == 116282 or id == 116283 or id == 116271 or id == 116272 or id == 85880 or id == 85881 or id == 116284 or id == 116285 or id == 85882 or id == 85883 or id == 184930 or id == 184932 or id == 185033 or id == 185036 or id == 185185 or id == 185186 or id == 185243 or id == 185240 or id == 185058 or id == 185050 or id == 45060 or id == 36641
                                or id == 45206 or id == 31751 or id == 45071 or id == 18866
                                or id == 45038 or id == 36616 or id == 44046 or id == 31698 or id == 45190 or id == 31421
                                or id == 86192 or id == 86191 or id == 85879 or id == 85878
                                or id == 116235 or id == 116230
                                or id == 39255 or id == 45622 or id == 55366 or id == 55386
                                or id == 33093 or id == 33090 or id == 116198 or id == 116197 or id == 116199 or id == 116201
                                or id == 116192 or id == 116194 or id == 29455 or id == 44922 or id == 116273 or id == 116275 or id == 116286 or id == 116287
                                or id == 184847 or id == 184844
                                or id == 30959 or id == 45513 or id == 30893 or id == 45482
                                or id == 30957 or id == 45509 or id == 36636 or id == 45053
                                or id == 35803 or id == 45595 or id == 45596 or id == 40438 or id == 45603
                                or id == 30873 or id == 45477 or id == 263605 or armorRules[id]
                                or id == 29769 or id == 45526 or id == 30980 or id == 45519
                                or id == 31718 or id == 44730 or id == 36630 or id == 45048
                                or id == 31425 or id == 45195 or id == 86189 or id == 86190
                                or id == 86195 or id == 86196 or id == 263604 or id == 263520 or id == 263410
                                or id == 263587 or id == 86193 or id == 86194 or id == 263509 or id == 263522 or id == 116186 or id == 116188 or slottedRules[id]
                                or id == 29424 or id == 45011 or id == 29462 or id == 44953 or id == 29460 or id == 44951
                                or id == 29439 or id == 45023
                                or id == 29430 or id == 45012
                                or id == 29473 or id == 45001 or id == 29475 or id == 45009
                                or id == 29451 or id == 45029 or id == 29468 or id == 44996
                                or id == 29457 or id == 44933 or id == 31422 or id == 45192
                                or id == 29463 or id == 44984 or id == 238232 or id == 31739 or id == 45214 or id == 36552 or id == 45115 or id == 116239 or id == 116240 or id == 31417 or id == 45200 or id == 31757 or id == 45207 or id == 184918 or id == 184923 or id == 31760 or id == 45208 or id == 31747 or id == 45202 or costPassiveIds[id])
                                and GetAbilityDescription then
                                row.description = GetAbilityDescription(id, nil, "player") or ""
                                local text = string.lower(row.description):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
                                if id == 263448 then
                                    result.nothingWasted = P.NothingWastedRule(id, row.description)
                                    if result.nothingWasted then row.modeled = true end
                                elseif id == 263587 then
                                    result.brightHarbinger = P.BrightHarbingerRule(id, row.description)
                                    if result.brightHarbinger then row.modeled = true end
                                elseif id == 86193 or id == 86194 then
                                    result.icyAura = P.IcyAuraRule(id, row.description)
                                    if result.icyAura then row.modeled = true end
                                elseif id == 263606 then
                                    result.cutthroat = P.CutthroatRule(id, row.description)
                                    row.modeled = result.cutthroat ~= nil
                                elseif id == 263554 then
                                    result.veil = P.VeilRule(id, row.description)
                                    row.modeled = result.veil ~= nil
                                elseif id == 263465 then
                                    result.malevolent = P.MalevolentRule(id, row.description)
                                    row.modeled = result.malevolent ~= nil
                                elseif id == 263589 then
                                    result.steadfast = P.SteadfastRule(id, row.description)
                                    row.modeled = result.steadfast ~= nil
                                elseif id == 263412 then
                                    result.erudite = P.EruditeRule(id, row.description)
                                    row.modeled = result.erudite ~= nil
                                elseif id == 259224 then
                                    result.wildfire = P.WildfireRule(id, row.description)
                                    row.modeled = result.wildfire ~= nil
                                elseif id == 263220 then
                                    result.resoluteDefense = P.ResoluteDefenseRule(id, row.description)
                                    row.modeled = result.resoluteDefense ~= nil
                                elseif id == 263416 then
                                    result.inkScribe = P.InkScribeRule(id, row.description)
                                    row.modeled = result.inkScribe ~= nil
                                elseif id == 263874 then
                                    result.sphereOfInfluence = P.SphereOfInfluenceRule(id, row.description)
                                    row.modeled = result.sphereOfInfluence ~= nil
                                elseif id == 263872 then
                                    result.staticReverberation = P.StaticReverberationRule(id, row.description)
                                    row.modeled = result.staticReverberation ~= nil
                                elseif id == 263873 then
                                    result.calculatedDefense = P.CalculatedDefenseRule(id, row.description)
                                    row.modeled = result.calculatedDefense ~= nil
                                elseif id == 263607 then
                                    result.shareTheSpoils = P.ShareTheSpoilsRule(id, row.description)
                                    row.modeled = result.shareTheSpoils ~= nil
                                elseif id == 263603 then
                                    result.nocturnalInspiration = P.NocturnalInspirationRule(id, row.description)
                                    row.modeled = result.nocturnalInspiration ~= nil
                                elseif id == 263588 then
                                    result.judgmentsBrand = P.JudgmentsBrandRule(id, row.description)
                                    row.modeled = result.judgmentsBrand ~= nil
                                elseif id == 263585 then
                                    result.bastionOfLight = P.BastionOfLightRule(id, row.description)
                                    row.modeled = result.bastionOfLight ~= nil
                                elseif id == 263586 then
                                    result.devoutGuardian = P.DevoutGuardianRule(id, row.description)
                                    row.modeled = result.devoutGuardian ~= nil
                                elseif id == 263549 then
                                    result.poundOfFlesh = P.PoundOfFleshRule(id, row.description)
                                    row.modeled = result.poundOfFlesh ~= nil
                                elseif id == 185187 or id == 185195 then
                                    result.intricateRuneforms = P.IntricateRuneformsRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.intricateRuneforms ~= nil
                                elseif id == 263523 then
                                    result.bountifulHarvest = P.BountifulHarvestRule(id, row.description)
                                    if result.bountifulHarvest then row.modeled = true end
                                elseif id == 240268 then
                                    result.boomingVoice = P.BoomingVoiceRule(id, row.description)
                                    if result.boomingVoice then row.modeled = true end
                                elseif id == 263521 then
                                    result.glacialObstinance = P.GlacialObstinanceRule(id, row.description, P.WinterEmbraceLine())
                                    if result.glacialObstinance then row.modeled = true end
                                elseif id == 263519 then
                                    result.tundrasMaw = P.TundrasMawRule(id, row.description)
                                    if result.tundrasMaw then row.modeled = true end
                                elseif id == 263247 then
                                    result.leadFromFront = P.LeadFromFrontRule(id, row.description)
                                    if result.leadFromFront then row.modeled = true end
                                elseif id == 263398 then
                                    result.fateRealigned = P.FateRealignedRule(id, row.description)
                                    if result.fateRealigned then row.modeled = true end
                                elseif id == 263316 then
                                    result.abyssalEmergence = P.AbyssalEmergenceRule(id, row.description)
                                    if result.abyssalEmergence then row.modeled = true end
                                elseif id == 36560 or id == 45135 then
                                    result.catalyst = P.CatalystRule(id, row.description)
                                    if result.catalyst then row.modeled = true end
                                elseif id == 184857 or id == 184858 then
                                    result.harnessedQuintessence = P.HarnessedQuintessenceRule(id, row.description)
                                    if result.harnessedQuintessence then row.modeled = true end
                                elseif id == 31398 or id == 45198 then
                                    result.rebate = P.RebateRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    if result.rebate then row.modeled = true end
                                elseif id == 86064 or id == 86065 then
                                    result.bondWithNature = P.BondWithNatureRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    if result.bondWithNature then row.modeled = true end
                                elseif id == 31378 or id == 45165 then
                                    result.persistence = P.PersistenceRule(id, row.description)
                                    if result.persistence then row.modeled = true end
                                elseif id == 31389 or id == 45181 then
                                    result.exploitation = P.ExploitationRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    if result.exploitation then row.modeled = true end
                                elseif id == 263871 then
                                    result.fontOfPower = P.FontRule(id, row.description)
                                    if result.fontOfPower then row.modeled = true end
                                elseif id == 263870 then
                                    result.conservationOfEnergy = P.ConservationRule(id, row.description)
                                    if result.conservationOfEnergy then row.modeled = true end
                                elseif id == 31383 or id == 45172 then
                                    result.bloodMagicRank2 = id == 45172
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.bloodMagic = P.BloodMagicRule(id, row.description, lineId)
                                    if result.bloodMagic then row.modeled = true end
                                elseif id == 31412 or id == 45199 then
                                    local rule = P.SummonerRule(id, row.description)
                                    if rule then
                                        result.staticPassives = result.staticPassives or {}
                                        result.staticPassives[#result.staticPassives + 1] = { sourceId = id, stat = "maxMagickaStaminaPercent", value = rule.resources }
                                        result.staticPassives[#result.staticPassives + 1] = { sourceId = id, stat = "petHealthPercent", value = rule.health }
                                        row.modeled = true
                                    end
                                elseif id == 31565 or id == 44732 then
                                    result.balancedWarrior = P.BalancedWarriorRule(id, row.description)
                                    if result.balancedWarrior then row.modeled = true end
                                elseif id == 31743 or id == 45215 then
                                    result.illuminate = P.IlluminateRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    if result.illuminate then row.modeled = true end
                                elseif id == 31708 or id == 44721 then
                                    result.spearWall = P.SpearWallRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    if result.spearWall then row.modeled = true end
                                elseif id == 116282 or id == 116283 then
                                    result.undeadConfederate = P.UndeadConfederateRule(id, row.description)
                                    if result.undeadConfederate then row.modeled = true end
                                elseif id == 116271 or id == 116272 then
                                    local amount = P.LastGaspRule(id, row.description)
                                    if amount then
                                        result.staticPassives = result.staticPassives or {}
                                        result.staticPassives[#result.staticPassives + 1] = { sourceId = id, stat = "maxHealth", value = amount }
                                        row.modeled = true
                                    end
                                elseif id == 85880 or id == 85881 then
                                    result.maturationDuration = P.MaturationRule(id, row.description)
                                    if result.maturationDuration then row.modeled = true end
                                elseif id == 116284 or id == 116285 then
                                    result.corpseConsumption = P.CorpseConsumptionRule(id, row.description)
                                    if result.corpseConsumption then row.modeled = true end
                                elseif id == 85882 or id == 85883 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.acceleratedGrowth = P.AcceleratedGrowthRule(id, row.description, lineId)
                                    if result.acceleratedGrowth then row.modeled = true end
                                elseif id == 184930 or id == 184932 then
                                    result.circumventedFate = P.CircumventedFateRule(id, row.description)
                                    if result.circumventedFate then row.modeled = true end
                                elseif id == 185033 or id == 185036 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.wellspring = P.WellspringRule(id, row.description, lineId)
                                    if result.wellspring then row.modeled = true end
                                elseif id == 185185 or id == 185186 then
                                    result.healingTides = P.HealingTidesRule(id, row.description)
                                    if result.healingTides then row.modeled = true end
                                elseif id == 85879 or id == 85878 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.naturesGift = P.NaturesGiftRule(id, row.description, lineId)
                                    if result.naturesGift then row.modeled = true end
                                elseif id == 86192 or id == 86191 then
                                    result.glacialPresence = P.GlacialPresenceRule(id, row.description)
                                    if result.glacialPresence then row.modeled = true end
                                elseif id == 44046 or id == 31698 then
                                    result.piercingSpear = P.PiercingSpearRule(id, row.description)
                                    if result.piercingSpear then
                                        result.staticPassives = result.staticPassives or {}
                                        result.staticPassives[#result.staticPassives + 1] = { sourceId = id,
                                            stat = "critDamage", value = result.piercingSpear.critical }
                                        row.modeled = true
                                    end
                                elseif id == 45190 or id == 31421 then
                                    result.energized = P.EnergizedRule(id, row.description)
                                    if result.energized then row.modeled = true end
                                elseif id == 45038 or id == 36616 then
                                    result.masterAssassin = P.MasterAssassinRule(id, row.description)
                                    if result.masterAssassin then row.modeled = true end
                                elseif castUltimateNames[id] then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    local rule = P.CastUltimateRule(id, row.description, lineId)
                                    if rule then
                                        result.castUltimate = result.castUltimate or {}
                                        result.castUltimate[#result.castUltimate + 1] = rule
                                        row.modeled = true
                                    end
                                elseif id == 116235 or id == 116230 then
                                    result.deathGleaning = P.DeathGleaningRule(id, row.description)
                                    if result.deathGleaning then row.modeled = true end
                                elseif id == 45071 or id == 18866 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.shadowBarrier = P.ShadowBarrierRule(id, row.description, lineId)
                                    if result.shadowBarrier then row.modeled = true end
                                elseif id == 45206 or id == 31751 then
                                    result.mendingMax = P.MendingRule(id, row.description)
                                    if result.mendingMax then row.modeled = true end
                                elseif id == 45060 or id == 36641 then
                                    result.hemorrhage = P.HemorrhageRule(id, row.description)
                                    if result.hemorrhage then
                                        result.hemorrhageId = id
                                        result.staticPassives = result.staticPassives or {}
                                        result.staticPassives[#result.staticPassives + 1] = { sourceId = id,
                                            stat = "critDamage", value = result.hemorrhage.critical }
                                        row.modeled = true
                                    end
                                elseif id == 185058 or id == 185050 then
                                    result.implacableOutcome = P.ImplacableOutcomeRule(id, row.description)
                                    if result.implacableOutcome then row.modeled = true end
                                elseif id == 185243 or id == 185240 then
                                    result.cruxResourceRestore = P.HideousClarityRule(id, row.description)
                                    if result.cruxResourceRestore then row.modeled = true end
                                elseif recoveryRules[id] or id == 184873 or id == 184870 then
                                    local rows
                                    if recoveryRules[id] then rows = P.RecoveryRule(id, row.description)
                                    else rows = P.PsychicLesionRule(id, row.description) end
                                    if rows then
                                        result.staticPassives = result.staticPassives or {}
                                        for _, rule in ipairs(rows) do
                                            result.staticPassives[#result.staticPassives + 1] = rule
                                        end
                                        row.modeled = true
                                    end
                                elseif costPassiveIds[id] then
                                    local kind, reduction = P.CostPassiveRule(id, row.description)
                                    if kind then
                                        result.costRules = result.costRules or {}
                                        result.costRules[kind] = reduction
                                        row.modeled = true
                                    end
                                elseif id == 31747 or id == 45202 then
                                    result.masterRitualist = P.MasterRitualistRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.masterRitualist ~= nil
                                elseif id == 31760 or id == 45208 then
                                    result.lightWeaver = P.LightWeaverRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.lightWeaver ~= nil
                                elseif id == 184918 or id == 184923 then
                                    result.aegisOfTheUnseen = P.AegisOfTheUnseenRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.aegisOfTheUnseen ~= nil
                                elseif id == 31757 or id == 45207 then
                                    result.sacredGround = P.SacredGroundRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.sacredGround ~= nil
                                elseif id == 31417 or id == 45200 then
                                    result.daedricProtection = P.DaedricProtectionRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.daedricProtection ~= nil
                                elseif id == 116239 or id == 116240 then
                                    result.disdainHarm = P.DisdainHarmRule(id, row.description, GetSkillLineId and GetSkillLineId(skillType, line))
                                    row.modeled = result.disdainHarm ~= nil
                                elseif id == 36552 or id == 45115 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.darkVeil = P.DarkVeilRule(id, row.description, lineId)
                                    row.modeled = result.darkVeil ~= nil
                                elseif id == 31739 or id == 45214 then
                                    result.enduringRays = P.EnduringRaysRule(id, row.description)
                                    row.modeled = result.enduringRays ~= nil
                                elseif slottedRules[id] then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    local rule = P.SlottedRule(id, row.description, lineId)
                                    if rule then
                                        result.slottedFlat = result.slottedFlat or {}
                                        result.slottedFlat[#result.slottedFlat + 1] = rule
                                        if rule.stat == "slottedGreenBalanceHealing" then result.greenBalanceLineId = lineId end
                                        row.modeled = true
                                    end
                                elseif id == 29430 or id == 45012 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.traumaticBurns = P.TraumaticBurnsRule(id, row.description, lineId)
                                    if result.traumaticBurns then row.modeled = true end
                                elseif id == 29439 or id == 45023 then
                                    result.fanTheFlames = P.FanTheFlamesRule(id, row.description)
                                    if result.fanTheFlames then row.modeled = true end
                                elseif id == 29451 or id == 45029 or id == 29468 or id == 44996 then
                                    local rule = P.DragonknightStaticRule(id, row.description)
                                    if rule then
                                        result.staticPassives = result.staticPassives or {}
                                        result.staticPassives[#result.staticPassives + 1] = rule
                                        row.modeled = true
                                    end
                                elseif id == 29475 or id == 45009 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.mountainGiant = P.MountainGiantRule(id, row.description, lineId)
                                    if result.mountainGiant then row.modeled = true end
                                elseif id == 29473 or id == 45001 then
                                    local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                    result.blessing = P.BlessingRule(id, row.description, lineId)
                                    if result.blessing then row.modeled = true end
                                elseif id == 29460 or id == 44951 then
                                    result.elderDragon = P.ElderDragonRule(id, row.description)
                                    if result.elderDragon then row.modeled = true end
                                elseif id == 29462 or id == 44953 then
                                    result.stormVoice = P.StormVoiceRule(id, row.description)
                                    if result.stormVoice then row.modeled = true end
                                elseif id == 29424 or id == 45011 then
                                    result.combustion = P.CombustionRule(id, row.description)
                                    if result.combustion then
                                        result.combustion.lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                                        row.modeled = true
                                    end
                                elseif id == 29457 or id == 44933 then
                                    local bonus = tonumber(text:match("damage done with area and over time attacks by%s+([%d%.]+)%%"))
                                    if bonus and bonus > 0 and bonus <= 100 then
                                        result.worldInRuin, row.modeled = bonus / 100, true
                                    end
                                elseif id == 31422 or id == 45192 then
                                    local step = tonumber(text:match("damage done against enemies by%s+1%% for every%s+([%d%.]+)%% current health"))
                                    if step and step > 0 and step <= 100 then
                                        result.amplitudeStep, row.modeled = step / 100, true
                                    end
                                elseif id == 33093 or id == 33090 then
                                    result.undeathMax = P.UndeathRule(id, row.description)
                                    if result.undeathMax then result.undeathId, row.modeled = id, true end
                                elseif racialKinds[id] then
                                    local rule = P.RacialRule(id, row.description)
                                    if rule then
                                        result.racialRules = result.racialRules or {}
                                        result.racialRules[#result.racialRules + 1] = rule
                                        row.modeled = true
                                    end
                                elseif id == 36630 or id == 45048 then
                                    result.executioner = P.ExecutionerRule(row.description)
                                    if result.executioner then result.executionerId, row.modeled = id, true end
                                elseif id == 31718 or id == 44730 then
                                    result.burningLight = P.BurningRule(row.description)
                                    if result.burningLight then result.burningLightId, row.modeled = id, true end
                                elseif id == 30980 or id == 45519 then
                                    result.restorationExpert = P.RestorationRule(row.description)
                                    if result.restorationExpert then result.restorationExpertId, row.modeled = id, true end
                                elseif id == 29769 or id == 45526 then
                                    result.constitution = P.ConstitutionRule(id, row.description)
                                    if result.constitution then result.constitutionId, row.modeled = id, true end
                                    local recovery = P.ArmorRule(id, row.description)
                                    if recovery then
                                        result.armorRules = result.armorRules or {}
                                        result.armorRules[#result.armorRules + 1] = { id = id, rule = recovery }
                                        row.modeled = true
                                    end
                                elseif armorRules[id] then
                                    local rule = P.ArmorRule(id, row.description)
                                    if rule then
                                        result.armorRules = result.armorRules or {}
                                        result.armorRules[#result.armorRules + 1] = { id = id, rule = rule }
                                        row.modeled = true
                                    end
                                elseif id == 29463 or id == 44984 then
                                    result.landslide = P.LandslideRule(id, row.description)
                                    if result.landslide then row.modeled = true end
                                elseif id == 238232 then
                                    if text:find("damage done, healing done, and damage shield strength", 1, true)
                                        and text:find("per stack", 1, true) then
                                        result.landslideMastery, row.modeled = true, true
                                    end
                                elseif id == 263605 then
                                    local bonus = tonumber(text:match("critical damage and healing by%s+([%d%.]+)%%"))
                                    local pvp = tonumber(text:match("reduced to%s+([%d%.]+)%%"))
                                    local cap = tonumber(text:match("maximum critical damage and healing by%s+([%d%.]+)%%"))
                                    if bonus and pvp and cap then
                                        result.advancedCritical = { bonus = bonus / 100, pvpBonus = pvp / 100, cap = cap / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 55366 or id == 55386 then
                                    local pct = tonumber(text:match("max health, stamina, and magicka by%s+([%d%.]+)%% per type of armor"))
                                    if pct then result.undauntedMettle, result.undauntedMettleId = pct / 100, id; row.modeled = true end
                                elseif id == 35803 or id == 45595 or id == 45596 or id == 40438 or id == 45603
                                    or id == 39255 or id == 45622 then
                                    local pct = tonumber(text:match("by%s+([%d%.]+)%%%s+for each.-ability slotted"))
                                    if pct and GetSkillLineId then
                                        local lineId = GetSkillLineId(skillType, line)
                                        if lineId and lineId > 0 then
                                            result.slottedGuild = result.slottedGuild or {}
                                            result.slottedGuild[#result.slottedGuild + 1] = { id = id, lineId = lineId,
                                                stat = (id == 39255 or id == 45622) and "slottedMagickaRecoveryPercent"
                                                    or ((id == 40438 or id == 45603) and "slottedMagickaPercent" or "slottedPowerPercent"),
                                                percent = pct / 100,
                                                alsoRecovery = (id == 40438 or id == 45603) and text:find("magicka recovery", 1, true) ~= nil }
                                            row.modeled = true
                                        end
                                    end
                                elseif id == 116186 or id == 116188 then
                                    local reduction = tonumber(text:match("cost of your next.-reduced by%s+([%d%.]+)%%"))
                                    if text:find("sacrificial bones", 1, true) and text:find("dies", 1, true) then
                                        if reduction and reduction > 0 and reduction < 100 then
                                            result.reusableParts = { id = id, reduction = reduction / 100 }
                                            result.reusablePartsRank2 = id == 116188
                                            row.modeled = true
                                        end
                                    end
                                elseif id == 263509 then
                                    local duration = tonumber(text:match("cycle unending for%s+([%d%.]+)%s+seconds"))
                                    local cap, pvp = text:match("damage bonus caps at%s+([%d%.]+)%%, or%s+([%d%.]+)%% against players")
                                    cap, pvp = tonumber(cap), tonumber(pvp)
                                    if duration and duration > 0 and duration <= 60 and cap and pvp and cap <= 100 and pvp <= cap then
                                        result.cycleUnending = { duration = duration, cap = cap / 100, pvpCap = pvp / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 263522 then
                                    local per = tonumber(text:match("damage taken by%s+([%d%.]+)%% for every status effect"))
                                    local cap = tonumber(text:match("maximum of%s+([%d%.]+)%%"))
                                    if per and cap and per > 0 and cap >= per and cap <= 100 then
                                        result.greenKeepersHide = { id = id, perStatus = per / 100, cap = cap / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 263410 then
                                    local bonus = tonumber(text:match("damage done by%s+([%d%.]+)%%"))
                                    if bonus and bonus > 0 and bonus <= 100 and text:find("halving against players", 1, true) then
                                        result.unboundPotential = bonus / 100
                                        row.modeled = true
                                    end
                                elseif id == 263520 then
                                    local amount, cap = text:match("gain%s+([%d,]+)%s+weapon and spell damage for each status effect on your target, up to a maximum of%s+([%d,]+)")
                                    amount = amount and tonumber((amount:gsub(",", "")))
                                    cap = cap and tonumber((cap:gsub(",", "")))
                                    if amount and cap and amount > 0 and cap >= amount and cap <= 10000 then
                                        result.wildAdaptation = { id = id, perStatus = amount, cap = cap }
                                        row.modeled = true
                                    end
                                elseif id == 263604 then
                                    local power = text:match("weapon and spell damage by up to%s+([%d,]+)")
                                    local reduction = tonumber(text:match("damage taken by up to%s+([%d%.]+)%%"))
                                    power = power and tonumber((power:gsub(",", "")))
                                    if power and power > 0 and power <= 10000 and reduction and reduction > 0
                                        and reduction <= 100 and text:find("halved against targets with battle spirit", 1, true) then
                                        result.eyeExploitation = { id = id, power = power, reduction = reduction / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 86195 or id == 86196 then
                                    local block = tonumber(text:match("amount of damage you block by%s+([%d%.]+)%%"))
                                    local frost = tonumber(text:match("frost damage by%s+([%d%.]+)%%"))
                                    if block and frost and block > 0 and block <= 100 and frost > 0 and frost <= 100 then
                                        result.piercingCold = { id = id, block = block / 100, frost = frost / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 31425 or id == 45195 or id == 86189 or id == 86190 then
                                    local classCount = id == 31425 or id == 45195
                                    local pattern = classCount and "weapon and spell damage by%s+([%d,]+)%s+for each sorcerer ability slotted"
                                        or "physical and spell resistance by%s+([%d,]+)%s+for each winter's embrace ability slotted"
                                    local amount = text:match(pattern)
                                    amount = amount and tonumber((amount:gsub(",", "")))
                                    local scope = classCount and GetSkillLineClassId and GetSkillLineClassId(skillType, line)
                                        or (not classCount and GetSkillLineId and GetSkillLineId(skillType, line))
                                    if amount and amount > 0 and scope and scope > 0 then
                                        result.slottedFlat = result.slottedFlat or {}
                                        result.slottedFlat[#result.slottedFlat + 1] = { id = id, scope = scope,
                                            class = classCount, stat = classCount and "weaponDamage" or "armor", value = amount }
                                        row.modeled = true
                                    end
                                elseif id == 36636 or id == 45053 then
                                    local rating = text:match("critical chance rating by%s+([%d,]+)%s+for each.-ability slotted")
                                    local classId = GetSkillLineClassId and GetSkillLineClassId(skillType, line)
                                    if rating and classId and classId > 0 then
                                        result.pressurePoints = { id = id, classId = classId,
                                            rating = tonumber((rating:gsub(",", ""))) }
                                        row.modeled = true
                                    end
                                elseif id == 116198 or id == 116197 then
                                    local threshold, bonus = text:match("under%s+(%d+)%%%s+health by%s+([%d%.]+)%%")
                                    if threshold and bonus and tonumber(threshold) <= 100 and tonumber(bonus) <= 100 then
                                        result.deathKnell = { id = id, skillType = skillType, line = line,
                                            threshold = tonumber(threshold) / 100, chance = tonumber(bonus) / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 116199 or id == 116201 then
                                    local bonus = tonumber(text:match("damage done with damage over time effects by%s+([%d%.]+)%%"))
                                    if bonus and bonus > 0 and bonus <= 100 then
                                        result.rapidRot, result.rapidRotId, row.modeled = bonus / 100, id, true
                                    end
                                elseif id == 116192 or id == 116194 then
                                    local penetration = text:match("while a grave lord ability is active.-penetration are increased by%s+([%d,]+)")
                                    penetration = penetration and tonumber((penetration:gsub(",", "")))
                                    if penetration and penetration > 0 and penetration <= 10000 then
                                        result.dismember = { id = id, skillType = skillType, line = line, penetration = penetration }
                                        row.modeled = true
                                    end
                                elseif id == 29455 or id == 44922 then
                                    result.burnishedScales = P.BurnishedScalesRule(id, row.description)
                                    if result.burnishedScales then row.modeled = true end
                                elseif id == 116286 or id == 116287 then
                                    result.curativeCurse = P.CurativeCurseRule(id, row.description)
                                    if result.curativeCurse then row.modeled = true end
                                elseif id == 116273 or id == 116275 then
                                    local bonus = tonumber(text:match("critical strike chance with all healing abilities is increased by up to%s+([%d%.]+)%%"))
                                    if bonus and bonus > 0 and bonus <= 100 and text:find("living death ability slotted", 1, true) then
                                        result.nearDeath = { id = id, skillType = skillType, line = line, chance = bonus / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 184847 or id == 184844 then
                                    local bonus = tonumber(text:match("critical damage and critical healing by%s+([%d%.]+)%%"))
                                    local duration = tonumber(text:match("for%s+([%d%.]+)%s+seconds"))
                                    if bonus and duration then
                                        result.fatedFortune = { bonus = bonus / 100, duration = duration, rank2 = id == 184847 }
                                        row.modeled = true
                                    end
                                elseif id == 30957 or id == 45509 then
                                    local value = text:match("destruction staff abilities ignore%s+([%d,]+)%s+of the enemy")
                                    if value then
                                        result.penetratingMagic = tonumber((value:gsub(",", "")))
                                        result.destructionLine = { skillType = skillType, line = line }
                                        row.modeled = true
                                    end
                                elseif id == 30873 or id == 45477 then
                                    local pct = tonumber(text:match("weapon and spell damage by%s+([%d%.]+)%%%s+of off%-hand weapon"))
                                    if pct and pct >= 0 and pct <= 100 then
                                        result.dualWieldExpert = { id = id, percent = pct / 100 }
                                        row.modeled = true
                                    end
                                elseif id == 30893 or id == 45482 then
                                    local axe = tonumber(text:match("each axe increases your critical damage done by%s+([%d%.]+)%%"))
                                    local mace = tonumber(text:match("each mace increases your offensive penetration by%s+([%d,]+)")
                                        and (text:match("each mace increases your offensive penetration by%s+([%d,]+)"):gsub(",", "")))
                                    local sword = tonumber(text:match("each sword increases your weapon and spell damage by%s+([%d,]+)")
                                        and (text:match("each sword increases your weapon and spell damage by%s+([%d,]+)"):gsub(",", "")))
                                    local dagger = tonumber(text:match("each dagger increases your critical chance rating by%s+([%d,]+)")
                                        and (text:match("each dagger increases your critical chance rating by%s+([%d,]+)"):gsub(",", "")))
                                    if axe and mace and sword and dagger then
                                        result.twinBlade = { id = id, axe = axe / 100, mace = mace, sword = sword, dagger = dagger }
                                        row.modeled = true
                                    end
                                else
                                    local fire = tonumber(text:match("inferno staves.-by%s+([%d%.]+)%%"))
                                    local lightning = tonumber(text:match("lightning staves.-by%s+([%d%.]+)%%"))
                                    result.ancientKnowledge = { fire = (fire or 0) / 100, lightning = (lightning or 0) / 100 }
                                    row.modeled = fire ~= nil or lightning ~= nil
                                end
                            end
                            local staticType = (SKILL_TYPE_CLASS and skillType == SKILL_TYPE_CLASS)
                                or (SKILL_TYPE_RACIAL and skillType == SKILL_TYPE_RACIAL)
                                or (SKILL_TYPE_WORLD and skillType == SKILL_TYPE_WORLD)
                                or (SKILL_TYPE_GUILD and skillType == SKILL_TYPE_GUILD)
                                or (SKILL_TYPE_AVA and skillType == SKILL_TYPE_AVA)
                            if row.active and not row.modeled and not recoveryRules[id] and id ~= 184873 and id ~= 184870
                                and id ~= 185243 and id ~= 185240 and id ~= 185058 and id ~= 185050
                                and id ~= 45060 and id ~= 36641
                                and id ~= 45206 and id ~= 31751
                                and id ~= 45071 and id ~= 18866
                                and id ~= 116235 and id ~= 116230 and not castUltimateNames[id]
                                and id ~= 45038 and id ~= 36616
                                and id ~= 44046 and id ~= 31698 and id ~= 45190 and id ~= 31421
                                and id ~= 86192 and id ~= 86191
                                and id ~= 85879 and id ~= 85878
                                and staticType and GetAbilityDescription then
                                row.description = row.description or GetAbilityDescription(id, nil, "player") or ""
                                local rule = P.StaticRule(row.description)
                                if rule then
                                    result.staticPassives = result.staticPassives or {}
                                    result.staticPassives[#result.staticPassives + 1] = { sourceId = id, stat = rule.stat, value = rule.value }
                                    row.modeled = true
                                end
                            end
                        end
                    end
                end
                end
            end
        end
    end
    table.sort(fingerprint)
    result.fingerprint = table.concat(fingerprint, "/")
    return result
end
-- Death Knell requires a Grave Lord ability on the active bar. Check the
-- purchased passive's own skill line so subclassed skill lines work as well.
local function slottedRule(rule, bar)
    if not rule or not GetSlotBoundId or not GetSlotType or not ACTION_TYPE_ABILITY
        or not GetSpecificSkillAbilityKeysByAbilityId or not ACTION_BAR_FIRST_NORMAL_SLOT_INDEX
        or not ACTION_BAR_ULTIMATE_SLOT_INDEX then return nil end
    for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
        if GetSlotType(slot, bar) == ACTION_TYPE_ABILITY then
            local id = GetSlotBoundId(slot, bar)
            if id and id > 0 then
                local skillType, line = GetSpecificSkillAbilityKeysByAbilityId(id)
                if skillType == rule.skillType and line == rule.line then return rule end
            end
        end
    end
end
function P.SlottedDeathKnell(bar) return slottedRule(P.Get().deathKnell, bar) end
function P.SlottedNearDeath(bar) return slottedRule(P.Get().nearDeath, bar) end
function P.IsGraveLord(id)
    local rule = P.Get().dismember
    if not rule or not id or not GetSpecificSkillAbilityKeysByAbilityId then return false end
    local skillType, line = GetSpecificSkillAbilityKeysByAbilityId(id)
    return skillType == rule.skillType and line == rule.line
end
function P.GraveLordDuration(id, duration)
    if not P.IsGraveLord(id) then return nil end
    return math.max(1, math.min(60, duration or 0))
end
function P.ObserveGraveLord(id, now, duration)
    local length = P.GraveLordDuration(id, duration)
    if length and CombatCueState.Finite(now) then graveLordUntil = math.max(graveLordUntil or 0, now + length) end
end
function P.GraveLordRemaining(now) return math.max(0, (graveLordUntil or 0) - now) end
-- Dual wield contributes a fraction of the off-hand weapon's displayed power.
-- The passive adds its own fraction. Shields never contribute weapon power.
function P.OffHandLedger(barData)
    local function oneHanded(weapon)
        return (WEAPONTYPE_AXE and weapon == WEAPONTYPE_AXE)
            or (WEAPONTYPE_HAMMER and weapon == WEAPONTYPE_HAMMER)
            or (WEAPONTYPE_SWORD and weapon == WEAPONTYPE_SWORD)
            or (WEAPONTYPE_DAGGER and weapon == WEAPONTYPE_DAGGER)
    end
    local main, off
    for _, item in ipairs(barData and barData.items or {}) do
        if item.slotName == "MAIN_HAND" or item.slotName == "BACKUP_MAIN" then main = item end
        if item.slotName == "OFF_HAND" or item.slotName == "BACKUP_OFF" then off = item end
    end
    if not main or not off or not oneHanded(main.weaponType) or not oneHanded(off.weaponType)
        or not off.weaponPower or off.weaponPower <= 0 then return {} end
    local rows = { { sourceType = "weapon", sourceId = off.id, stat = "offHandPower",
        value = off.weaponPower * 0.20, slot = off.slotName } }
    local passive = P.Get().dualWieldExpert
    if passive then rows[#rows + 1] = { sourceType = "passive", sourceId = passive.id, stat = "offHandPower",
        value = off.weaponPower * passive.percent, slot = off.slotName } end
    return rows
end
-- The transformation's passive recovery applies while its ultimate is slotted,
-- including before transformation. The transformation itself remains manual.
local werewolfSlots = { [32455] = true, [42356] = true, [42357] = true, [42358] = true,
    [39075] = true, [42365] = true, [42366] = true, [42367] = true,
    [39076] = true, [42377] = true, [42378] = true, [42379] = true }
function P.WerewolfSlotRule(id, description)
    if not werewolfSlots[id] then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local pct = tonumber(text:match("while slotted, your stamina recovery is increased by%s+([%d%.]+)%%"))
    if pct ~= 15 then return nil end
    return { sourceType = "skill", sourceId = id, stat = "slottedStaminaRecoveryPercent",
        value = pct / 100, slot = "slotted Werewolf ultimate" }
end
function P.CorpseLinkSlottedRule(id, description)
    local family = CombatCuePatch51 and CombatCuePatch51.Family(id)
    if family ~= "corpse-siphon" and family ~= "corpse-tether" and family ~= "corpse-harvest" then return nil end
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    if family == "corpse-harvest" then
        local percent = tonumber(text:match("while slotted, your damage taken is reduced by%s+([%d%.]+)%%"))
        if not percent or percent <= 0 or percent > 30 then return nil end
        return { sourceType = "skill", sourceId = id, stat = "slottedDamageTakenReduction", value = percent / 100,
            slot = "slotted corpse harvest" }
    end
    local stat = family == "corpse-siphon" and "slottedDamageDonePercent" or "slottedHealingDonePercent"
    local subject = family == "corpse-siphon" and "damage" or "healing"
    local percent = tonumber(text:match("while slotted, your " .. subject .. " done is increased by%s+([%d%.]+)%%%s*[%.!]?"))
    if not percent or percent <= 0 or percent > 30 then return nil end
    return { sourceType = "skill", sourceId = id, stat = stat, value = percent / 100, slot = "slotted corpse link" }
end
-- Pressure Points counts abilities from the passive's class on each bar.
-- Resolve the class from the ability's skill line, including subclass lines.
function P.SlottedLedger(bar)
    local passive = P.Get().pressurePoints
    local storm = P.Get().stormVoice
    local fan = P.Get().fanTheFlames
    local guild = P.Get().slottedGuild or {}
    local flat = P.Get().slottedFlat or {}
    if not GetSlotBoundId or not GetSlotType or not GetSpecificSkillAbilityKeysByAbilityId
        or not ACTION_BAR_FIRST_NORMAL_SLOT_INDEX
        or not ACTION_BAR_ULTIMATE_SLOT_INDEX then
        return storm and { { sourceId = storm.id, stat = "stormVoicePerUltimate", value = storm.base,
            slot = "base return; slotted class count unavailable" } } or {}
    end
    local count, lines, classes, rows, seenLinks = 0, {}, {}, {}, {}
    local innerLightSeen, werewolfSeen = false, false
    for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
        local id = GetSlotBoundId(slot, bar)
        if id and id > 0 and GetSlotType(slot, bar) ~= ACTION_TYPE_CRAFTED_ABILITY then
            local family = CombatCuePatch51 and CombatCuePatch51.Family(id)
            if not werewolfSeen and werewolfSlots[id] and GetAbilityDescription
                and GetCVar and string.lower(GetCVar("language.2") or "") == "en" then
                local rule = P.WerewolfSlotRule(id, GetAbilityDescription(id, nil, "player"))
                if rule then rows[#rows + 1], werewolfSeen = rule, true end
            end
            if not innerLightSeen and CombatCuePatch51 and CombatCuePatch51.GuildSlotFamily(id) == "inner-light"
                and GetAbilityDescription and GetCVar and string.lower(GetCVar("language.2") or "") == "en" then
                local rule = CombatCuePatch51.GuildSlotRule(id, GetAbilityDescription(id, nil, "player"))
                if rule and rule.magicka then
                    rows[#rows + 1] = { sourceType = "skill", sourceId = id, stat = "slottedMagickaPercent",
                        value = rule.magicka, slot = "Inner Light slotted on this bar" }
                    innerLightSeen = true
                end
            end
            if (family == "corpse-siphon" or family == "corpse-tether" or family == "corpse-harvest")
                and not seenLinks[family] and GetAbilityDescription then
                local rule = P.CorpseLinkSlottedRule(id, GetAbilityDescription(id, nil, "player"))
                if rule then rows[#rows + 1], seenLinks[family] = rule, true end
            end
            local skillType, line = GetSpecificSkillAbilityKeysByAbilityId(id)
            if skillType and line then
                local classId = GetSkillLineClassId and GetSkillLineClassId(skillType, line)
                if passive and classId == passive.classId then count = count + 1 end
                if classId then classes[classId] = (classes[classId] or 0) + 1 end
                local lineId = GetSkillLineId and GetSkillLineId(skillType, line)
                if lineId then lines[lineId] = (lines[lineId] or 0) + 1 end
            end
        end
    end
    if passive and count > 0 then rows[#rows + 1] = { sourceId = passive.id, stat = "critRating",
        value = passive.rating * count, slot = "class abilities slotted" } end
    if storm then rows[#rows + 1] = { sourceId = storm.id, stat = "stormVoicePerUltimate",
        value = storm.base + storm.per * (classes[1] or 0), slot = "Dragonknight abilities slotted" } end
    if fan then
        local countDK = classes[1] or 0
        rows[#rows + 1] = { sourceId = fan.id, stat = "fanBurningChance",
            value = fan.chance + fan.chancePer * countDK, slot = "Dragonknight abilities slotted" }
        rows[#rows + 1] = { sourceId = fan.id, stat = "fanBurningDamage",
            value = fan.damage + fan.damagePer * countDK, slot = "Dragonknight abilities slotted" }
    end
    for _, rule in ipairs(guild) do
        if (lines[rule.lineId] or 0) > 0 then
            local value = rule.percent * lines[rule.lineId]
            rows[#rows + 1] = { sourceId = rule.id, stat = rule.stat, value = value, slot = "skill line abilities slotted" }
            if rule.alsoRecovery then rows[#rows + 1] = { sourceId = rule.id, stat = "slottedMagickaRecoveryPercent",
                value = value, slot = "skill line abilities slotted" } end
        end
    end
    local warrior = P.Get().balancedWarrior
    if warrior then
        local count = classes[6] or 0
        rows[#rows + 1] = { sourceId = warrior.id, stat = "balancedWarriorArmorPercent",
            value = warrior.armorPer * (1 + count), slot = "Templar abilities slotted" }
        if count > 0 then rows[#rows + 1] = { sourceId = warrior.id, stat = "balancedWarriorSlotPower",
            value = warrior.slotPower * count, slot = "Templar abilities slotted" } end
    end
    local intricate = P.Get().intricateRuneforms
    if intricate and (lines[intricate.lineId] or 0) > 0 then
        rows[#rows + 1] = { sourceId = intricate.id, stat = "slottedShieldBonus", value = intricate.value,
            slot = "Curative Runeforms ability slotted" }
    end
    local wellspring = P.Get().wellspring
    if wellspring and (lines[wellspring.lineId] or 0) > 0 then
        local value = wellspring.amount * lines[wellspring.lineId]
        for _, stat in ipairs({ "healthRecovery", "magickaRecovery", "staminaRecovery" }) do
            rows[#rows + 1] = { sourceId = wellspring.id, stat = stat, value = value,
                slot = "Soldier of Apocrypha abilities slotted" }
        end
    end
    for _, rule in ipairs(flat) do
        local n = (rule.class and classes or lines)[rule.scope] or 0
        if n > 0 then rows[#rows + 1] = { sourceId = rule.id, stat = rule.stat,
            value = rule.value * n, slot = "slotted abilities" } end
    end
    return rows
end
-- Twin Blade and Blunt applies only while two one-handed weapons are equipped.
-- These values are already in the active live stats and are used only as bar deltas.
function P.WeaponLedger(gear, bar)
    local twin = P.Get().twinBlade
    if not twin then return {} end
    local kinds = {}
    local function kind(value)
        if WEAPONTYPE_AXE and value == WEAPONTYPE_AXE then return "axe" end
        if WEAPONTYPE_HAMMER and value == WEAPONTYPE_HAMMER then return "mace" end
        if WEAPONTYPE_SWORD and value == WEAPONTYPE_SWORD then return "sword" end
        if WEAPONTYPE_DAGGER and value == WEAPONTYPE_DAGGER then return "dagger" end
    end
    for _, item in ipairs(gear.bars[bar] and gear.bars[bar].items or {}) do
        if item.bar then
            local weapon = kind(item.weaponType)
            if weapon then kinds[#kinds + 1] = { kind = weapon, slot = item.slotName } end
        end
    end
    if #kinds ~= 2 then return {} end
    local result = {}
    local stats = { axe = "critDamage", mace = "pen", sword = "weaponDamage", dagger = "critRating" }
    for _, weapon in ipairs(kinds) do
        result[#result + 1] = { sourceId = twin.id, stat = stats[weapon.kind], value = twin[weapon.kind], slot = weapon.slot }
    end
    return result
end
function P.WeaponBonuses(gear, bar)
    local passives = P.Get()
    local knowledge = passives.ancientKnowledge or {}
    for _, item in ipairs(gear.bars[bar] and gear.bars[bar].items or {}) do
        if item.slotName == "MAIN_HAND" or item.slotName == "BACKUP_MAIN" then
            if WEAPONTYPE_HEALING_STAFF and item.weaponType == WEAPONTYPE_HEALING_STAFF then
                return { restorationExpert = passives.restorationExpert }
            elseif WEAPONTYPE_FIRE_STAFF and item.weaponType == WEAPONTYPE_FIRE_STAFF then
                return { periodic = knowledge.fire, status = knowledge.fire, fireStaff = true, penetratingMagic = passives.penetratingMagic, destructionStaff = true }
            elseif WEAPONTYPE_LIGHTNING_STAFF and item.weaponType == WEAPONTYPE_LIGHTNING_STAFF then
                return { direct = knowledge.lightning, channel = knowledge.lightning, lightningStaff = true, penetratingMagic = passives.penetratingMagic, destructionStaff = true }
            elseif WEAPONTYPE_FROST_STAFF and item.weaponType == WEAPONTYPE_FROST_STAFF then
                return { penetratingMagic = passives.penetratingMagic, frostStaff = true, triFocus = passives.triFocus, destructionStaff = true }
            end
        end
    end
    return {}
end
function P.IsDestruction(id)
    local line = P.Get().destructionLine
    if not line then return false end
    if GetSpecificSkillAbilityKeysByAbilityId then
        local skillType, index = GetSpecificSkillAbilityKeysByAbilityId(id)
        return skillType == line.skillType and index == line.line
    end
    return false
end
function P.IsWeapon(id)
    local row = P.Get().lines[id]
    if row then return SKILL_TYPE_WEAPON and row.skillType == SKILL_TYPE_WEAPON or false end
    if GetSpecificSkillAbilityKeysByAbilityId and SKILL_TYPE_WEAPON then
        local kind = GetSpecificSkillAbilityKeysByAbilityId(id)
        return kind == SKILL_TYPE_WEAPON
    end
    return false
end
function P.Lines()
    local lines = {}
    for _, row in ipairs(P.Get().purchased) do
        lines[#lines + 1] = tostring(row.name or row.id) .. " [" .. row.id .. "] "
            .. (row.active and "active" or "inactive") .. ((row.modeled and " · modeled condition") or " · live stats or unmodeled")
    end
    if #lines == 0 then lines[1] = "Passive information unavailable." end
    return lines
end
function P.Decorate(actions)
    local fortune = P.Get().fatedFortune
    for _, action in ipairs(actions) do
        P.ApplyDarkVeil(action, P.Get().darkVeil)
        P.ApplyEnduringRays(action, P.Get().enduringRays)
        local family = CombatCuePatch51.Family(action.id)
        if P.IsReusable(family) then
            local component = action.effects and action.effects[1]
            local delay = component and (family == "blastbones" and component.delay or component.duration)
            if delay and delay > 0 and delay <= 60 then
                action.cycleTrigger = P.CycleTrigger(family, delay)
                if P.Get().reusableParts then
                    action.reusableTrigger = { key = "reusable:" .. family, delay = delay,
                        reduction = P.Get().reusableParts.reduction }
                end
            end
        end
        if fortune then
        local scaling = action.stackScaling
        local generate = false
        for _, rule in ipairs(action.mechanics or {}) do
            if rule.key == "name:crux" and (rule.generate or 0) > 0 then generate = true end
        end
        for _, effect in ipairs(action.effects or {}) do
            if effect.onHitMechanic and effect.onHitMechanic.key == "name:crux" then
                generate, action.cruxOnHit = true, true
            end
        end
        if generate or (scaling and scaling.key == "name:crux" and scaling.consumeAll) then
            action.cruxPassive = { kind = "buff", key = "fated-fortune", duration = fortune.duration,
                critBonus = fortune.bonus, fatedDamageBonus = P.FortuneDamage() }
            action.cruxGenerates = generate
        end
        for _, effect in ipairs(action.effects or {}) do
            if effect.reactiveArmor and effect.reactiveArmor.cruxCooldown then
                effect.reactiveArmor.fortune = { kind = "buff", key = "fated-fortune", duration = fortune.duration,
                    critBonus = fortune.bonus, fatedDamageBonus = P.FortuneDamage() }
            end
        end
        end
    end
end
function P.IsReusable(family)
    return family == "skeletal-mage" or family == "spirit-mender" or family == "blastbones"
end
function P.CycleTrigger(family, delay)
    local passive = P.Get()
    local rule = passive.cycleUnending
    if not rule or not passive.reusablePartsRank2 then return nil end
    if family ~= "skeletal-mage" and family ~= "spirit-mender" and family ~= "blastbones" then return nil end
    return { key = "cycle:" .. family, delay = delay, rule = rule }
end
function P.RestoreCycle(snapshot, visible, visibleReusable)
    local passive = P.Get()
    if not passive.reusableParts then return end
    if visible and visible.remaining > 0 and passive.cycleUnending and passive.reusablePartsRank2 then
        snapshot.effects["cycle-unending"] = { expires = visible.remaining, cycleUnending = passive.cycleUnending }
    end
    if visibleReusable and visibleReusable.remaining > 0 then
        snapshot.effects["reusable-parts"] = { expires = visibleReusable.remaining, projected = true,
            reusableReduction = passive.reusableParts.reduction }
    end
    for _, effect in pairs(snapshot.effects or {}) do
        local family = effect.sourceId and CombatCuePatch51.Family(effect.sourceId)
        if effect.nextTick and effect.expires > 0 and (family == "skeletal-mage" or family == "spirit-mender") then
            local trigger = P.CycleTrigger(family, effect.expires)
            snapshot.pending = snapshot.pending or {}
            if trigger then
                snapshot.pending[#snapshot.pending + 1] = { time = effect.expires, key = trigger.key,
                    component = { kind = "buff", key = "cycle-unending", duration = trigger.rule.duration,
                        cycleUnending = trigger.rule }, multiplier = 1 }
            end
            snapshot.pending[#snapshot.pending + 1] = { time = effect.expires, key = "reusable:" .. family,
                component = { kind = "buff", key = "reusable-parts", duration = 60,
                    reusableReduction = passive.reusableParts.reduction }, multiplier = 1 }
        end
    end
end
function P.FortuneDamage()
    local passives = P.Get()
    return passives.fatedFortune and passives.fatedFortune.rank2 and passives.unboundPotential or nil
end

