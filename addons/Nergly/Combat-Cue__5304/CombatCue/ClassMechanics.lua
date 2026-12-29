CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Mechanics are keyed by observable effect IDs or explicitly supplied stack names.
-- Rules can be extended by ability definitions, including subclassed skills.
CombatCue.Mechanics = {}
local M = CombatCue.Mechanics

-- Corpses are not generally enumerable through the addon API. Keep only
-- explicitly declared nearby corpses and optional, estimated Blastbones corpses.
CombatCue.Corpses = { live = {} }
local C = CombatCue.Corpses
function C.Reset() C.live = {} end
function C.Add(expiries, expires)
    if not CombatCue.State.Finite(expires) then return end
    expiries[#expiries + 1] = expires
    table.sort(expiries)
    if #expiries > 8 then table.remove(expiries, 1) end
end
function C.Prune(expiries, now)
    while #expiries > 0 and expiries[1] <= now do table.remove(expiries, 1) end
end
function C.Consume(expiries, now)
    C.Prune(expiries, now)
    if #expiries == 0 then return false end
    table.remove(expiries, 1)
    return true
end
function C.Has(expiries, now)
    C.Prune(expiries, now)
    return #expiries > 0
end
function C.Harvest(expiries, now)
    C.Prune(expiries, now)
    local count = #expiries
    for i = count, 1, -1 do table.remove(expiries, i) end
    return count
end
function C.ObserveSelf(rule, now)
    if not CombatCue.State.Finite(now) or not rule or not CombatCue.State.Finite(rule.duration) or not CombatCue.State.Finite(rule.cooldown)
        or rule.duration <= 0 or rule.duration > 60 or rule.cooldown < 1 or rule.cooldown > 60 then return end
    local previous = C.live.selfCorpse
    C.live.selfCorpse = { expires = now + rule.duration, readyAt = previous and previous.readyAt or now, cooldown = rule.cooldown }
end
function C.SelfSnapshot(now)
    local self = C.live.selfCorpse
    if not self or self.expires <= now then return nil end
    return { expires = self.expires - now, readyAt = math.max(0, self.readyAt - now), cooldown = self.cooldown }
end
local function consumeSelf(now)
    local self = C.live.selfCorpse
    if not self or self.expires <= now or self.readyAt > now then return false end
    self.readyAt = now + self.cooldown
    return true
end
function C.Declare(count, duration, now)
    if not CombatCue.State.Finite(count) or count < 0 or count > 8 or count % 1 ~= 0
        or not CombatCue.State.Finite(duration) or duration < 0.1 or duration > 60
        or not CombatCue.State.Finite(now) then return false end
    C.live.expiries = {}
    for _ = 1, count do C.Add(C.live.expiries, now + duration) end
    return true
end
function C.Snapshot(now)
    local expiries, remaining = C.live.expiries or {}, {}
    C.Prune(expiries, now)
    for _, expires in ipairs(expiries) do remaining[#remaining + 1] = expires - now end
    return remaining
end
-- Only undo speculative consumption if no later event changed the inventory.
-- Never restore an expired corpse or rewind a different cast.
local function corpseSignature()
    local t = C.live
    local tokens = { tostring(t), tostring(t.selfCorpse and t.selfCorpse.readyAt),
        tostring(t.lastExplosion), tostring(t.venomReadyAt) }
    for _, expires in ipairs(t.expiries or {}) do tokens[#tokens + 1] = tostring(expires) end
    for _, at in ipairs(t.blastCasts or {}) do tokens[#tokens + 1] = tostring(at) end
    return table.concat(tokens, "/")
end
function C.InventoryCheckpoint()
    local t = C.live
    return { expiries = CombatCue.State.Copy(t.expiries or {}), selfCorpse = CombatCue.State.Copy(t.selfCorpse),
        blastCasts = CombatCue.State.Copy(t.blastCasts or {}), lastYard = t.lastYard,
        lastHarvest = t.lastHarvest, lastRestoration = t.lastRestoration }
end
function C.SealInventory(checkpoint)
    if checkpoint then checkpoint.after = corpseSignature() end
end
function C.RollbackInventory(checkpoint, now)
    if not checkpoint or checkpoint.after ~= corpseSignature() then return false end
    checkpoint.after = nil
    C.Prune(checkpoint.expiries, now)
    local t = C.live
    t.expiries, t.selfCorpse, t.blastCasts = checkpoint.expiries, checkpoint.selfCorpse, checkpoint.blastCasts
    t.lastYard, t.lastHarvest, t.lastRestoration = checkpoint.lastYard, checkpoint.lastHarvest, checkpoint.lastRestoration
    return true
end
function C.ObserveCast(family, now, id)
    if family == "boneyard" then
        C.live.lastYard = { id = id, at = now, boosted = C.Consume(C.live.expiries or {}, now) or consumeSelf(now) }
    end
    if family == "corpse-siphon" or family == "corpse-tether" then
        if not C.Consume(C.live.expiries or {}, now) then consumeSelf(now) end
    end
    if family == "corpse-harvest" then
        local count = C.Harvest(C.live.expiries or {}, now) + (consumeSelf(now) and 1 or 0)
        C.live.lastHarvest = { id = id, at = now, count = count }
    end
    if family == "aura" and type(id) == "number" and (id % 10000000 == 26821 or id % 10000000 == 27036
        or id % 10000000 == 27040 or id % 10000000 == 27043) then
        C.Harvest(C.live.expiries or {}, now)
        consumeSelf(now)
    end
    if family == "corpse-restoration" then
        local limit, count = id % 10000000 == 118809 and 6 or 1, 0
        for _ = 1, limit do
            if C.Consume(C.live.expiries or {}, now) or consumeSelf(now) then count = count + 1 else break end
        end
        C.live.lastRestoration = { id = id, at = now, count = count }
    end
    if family == "render-flesh" and id % 10000000 == 117888 then
        if not C.Consume(C.live.expiries or {}, now) then consumeSelf(now) end
    end
    if family == "resurrection" and type(id) == "number" and id % 10000000 == 118379 then
        for _ = 1, 3 do if not C.Consume(C.live.expiries or {}, now) then break end end
    end
    if family == "blastbones" then
        local casts = C.live.blastCasts or {}
        C.live.blastCasts = casts
        while #casts > 0 and now - casts[1] > 10 do table.remove(casts, 1) end
        casts[#casts + 1] = now
        if #casts > 8 then table.remove(casts, 1) end
    end
end
function C.HarvestCount(id, used)
    local row = C.live.lastHarvest
    return row and row.id == id and used and math.abs(row.at - used) < 0.001 and row.count or 0
end
function C.RestorationCount(id, used)
    local row = C.live.lastRestoration
    return row and row.id == id and used and math.abs(row.at - used) < 0.001 and row.count or 0
end
function C.WasConsumed(id, used)
    local yard = C.live.lastYard
    return yard and yard.boosted and yard.id == id and used and math.abs(yard.at - used) < 0.001 or false
end
function C.ObserveExplosion(family, now, enabled)
    if not enabled or family ~= "blastbones" or (C.live.lastExplosion and now - C.live.lastExplosion < 0.5) then return end
    local casts = C.live.blastCasts or {}
    while #casts > 0 and now - casts[1] > 10 do table.remove(casts, 1) end
    if not casts[1] or now - casts[1] < 1.5 then return end
    table.remove(casts, 1)
    C.live.lastExplosion = now
    C.live.expiries = C.live.expiries or {}
    C.Prune(C.live.expiries, now)
    C.Add(C.live.expiries, now + 6)
end
-- Venom Skull's corpse has a separate three-second lockout. Damage still
-- follows the third-cast cycle. Other Necromancer casts count only while the
-- morph is on the active bar and the player is in combat.
local function pruneVenom(now)
    local pending = C.live.venomPending or {}
    for i = #pending, 1, -1 do
        if now - pending[i].at > 5 then table.remove(pending, i) end
    end
    C.live.venomPending = pending
    return pending
end
local function quarantineVenom(pending, now)
    -- A result can arrive after the ambiguous cast. Discard the whole window
    -- so its next result cannot be assigned to a newer projectile.
    local untilTime = now
    for _, cast in ipairs(pending) do untilTime = math.max(untilTime, cast.at + 5) end
    C.live.venomUncertainUntil, C.live.venomPending = untilTime, {}
end
-- Blocked, dodged and otherwise failed attacks consume a pending result
-- without establishing a corpse. Shielded damage is treated as a landing.
function C.VenomOutcome(result, amount)
    if result == nil then return nil end
    if (ACTION_RESULT_DAMAGE and result == ACTION_RESULT_DAMAGE)
        or (ACTION_RESULT_CRITICAL_DAMAGE and result == ACTION_RESULT_CRITICAL_DAMAGE)
        or (ACTION_RESULT_DAMAGE_SHIELDED and result == ACTION_RESULT_DAMAGE_SHIELDED) then
        return (amount or 0) > 0
    end
    if (ACTION_RESULT_BLOCKED_DAMAGE and result == ACTION_RESULT_BLOCKED_DAMAGE)
        or (ACTION_RESULT_BLOCKED and result == ACTION_RESULT_BLOCKED)
        or (ACTION_RESULT_DODGED and result == ACTION_RESULT_DODGED)
        or (ACTION_RESULT_MISS and result == ACTION_RESULT_MISS)
        or (ACTION_RESULT_IMMUNE and result == ACTION_RESULT_IMMUNE)
        or (ACTION_RESULT_DEFENDED and result == ACTION_RESULT_DEFENDED)
        or (ACTION_RESULT_RESIST and result == ACTION_RESULT_RESIST)
        or (ACTION_RESULT_REFLECTED and result == ACTION_RESULT_REFLECTED) then return false end
    return nil
end
function C.ObserveVenomCast(isVenom, eligibleOther, now, targetId)
    if not CombatCue.State.Finite(now) or not (isVenom or eligibleOther) then return end
    local count = C.live.venomCount or 0
    if isVenom then
        -- Keep uncharged casts too, so their results cannot consume a
        -- subsequent charged cast. The combat event has no cast identifier.
        local pending = pruneVenom(now)
        C.live.venomSequence = (C.live.venomSequence or 0) + 1
        if (C.live.venomUncertainUntil and C.live.venomUncertainUntil >= now) or #pending >= 8 then
            C.live.venomUncertainUntil, C.live.venomPending = now + 5, {}
        else
            local hint = type(targetId) == "number" and targetId > 0 and targetId or nil
            pending[#pending + 1] = { at = now, charged = count == 2, target = hint,
                sequence = C.live.venomSequence }
        end
        C.live.venomCount = (count + 1) % 3
    else
        C.live.venomCount = math.min(2, count + 1)
    end
end
function C.ObserveVenomResult(now, targetId, landed, enabled)
    if not CombatCue.State.Finite(now) then return false end
    local pending = pruneVenom(now)
    if C.live.venomUncertainUntil and now <= C.live.venomUncertainUntil then return false end
    local previous = C.live.venomResult
    if previous and previous.target == targetId and now >= previous.at and now - previous.at <= 0.025 then
        -- Same-frame duplicate or simultaneous projectiles cannot be distinguished.
        if #pending > 0 then quarantineVenom(pending, now) end
        return false
    end
    local match, ambiguous = nil, false
    local knownTarget = type(targetId) == "number" and targetId > 0
    for i, cast in ipairs(pending) do
        if now >= cast.at and (not knownTarget or not cast.target or cast.target == targetId) then
            if match then
                local first = pending[match]
                -- An absent hint is compatible with any target. A charged
                -- and an uncharged cast can also resolve in either order.
                if not first.target or not cast.target or first.target ~= cast.target
                    or first.charged ~= cast.charged then ambiguous = true end
            end
            match = match or i
        end
    end
    -- A lone compatible unknown hint is still ambiguous when another cast
    -- is pending, since a reticle hint can be stale.
    if match and not pending[match].target and #pending > 1 then ambiguous = true end
    if not match then
        if knownTarget and #pending > 0 then quarantineVenom(pending, now) end
        return false
    end
    if ambiguous then
        quarantineVenom(pending, now)
        return false
    end
    local cast = table.remove(pending, match)
    C.live.venomResult = { at = now, target = targetId }
    if not landed or not cast.charged then return false end
    if C.live.venomReadyAt and now < C.live.venomReadyAt then return false end
    C.live.venomReadyAt = now + 3
    if enabled then
        C.live.expiries = C.live.expiries or {}
        C.Prune(C.live.expiries, now)
        C.Add(C.live.expiries, now + 6)
    end
    return true
end
function C.ObserveVenomHit(now, enabled, targetId)
    return C.ObserveVenomResult(now, targetId, true, enabled)
end
function C.VenomSnapshot(now)
    local remaining = math.max(0, (C.live.venomReadyAt or now) - now)
    return C.live.venomCount or 0, remaining
end
function C.VenomCheckpoint()
    return { count = C.live.venomCount, sequence = C.live.venomSequence or 0 }
end
function C.RestoreVenom(checkpoint)
    if not checkpoint then return end
    C.live.venomCount = checkpoint.count
    for i = #(C.live.venomPending or {}), 1, -1 do
        if C.live.venomPending[i].sequence > checkpoint.sequence then table.remove(C.live.venomPending, i) end
    end
end
function C.ProjectVenomCorpse(state)
    local key = "cooldown:venom-corpse"
    local cooldown = state.stacks[key]
    if cooldown and cooldown.expires and cooldown.expires > state.t then return false end
    state.stacks[key] = { count = 1, expires = state.t + 3 }
    if state.corpseForecast then CombatCue.Corpses.Add(state.corpseExpiries, state.t + 6) end
    return true
end
function M.Count(stacks, key, t)
    local entry = stacks[key]
    if not entry or (entry.expires and entry.expires <= t) then return 0 end
    return entry.count or 0
end
function M.CanUse(stacks, requirements, t)
    for _, rule in ipairs(requirements or {}) do
        if M.Count(stacks, rule.key, t) + 0.000001 < (rule.count or 1) then return false end
    end
    return true
end
local function quantile(distribution, cap, confidence)
    local tail = 0
    for k = cap, 0, -1 do
        tail = tail + (distribution[k] or 0)
        if tail + 0.0000001 >= confidence then return k end
    end
    return 0
end
-- Independent weave attempts retain integer stack states. The count used for
-- eligibility is a conservative quantile of the distribution.
function M.GenerateChance(stacks, key, probability, cap, t, confidence, duration)
    if not CombatCue.State.Finite(probability) then return end
    probability, cap = math.max(0, math.min(1, probability or 0)), cap or 10
    if probability <= 0 then return end
    confidence = math.max(0.5, math.min(1, confidence or 0.8))
    local old = stacks[key]
    local distribution = old and (not old.expires or old.expires > t) and old.distribution
        or { [math.floor(M.Count(stacks, key, t))] = 1 }
    local nextDist = {}
    for count, weight in pairs(distribution) do
        count = math.min(cap, math.max(0, math.floor(count)))
        local more = math.min(cap, count + 1)
        nextDist[count] = (nextDist[count] or 0) + weight * (1 - probability)
        nextDist[more] = (nextDist[more] or 0) + weight * probability
    end
    stacks[key] = { count = quantile(nextDist, cap, confidence), distribution = nextDist,
        cap = cap, confidence = confidence, expires = duration and (t + duration) or nil }
end
function M.Apply(stacks, changes, t)
    for _, rule in ipairs(changes or {}) do
        if rule.cycle then
            local entry = stacks[rule.key] or { count = 0 }
            entry.count = (entry.count + 1) % rule.cycle
            stacks[rule.key] = entry
        else
        local current = M.Count(stacks, rule.key, t)
        local count = rule.consumeAll and 0 or math.max(0, current - (rule.consume or 0))
        count = math.min(rule.cap or 100, count + (rule.generate or 0))
        local old, distribution = stacks[rule.key], nil
        if old and old.distribution and not (old.expires and old.expires <= t) then
            distribution = {}
            for n, p in pairs(old.distribution) do
                local nextCount = rule.consumeAll and 0 or math.max(0, n - (rule.consume or 0))
                nextCount = math.min(old.cap, nextCount + (rule.generate or 0))
                distribution[nextCount] = (distribution[nextCount] or 0) + p
            end
            count = quantile(distribution, old.cap, old.confidence)
        end
        stacks[rule.key] = { count = count, distribution = distribution, cap = old and old.cap,
            confidence = old and old.confidence, expires = rule.duration and (t + rule.duration)
                or ((count > 0 or (distribution and rule.consume)) and old and old.expires or nil) }
        end
    end
end
function M.Variant(action, stacks, t)
    for _, variant in ipairs(action.variants or {}) do
        if M.CanUse(stacks, variant.requires, t) then
            local result = CombatCue.State.Copy(action)
            for key, value in pairs(variant) do
                if key ~= "requires" then result[key] = CombatCue.State.Copy(value) end
            end
            return result
        end
    end
    return action
end
function M.Multiplier(stacks, scaling, t, targetKind)
    if not scaling then return 1 end
    local factor = targetKind == "player" and (scaling.playerFactor or 1) or 1
    return 1 + M.Count(stacks, scaling.key, t) * (scaling.perStack or 0) * factor
end

-- Names describe extension points. A mechanic is simulated only when an ability
-- definition supplies its rules and the relevant stack/proc is observable.
M.classes = {
    dragonknight = "Seething Fury and conditional class effects",
    sorcerer = "Crystal Fragments procs, pets and conversions",
    nightblade = "Merciless Resolve and execute channels",
    templar = "Execute channels and delayed healing",
    warden = "Delayed hits and timed buffs",
    necromancer = "Corpses and summons",
    arcanist = "Crux generation and spending",
}
