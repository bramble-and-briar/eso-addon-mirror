-- Learn recurring Sorcerer pet hits from the current target. Unobserved pets
-- and uncertain cadences are never credited.
CombatCuePets = {}
local P = CombatCuePets
function P.New() return { entries = {}, count = 0 } end
-- Only an observed player-pet combat event establishes recent presence.
function P.ObservePresence(store, name, now, sourceId)
    name = string.lower(name or "")
    if not CombatCueState.Finite(now) then return end
    for _, token in ipairs({ "familiar", "twilight", "clannfear", "eternal guardian", "wild guardian" }) do
        if string.find(name, token, 1, true) then
            store.presenceAt, store.permanentAt = now, now
            if sourceId and sourceId > 0 then
                store.permanentPets = store.permanentPets or {}
                local count = 0
                for id, at in pairs(store.permanentPets) do
                    if now < at or now - at > 6 then store.permanentPets[id] = nil else count = count + 1 end
                end
                if store.permanentPets[sourceId] or count < 32 then store.permanentPets[sourceId] = now end
            end
            return
        end
    end
    for _, token in ipairs({ "skeletal mage", "skeletal arcanist", "skeletal archer", "blastbones" }) do
        if string.find(name, token, 1, true) then store.presenceAt = now; return end
    end
end
function P.PermanentCount(store, now, override)
    if override == false or not store or not CombatCueState.Finite(now) then return 0 end
    local count = 0
    for _, at in pairs(store.permanentPets or {}) do if now >= at and now - at <= 6 then count = count + 1 end end
    if count == 0 and store.permanentAt and now >= store.permanentAt and now - store.permanentAt <= 6 then return 1 end
    return count
end
function P.Presence(store, now, override)
    local recent = store and CombatCueState.Finite(now) and store.presenceAt
        and now >= store.presenceAt and now - store.presenceAt <= 6
    local permanent = store and CombatCueState.Finite(now) and store.permanentAt
        and now >= store.permanentAt and now - store.permanentAt <= 6
    if override == false then return false, false end
    return override ~= nil and override or (recent and true or nil), permanent and true or nil
end
function P.Observe(store, name, fingerprint, target, source, ability, damageType, value, critical, stats, targetModel, modifiers, now)
    name = string.lower(name or "")
    if not (string.find(name, "familiar", 1, true) or string.find(name, "twilight", 1, true)
        or string.find(name, "clannfear", 1, true)) or not target or target <= 0 or not source or source <= 0
        or not ability or ability <= 0 or not damageType or not value or value <= 0 then return end
    local petFamily = string.find(name, "tormentor", 1, true) and "tormentor" or nil
    local scale = CombatCueDamage.Amount({ kind = "direct", amount = 1, damageType = damageType,
        canCrit = false, pet = true, petFamily = petFamily }, stats, targetModel, modifiers)
    local crit = critical and CombatCueDamage.CritMultiplier({ kind = "direct" }, stats, targetModel, modifiers) or 1
    if scale <= 0 or crit <= 0 then return end
    local k = table.concat({ fingerprint, target, source, ability, damageType }, "/")
    local entry = store.entries[k]
    if not entry then
        if store.count >= 64 then return end
        entry = { fingerprint = fingerprint, target = target, damageType = damageType, petFamily = petFamily, familiar = string.find(name, "familiar", 1, true) ~= nil }
        store.entries[k], store.count = entry, store.count + 1
    end
    local normal = value / (scale * crit)
    local dt = entry.last and now - entry.last
    if dt and dt < 0.5 then return end
    if not dt or dt > 6 then
        entry.n, entry.mean, entry.interval = 1, normal, nil
    else
        entry.n = entry.n + 1
        entry.mean = entry.mean + 0.2 * (normal - entry.mean)
        entry.interval = entry.interval and (entry.interval * 0.7 + dt * 0.3) or dt
    end
    entry.last = now
end
function P.Events(store, fingerprint, target, now, horizon, excludeFamiliar)
    local events = {}
    for _, entry in pairs(store.entries) do
        if not (excludeFamiliar and entry.familiar) and entry.fingerprint == fingerprint and entry.target == target and entry.n >= 4 and entry.interval
            and now - entry.last <= entry.interval * 1.5 then
            local nextHit = math.max(0.05, entry.interval - (now - entry.last))
            -- Limit extrapolation because the pet can die, move or change targets.
            local ending = math.min(horizon, nextHit + entry.interval)
            while nextHit <= ending + 0.00001 and #events < 128 do
                events[#events + 1] = { time = nextHit, multiplier = 1, component = {
                    kind = "direct", amount = entry.mean, damageType = entry.damageType, pet = true, petFamily = entry.petFamily, isProc = true } }
                nextHit = nextHit + entry.interval
            end
        end
    end
    return events
end
