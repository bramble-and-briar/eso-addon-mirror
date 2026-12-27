-- Session-only light attack estimates. Observations are normalized to the
-- model's unmodified, pre-armor amount before they are used in a simulation.
CombatCueWeaving = {}
local W = CombatCueWeaving
function W.New() return { entries = {}, count = 0, rhythm = {}, rhythmCount = 0, weaponHits = {}, weaponHitCount = 0, heavies = {}, heavyCount = 0 } end
local function key(fingerprint, target, bar, damageType)
    if not target or target <= 0 or not bar or not damageType then return nil end
    return table.concat({ fingerprint or "?", target, bar, damageType }, "/")
end
-- Slot type identifies weapon hits where ESO exposes it. A hit can be one
-- tick of a channel, so these records never imply a fully charged attack.
function W.ObserveWeaponHit(store, fingerprint, target, bar, weapons, kind, amount, critical, now)
    if type(weapons) ~= "string" or not key(fingerprint, target, bar, weapons) or (kind ~= "light" and kind ~= "heavy")
        or not CombatCueState.Finite(amount) or amount <= 0 or not CombatCueState.Finite(now) then return end
    local identity = key(fingerprint, target, bar, weapons .. "/" .. kind)
    local row = store.weaponHits[identity]
    if not row then
        if store.weaponHitCount >= 64 then
            local oldestKey, oldest = nil, math.huge
            for k, entry in pairs(store.weaponHits) do
                if entry.last < oldest then oldestKey, oldest = k, entry.last end
            end
            if oldestKey then store.weaponHits[oldestKey] = nil; store.weaponHitCount = store.weaponHitCount - 1 end
        end
        row = { fingerprint = fingerprint, target = target, bar = bar, weapons = weapons, kind = kind,
            normal = 0, critical = 0, total = 0 }
        store.weaponHits[identity], store.weaponHitCount = row, store.weaponHitCount + 1
    end
    if critical then row.critical = row.critical + 1 else row.normal = row.normal + 1 end
    row.total, row.last = row.total + amount, now
end
-- Restrict estimates to weapon families with a single expected heavy hit.
-- Channel and dual-wield hits cannot be reliably assembled from slot events.
function W.SingleHitHeavy(weapons)
    local main, off = (weapons or ""):match("^(%d+)/(.+)$")
    if not main or off ~= "-" then return false end
    main = tonumber(main)
    for _, kind in pairs({ WEAPONTYPE_FIRE_STAFF, WEAPONTYPE_FROST_STAFF, WEAPONTYPE_BOW,
        WEAPONTYPE_TWO_HANDED_SWORD, WEAPONTYPE_TWO_HANDED_AXE, WEAPONTYPE_TWO_HANDED_HAMMER }) do
        if kind and main == kind then return true end
    end
    return false
end
function W.ObserveHeavy(store, fingerprint, target, bar, weapons, damageType, observed, critical, stats, targetModel, modifiers)
    if not W.SingleHitHeavy(weapons) or not CombatCueState.Finite(observed) or observed <= 0 then return end
    local identity = key(fingerprint, target, bar, weapons .. "/" .. tostring(damageType or ""))
    if not identity or not damageType then return end
    local unit = { kind = "direct", amount = 0, damageType = damageType, canCrit = false, heavyAttack = true,
        barScaling = true, applyConditionalSets = true, applyWeaponChampion = true }
    local zero = CombatCueDamage.Amount(unit, stats, targetModel, modifiers)
    unit.amount = 1
    local scale = CombatCueDamage.Amount(unit, stats, targetModel, modifiers) - zero
    local crit = critical and CombatCueDamage.CritMultiplier(unit, stats, targetModel, modifiers) or 1
    if scale <= 0 or crit <= 0 then return end
    local normal = (observed / crit - zero) / scale
    if not CombatCueState.Finite(normal) or normal <= 0 then return end
    local row = store.heavies[identity]
    if not row then
        if store.heavyCount >= 64 then return end
        row = { fingerprint = fingerprint, target = target, bar = bar, weapons = weapons, damageType = damageType, n = 0, mean = normal }
        store.heavies[identity], store.heavyCount = row, store.heavyCount + 1
    end
    row.n = row.n + 1
    row.mean = row.mean + 0.2 * (normal - row.mean)
end
function W.HeavyAction(store, fingerprint, target, bar, weapons, seconds)
    if not W.SingleHitHeavy(weapons) then return nil end
    local best
    for _, row in pairs(store.heavies or {}) do
        if row.fingerprint == fingerprint and row.target == target and row.bar == bar and row.weapons == weapons
            and row.n >= 3 and (not best or row.n > best.n) then best = row end
    end
    if not best then return nil end
    seconds = math.max(1, math.min(3, seconds or 1.8))
    return { key = "heavy:" .. tostring(bar), bar = bar, kind = "heavy", cast = seconds, noWeave = true,
        liveReady = true, confidence = 0.35, effects = { { kind = "direct", amount = best.mean, damageType = best.damageType,
            heavyAttack = true, fullyChargedHeavy = true, barScaling = true, applyConditionalSets = true, applyWeaponChampion = true } } }
end
function W.WeaponLines(store, fingerprint, target, bar)
    local lines = {}
    for _, row in pairs(store.weaponHits or {}) do
        if row.fingerprint == fingerprint and row.target == target and row.bar == bar then
            local count = row.normal + row.critical
            lines[#lines + 1] = string.format("%s attack hits · weapon types %s · normal %d · critical %d · mean %.0f",
                row.kind, row.weapons, row.normal, row.critical, row.total / math.max(1, count))
        end
    end
    table.sort(lines)
    return lines
end
local function rhythm(store, fingerprint, target, bar)
    local k = key(fingerprint, target, bar, "")
    if not k then return nil end
    local row = store.rhythm[k]
    if not row and store.rhythmCount < 64 then
        row = { intervals = {}, successes = {}, n = 0 }
        store.rhythm[k], store.rhythmCount = row, store.rhythmCount + 1
    end
    return row
end
function W.Observe(store, fingerprint, target, bar, damageType, observed, critical, stats, targetModel, modifiers, now)
    local k = key(fingerprint, target, bar, damageType)
    if not k or not observed or observed <= 0 then return end
    local unit = { kind = "direct", amount = 1, damageType = damageType, canCrit = false,
        lightAttack = true, applyConditionalSets = true, applyWeaponChampion = true }
    unit.amount = 0
    local zero = CombatCueDamage.Amount(unit, stats, targetModel, modifiers)
    unit.amount = 1
    local scale = CombatCueDamage.Amount(unit, stats, targetModel, modifiers) - zero
    local crit = critical and CombatCueDamage.CritMultiplier(unit, stats, targetModel, modifiers) or 1
    if scale <= 0 or crit <= 0 then return end
    local normal = math.max(0, (observed / crit - zero) / scale)
    local entry = store.entries[k]
    if not entry then
        if store.count >= 64 then return end
        entry = { n = 0, mean = normal }
        store.entries[k], store.count = entry, store.count + 1
    end
    entry.n = entry.n + 1
    entry.mean = entry.mean + 0.2 * (normal - entry.mean)
    local row = now and rhythm(store, fingerprint, target, bar)
    if row then row.lastLight = now end
end
-- Pair consecutive manual ability events with a light-attack hit in between.
-- Travel time, misses and network ordering make this an execution proxy.
function W.Ability(store, fingerprint, target, bar, now)
    local row = rhythm(store, fingerprint, target, bar)
    if not row then return end
    if row.lastAbility then
        local interval = now - row.lastAbility
        if interval >= 0.8 and interval <= 3 then
            row.n = row.n + 1
            local index = (row.n - 1) % 24 + 1
            row.successes[index] = row.lastLight and row.lastLight > row.lastAbility
                and row.lastLight <= now and 1 or 0
            row.intervals[index] = interval
        end
    end
    row.lastAbility = now
end
function W.Estimate(store, fingerprint, target, bar, fallbackRate, fallbackDelay)
    local k = key(fingerprint, target, bar, "")
    local row = k and store.rhythm[k]
    if not row or row.n < 8 then return fallbackRate, fallbackDelay, row and row.n or 0 end
    local n, successes, intervals = math.min(row.n, 24), 0, {}
    for i = 1, n do
        successes = successes + (row.successes[i] or 0)
        -- Exclude long gaps, which can reflect movement or mechanics.
        if row.intervals[i] and row.intervals[i] <= 1.5 then intervals[#intervals + 1] = row.intervals[i] end
    end
    table.sort(intervals)
    local delay = fallbackDelay
    if #intervals >= 8 then
        local median = (intervals[math.floor((#intervals + 1) / 2)] + intervals[math.ceil((#intervals + 1) / 2)]) / 2
        delay = math.max(0, math.min(0.5, median - 1))
    end
    return successes / n, delay, n
end
function W.Profile(name, rate, delay)
    local presets = { conservative = { 0.60, 0.20 }, standard = { 0.80, 0.10 }, advanced = { 0.95, 0.05 } }
    local preset = presets[name]
    return preset and preset[1] or rate, preset and preset[2] or delay
end
function W.Get(store, fingerprint, target, bar)
    local best, prefix = nil, key(fingerprint, target, bar, "")
    if not prefix then return nil end
    for k, entry in pairs(store.entries) do
        if string.sub(k, 1, #prefix) == prefix and entry.n >= 3 and (not best or entry.n > best.n) then
            best = { amount = entry.mean, damageType = string.sub(k, #prefix + 1), n = entry.n }
        end
    end
    return best
end
