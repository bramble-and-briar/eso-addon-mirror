-- Pure state helpers shared by the live adapter and the simulator.
CombatCueState = {}
local S = CombatCueState
function S.Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = S.Copy(v) end
    return copy
end
-- World coordinates are transient. A missing or cross-zone position is unknown.
function S.WorldDistance(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or not S.Finite(a.zone) or a.zone <= 0
        or a.zone ~= b.zone then return nil end
    for _, p in ipairs({ a, b }) do
        if not S.Finite(p.x) or not S.Finite(p.y) or not S.Finite(p.z)
            or math.abs(p.x) > 100000000 or math.abs(p.y) > 100000000 or math.abs(p.z) > 100000000
            or (p.x == 0 and p.y == 0 and p.z == 0) then return nil end
    end
    local distance = math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2 + (a.z - b.z)^2) / 100
    return distance <= 2000000 and distance or nil
end
-- Select a reachable fallen ally as the ground center. Count only known
-- positions in the radius, with a one-target fallback for unknown positions.
function S.ResurrectionTargets(player, positions, unknown, maximum)
    if not positions or not S.WorldDistance(player, player) then
        if (unknown or 0) > 0 or (positions and #positions > 0) then return 1 end
        return nil
    end
    local best = 0
    for _, center in ipairs(positions) do
        local range = S.WorldDistance(player, center)
        if not range then unknown = (unknown or 0) + 1 end
        if range and range <= 28 then
            local count = 0
            for _, other in ipairs(positions) do
                local distance = S.WorldDistance(center, other)
                if distance and distance <= 12 then count = count + 1 end
            end
            best = math.max(best, math.min(maximum or 3, count))
        end
    end
    if best == 0 and unknown and unknown > 0 then return 1 end
    return best
end
function S.GroupCoverage(ally, component)
    local coverage = S.Clamp(component.groupCoverage or 0.5, 0, 1)
    local distance, radius = ally.distanceMeters, component.groupRadiusMeters
    if not component.groupFromPlayer or not S.Finite(distance) or not S.Finite(radius) or radius <= 0 then
        return coverage
    end
    local margin = math.min(2, radius * 0.2)
    return coverage * S.Clamp((radius - distance) / margin, 0, 1)
end
-- Group Health observations are local and short lived. Names are used only to
-- reject slot reuse and are never included in a forecast or report.
function S.ObserveGroupHealth(history, index, identity, time, current, maximum)
    if type(history) ~= "table" or not S.Finite(index) or index < 1 or index > 12 or index % 1 ~= 0
        or type(identity) ~= "string" or identity == "" or #identity > 128 or not S.Finite(time)
        or not S.Finite(current) or not S.Finite(maximum) or maximum <= 100 or maximum > 100000000
        or current < 0 or current > maximum then
        if type(history) == "table" and S.Finite(index) then history[index] = nil end
        return nil
    end
    local entry = history[index]
    local last = entry and entry.samples[#entry.samples]
    if not entry or entry.identity ~= identity or entry.maximum ~= maximum or not last
        or time < last.t or time - last.t > 2 then
        entry = { identity = identity, maximum = maximum, samples = {} }
        history[index] = entry
    end
    local samples = entry.samples
    last = samples[#samples]
    if not last or time - last.t >= 0.5 then
        samples[#samples + 1] = { t = time, health = current }
        while #samples > 1 and (samples[2].t < time - 4 or #samples > 9) do table.remove(samples, 1) end
    end
    if #samples < 3 or samples[#samples].t - samples[1].t < 1 then return nil end
    -- Least-squares net Health loss includes healing. It is a conservative
    -- pressure estimate, not a measurement of incoming damage.
    local origin, sumT, sumH = samples[1].t, 0, 0
    for _, sample in ipairs(samples) do sumT, sumH = sumT + sample.t - origin, sumH + sample.health end
    local meanT, meanH = sumT / #samples, sumH / #samples
    local covariance, variance = 0, 0
    for _, sample in ipairs(samples) do
        local dt = sample.t - origin - meanT
        covariance, variance = covariance + dt * (sample.health - meanH), variance + dt * dt
    end
    if variance <= 0 then return nil end
    return math.max(0, math.min(maximum * 0.5, -covariance / variance))
end
-- Advance observed ally pressure between simulated events. Shield coverage is
-- an explicit estimate of range and line of sight, and capacity is consumed
-- only once even when several shields overlap.
function S.AdvanceGroup(state, from, untilTime)
    if untilTime <= from then return end
    for _, ally in ipairs(state.groupPools or {}) do
        local rate = ally.damageRate or 0
        if rate > 0 then rate = math.min(ally.max * 0.5, rate + (ally.observedHealRate or 0)) end
        if rate > 0 and ally.current > 0 then
            local activeShield = false
            if ally.groupShields then
                for key, shield in pairs(ally.groupShields) do
                    if shield.expires <= from or shield.amount <= 0 then ally.groupShields[key] = nil
                    else activeShield = true end
                end
            end
            if not activeShield then
                ally.current = math.max(0, ally.current - rate * (untilTime - from))
                if ally.current <= 0 then ally.projectedDead = true end
            else
                local t = from
                while t < untilTime - 0.000001 and ally.current > 0 do
                    local ending, shields = untilTime, {}
                    for key, shield in pairs(ally.groupShields or {}) do
                        if shield.expires > t and shield.amount > 0 then
                            shields[#shields + 1] = { key = key, shield = shield }
                            ending = math.min(ending, shield.expires)
                        end
                    end
                    table.sort(shields, function(a, b)
                        if a.shield.expires == b.shield.expires then return tostring(a.key) < tostring(b.key) end
                        return a.shield.expires < b.shield.expires
                    end)
                    local capacity = 0
                    for _, row in ipairs(shields) do capacity = capacity + row.shield.amount * row.shield.coverage end
                    local raw, absorbed = math.min(rate * (ending - t), ally.current + capacity), 0
                    local remaining = raw
                    for _, row in ipairs(shields) do
                        local shield = row.shield
                        -- Coverage discounts effective capacity before damage is applied.
                        local used = math.min(remaining, shield.amount * shield.coverage)
                        shield.amount = math.max(0, shield.amount - used / shield.coverage)
                        remaining = remaining - used
                        absorbed = absorbed + used
                    end
                    local loss = math.min(ally.current, math.max(0, raw - absorbed))
                    ally.current = ally.current - loss
                    if ally.current <= 0 then ally.projectedDead = true end
                    state.groupPrevented = (state.groupPrevented or 0) + absorbed
                    state.uncertainHealing = (state.uncertainHealing or 0) + absorbed
                    state.contributions.groupShield = (state.contributions.groupShield or 0) + absorbed
                    t = ending
                end
            end
        end
    end
end
-- Search states share read-only build data. Mutable combat state is copied.
local shared = { baseStats = true, stats = true, statsByBar = true, target = true, procs = true, procOrder = true,
    weaves = true, weaveMechanics = true, areaCounts = true, areaTargets = true, incoming = true, arenaBonuses = true, burningLight = true,
    manualBlock = true, blockProfile = true, manualBash = true, manualSprint = true, combustion = true, traumaticBurns = true }
function S.CopyState(state)
    local copy = {}
    for key, value in pairs(state) do
        copy[key] = shared[key] and value or S.Copy(value)
    end
    return copy
end
-- Resource history is sampled in seconds. Duplicate timestamps preserve
-- instantaneous costs and gains on either side of a simulated event.
local resourceNames = { "health", "magicka", "stamina" }
function S.RecordResources(history, time, pools)
    if type(history) ~= "table" or not S.Finite(time) or type(pools) ~= "table" then return false end
    local row = { t = time }
    for _, name in ipairs(resourceNames) do
        local pool = pools[name]
        if not pool or not S.Finite(pool.current) or not S.Finite(pool.max)
            or pool.max <= 0 or pool.current < 0 or pool.current > pool.max then return false end
        row[name] = pool.current
    end
    local last = history[#history]
    if last and time < last.t then return false end
    if last and time == last.t and last.health == row.health and last.magicka == row.magicka
        and last.stamina == row.stamina then return true end
    history[#history + 1] = row
    while #history > 1 and (history[2].t < time - 4.8 or #history > 160) do table.remove(history, 1) end
    return true
end
function S.ObserveResources(history, time, pools)
    local last = history[#history]
    if last and (time < last.t or time - last.t > 0.65) then
        for i = #history, 1, -1 do history[i] = nil end
        last = nil
    end
    if last and time - last.t < 0.15 then return end
    S.RecordResources(history, time, pools)
end
function S.RelativeResources(history, now, pools)
    local last = history and history[#history]
    if not last or not S.Finite(now) or now < last.t or now - last.t > 0.65 then return nil end
    local result = {}
    for _, row in ipairs(history) do
        if row.t >= now - 4.8 then
            result[#result + 1] = { t = row.t - now, health = row.health, magicka = row.magicka, stamina = row.stamina }
        end
    end
    if not S.RecordResources(result, 0, pools) then return nil end
    return result
end
function S.ValidResourceHistory(history)
    if type(history) ~= "table" or #history < 1 or #history > 160 then return false end
    local previous = -math.huge
    for _, row in ipairs(history) do
        if type(row) ~= "table" or not S.Finite(row.t) or row.t < -4.8 or row.t > 0 or row.t < previous then return false end
        for _, name in ipairs(resourceNames) do
            if not S.Finite(row[name]) or row[name] < 0 or row[name] > 100000000 then return false end
        end
        previous = row.t
    end
    return previous == 0
end
function S.ResourcesAt(history, time)
    if type(history) ~= "table" or not S.Finite(time) then return nil end
    for i = #history, 1, -1 do
        local a = history[i]
        if a.t <= time + 0.000001 then
            if math.abs(a.t - time) <= 0.000001 then return a end
            local b = history[i + 1]
            if not b or b.t - a.t > 0.65 or b.t <= a.t then return nil end
            local fraction = (time - a.t) / (b.t - a.t)
            return { t = time, health = a.health + (b.health - a.health) * fraction,
                magicka = a.magicka + (b.magicka - a.magicka) * fraction,
                stamina = a.stamina + (b.stamina - a.stamina) * fraction }
        end
    end
    return nil
end
function S.Clamp(value, low, high) return math.max(low, math.min(high, value)) end
function S.Finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end
-- NPC names and zone IDs are available across sessions, although identical
-- names in the same zone can refer to different encounters.
function S.EncounterArmorKey(zone, name)
    if not S.Finite(zone) or zone < 1 or zone > 10000000 or zone % 1 ~= 0
        or type(name) ~= "string" or #name > 128 or name:find("%c") then return nil end
    name = name:match("^%s*(.-)%s*$")
    if name == "" then return nil end
    return tostring(zone) .. ":" .. tostring(#name) .. ":" .. name:lower()
end
local function encounterValue(value)
    return S.Finite(value) and value >= 0 and value <= 100000 and value % 1 == 0 and value or nil
end
function S.ResolveTargetArmor(settings, zone, name)
    local physical, spell = settings.targetPhysicalArmor, settings.targetSpellArmor
    local key = S.EncounterArmorKey(zone, name)
    local records = type(settings.encounterArmor) == "table" and settings.encounterArmor
    local record = key and records and records[key]
    if type(record) == "table" then
        physical = encounterValue(record.physical) or physical
        spell = encounterValue(record.spell) or spell
    end
    return settings.resistance, physical, spell
end
function S.TargetArmorKey(settings, zone, name)
    local shared, physical, spell = S.ResolveTargetArmor(settings, zone, name)
    return table.concat({ tostring(shared), tostring(physical), tostring(spell) }, ":")
end
function S.EncounterArmorList(settings)
    local rows = {}
    for key, record in pairs(type(settings.encounterArmor) == "table" and settings.encounterArmor or {}) do
        if type(record) == "table" and key == S.EncounterArmorKey(record.zone, record.name)
            and (encounterValue(record.physical) or encounterValue(record.spell)) then
            rows[#rows + 1] = { key = key, zone = record.zone, name = record.name,
                physical = encounterValue(record.physical), spell = encounterValue(record.spell) }
            if #rows >= 32 then break end
        end
    end
    table.sort(rows, function(a, b)
        if a.zone == b.zone then return a.name < b.name end
        return a.zone < b.zone
    end)
    return rows
end
function S.SetEncounterArmor(settings, zone, name, family, value)
    local key = S.EncounterArmorKey(zone, name)
    if not key or (family ~= "physical" and family ~= "spell" and family ~= "all")
        or not S.Finite(value) or value < -1 or value > 100000 or value % 1 ~= 0 then
        return false, "Invalid encounter resistance."
    end
    if type(settings.encounterArmor) ~= "table" then settings.encounterArmor = {} end
    local records, record = settings.encounterArmor, settings.encounterArmor[key]
    if type(record) ~= "table" then
        if value == -1 then return true end
        if #S.EncounterArmorList(settings) >= 32 then return false, "Encounter resistance limit reached." end
        record = { zone = zone, name = name }
        records[key] = record
    end
    local amount = value >= 0 and value or nil
    if family == "physical" or family == "all" then record.physical = amount end
    if family == "spell" or family == "all" then record.spell = amount end
    if record.physical == nil and record.spell == nil then records[key] = nil end
    return true
end
-- Shared armor remains the fallback. A nonnegative typed override can
-- explicitly represent zero armor; -1 leaves that damage family unknown.
function S.ApplyTargetArmor(target, shared, physical, spell)
    local function valid(value, minimum)
        return S.Finite(value) and value >= minimum and value <= 100000 and value or nil
    end
    shared, physical, spell = valid(shared, 1), valid(physical, 0), valid(spell, 0)
    target.armor, target.armorPhysical, target.armorSpell = shared, physical, spell
    target.armorScenarios = nil
    if not shared and (physical == nil or spell == nil) then
        if target.kind == "npc" then
            target.armorScenarios = { { armor = 0 }, { armor = 9100 }, { armor = 18200 } }
        elseif target.kind == "player" then
            target.armorScenarios = { { armor = 0 }, { armor = 16500 }, { armor = 33000 } }
        end
    end
    return target
end
local function finiteFields(row, fields, prefix)
    if type(row) ~= "table" then return false, prefix .. " is missing" end
    for _, field in ipairs(fields) do
        if row[field] ~= nil and not S.Finite(row[field]) then return false, prefix .. "." .. field .. " is invalid" end
    end
    return true
end
local function validElderDragon(stats)
    local maximum, baseline = stats.elderDragonRecoveryMax, stats.baselineElderDragonRecovery
    return (maximum == nil or (maximum >= 0 and maximum <= 2000))
        and (baseline == nil or (baseline >= 0 and maximum ~= nil and baseline <= maximum))
end
local function validBloodMagic(rule)
    if rule == nil then return true end
    if type(rule) ~= "table" then return false end
    local upgrade = rule.conservation
    if upgrade ~= nil and (type(upgrade) ~= "table" or not S.Finite(upgrade.magicka)
        or upgrade.magicka <= 0 or upgrade.magicka > 5000 or not S.Finite(upgrade.stamina)
        or upgrade.stamina <= 0 or upgrade.stamina > 5000 or not S.Finite(upgrade.magickaBaseline)
        or upgrade.magickaBaseline <= 0 or not S.Finite(upgrade.staminaBaseline) or upgrade.staminaBaseline <= 0) then return false end
    return S.Finite(rule.lineId) and rule.lineId > 0
        and S.Finite(rule.heal) and rule.heal > 0 and rule.heal <= 10000
        and S.Finite(rule.healthBaseline) and rule.healthBaseline > 0
        and S.Finite(rule.bonus) and rule.bonus > 0 and rule.bonus <= 0.2
        and S.Finite(rule.duration) and rule.duration >= 1 and rule.duration <= 30
end
local function validConditionalBonuses(stats)
    if stats.baselineTimedPowerPercent and (not S.Finite(stats.baselineTimedPowerPercent)
        or stats.baselineTimedPowerPercent < 0 or stats.baselineTimedPowerPercent > 1) then return false end
    if not validBloodMagic(stats.bloodMagic) then return false end
    return (stats.fanBurningChance == nil or (stats.fanBurningChance >= 0 and stats.fanBurningChance <= 2))
        and (stats.fanBurningDamage == nil or (stats.fanBurningDamage >= 0 and stats.fanBurningDamage <= 1))
        and (stats.statusDamageBonus == nil or (stats.statusDamageBonus >= 0 and stats.statusDamageBonus <= 1))
        and (stats.maturationDuration == nil or (stats.maturationDuration >= 1 and stats.maturationDuration <= 30))
        and  (stats.baselineMaxHealthBonus == nil or (stats.baselineMaxHealthBonus >= 0 and stats.baselineMaxHealthBonus <= 0.300001))
        and (stats.healingTides == nil or (stats.healingTides >= 0 and stats.healingTides <= 0.1))
        and (stats.passiveBlockBonus == nil or (stats.passiveBlockBonus >= 0 and stats.passiveBlockBonus <= 1))
        and (stats.curativeCurse == nil or (stats.curativeCurse >= 0 and stats.curativeCurse <= 0.3))
        and (stats.mendingMax == nil or (stats.mendingMax >= 0 and stats.mendingMax <= 0.3))
        and (stats.flankingCrit == nil or (stats.flankingCrit >= 0 and stats.flankingCrit <= 0.3))
        and (stats.energized == nil or (stats.energized >= 0 and stats.energized <= 0.3))
        and (stats.glacialChilledChance == nil or (stats.glacialChilledChance >= 0 and stats.glacialChilledChance <= 10))
        and (stats.glacialChilledDamage == nil or (stats.glacialChilledDamage >= 0 and stats.glacialChilledDamage <= 10000))
        and (stats.glacialChilledPowerBaseline == nil or (stats.glacialChilledPowerBaseline > 0 and stats.glacialChilledPowerBaseline <= 1000000))
end
local damageTypes = { physical = true, poison = true, disease = true, bleed = true, fire = true, cold = true, shock = true, magic = true }
local function validDraugrkin(rule)
    return type(rule) == "table" and S.Finite(rule.damage) and rule.damage > 0 and rule.damage <= 1000
        and S.Finite(rule.healing) and rule.healing > 0 and rule.healing <= 0.5
end
local function validTitanborn(rule)
    return type(rule) == "table" and S.Finite(rule.power) and rule.power > 0 and rule.power <= 1000
        and S.Finite(rule.penetration) and rule.penetration > 0 and rule.penetration <= 5000
end
local function validDamageTakenByType(values)
    if values == nil then return true end
    if type(values) ~= "table" then return false end
    for damageType, value in pairs(values) do
        if not damageTypes[damageType] or not S.Finite(value) or value < 0 or value > 1 then return false end
    end
    return true
end
local function validRecovery(values)
    if values == nil then return true end
    if type(values) ~= "table" then return false end
    for pool, value in pairs(values) do
        if (pool ~= "health" and pool ~= "magicka" and pool ~= "stamina") or not S.Finite(value) or value < 0 or value > 1 then return false end
    end
    return true
end
local function validFlatRecovery(values)
    if values == nil then return true end
    if type(values) ~= "table" then return false end
    for pool, value in pairs(values) do
        if (pool ~= "health" and pool ~= "magicka" and pool ~= "stamina") or not S.Finite(value)
            or value < 0 or value > 5000 then return false end
    end
    return true
end
local function validOverload(r)
    return type(r) == "table" and S.Finite(r.light) and r.light > 0 and r.light <= 100000
        and S.Finite(r.heavy) and r.heavy > 0 and r.heavy <= 100000
        and S.Finite(r.restore) and r.restore >= 0 and r.restore <= 10000
        and S.Finite(r.cost) and r.cost > 0 and r.cost <= 1000
end
local function validProjectileRule(r)
    if type(r) ~= "table" or r.hits ~= 3 then return false end
    if r.ultimate ~= nil and (not S.Finite(r.ultimate) or r.ultimate <= 0 or r.ultimate > 10) then return false end
    if r.heroism ~= nil and (not S.Finite(r.heroism) or r.heroism <= 0 or r.heroism > 30) then return false end
    if r.retaliation ~= nil and (type(r.retaliation) ~= "table" or r.retaliation.kind ~= "direct"
        or r.retaliation.damageType ~= "cold" or not S.Finite(r.retaliation.amount) or r.retaliation.amount <= 0) then return false end
    return r.ultimate ~= nil or r.retaliation ~= nil
end
local function validWeaponHeal(r)
    return r == nil or (type(r) == "table" and S.Finite(r.light) and r.light > 0 and r.light <= 100000
        and S.Finite(r.heavy) and r.heavy > 0 and r.heavy <= 100000
        and S.Finite(r.targets) and r.targets >= 1 and r.targets <= 3 and r.targets % 1 == 0)
end
local function validWeaponProc(r)
    return r == nil or (type(r) == "table" and S.Finite(r.probability) and r.probability >= 0 and r.probability <= 1
        and S.Finite(r.amount) and r.amount > 0 and (r.damageType == "physical" or r.damageType == "magic")
        and type(r.elemental) == "boolean" and (r.breach == nil or (S.Finite(r.breach) and r.breach > 0 and r.breach <= 10000)))
end
local function validWeaponCharges(r)
    return r == nil or (type(r) == "table" and S.Finite(r.remaining) and r.remaining >= 0 and r.remaining <= 3
        and S.Finite(r.firstRemaining) and r.firstRemaining >= 0 and r.firstRemaining <= 1
        and r.firstRemaining <= r.remaining and S.Finite(r.first) and r.first > 0
        and S.Finite(r.other) and r.other > 0 and S.Finite(r.armor) and r.armor > 0 and r.armor <= 10000
        and S.Finite(r.armorTime) and r.armorTime > 0 and r.armorTime <= 10)
end
local function validStormRamp(rule)
    return rule == nil or (type(rule) == "table" and S.Finite(rule.step) and rule.step > 0 and rule.step <= 0.1
        and S.Finite(rule.battleStep) and rule.battleStep > 0 and rule.battleStep <= rule.step
        and S.Finite(rule.interval) and rule.interval >= 0.5 and rule.interval <= 5
        and S.Finite(rule.cap) and rule.cap >= 1 and rule.cap <= 10 and rule.cap % 1 == 0)
end
local function validLowHealthHeal(rule)
    if rule == nil then return true end
    if type(rule) ~= "table" or not S.Finite(rule.amount) or rule.amount <= 0
        or not S.Finite(rule.threshold) or rule.threshold <= 0 or rule.threshold > 1
        or rule.healthScale ~= true then return false end
    if rule.healthScaleBaseline ~= nil and (not S.Finite(rule.healthScaleBaseline) or rule.healthScaleBaseline <= 0) then return false end
    if rule.armor ~= nil then
        if not S.Finite(rule.armor) or rule.armor <= 0 or rule.armor > 10000
            or not S.Finite(rule.armorDuration) or rule.armorDuration <= 0 or rule.armorDuration > 15
            or not S.Finite(rule.cooldown) or rule.cooldown < 1 or rule.cooldown > 60 then return false end
    end
    return true
end
local function validReactiveHeal(rule)
    return rule == nil or (type(rule) == "table" and S.Finite(rule.amount) and rule.amount > 0
        and S.Finite(rule.cooldown) and rule.cooldown >= 0.5 and rule.cooldown <= 10
        and (rule.expiry == nil or (S.Finite(rule.expiry) and rule.expiry > 0))
        and (rule.barScaling == nil or type(rule.barScaling) == "boolean"))
end
local function validReactiveEclipse(rule)
    if rule == nil then return true end
    if type(rule) ~= "table" then return false end
    if rule.mode == "heal" then
        return rule.cooldown == 0.5 and S.Finite(rule.heal) and rule.heal > 0 and rule.stages == nil
    end
    if (rule.mode ~= "damage" and rule.mode ~= "control") or rule.cooldown ~= 1
        or type(rule.stages) ~= "table" or #rule.stages ~= (rule.mode == "damage" and 3 or 0) then return false end
    for _, hit in ipairs(rule.stages) do
        if type(hit) ~= "table" or hit.kind ~= "direct" or hit.damageType ~= "magic"
            or not S.Finite(hit.amount) or hit.amount <= 0 then return false end
    end
    return true
end
local function validStoredBurst(component)
    local rule = component.storedBurst
    if rule == nil then return true end
    if component.kind ~= "direct" or type(rule) ~= "table" or not S.Finite(rule.fraction)
        or rule.fraction < 0 or rule.fraction > 1 or not S.Finite(rule.maxBonus)
        or rule.maxBonus < 0 or rule.maxBonus > 5 then return false end
    local heal = rule.heal
    if heal ~= nil and (type(heal) ~= "table" or heal.kind ~= "hot" or type(heal.key) ~= "string"
        or not S.Finite(heal.amount) or heal.amount < 0 or not S.Finite(heal.interval) or heal.interval < 0.1
        or not S.Finite(heal.duration) or heal.duration < heal.interval or heal.duration > 60
        or not S.Finite(heal.groupLimit) or heal.groupLimit < 0 or heal.groupLimit > 12
        or not S.Finite(heal.groupCoverage) or heal.groupCoverage < 0 or heal.groupCoverage > 1
        or not S.Finite(heal.selfCoverage) or heal.selfCoverage < 0 or heal.selfCoverage > 1) then return false end
    return true
end
-- Validate at search entry, once per snapshot rather than once per node.
local function validScaling(component)
    local behavior = component.statBehavior
    if behavior ~= nil and behavior ~= "snapshot" and behavior ~= "dynamic" and behavior ~= "unknown"
        and behavior ~= "offense-snapshot" then return false end
    return component.offenseSnapshot == nil or (CombatCueDamage and CombatCueDamage.ValidOffense(component.offenseSnapshot))
end
local function validTypedResistance(effect, action)
    for _, field in ipairs({ "armorReductionPhysical", "armorReductionSpell" }) do
        local value = effect[field]
        if value ~= nil and (not effect.target or (action and effect.kind ~= "debuff")
            or not S.Finite(value) or value < 0 or value > 10000) then return false end
    end
    for _, field in ipairs({ "armorBonusPhysical", "armorBonusSpell" }) do
        local value = effect[field]
        if value ~= nil and (effect.target or (action and effect.kind ~= "buff")
            or not S.Finite(value) or value < 0 or value > 10000) then return false end
    end
    for _, field in ipairs({ "targetCritChanceReduction", "targetCritDamageReduction" }) do
        local value = effect[field]
        if value ~= nil and (not effect.target or (action and effect.kind ~= "debuff")
            or not S.Finite(value) or value < 0 or value > 0.5) then return false end
    end
    return true
end

function S.ValidateSnapshot(snapshot)
    if type(snapshot) ~= "table" then return false, "snapshot is missing" end
    if snapshot.spellRechargeReduction ~= nil and (not S.Finite(snapshot.spellRechargeReduction)
        or snapshot.spellRechargeReduction <= 0 or snapshot.spellRechargeReduction > 0.1) then
        return false, "invalid Spell Recharge cast reduction"
    end
    if snapshot.inCombat ~= nil and type(snapshot.inCombat) ~= "boolean" then return false, "invalid combat flag" end
    if snapshot.highland ~= nil then
        local h = snapshot.highland
        if type(h) ~= "table" or not S.Finite(h.stacks) or h.stacks < 0 or h.stacks > 3
            or h.stacks % 1 ~= 0 or (h.movingUntil ~= nil and
                (not S.Finite(h.movingUntil) or h.movingUntil < 0 or h.movingUntil > 1)) then
            return false, "invalid Highland Sentinel state"
        end
    end
    if type(snapshot.bar) ~= "number" and type(snapshot.bar) ~= "string" then return false, "active bar is missing" end
    if snapshot.wildfire ~= nil then
        local w = snapshot.wildfire
        local r = type(w) == "table" and w.rule
        if type(r) ~= "table" or not S.Finite(r.amount) or r.amount <= 0 or r.amount > 1000000
            or r.duration ~= 12 or r.cap ~= 12 or r.bonus ~= 0.25 or r.interval ~= 2 then
            return false, "invalid Wildfire state"
        end
    end
    if snapshot.erudite ~= nil then
        local e = snapshot.erudite
        local r = type(e) == "table" and e.rule
        if type(r) ~= "table" or r.duration ~= 4 or r.ultimate ~= 1 or r.cooldown ~= 2
            or not S.Finite(e.readyAt) or e.readyAt < 0 then return false, "invalid Erudite state" end
    end
    if snapshot.cutthroat ~= nil then
        local c = snapshot.cutthroat
        local r = type(c) == "table" and c.rule
        if type(r) ~= "table" or r.dodge ~= 0.3 or r.bonus ~= 0.05 or r.duration ~= 5 or r.monsterDuration ~= 20
            or not S.Finite(c.dodgeUntil) or c.dodgeUntil < 0 then return false, "invalid Cutthroat state" end
    end
    if snapshot.veil ~= nil then
        local v = snapshot.veil
        local r = type(v) == "table" and v.rule
        if type(r) ~= "table" or r.threshold ~= 0.66 or r.duration ~= 10 or r.cooldown ~= 1 or r.bonus ~= 0.5
            or not S.Finite(v.readyAt) or v.readyAt < 0 or type(v.marks) ~= "table" then return false, "invalid Veil state" end
        local count = 0
        for index, expires in pairs(v.marks) do
            count = count + 1
            if not S.Finite(index) or index % 1 ~= 0 or (index ~= -1 and (index < 1 or index > 12))
                or not S.Finite(expires) or expires < 0 or count > 13 then return false, "invalid Veil mark" end
        end
    end
    if snapshot.malevolent ~= nil then
        local m = snapshot.malevolent
        local r = type(m) == "table" and m.rule
        if type(r) ~= "table" or r.duration ~= 6 or r.cooldown ~= 2 or m.ultimate ~= 5
            or not S.Finite(m.readyAt) or m.readyAt < 0 or not S.Finite(m.markUntil) or m.markUntil < 0
            or (m.glean ~= nil and (not S.Finite(m.glean) or m.glean < 1 or m.glean > 50)) then
            return false, "invalid Malevolent state"
        end
    end
    if snapshot.steadfast ~= nil then
        local f = snapshot.steadfast
        if type(f) ~= "table" or type(f.rule) ~= "table" or f.rule.block ~= 0.2
            or (f.ground ~= nil and (type(f.ground) ~= "table" or (f.ground.linger ~= 2 and f.ground.linger ~= 4)
                or f.ground.healing ~= 0.08 or f.ground.block ~= 0.1)) then return false, "invalid Steadfast state" end
    end
    if snapshot.mend ~= nil then
        local m = snapshot.mend
        if type(m) ~= "table" or not CombatCueMend or not CombatCueMend.Valid(m.rule)
            or not S.Finite(m.id) or m.id <= 0 or CombatCuePatch51.Family(m.id) ~= "mend-wounds" then
            return false, "invalid Mend state"
        end
    end
    if snapshot.frenzy ~= nil then
        local f = snapshot.frenzy
        if type(f) ~= "table" or not CombatCueFrenzy or not CombatCueFrenzy.Valid(f.rule)
            or not S.Finite(f.id) or f.id <= 0 or not S.Finite(f.stacks) or f.stacks < 1
            or f.stacks > f.rule.cap or f.stacks % 1 ~= 0 or not S.Finite(f.spent) or f.spent < 0 then
            return false, "invalid Frenzy state"
        end
    end
    if snapshot.rewindHistory ~= nil and not S.ValidResourceHistory(snapshot.rewindHistory) then
        return false, "invalid resource history"
    end
    if snapshot.statsByBar ~= nil and type(snapshot.statsByBar) ~= "table" then return false, "bar stats are invalid" end
    if snapshot.resurrectionHealthBonus ~= nil and (not S.Finite(snapshot.resurrectionHealthBonus)
        or snapshot.resurrectionHealthBonus < 0 or snapshot.resurrectionHealthBonus > 1) then
        return false, "invalid resurrection health bonus"
    end
    if snapshot.resurrectionTargets ~= nil and (not S.Finite(snapshot.resurrectionTargets)
        or snapshot.resurrectionTargets < 0 or snapshot.resurrectionTargets > 3 or snapshot.resurrectionTargets % 1 ~= 0
        or not snapshot.groupDeadCount or snapshot.resurrectionTargets > snapshot.groupDeadCount) then
        return false, "invalid resurrection targets"
    end
    if snapshot.groupDeadCount ~= nil and (not S.Finite(snapshot.groupDeadCount) or snapshot.groupDeadCount < 0 or snapshot.groupDeadCount % 1 ~= 0 or snapshot.groupDeadCount > (snapshot.groupAllyCount or 0)) then return false, "invalid group dead count" end
    if snapshot.groupAllyCount ~= nil and (not S.Finite(snapshot.groupAllyCount) or snapshot.groupAllyCount < 0
        or snapshot.groupAllyCount > 11 or snapshot.groupAllyCount % 1 ~= 0) then return false, "invalid group ally count" end
    if snapshot.guardPlan ~= nil and (not CombatCuePatch51 or not CombatCuePatch51.ValidGuardPlan(snapshot.guardPlan)) then
        return false, "invalid guard plan"
    end
    if snapshot.guardBond ~= nil then
        local bond = snapshot.guardBond
        if type(bond) ~= "table" or not CombatCuePatch51.ValidGuardPlan(bond)
            or bond.fraction ~= 0.3 or CombatCuePatch51.Family(bond.id) ~= "guard-bond"
            or bond.buff ~= CombatCuePatch51.GuardBuff(bond.id) then return false, "invalid guard bond" end
    end
    if snapshot.manualBash ~= nil then
        local plan = snapshot.manualBash
        if type(plan) ~= "table" or not S.Finite(plan.perMinute) or plan.perMinute <= 0 or plan.perMinute > 60
            or not S.Finite(plan.cost) or plan.cost <= 0 or plan.cost > 10000 then return false, "invalid manual bash plan" end
    end
    if snapshot.blockProfile ~= nil then
        local profile = snapshot.blockProfile
        if type(profile) ~= "table" or not S.Finite(profile.blockableFraction) or profile.blockableFraction < 0
            or profile.blockableFraction > 1 or not S.Finite(profile.baseMitigation)
            or profile.baseMitigation < 0 or profile.baseMitigation > 0.9 then return false, "invalid block profile" end
    end
    if snapshot.manualSprint ~= nil then
        local plan = snapshot.manualSprint
        if type(plan) ~= "table" or not S.Finite(plan.untilTime) or plan.untilTime < 0 or plan.untilTime > 15
            or not S.Finite(plan.rate) or plan.rate <= 0 or plan.rate > 100000 or type(plan.byBar) ~= "table" then
            return false, "invalid manual sprint plan"
        end
        for _, row in pairs(plan.byBar) do
            if type(row) ~= "table" or not S.Finite(row.movementMultiplier)
                or row.movementMultiplier < 0 or row.movementMultiplier > 1 then return false, "invalid sprint cost" end
        end
    end
    if snapshot.manualBlock ~= nil then
        local plan = snapshot.manualBlock
        if type(plan) ~= "table" or not S.Finite(plan.untilTime) or plan.untilTime < 0 or plan.untilTime > 15
            or not S.Finite(plan.rate) or plan.rate < 0 or plan.rate > 4 or type(plan.byBar) ~= "table" then
            return false, "invalid manual block plan"
        end
        if (plan.blockableFraction ~= nil and (not S.Finite(plan.blockableFraction) or plan.blockableFraction < 0 or plan.blockableFraction > 1))
            or (plan.baseMitigation ~= nil and (not S.Finite(plan.baseMitigation) or plan.baseMitigation < 0 or plan.baseMitigation > 0.9)) then
            return false, "invalid block mitigation assumption"
        end
        for _, row in pairs(plan.byBar) do
            if type(row) ~= "table" or (row.pool ~= "magicka" and row.pool ~= "stamina")
                or not S.Finite(row.block) or row.block < 0 or row.block > 100000 then
                return false, "invalid manual block cost"
            end
        end
    end
    if type(snapshot.bar) == "number" and not S.Finite(snapshot.bar) then return false, "active bar is invalid" end
    local statFields = { "weaponDamage", "spellDamage", "maxHealth", "maxMagicka", "maxStamina", "physicalPen",
        "spellPen", "physicalCrit", "spellCrit", "critMultiplier", "statusChanceBonus", "statusDamageBonus", "bloodthirsty",
        "bloodthirstyThreshold", "livePowerBaseline", "liveWeaponPowerBaseline", "baselinePowerBonus", "baselinePowerMultiplier", "baselineNamedPowerPercent", "baselineOtherPowerPercent", "baselineTimedPowerPercent", "baselinePenetrationBonus",
        "baselineCritBonus", "baselineCritChanceBonus", "baselineCritResistanceBonus", "baselineMaxResourceBonus", "baselineMaxMagickaBonus", "baselineMaxStaminaBonus", "baselineHealthPercent", "baselineMagickaPercent", "baselineStaminaPercent",
        "baselineOtherHealthRecoveryPercent", "baselineOtherMagickaRecoveryPercent", "baselineOtherStaminaRecoveryPercent",
        "critRatingScale", "balancedWarriorArmorScale", "baselineArmorBonus", "baselineTakenMultiplier", "baselineMonsterTakenMultiplier", "armor", "armorPhysical", "armorSpell", "critResistance", "healingDoneRatio", "decisiveChance", "stormVoicePerUltimate",
        "elderDragonRecoveryMax", "baselineElderDragonRecovery", "fanBurningChance", "fanBurningDamage", "mendingMax", "curativeCurse", "passiveBlockBonus", "healingTides", "maturationDuration", "baselineMaxHealthBonus", "flankingCrit", "energized",
        "glacialChilledChance", "glacialChilledDamage", "glacialChilledPowerBaseline",
        "healthRecovery", "magickaRecovery", "staminaRecovery", "setHealingReceived", "critCap", "masteryCritPvpAdjustment", "armorHealingReceived",
        "runicCruxMitigation", "undeathMax", "undeathBaseline", "rapidRot", "dismemberPen", "dismemberBaseline", "frostDamageBonus" }
    local ok, why = finiteFields(snapshot.stats, statFields, "stats")
    if not ok then return false, why end
    if not validElderDragon(snapshot.stats) then return false, "invalid Elder Dragon recovery" end
    if not validConditionalBonuses(snapshot.stats) then return false, "invalid conditional bonus" end
    if snapshot.stats.stormVoicePerUltimate and (snapshot.stats.stormVoicePerUltimate < 0
        or snapshot.stats.stormVoicePerUltimate > 200) then return false, "invalid Storm Voice return" end
    if snapshot.stats.baselineNamedPowerPercent and (snapshot.stats.baselineNamedPowerPercent < 0
        or snapshot.stats.baselineNamedPowerPercent > 0.300001) then return false, "invalid named power baseline" end
    if snapshot.stats.baselineTimedPowerPercent and (snapshot.stats.baselineTimedPowerPercent < 0
        or snapshot.stats.baselineTimedPowerPercent > 1) then return false, "invalid timed power baseline" end
    if snapshot.stats.baselineOtherPowerPercent and (snapshot.stats.baselineOtherPowerPercent < 0
        or snapshot.stats.baselineOtherPowerPercent > 3) then return false, "invalid other power baseline" end
    if not validRecovery(snapshot.stats.baselineResourceRecovery) then return false, "invalid recovery baseline" end
    if not validFlatRecovery(snapshot.stats.baselineFlatRecovery) then return false, "invalid flat recovery baseline" end
    ok, why = finiteFields(snapshot.target, { "health", "maxHealth", "armor", "armorPhysical", "armorSpell", "lifetime", "lifetimeUncertainty", "externalRate", "externalRateUncertainty", "critResistance", "distanceMeters", "shieldEvidenceFor", "bastionShieldChance" }, "target")
    if not ok then return false, why end
    if (snapshot.target.shieldEvidenceFor or 0) < 0 or (snapshot.target.shieldEvidenceFor or 0) > 1
        or (snapshot.target.bastionShieldChance or 0) < 0 or (snapshot.target.bastionShieldChance or 0) > 0.5 then
        return false, "invalid target shield evidence"
    end
    if snapshot.target.distanceMeters and (snapshot.target.distanceMeters < 0 or snapshot.target.distanceMeters > 2000000) then
        return false, "invalid target distance"
    end
    if snapshot.target.lifetimeUncertainty and (snapshot.target.lifetimeUncertainty < 0 or snapshot.target.lifetimeUncertainty > 1.5) then
        return false, "invalid target lifetime uncertainty"
    end
    if snapshot.target.externalRateUncertainty and (snapshot.target.externalRateUncertainty < 0 or snapshot.target.externalRateUncertainty > 1.5) then
        return false, "invalid target external rate uncertainty"
    end
    if (snapshot.target.controlImmune ~= nil and type(snapshot.target.controlImmune) ~= "boolean")
        or (snapshot.target.controlFacing ~= nil and type(snapshot.target.controlFacing) ~= "boolean") then
        return false, "invalid target control assumptions"
    end
    if snapshot.target.structure ~= nil and type(snapshot.target.structure) ~= "boolean" then return false, "invalid structure assumption" end
    if snapshot.target.noTarget ~= nil and (snapshot.target.noTarget ~= true or snapshot.target.kind ~= "none") then
        return false, "invalid no-target state"
    end
    if snapshot.target.health and (snapshot.target.health < 0 or snapshot.target.health > 1) then
        return false, "target.health is outside 0–1"
    end
    for _, field in ipairs({ "armorPhysical", "armorSpell" }) do
        local value = snapshot.target[field]
        if value ~= nil and (value < 0 or value > 100000) then return false, "invalid typed target armor" end
    end
    if snapshot.target.armorScenarios ~= nil then
        if type(snapshot.target.armorScenarios) ~= "table" then return false, "armor scenarios are invalid" end
        for _, scenario in ipairs(snapshot.target.armorScenarios) do
            ok, why = finiteFields(scenario, { "armor", "weight" }, "armor scenario")
            if not ok then return false, why end
        end
    end
    if snapshot.areaTargets ~= nil then
        if type(snapshot.areaTargets) ~= "table" then return false, "invalid area targets" end
        for _, rows in pairs(snapshot.areaTargets) do
            if type(rows) ~= "table" or #rows > 7 then return false, "invalid area target list" end
            local seen = {}
            for _, row in ipairs(rows) do
                ok, why = finiteFields(row, { "id", "health", "maxHealth", "externalRate", "armor", "armorPhysical", "armorSpell", "critResistance" }, "area target")
                if not ok then return false, why end
                if (row.armorPhysical and (row.armorPhysical < 0 or row.armorPhysical > 100000))
                    or (row.armorSpell and (row.armorSpell < 0 or row.armorSpell > 100000)) then
                    return false, "invalid typed area armor"
                end
                if not row.id or row.id <= 0 or seen[row.id] or not row.health or row.health < 0 or row.health > 1
                    or not row.maxHealth or row.maxHealth <= 0 or (row.externalRate or 0) < 0 then
                    return false, "invalid area target bounds"
                end
                if row.debuffs ~= nil then
                    if type(row.debuffs) ~= "table" then return false, "invalid area debuffs" end
                    local count = 0
                    for name, duration in pairs(row.debuffs) do
                        count = count + 1
                        if count > 10 or type(name) ~= "string" or not S.Finite(duration) or duration <= 0 or duration > 60
                            or not CombatCueEffects.NamedDebuff(name, duration) then return false, "invalid area debuff" end
                    end
                end
                seen[row.id] = true
            end
        end
    end
    if snapshot.corpseExpiries ~= nil then
        if type(snapshot.corpseExpiries) ~= "table" or #snapshot.corpseExpiries > 8 then return false, "invalid corpses" end
        local previous = 0
        for _, expires in ipairs(snapshot.corpseExpiries) do
            if not S.Finite(expires) or expires < previous or expires > 60 then return false, "invalid corpse expiry" end
            previous = expires
        end
    end
    if snapshot.graveLordUntil ~= nil and (not S.Finite(snapshot.graveLordUntil) or snapshot.graveLordUntil < 0
        or snapshot.graveLordUntil > 60) then return false, "invalid Grave Lord duration" end
    if snapshot.selfCorpse ~= nil then
        ok, why = finiteFields(snapshot.selfCorpse, { "expires", "readyAt", "cooldown" }, "self corpse")
        if not ok or not snapshot.selfCorpse.expires or not snapshot.selfCorpse.readyAt or not snapshot.selfCorpse.cooldown
            or snapshot.selfCorpse.cooldown < 1 or snapshot.selfCorpse.cooldown > 60 then return false, "invalid self corpse" end
    end
    if type(snapshot.pools) ~= "table" then return false, "pools are missing" end
    if snapshot.groupPools ~= nil then
        if type(snapshot.groupPools) ~= "table" or #snapshot.groupPools > 12 then return false, "invalid group pools" end
        for _, ally in ipairs(snapshot.groupPools) do
            if type(ally) ~= "table" or not S.Finite(ally.current) or not S.Finite(ally.max)
                or ally.max <= 0 or ally.current < 0 or ally.current > ally.max
                or (ally.damageRate ~= nil and (not S.Finite(ally.damageRate) or ally.damageRate < 0
                    or ally.damageRate > ally.max * 0.5))
                or (ally.observedHealRate ~= nil and (not S.Finite(ally.observedHealRate)
                    or ally.observedHealRate < 0 or ally.observedHealRate > ally.max * 0.5))
                or (ally.distanceMeters ~= nil and (not S.Finite(ally.distanceMeters)
                    or ally.distanceMeters < 0 or ally.distanceMeters > 2000000))
                or (ally.roaringReadyAt ~= nil and (not S.Finite(ally.roaringReadyAt)
                    or ally.roaringReadyAt < 0 or ally.roaringReadyAt > 300)) then return false, "invalid group Health" end
        end
    end
    for name, pool in pairs(snapshot.pools) do
        ok, why = finiteFields(pool, { "current", "max", "regen" }, "pool " .. tostring(name))
        if not ok then return false, why end
        if not pool.current or not pool.max or pool.current < 0 or pool.max < 0 or pool.current > pool.max then
            return false, "pool " .. tostring(name) .. " has invalid bounds"
        end
        if pool.tickIn ~= nil and (not S.Finite(pool.tickIn) or pool.tickIn <= 0 or pool.tickIn > 2) then
            return false, "pool " .. tostring(name) .. " has invalid recovery phase"
        end
    end
    for bar, stats in pairs(snapshot.statsByBar or {}) do
        ok, why = finiteFields(stats, statFields, "bar " .. tostring(bar))
        if not ok then return false, why end
        if not validElderDragon(stats) then return false, "invalid Elder Dragon recovery" end
        if not validConditionalBonuses(stats) then return false, "invalid conditional bonus" end
        if stats.stormVoicePerUltimate and (stats.stormVoicePerUltimate < 0 or stats.stormVoicePerUltimate > 200) then
            return false, "invalid Storm Voice return"
        end
        if not validRecovery(stats.baselineResourceRecovery) then return false, "invalid recovery baseline" end
        if not validFlatRecovery(stats.baselineFlatRecovery) then return false, "invalid flat recovery baseline" end
    end
    if snapshot.incoming ~= nil then
        ok, why = finiteFields(snapshot.incoming, { "rate", "armor", "critResistance", "criticalFraction", "monsterFraction", "directRate", "directTargetRate", "directTargetFraction",
            "forecastDecay", "forecastFloor", "forecastAge", "targetFraction", "statusCount", "targetMaimBaseline", "runicCruxBaseline", "areaFraction", "areaTakenBaseline", "projectileFraction", "projectileTakenBaseline",
            "enemyScalingPower", "targetPowerReductionBaseline", "hitRate", "siegeFraction", "siegeBaseline", "periodicFraction", "disdainBaseline", "daedricBaseline" }, "incoming")
        if not ok then return false, why end
        if snapshot.incoming.hitAmounts ~= nil then
            if type(snapshot.incoming.hitAmounts) ~= "table" or #snapshot.incoming.hitAmounts > 64 then
                return false, "invalid incoming hit samples"
            end
            for _, amount in ipairs(snapshot.incoming.hitAmounts) do
                if not S.Finite(amount) or amount <= 0 then return false, "invalid incoming hit amount" end
            end
        end
        if (snapshot.incoming.hitRate or 0) < 0 or (snapshot.incoming.hitRate or 0) > 32 then return false, "invalid incoming hit rate" end
        if (snapshot.incoming.rate or 0) < 0 or (snapshot.incoming.directRate or 0) < 0
            or (snapshot.incoming.directTargetRate or 0) < 0
            or (snapshot.incoming.directTargetRate or 0) > (snapshot.incoming.directRate or 0) + 0.00001
            or (snapshot.incoming.directTargetFraction or 0) < 0 or (snapshot.incoming.directTargetFraction or 0) > 1
            or (snapshot.incoming.criticalFraction or 0) < 0
            or (snapshot.incoming.criticalFraction or 0) > 1 or (snapshot.incoming.monsterFraction or 0) < 0
            or (snapshot.incoming.monsterFraction or 0) > 1 or (snapshot.incoming.forecastAge or 0) < 0
            or (snapshot.incoming.areaFraction or 0) < 0 or (snapshot.incoming.areaFraction or 0) > 1
            or (snapshot.incoming.projectileFraction or 0) < 0 or (snapshot.incoming.projectileFraction or 0) > 1
            or (snapshot.incoming.daedricBaseline or 0) < 0 or (snapshot.incoming.daedricBaseline or 0) > 0.05
            or (snapshot.incoming.periodicFraction or 0) < 0 or (snapshot.incoming.periodicFraction or 0) > 1
            or (snapshot.incoming.disdainBaseline or 0) < 0 or (snapshot.incoming.disdainBaseline or 0) > 0.15
            or (snapshot.incoming.siegeFraction or 0) < 0 or (snapshot.incoming.siegeFraction or 0) > 1
            or (snapshot.incoming.siegeBaseline or 0) < 0 or (snapshot.incoming.siegeBaseline or 0) > 0.5
            or (snapshot.incoming.projectileTakenBaseline or 1) < 0.1 or (snapshot.incoming.projectileTakenBaseline or 1) > 1
            or (snapshot.incoming.areaTakenBaseline or 1) < 0.1 or (snapshot.incoming.areaTakenBaseline or 1) > 1
            or (snapshot.incoming.targetFraction or 0) < 0 or (snapshot.incoming.targetFraction or 0) > 1
            or (snapshot.incoming.runicCruxBaseline or 0) < 0 or (snapshot.incoming.runicCruxBaseline or 0) > 0.3
            or (snapshot.incoming.targetMaimBaseline or 0) < 0 or (snapshot.incoming.targetMaimBaseline or 0) > 0.15
            or (snapshot.incoming.enemyScalingPower or 10000) < 1000 or (snapshot.incoming.enemyScalingPower or 10000) > 100000
            or (snapshot.incoming.targetPowerReductionBaseline or 0) < 0 or (snapshot.incoming.targetPowerReductionBaseline or 0) > 2000
            or (snapshot.incoming.statusCount or 0) < 0 or (snapshot.incoming.statusCount or 0) > 8
            or (snapshot.incoming.forecastDecay or 0) < 0 or (snapshot.incoming.forecastFloor or 0) < 0
            or (snapshot.incoming.forecastFloor or 0) > 1 then return false, "incoming bounds are invalid" end
    end
    if snapshot.heatCharge ~= nil then
        local h = snapshot.heatCharge
        if type(h) ~= "table" or not S.Finite(h.readyAt) or h.readyAt < 0
            or (h.untilTime ~= nil and (not S.Finite(h.untilTime) or h.untilTime < 0)) then return false, "invalid heat charge" end
    end
    if snapshot.overload ~= nil and not validOverload(snapshot.overload) then return false, "invalid active overload" end
    if snapshot.scion ~= nil then
        local form = snapshot.scion
        if type(form) ~= "table" or form.bonus ~= 10000 or form.leech ~= 0.15
            or not S.Finite(form.expires) or form.expires < 0 or snapshot.goliath then
            return false, "invalid active Scion"
        end
    end
    if snapshot.goliath ~= nil then
        local g = snapshot.goliath
        if type(g) ~= "table" or not S.Finite(g.bonus) or g.bonus <= 0 or g.bonus > 200000
            or not S.Finite(g.restore) or g.restore < 0 or g.restore > g.bonus
            or not S.Finite(g.expires) or g.expires < 0 or not S.Finite(g.light) or g.light <= 0
            or not S.Finite(g.heavy) or g.heavy <= g.light or not S.Finite(g.baseline) or g.baseline <= 0
            or (g.bash ~= nil and (not S.Finite(g.bash) or g.bash <= 0 or g.bash > 100000)) then
            return false, "invalid active transformation"
        end
    end
    for _, field in ipairs({ "effects", "pending", "stacks", "cooldowns", "procs", "cleanseEffects", "negativeEffects", "shields" }) do
        if snapshot[field] ~= nil and type(snapshot[field]) ~= "table" then return false, "invalid " .. field end
    end
    local shieldCount = 0
    for key, shield in pairs(snapshot.shields or {}) do
        shieldCount = shieldCount + 1
        ok, why = finiteFields(shield, { "amount", "expires", "absorbed", "absorbExplosion", "absorbExplosionDuration", "absorbFraction", "nextRetaliation", "projectileFraction", "nextProjectileAt", "projectileHits", "projectileCredited", "reflectDirect", "reflectedPending" }, "shield")
        if type(key) ~= "string" or not ok or shieldCount > 64 then return false, why or "invalid shield" end
        if not shield.amount or shield.amount < 0 or not shield.expires or shield.expires < 0
            or (shield.absorbed or 0) < 0 or (shield.absorbExplosion and (shield.absorbExplosion <= 0 or shield.absorbExplosion > 1))
            or (shield.nextRetaliation or 0) < 0 then return false, "invalid shield bounds" end
        if shield.projectileRule and (not validProjectileRule(shield.projectileRule)
            or not S.Finite(shield.projectileFraction) or shield.projectileFraction < 0 or shield.projectileFraction > 1
            or not S.Finite(shield.projectileHits) or shield.projectileHits < 0 or shield.projectileHits > 3
            or shield.projectileHits % 1 ~= 0 or (shield.projectileCredited or 0) < 0
            or (shield.nextProjectileAt and shield.nextProjectileAt < 0)) then return false, "invalid projectile shield state" end
        if shield.absorbFraction and (shield.absorbFraction <= 0 or shield.absorbFraction > 1) then return false, "invalid shield absorption" end
        if shield.reflectDirect and (key ~= "skill:bone-shield:ward" or
            (shield.reflectDirect ~= 0.85 and shield.reflectDirect ~= 0.9 and shield.reflectDirect ~= 0.95 and shield.reflectDirect ~= 1))
            or (shield.reflectedPending or 0) < 0 then return false, "invalid reflected shield damage" end
        if shield.absorbExplosionDuration and (shield.absorbExplosionDuration < 1 or shield.absorbExplosionDuration > 30
            or shield.absorbExplosionDuration % 1 ~= 0 or not shield.absorbExplosion) then return false, "invalid shield release duration" end
        if shield.endHeal and (type(shield.endHeal) ~= "table" or shield.endHeal.kind ~= "heal" or not S.Finite(shield.endHeal.amount) or shield.endHeal.amount <= 0) then return false, "invalid shield end heal" end
        if shield.endResource and (type(shield.endResource) ~= "table" or shield.endResource.kind ~= "resource"
            or (shield.endResource.pool ~= "magicka" and shield.endResource.pool ~= "stamina")
            or not S.Finite(shield.endResource.amount) or shield.endResource.amount <= 0) then return false, "invalid shield end resource" end
        if shield.nextHitReduction and (not S.Finite(shield.nextHitReduction) or shield.nextHitReduction <= 0 or shield.nextHitReduction > 1) then return false, "invalid shield hit reduction" end
        if shield.nextHitAt and (not S.Finite(shield.nextHitAt) or shield.nextHitAt < 0) then return false, "invalid shield hit time" end
        if shield.wardRetaliation then
            local r = shield.wardRetaliation
            if type(r) ~= "table" or r.kind ~= "direct" or r.damageType ~= "magic" or not S.Finite(r.amount) or r.amount < 0
                or (r.armorScaleBaseline ~= nil and (not S.Finite(r.armorScaleBaseline) or r.armorScaleBaseline <= 0)) then
                return false, "invalid shield retaliation"
            end
        end
    end
    for key, proc in pairs(snapshot.procs or {}) do
        if type(key) ~= "string" then return false, "invalid proc key" end
        ok, why = S.ValidateProc(proc)
        if not ok then return false, "proc " .. tostring(key) .. ": " .. why end
    end
    local negativeCount = 0
    for name, effect in pairs(snapshot.negativeEffects or {}) do
        negativeCount = negativeCount + 1
        ok, why = finiteFields(effect, { "expires" }, "negative effect")
        if negativeCount > 128 or type(name) ~= "string" or #name > 128 or not ok or not effect.expires
            or effect.expires < 0 then return false, why or "invalid negative effect" end
    end
    for name, effect in pairs(snapshot.cleanseEffects or {}) do
        ok, why = finiteFields(effect, { "expires", "priority" }, "cleanse effect")
        if type(name) ~= "string" or not ok or not effect.expires or not effect.priority then
            return false, why or "invalid cleanse effect"
        end
    end
    for key, effect in pairs(snapshot.effects or {}) do
        if effect.contingency ~= nil then
            local rule = effect.contingency
            if key ~= "skill:ulfsild:armed" or type(rule) ~= "table" or not S.Finite(rule.sourceId)
                or not CombatCueDefinitions or not CombatCueDefinitions.IsContingency(rule.sourceId)
                or type(rule.effects) ~= "table" or #rule.effects == 0
                or not S.ValidateAction({ key = "contingency-payload", bar = 1, effects = rule.effects }) then
                return false, "invalid active contingency"
            end
        end
        if effect.component and (type(effect.component) ~= "table" or not validScaling(effect.component)) then
            return false, "invalid active effect scaling"
        end
        if not validTypedResistance(effect, false) then return false, "invalid typed resistance reduction" end
        if effect.successionTrials ~= nil then
            if type(effect.successionTrials) ~= "table" or #effect.successionTrials > 42
                or (effect.successionElement ~= "fire" and effect.successionElement ~= "shock" and effect.successionElement ~= "cold")
                or key ~= "set:elemental-succession:" .. tostring(effect.successionElement)
                or not S.Finite(effect.successionPower) or effect.successionPower <= 0 or effect.successionPower > 2000 then
                return false, "invalid Elemental Succession effect"
            end
            local mass, previous = 0, 0
            for _, trial in ipairs(effect.successionTrials) do
                if type(trial) ~= "table" or not S.Finite(trial.expires) or trial.expires < previous
                    or not S.Finite(trial.chance) or trial.chance <= 0 or trial.chance > 1 then return false, "invalid succession trial" end
                mass, previous = mass + trial.chance, trial.expires
            end
            if mass > 1.000001 or previous ~= effect.expires then return false, "invalid succession probability" end
        end
        if effect.breachTrials ~= nil then
            if type(effect.breachTrials) ~= "table" or #effect.breachTrials > 32
                or not S.Finite(effect.breachDuration) or effect.breachDuration ~= 4
                or effect.trackName ~= "major breach" or effect.armorReduction ~= 5948 then
                return false, "invalid breach trials"
            end
            for _, trial in ipairs(effect.breachTrials) do
                if type(trial) ~= "table" or not S.Finite(trial.at) or not S.Finite(trial.chance)
                    or trial.chance < 0 or trial.chance > 1 then return false, "invalid breach trial" end
            end
        end
        if effect.draugrkinRule ~= nil and (not validDraugrkin(effect.draugrkinRule)
            or type(effect.activeBars) ~= "table") then return false, "invalid Draugrkin effect" end
        if effect.titanbornRule ~= nil and (not validTitanborn(effect.titanbornRule)
            or type(effect.inCombat) ~= "boolean" or type(effect.activeBars) ~= "table") then
            return false, "invalid Titanborn effect"
        end
        if effect.heatShock ~= nil then
            local h = effect.heatShock
            if type(h) ~= "table" or not S.Finite(h.flat) or h.flat <= 0 or h.flat > 1000
                or type(h.stacks) ~= "table" or #h.stacks > 3 then return false, "invalid heat stacks" end
            for _, expires in ipairs(h.stacks) do if not S.Finite(expires) or expires < 0 then return false, "invalid heat expiration" end end
        end
        if not validWeaponHeal(effect.weaponHeal) then return false, "invalid weapon healing" end
        if not validWeaponCharges(effect.weaponCharges) then return false, "invalid weapon charges" end
        if not validWeaponProc(effect.weaponProc) then return false, "invalid weapon proc" end
        if not validStormRamp(effect.stormRamp) or (effect.stormRamp and effect.appliedAt ~= nil and not S.Finite(effect.appliedAt)) then
            return false, "invalid storm ramp"
        end
        if not validReactiveHeal(effect.reactiveHeal) then return false, "invalid reactive healing" end
        if not validLowHealthHeal(effect.lowHealthHeal) then return false, "invalid conditional heal" end
        if not validReactiveEclipse(effect.reactiveEclipse)
            or (effect.eclipseStage ~= nil and (not S.Finite(effect.eclipseStage) or effect.eclipseStage % 1 ~= 0 or effect.eclipseStage < 0))
            or (effect.nextEclipseAt ~= nil and not S.Finite(effect.nextEclipseAt)) then return false, "invalid reactive eclipse" end
        ok, why = finiteFields(effect, { "expires", "nextTick", "interval", "multiplier", "tickCount", "lastDamageTick",
            "damageMultiplier", "directDamageBonus", "areaTakenMultiplier", "projectileTakenMultiplier", "healingMultiplier", "healingDoneBonus", "armorReduction", "powerMultiplier", "armorBonus", "penetrationBonus", "classDamageBonus",
            "damageTakenMultiplier", "blockBonus", "blockCostReduction", "petDamageMultiplier", "tormentorMultiplier", "critBonus", "powerBonus", "utilityPerSecond",
            "shieldMultiplier", "costReduction", "monsterDamageBonus", "monsterTakenMultiplier", "siegeReduction", "targetCritBonus",
            "receivedBonus", "critChanceBonus", "targetMaim", "targetPowerReduction", "targetPowerBonus", "incomingHitCap", "flatMonsterDamage", "heavyFlatBonus", "heavyMonsterFlatBonus", "monsterWeaponFlatBonus", "necromancerOrDotBonus", "acuityCrit", "maxResourceBonus", "maxHealthBonus", "maxMagickaBonus", "maxStaminaBonus", "timedPowerPercent", "fightersStaminaBonus", "weaponAttackBonus", "directPenetrationBonus", "disdainHarm", "daedricProtection", "nothingWastedBonus", "templarFlatDamage" }, "active effect")
        if not ok then return false, why end
        if (effect.daedricProtection or 0) < 0 or (effect.daedricProtection or 0) > 0.05 then return false, "invalid Daedric Protection" end
        if (effect.disdainHarm or 0) < 0 or (effect.disdainHarm or 0) > 0.15 then return false, "invalid Disdain Harm" end
        if effect.siegeReduction ~= nil and (effect.siegeReduction ~= 0.5 or key ~= "skill:siege-shield:field") then
            return false, "invalid active siege reduction"
        end
        if effect.onTargetHitBuff ~= nil then
            local r = effect.onTargetHitBuff
            if not effect.target or type(r) ~= "table" or r.name ~= "minor expedition" or r.duration ~= 4 then
                return false, "invalid active target-hit buff"
            end
        end
        if effect.targetPowerBonus and (not effect.target or effect.targetPowerBonus < 0 or effect.targetPowerBonus > 2000) then
            return false, "invalid active target power bonus"
        end
        if effect.nothingWastedBonus ~= nil and (key ~= "passive:nothing-wasted" or effect.nothingWastedBonus < 0
            or effect.nothingWastedBonus > 0.200001) then return false, "invalid Nothing Wasted bonus" end
        if effect.timedPowerPercent and (effect.timedPowerPercent < 0 or effect.timedPowerPercent > 1) then return false, "invalid timed power" end
        if effect.directPenetrationBonus and (effect.directPenetrationBonus < 0 or effect.directPenetrationBonus > 100000)
            then return false, "invalid direct penetration" end
        if effect.onslaughtCrit ~= nil and effect.onslaughtCrit ~= true then return false, "invalid Onslaught critical flag" end
        if effect.mistProjectiles ~= nil and (key ~= "skill:mist:guard" or not S.Finite(effect.mistProjectiles)
            or effect.mistProjectiles < 0 or effect.mistProjectiles > 3) then return false, "invalid Mist Form guard" end
        if effect.projectileTakenMultiplier and (effect.projectileTakenMultiplier < 0.1 or effect.projectileTakenMultiplier > 1) then return false, "invalid projectile mitigation" end
        if effect.seaSerpentRule and (type(effect.seaSerpentRule) ~= "table" or not S.Finite(effect.seaSerpentRule.reduction) or effect.seaSerpentRule.reduction ~= 0.4 or effect.seaSerpentRule.duration ~= 10) then return false, "invalid sea serpent rule" end
        if effect.nextSeaHit and not S.Finite(effect.nextSeaHit) then return false, "invalid sea serpent hit time" end
        if effect.tormentorMultiplier and (effect.tormentorMultiplier < 1 or effect.tormentorMultiplier > 1.6) then
            return false, "invalid tormentor multiplier"
        end
        if effect.heavyMonsterFlatBonus and (effect.heavyMonsterFlatBonus < 0 or effect.heavyMonsterFlatBonus > 5000) then return false, "invalid monster heavy bonus" end
        if effect.monsterWeaponFlatBonus and (effect.monsterWeaponFlatBonus < 0 or effect.monsterWeaponFlatBonus > 5000) then return false, "invalid monster weapon bonus" end
        if effect.heavyFlatBonus and (effect.heavyFlatBonus < 0 or effect.heavyFlatBonus > 50000) then return false, "invalid heavy attack bonus" end
        if effect.templarFlatDamage and (effect.templarFlatDamage < 0 or effect.templarFlatDamage > 10000) then
            return false, "invalid Templar flat damage"
        end
        if effect.flatMonsterDamage and (effect.flatMonsterDamage < 0 or effect.flatMonsterDamage > 1000) then
            return false, "invalid flat monster damage"
        end
        if effect.necromancerOrDotBonus and (effect.necromancerOrDotBonus < 0 or effect.necromancerOrDotBonus > 0.5) then
            return false, "invalid sacrifice bonus"
        end
        if effect.acuityBranches ~= nil then
            local branches, total = effect.acuityBranches, 0
            if type(branches) ~= "table" or #branches < 1 or #branches > 32 or not effect.acuityCrit
                or effect.acuityCrit <= 0 or effect.acuityCrit > 0.2 then return false, "invalid Acuity branches" end
            for _, branch in ipairs(branches) do
                ok, why = finiteFields(branch, { "count", "expires", "ready", "lock", "weight" }, "Acuity branch")
                if not ok or not branch.count or branch.count < 0 or branch.count > 5 or branch.count % 1 ~= 0
                    or not branch.expires or not branch.ready or not branch.lock or not branch.weight
                    or branch.weight < 0 or branch.weight > 1 then return false, "invalid Acuity branch" end
                total = total + branch.weight
            end
            if math.abs(total - 1) > 0.0001 then return false, "invalid Acuity weights" end
        end
        if effect.landslide ~= nil then
            local r = effect.landslide
            ok, why = finiteFields(r, { "perStack", "cap", "cooldown", "decay", "count", "lastGain", "lastRegular", "lastExtra" }, "Landslide")
            if not ok then return false, why end
            if not r.perStack or r.perStack <= 0 or r.perStack > 0.05 or r.cap ~= 12 or r.decay ~= 6
                or (r.cooldown ~= 4 and r.cooldown ~= 5) or (r.count and (r.count < 0 or r.count > r.cap or r.count % 1 ~= 0))
                or (r.mastery ~= nil and type(r.mastery) ~= "boolean") then return false, "invalid Landslide rule" end
        end
        if effect.triggeredProc then
            local valid, reason = S.ValidateProc(effect.triggeredProc)
            if not valid then return false, reason end
        end
        if not validRecovery(effect.resourceRecovery) then return false, "invalid recovery effect" end
        if not validFlatRecovery(effect.flatRecovery) then return false, "invalid flat recovery effect" end
        if effect.blockCostReduction and (effect.blockCostReduction < 0 or effect.blockCostReduction > 1) then return false, "invalid block cost reduction" end
        if effect.blockBonus and (effect.blockBonus < 0 or effect.blockBonus > 1) then return false, "invalid block bonus" end
        if effect.incomingHitCap and (effect.incomingHitCap <= 0 or effect.incomingHitCap > 1) then
            return false, "invalid incoming hit cap"
        end
        if (effect.noUltimate ~= nil and type(effect.noUltimate) ~= "boolean")
            or (effect.ignoreArmorDirect ~= nil and type(effect.ignoreArmorDirect) ~= "boolean") then
            return false, "invalid combat restriction"
        end
        if not validDamageTakenByType(effect.damageTakenByType) then return false, "invalid target damage types" end
        if not effect.expires or (effect.nextTick and (not effect.interval or effect.interval < 0.1
            or type(effect.component) ~= "table")) then return false, "invalid active effect timing" end
    end
    for _, event in ipairs(snapshot.pending or {}) do
        ok, why = finiteFields(event, { "time", "multiplier", "storedDamage", "rallyStarted" }, "pending event")
        if not ok then return false, why end
        if not event.time or type(event.component) ~= "table" then return false, "invalid pending event" end
        if (event.storedDamage and event.storedDamage < 0) or not validStoredBurst(event.component) then
            return false, "invalid stored burst"
        end
        local c = event.component
        if not validScaling(c) then return false, "invalid pending effect scaling" end
        if c.kind == "cleverPotion" and not (snapshot.procs and snapshot.procs["set:clever-alchemist"]
            and snapshot.procs["set:clever-alchemist"].cleverRule) then return false, "invalid Clever Alchemist event" end
        if c.kind == "mendPulse" and not snapshot.mend then return false, "invalid Mend pulse" end
        if c.kind == "frenzyTick" and not snapshot.frenzy then return false, "invalid Frenzy tick" end
        if c.kind == "scionEnd" and not snapshot.scion then return false, "invalid Scion end" end
        if (c.kind == "goliathEnd" or c.kind == "goliathBash") and not snapshot.goliath then return false, "invalid transformation end" end
        if c.kind == "channelPay" then
            if type(c.costs) ~= "table" then return false, "invalid channel payment" end
            for pool, amount in pairs(c.costs) do
                if (pool ~= "magicka" and pool ~= "stamina") or not S.Finite(amount) or amount < 0 then
                    return false, "invalid channel payment"
                end
            end
        end
        if c.kind == "shieldEnd" and (type(c.key) ~= "string" or not snapshot.shields or not snapshot.shields[c.key]) then return false, "invalid shield end event" end
        if c.kind == "shieldHeal" and (type(c.key) ~= "string" or not snapshot.shields
            or not snapshot.shields[c.key] or not S.Finite(c.fraction) or c.fraction <= 0 or c.fraction > 1) then
            return false, "invalid shield healing event"
        end
        if c.kind == "shieldExplosion" and (type(c.key) ~= "string" or not snapshot.shields
            or not snapshot.shields[c.key] or not snapshot.shields[c.key].absorbExplosion) then
            return false, "invalid shield explosion event"
        end
        if c.kind == "wardPhase" and (type(c.key) ~= "string" or type(c.phase) ~= "table"
            or not S.Finite(c.phase.amount) or c.phase.amount <= 0 or not S.Finite(c.phase.duration)
            or c.phase.duration <= 0 or c.phase.duration > 30 or (c.phase.healthScaleBaseline ~= nil
            and (not S.Finite(c.phase.healthScaleBaseline) or c.phase.healthScaleBaseline <= 0))) then
            return false, "invalid ward phase event"
        end
    end
    for _, untilTime in pairs(snapshot.cooldowns or {}) do
        if not S.Finite(untilTime) then return false, "invalid cooldown" end
    end
    if snapshot.constitution then
        ok, why = finiteFields(snapshot.constitution, { "amount", "cooldown", "nextAt" }, "constitution")
        if not ok then return false, why end
        local c = snapshot.constitution
        if not c.amount or c.amount <= 0 or not c.cooldown or c.cooldown < 1 or not c.nextAt or c.nextAt < 0 then
            return false, "invalid constitution timing"
        end
    end
    if snapshot.traumaticBurns then
        local rule = snapshot.traumaticBurns
        ok, why = finiteFields(rule, { "lineId", "bonus", "duration" }, "Traumatic Burns")
        if not ok then return false, why end
        if not rule.lineId or rule.lineId <= 0 or not rule.bonus or rule.bonus <= 0 or rule.bonus > 0.3
            or not rule.duration or rule.duration < 1 or rule.duration > 30 then return false, "invalid Traumatic Burns" end
    end
    if snapshot.cruxResourceRestore ~= nil and (not S.Finite(snapshot.cruxResourceRestore)
        or snapshot.cruxResourceRestore <= 0 or snapshot.cruxResourceRestore > 1000) then
        return false, "invalid Crux resource return"
    end
    if snapshot.implacableOutcome then
        local rule = snapshot.implacableOutcome
        ok, why = finiteFields(rule, { "amount", "cooldown", "readyAt" }, "Implacable Outcome")
        if not ok then return false, why end
        if not rule.amount or rule.amount < 1 or rule.amount > 10 or not rule.cooldown or rule.cooldown < 1
            or rule.cooldown > 30 or not rule.readyAt or rule.readyAt < 0 or rule.readyAt > rule.cooldown then
            return false, "invalid Implacable Outcome timing"
        end
    end
    if snapshot.combustion then
        ok, why = finiteFields(snapshot.combustion, { "amount", "cooldown", "readyAt" }, "combustion")
        if not ok then return false, why end
        local c = snapshot.combustion
        if not c.amount or c.amount <= 0 or c.amount > 2000 or not c.cooldown or c.cooldown < 1 or c.cooldown > 10
            or not c.readyAt or c.readyAt < 0 or c.readyAt > c.cooldown then return false, "invalid combustion timing" end
        if c.activeBars ~= nil then
            if type(c.activeBars) ~= "table" then return false, "invalid combustion bars" end
            for bar, active in pairs(c.activeBars) do
                if not S.Finite(bar) or type(active) ~= "boolean" then return false, "invalid combustion bars" end
            end
        end
    end
    return true
end
local componentKinds = { direct = true, dot = true, channel = true, heal = true, hot = true, shield = true,
    buff = true, debuff = true, resource = true, utility = true, summon = true, taunt = true }
local function denseList(list, name)
    if list == nil then return true end
    if type(list) ~= "table" then return false, "invalid " .. name end
    local count = 0
    for key in pairs(list) do
        if type(key) ~= "number" or key < 1 or key ~= math.floor(key) or key > 128 then
            return false, "invalid " .. name .. " index"
        end
        count = count + 1
    end
    for i = 1, count do if list[i] == nil then return false, "sparse " .. name end end
    return true
end
local function validRules(list, name)
    local ok, why = denseList(list, name)
    if not ok then return false, why end
    for _, rule in ipairs(list or {}) do
        if type(rule) ~= "table" or (type(rule.key) ~= "string" and type(rule.key) ~= "number") then
            return false, "invalid " .. name .. " key"
        end
        ok, why = finiteFields(rule, { "count", "cap", "cycle", "consume", "generate", "duration" }, name)
        if not ok then return false, why end
        if (rule.cap and rule.cap <= 0) or (rule.cycle and rule.cycle <= 0) then return false, "invalid " .. name .. " cap" end
    end
    return true
end
-- With no hostile target, only actions with a supported self or group
-- benefit may enter the search. Unknown and enemy-bound mechanics stay out.
function S.SupportAction(action)
    if type(action) ~= "table" or action.requiresCorpse or action.corpseHarvest or action.requiresObservedPet
        or action.mechanicsAtStart or action.variants or action.stackVolley
        or action.cycleTrigger or action.reusableTrigger then return false end
    if action.contingency then
        if type(action.contingency) ~= "table" or type(action.contingency.effects) ~= "table" then return false end
        return S.SupportAction({ effects = action.contingency.effects })
    end
    if action.mechanics or action.stackScaling then
        if not action.supportCrux then return false end
        if action.stackScaling and (action.stackScaling.key ~= "name:crux" or not action.stackScaling.consumeAll
            or (action.stackScaling.perStack or 0) ~= 0) then return false end
        for _, rule in ipairs(action.mechanics or {}) do
            if rule.key ~= "name:crux" or rule.generate ~= 1 or rule.cap ~= 3 or rule.duration ~= 30 then return false end
        end
    end
    local useful = action.guardBond == true or action.portal == true or action.mendToggle ~= nil or action.mendLight == true or action.mendHeavy == true or action.frenzyToggle ~= nil or action.rewind == 4 or (type(action.cleanse) == "number" and action.cleanse > 0)
    for _, effect in ipairs(action.effects or {}) do
        local scionBats = action.requiresScionInactive and effect.kind == "dot" and effect.key == "skill:scion:bats"
        local mistBlood = action.mistForm and effect.kind == "dot" and effect.key == "skill:mist:blood"
        if not scionBats and not mistBlood and (effect.target or effect.triggeredProc or effect.onHitGrants or effect.onHitHeal or effect.healFromDamage
            or effect.onHitEffect or effect.absorbExplosion or effect.wardRetaliation) then return false end
        local kind = effect.kind
        if scionBats or mistBlood then
            -- The defensive component remains useful without a hostile target.
        elseif kind == "heal" or kind == "hot" or kind == "shield" or (kind == "channel" and effect.channelHealing) then
            useful = true
        elseif kind == "utility" and (action.resurrection or action.portal) then
            useful = true
        elseif kind == "resource" then
            if effect.drain or (effect.amount or 0) <= 0 then return false end
            useful = true
        elseif kind == "buff" then
            if effect.mistProjectiles or effect.armorBonus or effect.blockBonus or effect.autoBlock or effect.healingDoneBonus or effect.healingMultiplier
                or effect.receivedBonus or effect.resourceRecovery or effect.flatRecovery or effect.reactiveHeal
                or effect.scion or effect.lowHealthHeal or effect.costReduction or effect.movementBonus or effect.siegeReduction or (effect.damageTakenMultiplier or 1) < 1
                or (effect.shieldMultiplier or 1) > 1 then useful = true end
        else return false end
    end
    return useful and true or false
end
function S.ValidateAction(action, variant)
    if type(action) ~= "table" or (type(action.key) ~= "string" and type(action.key) ~= "number")
        or (type(action.bar) ~= "string" and type(action.bar) ~= "number") then return false, "action identity is missing" end
    if action.costs ~= nil and type(action.costs) ~= "table" then return false, "invalid costs" end
    local ok, why = denseList(action.effects, "effects")
    if not ok then return false, why end
    if action.contingency ~= nil then
        local rule = action.contingency
        if type(rule) ~= "table" or not S.Finite(rule.sourceId) or not CombatCueDefinitions
            or not CombatCueDefinitions.IsContingency(rule.sourceId)
            or not action.effects[1] or action.effects[1].key ~= "skill:ulfsild:armed"
            or action.effects[1].kind ~= "buff" or action.effects[1].duration ~= 20 then
            return false, "invalid contingency"
        end
        local valid = S.ValidateAction({ key = "contingency-payload", bar = 1, effects = rule.effects })
        if not valid or #rule.effects == 0 then return false, "invalid contingency payload" end
    end
    if action.abilityCostIncrease ~= nil and action.abilityCostIncrease ~= 0.05 then return false, "invalid ability cost increase" end
    if action.magickaAbilityCostDiscount ~= nil and action.magickaAbilityCostDiscount ~= 0.08 then return false, "invalid magicka ability discount" end
    if action.staminaAbilityCostDiscount ~= nil and action.staminaAbilityCostDiscount ~= 0.08 then return false, "invalid stamina ability discount" end
    ok, why = finiteFields(action, { "cast", "cooldown", "preference", "costMultiplier", "costPerStack", "elderDragonDuration",
        "castPerStack", "refreshWindow", "confidence" }, "action")
    if not ok then return false, why end
    if action.elderDragonDuration and (action.elderDragonDuration < 1 or action.elderDragonDuration > 60) then
        return false, "invalid Elder Dragon duration"
    end
    if action.vinesAlly ~= nil and (type(action.vinesAlly) ~= "table" or type(action.vinesAlly.burst) ~= "boolean"
        or not action.effects or not action.effects[1] or action.effects[1].healTargetKey ~= "skill:natures-grasp:target"
        or not action.effects[1].excludeSelf) then return false, "invalid targeted vines" end
    if action.siegeShield ~= nil and (action.siegeShield ~= true or not action.effects or #action.effects ~= 1
        or action.effects[1].key ~= "skill:siege-shield:field" or action.effects[1].siegeReduction ~= 0.5) then
        return false, "invalid siege shield"
    end
    if action.guardBond ~= nil and (action.guardBond ~= true or CombatCuePatch51.Family(action.id) ~= "guard-bond"
        or #action.effects ~= 0 or (action.cast or 0) ~= 0) then return false, "invalid guard action" end
    if action.requiresStructure ~= nil and (action.requiresStructure ~= true
        or CombatCuePatch51.Family(action.id) ~= "volendrung-sundering") then return false, "invalid structure action" end
    if action.mistForm ~= nil and (action.mistForm ~= true or not action.effects or not action.effects[1]
        or action.effects[1].key ~= "skill:mist:guard" or action.effects[1].mistProjectiles ~= 3) then
        return false, "invalid Mist Form"
    end
    if action.mendToggle ~= nil and (not S.Finite(action.id) or not CombatCueMend or not CombatCueMend.Valid(action.mendToggle)
        or CombatCuePatch51.Family(action.id) ~= "mend-wounds" or #action.effects ~= 0 or (action.cast or 0) ~= 0) then
        return false, "invalid Mend toggle"
    end
    if action.mendLight ~= nil and (action.mendLight ~= true or action.kind ~= "light"
        or #action.effects ~= 0 or action.cast ~= 1 or not action.noWeave) then return false, "invalid Mend light" end
    if action.mendHeavy ~= nil and (action.mendHeavy ~= true or action.kind ~= "heavy"
        or #action.effects ~= 0 or action.cast ~= 3 or not action.noWeave) then return false, "invalid Mend heavy" end
    if action.frenzyToggle ~= nil and (not S.Finite(action.id) or action.id <= 0 or not CombatCueFrenzy or not CombatCueFrenzy.Valid(action.frenzyToggle)
        or #(action.effects or {}) ~= 0 or (action.cast or 0) ~= 0) then return false, "invalid Frenzy toggle" end
    if action.rewind ~= nil and (action.rewind ~= 4 or type(action.effects) ~= "table"
        or #action.effects ~= 0 or (action.cast or 0) ~= 0) then return false, "invalid resource rewind" end
    if action.powerSlam ~= nil and (type(action.powerSlam) ~= "table"
        or not CombatCueState.Finite(action.powerSlam.reduction)
        or action.powerSlam.reduction < 0.47 or action.powerSlam.reduction > 0.5) then
        return false, "invalid Power Slam discount"
    end
    if action.bashStun ~= nil and (not CombatCueState.Finite(action.bashStun) or action.bashStun < 2
        or action.bashStun > 3 or not action.effects[2] or action.effects[2].delay ~= action.bashStun) then
        return false, "invalid Reverberating Bash"
    end
    if action.fireRune ~= nil and (type(action.fireRune) ~= "table" or action.fireRune.arm ~= 2
        or action.fireRune.lifetime ~= 20 or not action.effects[1] or action.effects[1].kind ~= "direct"
        or action.effects[1].delay ~= 2) then return false, "invalid Fire Rune" end
    if action.detonation ~= nil then
        local r = action.detonation
        if type(r) ~= "table" or (r.delay ~= 4 and r.delay ~= 8) or type(r.selfBomb) ~= "boolean"
            or r.selfBomb ~= (r.delay == 8) or #action.effects ~= 1 or action.effects[1].kind ~= "direct"
            or action.effects[1].delay ~= r.delay or action.effects[1].targetCountBonus ~= 1 then
            return false, "invalid Detonation"
        end
    end
    if action.flyingBlade ~= nil then
        local r = action.flyingBlade
        if type(r) ~= "table" or not S.Finite(r.jump) or r.jump <= 0 or r.jump > 100000
            or not action.effects[1] or action.effects[1].kind ~= "direct"
            or not action.effects[1].onHitEffect or action.effects[1].onHitEffect.key ~= "skill:flying-blade:mark" then
            return false, "invalid Flying Blade reactivation" end
    end
    if action.overloadToggle ~= nil and (not validOverload(action.overloadToggle) or action.noWeave ~= true) then
        return false, "invalid overload toggle"
    end
    if action.overloadHeavy ~= nil and (action.overloadHeavy ~= true or action.kind ~= "heavy" or action.noWeave ~= true
        or not S.Finite(action.cast) or action.cast < 1 or action.cast > 3 or action.cast % 1 ~= 0
        or #action.effects ~= 0 or next(action.costs or {}) ~= nil) then return false, "invalid overload heavy" end
    if action.channelCost ~= nil then
        local rule = action.channelCost
        if type(rule) ~= "table" or not S.Finite(rule.interval) or rule.interval < 0.5 or rule.interval > 5
            or not action.cast or action.cast <= 0 then return false, "invalid channel cost" end
        local channels = 0
        for _, effect in ipairs(action.effects or {}) do if effect.kind == "channel" then channels = channels + 1 end end
        if channels ~= 1 then return false, "invalid channel cost effect" end
        for pool, amount in pairs(action.costs or {}) do
            if not S.Finite(amount) or amount < 0 or (amount > 0 and pool ~= "magicka" and pool ~= "stamina") then
                return false, "invalid channel cost pool"
            end
        end
    end
    if action.tidalPerCrux ~= nil and (not S.Finite(action.tidalPerCrux) or action.tidalPerCrux <= 0
        or action.tidalPerCrux > 0.33 or not action.stackScaling or action.stackScaling.key ~= "name:crux"
        or not action.effects or not action.effects[1] or action.effects[1].kind ~= "shield") then
        return false, "invalid Crux shield healing"
    end
    if action.requiresObservedPet ~= nil and action.requiresObservedPet ~= "tormentor" then
        return false, "invalid observed pet requirement"
    end
    if action.vinesSelfTarget ~= nil and type(action.vinesSelfTarget) ~= "boolean" then return false, "invalid vines target" end
    if action.allowPartialChannel ~= nil then
        local channels = 0
        for _, component in ipairs(action.effects or {}) do
            if type(component) == "table" and component.kind == "channel" then channels = channels + 1 end
        end
        if type(action.allowPartialChannel) ~= "boolean" or (channels ~= 1 and not (channels == 0 and action.overloadHeavy))
            or not action.cast or action.cast <= 0 then
            return false, "invalid partial channel"
        end
    end
    if action.controlReactive ~= nil then
        local c = action.controlReactive
        if type(c) ~= "table" or (c.duration ~= 60 and c.duration ~= 80 and c.duration ~= 100 and c.duration ~= 120)
            or c.stun ~= 3 or c.delay ~= 1
            or not action.effects or #action.effects ~= 1 or action.effects[1].kind ~= "buff"
            or action.effects[1].key ~= "skill:defensive-rune:field" then return false, "invalid reactive control" end
    end
    if action.control ~= nil then
        local c = action.control
        if type(c) ~= "table" or (c.duration ~= 3 and c.duration ~= 5)
            or (c.ground ~= nil and type(c.ground) ~= "boolean")
            or (c.npcOnly ~= nil and type(c.npcOnly) ~= "boolean")
            or (c.ground and (c.duration ~= 3 or (c.delay ~= 0 and c.delay ~= 2 and c.delay ~= 4)))
            or (not c.ground and c.delay ~= 0 and c.delay ~= 1) or type(c.facing) ~= "boolean"
            or not action.effects or #action.effects ~= 1 or action.effects[1].kind ~= "utility"
            or action.effects[1].amount ~= 0 then return false, "invalid control" end
    end
    if action.portal ~= nil then
        local effects, mechanics = action.effects, action.mechanics
        if action.portal ~= true or action.supportCrux ~= true or type(mechanics) ~= "table"
            or #mechanics ~= 1 or type(mechanics[1]) ~= "table" or mechanics[1].key ~= "name:crux"
            or mechanics[1].generate ~= 1 or mechanics[1].cap ~= 3 or mechanics[1].duration ~= 30
            or #effects ~= 1 or type(effects[1]) ~= "table" or (effects[1].kind ~= "utility" and
                (effects[1].kind ~= "buff" or effects[1].key ~= "major-expedition")) then
            return false, "invalid portal"
        end
    end
    if action.resurrection ~= nil then
        local r = action.resurrection
        if type(r) ~= "table" or r.maximum ~= 3 or not S.Finite(r.restore) or r.restore < 0 or r.restore > 10000
            or type(r.blastbones) ~= "boolean" or not action.effects or #action.effects ~= 1
            or action.effects[1].kind ~= "utility" or action.effects[1].amount ~= 0 then
            return false, "invalid resurrection"
        end
        if r.blast ~= nil then
            local b = r.blast
            if not r.blastbones or type(b) ~= "table" or CombatCuePatch51.Family(b.id) ~= "blastbones"
                or b.damageType ~= "disease" or not S.Finite(b.amount) or b.amount <= 0 or b.amount > 1000000
                or b.delay ~= 2.5 or (b.defile ~= nil and (not S.Finite(b.defile) or b.defile <= 0 or b.defile > 30)) then
                return false, "invalid resurrection summon"
            end
        end
    end
    if action.glyphic ~= nil then
        local g = action.glyphic
        if type(g) ~= "table" or not S.Finite(g.initial) or g.initial <= 0 or g.initial > 1
            or not S.Finite(g.power) or g.power <= 0 or g.power > 1000
            or not S.Finite(g.heal) or g.heal <= 0 or g.heal > 1000000
            or type(g.combatOnly) ~= "boolean" or type(g.tides) ~= "boolean"
            or not action.effects or not action.effects[1] or action.effects[1].key ~= "skill:glyphic:field"
            or not action.effects[2] or action.effects[2].key ~= "skill:glyphic:healing" then
            return false, "invalid glyphic"
        end
    end
    if action.seedBloom ~= nil and (type(action.seedBloom) ~= "boolean" or not action.effects
        or not action.effects[1] or action.effects[1].kind ~= "hot"
        or action.effects[1].key ~= "skill:seed:bloom") then return false, "invalid seed bloom" end
    if action.stackVolley ~= nil then
        local volley = action.stackVolley
        if type(volley) ~= "table" or type(volley.key) ~= "string" or not S.Finite(volley.maximum)
            or volley.maximum < 1 or volley.maximum > 8 or volley.maximum % 1 ~= 0
            or not S.Finite(volley.interval) or volley.interval < 0.1 or volley.interval > 2
            or not action.effects or #action.effects ~= 1 or type(action.effects[1]) ~= "table"
            or action.effects[1].kind ~= "direct" then
            return false, "invalid stack volley"
        end
    end
    if action.cleanse ~= nil and (not S.Finite(action.cleanse) or action.cleanse < 1 or action.cleanse > 6
        or action.cleanse ~= math.floor(action.cleanse)) then return false, "invalid cleanse count" end
    if action.cleanseHeal ~= nil and (not action.cleanse or not S.Finite(action.cleanseHeal)
        or action.cleanseHeal <= 0 or action.cleanseHeal > 0.1) then return false, "invalid cleanse healing" end
    if action.cleanseRefund ~= nil then
        if not action.cleanse or type(action.cleanseRefund) ~= "table" then return false, "invalid cleanse refund" end
        local count = 0
        for pool, amount in pairs(action.cleanseRefund) do
            if (pool ~= "magicka" and pool ~= "stamina") or not S.Finite(amount) or amount <= 0 or amount > 2000 then
                return false, "invalid cleanse refund"
            end
            count = count + 1
        end
        if count == 0 then return false, "invalid cleanse refund" end
    end
    if action.optionalCleanse ~= nil and (action.optionalCleanse ~= true or not action.cleanse) then return false, "invalid optional cleanse" end
    if action.corpseConsumer ~= nil and (not S.Finite(action.corpseConsumer) or action.corpseConsumer <= 0
        or action.corpseConsumer > 1 or not action.effects or not action.effects[1] or action.effects[1].kind ~= "dot") then
        return false, "invalid corpse consumer"
    end
    if action.requiresCorpse ~= nil and type(action.requiresCorpse) ~= "boolean" then return false, "invalid corpse requirement" end
    if action.corpseRepentance ~= nil and (action.corpseRepentance ~= true or not action.effects
        or not action.effects[1] or action.effects[1].kind ~= "heal"
        or not action.effects[2] or action.effects[2].kind ~= "resource" or action.effects[2].pool ~= "stamina") then
        return false, "invalid corpse repentance"
    end
    if action.consumesCorpse ~= nil and (type(action.consumesCorpse) ~= "boolean"
        or (action.consumesCorpse and not action.requiresCorpse)) then return false, "invalid corpse consumption" end
    if action.corpseHarvest ~= nil then
        local r = action.corpseHarvest
        if type(r) ~= "table" or type(action.effects) ~= "table" or not S.Finite(r.ultimate) or r.ultimate < 1 or r.ultimate > 20
            or (r.seconds ~= 2 and r.seconds ~= 4) or type(r.protection) ~= "boolean"
            or not action.effects[1] or action.effects[1].kind ~= "hot" or not action.effects[2]
            or action.effects[2].kind ~= "resource" or action.effects[2].pool ~= "ultimate"
            or (r.protection and (not action.effects[3] or action.effects[3].kind ~= "buff")) then
            return false, "invalid corpse harvest"
        end
    end
    if action.corpseRestoration ~= nil then
        local r = action.corpseRestoration
        if type(r) ~= "table" or type(action.effects) ~= "table" or r.duration ~= 5 or (r.maxCorpses ~= 1 and r.maxCorpses ~= 6)
            or not S.Finite(r.cleanse) or r.cleanse < 0 or r.cleanse > 6 or r.cleanse % 1 ~= 0
            or not action.effects[1] or action.effects[1].kind ~= "heal" or not action.effects[2]
            or action.effects[2].kind ~= "hot" then return false, "invalid corpse restoration" end
    end
    if action.corpseSecondHeal ~= nil and (action.corpseSecondHeal ~= true or type(action.effects) ~= "table"
        or not action.effects[3] or action.effects[3].kind ~= "heal" or not action.effects[3].excludePreviousHeal) then
        return false, "invalid corpse second heal"
    end
    if action.cruxBlockPer ~= nil and (not S.Finite(action.cruxBlockPer) or action.cruxBlockPer <= 0
        or action.cruxBlockPer > 0.1 or not action.stackScaling or action.stackScaling.key ~= "name:crux"
        or not action.stackScaling.consumeAll) then return false, "invalid Crux block scaling" end
    if action.graveLordDuration ~= nil and (not S.Finite(action.graveLordDuration) or action.graveLordDuration < 1
        or action.graveLordDuration > 60) then return false, "invalid Grave Lord duration" end
    if action.diveOffBalanceDuration ~= nil and (not S.Finite(action.diveOffBalanceDuration)
        or action.diveOffBalanceDuration <= 0 or action.diveOffBalanceDuration > 15) then
        return false, "invalid Dive Off Balance duration"
    end
    if action.selfCorpse ~= nil then
        local rule = action.selfCorpse
        if type(rule) ~= "table" or not S.Finite(rule.duration) or rule.duration < 1 or rule.duration > 60
            or not S.Finite(rule.cooldown) or rule.cooldown < 1 or rule.cooldown > 60 then return false, "invalid self corpse rule" end
    end
    if action.cycleTrigger ~= nil then
        local trigger = action.cycleTrigger
        local rule = type(trigger) == "table" and trigger.rule
        if type(rule) ~= "table" or type(trigger.key) ~= "string" or not S.Finite(trigger.delay)
            or trigger.delay <= 0 or trigger.delay > 60 or not S.Finite(rule.duration)
            or rule.duration <= 0 or rule.duration > 60 or not S.Finite(rule.cap) or rule.cap < 0 or rule.cap > 1
            or not S.Finite(rule.pvpCap) or rule.pvpCap < 0 or rule.pvpCap > rule.cap then
            return false, "invalid cycle trigger"
        end
    end
    if action.runePrime ~= nil then
        local rule = action.runePrime
        if type(rule) ~= "table" or type(rule.key) ~= "string" or #rule.key > 128
            or not S.Finite(rule.delay) or rule.delay < 1 or rule.delay > 10
            or not S.Finite(rule.lockout) or rule.lockout < 1 or rule.lockout > 15 then
            return false, "invalid rune priming rule"
        end
    end
    if action.reusableTrigger ~= nil then
        local trigger = action.reusableTrigger
        if type(trigger) ~= "table" or type(trigger.key) ~= "string" or not S.Finite(trigger.delay)
            or trigger.delay <= 0 or trigger.delay > 60 or not S.Finite(trigger.reduction)
            or trigger.reduction <= 0 or trigger.reduction >= 1 then return false, "invalid reusable trigger" end
    end
    if action.fragmentGenerator ~= nil then
        local rule = action.fragmentGenerator
        if type(rule) ~= "table" or not S.Finite(rule.chance) or rule.chance <= 0 or rule.chance > 1
            or not S.Finite(rule.duration) or rule.duration < 0.1 or rule.duration > 15 then
            return false, "invalid fragment generator"
        end
    end
    if action.channelDamageTakenMultiplier ~= nil and (not S.Finite(action.channelDamageTakenMultiplier)
        or action.channelDamageTakenMultiplier < 0.2 or action.channelDamageTakenMultiplier > 1
        or not action.cast or action.cast <= 0) then return false, "invalid channel protection" end
    if action.ultimateEmpower ~= nil then
        local rule = action.ultimateEmpower
        if type(rule) ~= "table" or not S.Finite(rule.threshold) or rule.threshold <= 0 or rule.threshold > 1000
            or not S.Finite(rule.amount) or rule.amount <= 0 or not S.Finite(rule.duration)
            or rule.duration <= 0 or rule.duration > 60 or not action.effects or #action.effects ~= 1
            or action.effects[1].kind ~= "direct" or not action.effects[1].onHitEffect then
            return false, "invalid ultimate empowerment"
        end
    end
    if (action.cast and action.cast < 0) or (action.cooldown and action.cooldown < 0) then
        return false, "invalid action timing"
    end
    for _, name in ipairs({ "requires", "mechanics", "mechanicsAtStart" }) do
        ok, why = validRules(action[name], name)
        if not ok then return false, why end
    end
    for _, name in ipairs({ "replacePending", "replaceEffects" }) do
        ok, why = denseList(action[name], name)
        if not ok then return false, why end
        for _, key in ipairs(action[name] or {}) do
            if type(key) ~= "string" and type(key) ~= "number" then return false, "invalid " .. name .. " key" end
        end
    end
    if action.stackScaling ~= nil then
        ok, why = finiteFields(action.stackScaling, { "perStack", "playerFactor" }, "stack scaling")
        if not ok then return false, why end
        if type(action.stackScaling.key) ~= "string" and type(action.stackScaling.key) ~= "number" then
            return false, "invalid stack scaling key"
        end
    end
    if action.wardHealPerCrux ~= nil and (action.wardHealPerCrux ~= true or not action.stackScaling
        or action.stackScaling.key ~= "name:crux" or not action.stackScaling.consumeAll
        or not action.effects[2] or action.effects[2].kind ~= "heal") then return false, "invalid ward healing" end
    if action.wardRefundPerCrux ~= nil and (not S.Finite(action.wardRefundPerCrux)
        or action.wardRefundPerCrux < 0 or action.wardRefundPerCrux > 0.33) then return false, "invalid ward refund" end
    if action.stackCostReduction ~= nil then
        local r = action.stackCostReduction
        if type(r) ~= "table" or type(r.key) ~= "string" or r.pool ~= "health"
            or not S.Finite(r.fraction) or r.fraction <= 0 or r.fraction > 0.2 then
            return false, "invalid stack cost reduction"
        end
    end
    if action.critRatingByStack ~= nil then
        local values = action.critRatingByStack
        if not action.stackScaling or type(values) ~= "table" or #values ~= 4 then
            return false, "invalid stack critical rating"
        end
        for i = 1, 4 do
            if not S.Finite(values[i]) or values[i] < 0 or values[i] > 10000
                or (i > 1 and values[i] < values[i - 1]) then return false, "invalid stack critical rating" end
        end
    end
    if action.requiresScionInactive ~= nil and action.requiresScionInactive ~= true then return false, "invalid Scion condition" end
    if action.requiresGoliathInactive ~= nil and action.requiresGoliathInactive ~= true then return false, "invalid transformation condition" end
    if action.conditions ~= nil then
        ok, why = finiteFields(action.conditions, { "playerHealthMax", "targetHealthMax" }, "conditions")
        if not ok then return false, why end
    end
    for key, value in pairs(action.costs or {}) do
        if not S.Finite(value) or value < 0 then return false, "invalid cost " .. tostring(key) end
    end
    for _, c in ipairs(action.effects or {}) do
        if type(c) ~= "table" or not componentKinds[c.kind] then return false, "unknown effect kind" end
        if c.groupShield ~= nil and (c.groupShield ~= true or c.kind ~= "shield"
            or not S.Finite(c.groupCoverage) or c.groupCoverage <= 0 or c.groupCoverage > 1) then
            return false, "invalid group shield" end
        if c.groupTargetHealthCap ~= nil and (c.groupTargetHealthCap ~= true or not c.groupShield
            or not c.shieldHealthCap) then return false, "invalid group shield cap" end
        if c.groupFixedAmount ~= nil and (not c.groupShield or c.groupTargetHealthCap
            or not S.Finite(c.groupFixedAmount) or c.groupFixedAmount <= 0 or c.groupFixedAmount > 100000000) then
            return false, "invalid group shield amount"
        end
        if c.targetedShield ~= nil and (c.targetedShield ~= true or c.kind ~= "shield" or c.groupShield
            or not S.Finite(c.groupCoverage) or c.groupCoverage <= 0 or c.groupCoverage > 1
            or not S.Finite(c.selfCoverage) or c.selfCoverage <= 0 or c.selfCoverage > 1) then
            return false, "invalid targeted shield"
        end
        if c.groupFromPlayer ~= nil and (c.groupFromPlayer ~= true
            or (c.kind ~= "shield" and c.kind ~= "heal" and c.kind ~= "hot")) then return false, "invalid group origin" end
        if c.groupRadiusMeters ~= nil and (not c.groupFromPlayer or not S.Finite(c.groupRadiusMeters)
            or c.groupRadiusMeters <= 0 or c.groupRadiusMeters > 100) then return false, "invalid group radius" end
        if c.controlDuration ~= nil and (c.kind ~= "direct" or not S.Finite(c.controlDuration)
            or c.controlDuration < 1 or c.controlDuration > 6) then return false, "invalid hit control duration" end
        if c.secondaryOrdinal ~= nil and (c.kind ~= "direct" or c.targetMode ~= "area" or not c.secondaryOnly
            or not S.Finite(c.secondaryOrdinal) or c.secondaryOrdinal < 1 or c.secondaryOrdinal > 7
            or c.secondaryOrdinal ~= math.floor(c.secondaryOrdinal) or not S.Finite(c.maxTargets)
            or c.maxTargets <= c.secondaryOrdinal) then return false, "invalid secondary ordinal" end
        if not validScaling(c) then return false, "invalid effect scaling" end
        if not validTypedResistance(c, true) then return false, "invalid typed resistance reduction" end
        if c.missingFraction ~= nil and (c.kind ~= "resource" or (c.pool ~= "magicka" and c.pool ~= "stamina")
            or not S.Finite(c.missingFraction) or c.missingFraction <= 0 or c.missingFraction > 0.5) then
            return false, "invalid missing-resource fraction"
        end
        if c.lowHealthHeal ~= nil and (c.kind ~= "buff" or not validLowHealthHeal(c.lowHealthHeal)) then
            return false, "invalid conditional heal"
        end
        if not validStoredBurst(c) then return false, "invalid stored burst" end
        ok, why = finiteFields(c, { "amount", "duration", "interval", "delay", "firstTick", "powerBonus", "critResistanceBonus",
            "damageMultiplier", "directDamageBonus", "projectileTakenMultiplier", "healingMultiplier", "healingDoneBonus", "armorReduction", "armorBonus", "damageTakenMultiplier", "blockBonus",
            "petDamageMultiplier", "tormentorMultiplier", "powerMultiplier", "powerPercent", "critBonus", "critChanceBonus", "critChance", "critMultiplier", "critRatingBonus", "penetrationBonus", "classDamageBonus", "fightersStaminaBonus", "weaponAttackBonus", "heavyMonsterFlatBonus", "monsterWeaponFlatBonus", "rampPercent",
            "linearRampMax", "linearRampStep",
            "durationPerStack", "damageMultiplierPerStack", "healFromDamage", "shieldPerTarget", "shieldBonusCap", "shieldPerAdditionalTarget",
            "extendOnRefresh", "maxDuration", "playerHealthBonus", "shieldMultiplier", "costReduction",
            "monsterDamageBonus", "monsterTakenMultiplier", "targetCritBonus", "landingChance", "receivedBonus", "movementBonus",
            "distanceBonus", "distanceMeters", "heavyMonsterBonus", "onslaughtPercent", "onslaughtDuration", "offBalanceDuration", "createsCorpse", "fatedDamageBonus", "guaranteedCritWindow", "maxTargets", "targetMaim", "targetPowerReduction", "targetPowerBonus", "statusBaseChance", "healFlatOnHit", "healPerAdditionalTarget", "healAdditionalCap", "healthScaleBaseline", "resourceScaleBaseline", "shieldHealthCap", "npcDelay", "missingHealthHealBonus", "missingHealthShieldBonus", "missingHealthDamageBonus", "playerCritThreshold", "blockHealBonus", "flatMonsterDamage", "necromancerOrDotBonus", "destructionBonus", "maxResourceBonus" }, "effect")
        if not ok then return false, why end
        if c.shieldPerAdditionalTarget ~= nil and (c.kind ~= "shield" or c.shieldPerAdditionalTarget <= 0
            or c.shieldPerAdditionalTarget > 1 or c.requiresEnemyHit ~= true) then return false, "invalid hit-scaled shield" end
        if c.siegeReduction ~= nil and (c.kind ~= "buff" or c.key ~= "skill:siege-shield:field"
            or c.siegeReduction ~= 0.5) then return false, "invalid siege reduction" end
        if c.powerPercent and (c.powerPercent < 0 or c.powerPercent > 1) then return false, "invalid power percentage" end
        if c.channelHitProc ~= nil then
            local r = c.channelHitProc
            if c.kind ~= "channel" or type(r) ~= "table" or r.key ~= "skill:claw-fury:trigger"
                or r.cooldown ~= 1 or not S.Finite(r.heal) or r.heal <= 0 then return false, "invalid channel hit proc" end
        end
        if c.healthScaledFraction ~= nil and (c.kind ~= "resource" or c.pool ~= "stamina"
            or not S.Finite(c.healthScaledFraction) or c.healthScaledFraction <= 0 or c.healthScaledFraction > 0.2)
            then return false, "invalid health-scaled resource" end
        if c.healthScaledBonus ~= nil and (c.kind ~= "buff" or not S.Finite(c.healthScaledBonus)
            or c.healthScaledBonus <= 0 or c.healthScaledBonus > 0.2) then return false, "invalid health-scaled bonus" end
        if c.stackBonusIfPresent ~= nil and (not action.stackScaling or not S.Finite(c.stackBonusIfPresent)
            or c.stackBonusIfPresent < 0 or c.stackBonusIfPresent > 1
            or (c.stackBonusField ~= "amount" and c.stackBonusField ~= "healFlatOnHit")
            or not S.Finite(c[c.stackBonusField])) then return false, "invalid conditional stack bonus" end
        if c.durationPerSpent ~= nil and (c.kind ~= "buff" or not S.Finite(c.durationPerSpent)
            or c.durationPerSpent <= 0 or c.durationPerSpent > 1) then return false, "invalid spend duration" end
        if c.tormentorMultiplier ~= nil and (c.kind ~= "buff" or c.tormentorMultiplier < 1 or c.tormentorMultiplier > 1.6) then
            return false, "invalid tormentor multiplier"
        end
        if c.healthDamageScaling ~= nil and (c.healthDamageScaling ~= true or (c.kind ~= "dot" and c.kind ~= "direct"))
            or c.destructionBonus ~= nil and (c.kind ~= "dot" or c.destructionBonus <= 0 or c.destructionBonus > 1) then
            return false, "invalid conditional damage scaling"
        end
        if c.recastMultiplier ~= nil and (c.kind ~= "shield" or not S.Finite(c.recastMultiplier)
            or c.recastMultiplier < 1 or c.recastMultiplier > 1.5) then return false, "invalid shield recast" end
        if c.absorbExplosion ~= nil and (c.kind ~= "shield" or not S.Finite(c.absorbExplosion)
            or c.absorbExplosion <= 0 or c.absorbExplosion > 1) then return false, "invalid shield explosion" end
        if c.heatShock ~= nil then
            local h = c.heatShock
            if c.kind ~= "direct" or type(h) ~= "table" or not S.Finite(h.flat) or h.flat <= 0 or h.flat > 1000
                or h.duration ~= 7 or h.cap ~= 3 or h.window ~= 6 or h.bonus ~= 0.66 or h.cooldown ~= 6 then
                return false, "invalid heat shock rule"
            end
        end
        if c.scion ~= nil and (c.kind ~= "buff" or c.key ~= "skill:scion:form"
            or action.requiresScionInactive ~= true or type(c.scion) ~= "table" or c.scion.bonus ~= 10000 or c.scion.leech ~= 0.15
            or c.duration ~= 20) then return false, "invalid Scion form" end
        if c.goliath ~= nil then
            local g = c.goliath
            if c.kind ~= "buff" or c.key ~= "skill:goliath:form" or type(g) ~= "table"
                or not S.Finite(g.bonus) or g.bonus <= 0 or g.bonus > 200000
                or not S.Finite(g.restore) or g.restore < 0 or g.restore > g.bonus
                or not S.Finite(g.light) or g.light <= 0 or not S.Finite(g.heavy) or g.heavy <= g.light
                or (g.bash ~= nil and (not S.Finite(g.bash) or g.bash <= 0 or g.bash > 100000)) 
                or (g.baseline ~= nil and (not S.Finite(g.baseline) or g.baseline <= 0)) then return false, "invalid transformation" end
        end
        if c.projectileHeal ~= nil and (c.kind ~= "shield" or type(c.projectileHeal) ~= "table"
            or c.projectileHeal.kind ~= "heal" or not S.Finite(c.projectileHeal.amount)
            or c.projectileHeal.amount <= 0) then return false, "invalid projectile heal" end
        if c.projectileRule ~= nil and (c.kind ~= "shield" or not validProjectileRule(c.projectileRule)) then
            return false, "invalid projectile shield rule" end
        if c.absorbFraction ~= nil and (c.kind ~= "shield" or not S.Finite(c.absorbFraction)
            or c.absorbFraction <= 0 or c.absorbFraction > 1) then return false, "invalid shield absorption" end
        if c.reflectDirect ~= nil and (c.kind ~= "shield" or c.key ~= "skill:bone-shield:ward"
            or (c.reflectDirect ~= 0.85 and c.reflectDirect ~= 0.9 and c.reflectDirect ~= 0.95 and c.reflectDirect ~= 1))
            then return false, "invalid shield reflection" end
        if c.berserkerDuration ~= nil and (c.kind ~= "direct" or not c.ignoreArmor or c.berserkerDuration ~= 12)
            then return false, "invalid Berserker resistance" end
        if c.absorbExplosionDuration ~= nil and (c.kind ~= "shield" or not c.absorbExplosion
            or not S.Finite(c.absorbExplosionDuration) or c.absorbExplosionDuration < 1
            or c.absorbExplosionDuration > 30 or c.absorbExplosionDuration % 1 ~= 0) then return false, "invalid shield release duration" end
        if c.thriveInChaos ~= nil and (not S.Finite(c.thriveInChaos) or c.thriveInChaos < 0.03 or c.thriveInChaos > 0.06 or c.kind ~= "dot"
            or c.statusOnTick ~= "bleed" or c.targetMode ~= "area") then return false, "invalid Thrive in Chaos rule" end
        if c.rallyEnd ~= nil and (c.rallyEnd ~= true or c.kind ~= "heal" or c.delay ~= 30
            or c.replaceKey ~= "skill:rally:heal" or not S.Finite(c.amount) or c.amount <= 0) then
            return false, "invalid Rally ending heal"
        end
        if c.endHeal ~= nil and (c.kind ~= "shield" or type(c.endHeal) ~= "table" or c.endHeal.kind ~= "heal" or not S.Finite(c.endHeal.amount) or c.endHeal.amount <= 0) then return false, "invalid shield end heal" end
        if c.nextHitReduction ~= nil and (c.kind ~= "shield" or not S.Finite(c.nextHitReduction) or c.nextHitReduction <= 0 or c.nextHitReduction > 1) then return false, "invalid shield hit reduction" end
        if c.wardRetaliation ~= nil then
            local r = c.wardRetaliation
            if c.kind ~= "shield" or type(r) ~= "table" or r.kind ~= "direct" or r.damageType ~= "magic"
                or not S.Finite(r.amount) or r.amount < 0 or (r.armorScaleBaseline ~= nil
                and (not S.Finite(r.armorScaleBaseline) or r.armorScaleBaseline <= 0)) then return false, "invalid ward retaliation" end
        end
        if c.wardPhase ~= nil then
            local r = c.wardPhase
            if c.kind ~= "shield" or type(r) ~= "table" or not S.Finite(r.amount) or r.amount <= 0
                or not S.Finite(r.duration) or r.duration <= 0 or r.duration > 30
                or (r.healthScaleBaseline ~= nil and (not S.Finite(r.healthScaleBaseline) or r.healthScaleBaseline <= 0)) then
                return false, "invalid ward phase"
            end
        end
        if c.netchPulse ~= nil then
            local p = c.netchPulse
            if c.kind ~= "resource" or c.pool ~= "magicka" or c.amount ~= 0 or not c.interval or not c.duration
                or type(p) ~= "table" or not S.Finite(p.bonus) or p.bonus <= 0 or p.bonus > 0.2
                or not S.Finite(p.duration) or p.duration <= 0 or p.duration > 15 then return false, "invalid netch pulse" end
        end
        if c.vampireDrain ~= nil then
            local r = c.vampireDrain
            if c.kind ~= "channel" or type(r) ~= "table" or r.heal ~= 0.25
                or (r.stamina ~= nil and (not S.Finite(r.stamina) or r.stamina < 0.07 or r.stamina > 0.1))
                or (r.ultimate ~= nil and (not S.Finite(r.ultimate) or r.ultimate < 2 or r.ultimate > 5)) then
                return false, "invalid Vampiric Drain"
            end
        end
        if c.missingHealthDamageBonus and (c.kind ~= "direct" or c.missingHealthDamageBonus < 0
            or c.missingHealthDamageBonus > 1) then return false, "invalid missing-health damage" end
        if c.playerCritThreshold and (c.kind ~= "direct" or c.playerCritThreshold <= 0
            or c.playerCritThreshold > 1) then return false, "invalid player critical threshold" end
        if c.statusDamageType and (c.kind ~= "direct" or c.statusDamageType ~= "bleed") then return false, "invalid status override" end
        if c.missingHealthShieldBonus and (c.kind ~= "shield" or c.missingHealthShieldBonus < 0
            or c.missingHealthShieldBonus > 1) then return false, "invalid missing-health shield" end
        if c.tidalFraction and (c.kind ~= "shield" or not S.Finite(c.tidalFraction)
            or c.tidalFraction <= 0 or c.tidalFraction > 1) then return false, "invalid shield healing fraction" end
        if c.missingHealthHealBonus and (c.missingHealthHealBonus < 0 or c.missingHealthHealBonus > 5
            or (c.kind ~= "heal" and c.kind ~= "hot" and not (c.kind == "channel" and c.channelHealing))) then return false, "invalid missing-health healing" end
        if c.drain ~= nil and (type(c.drain) ~= "boolean" or c.kind ~= "resource" or c.pool ~= "health"
            or not c.amount or c.amount < 0 or not c.interval or not c.duration) then return false, "invalid health drain" end
        if c.blockBonus and (c.blockBonus < 0 or c.blockBonus > 1) then return false, "invalid block bonus" end
        if c.targetCountBonusCap ~= nil and (not c.targetCountBonus or not S.Finite(c.targetCountBonusCap)
            or c.targetCountBonusCap < 1 or c.targetCountBonusCap > 8) then return false, "invalid target count cap" end
        if c.requiresStatus ~= nil and (c.kind ~= "direct" or c.requiresStatus ~= "fire") then return false, "invalid required status" end
        if c.targetCountBonus ~= nil and (c.kind ~= "direct" or c.targetMode ~= "area"
            or not S.Finite(c.targetCountBonus) or c.targetCountBonus <= 0 or c.targetCountBonus > 2) then
            return false, "invalid target count damage bonus"
        end
        if c.preserveTaunt ~= nil and (c.kind ~= "taunt" or type(c.preserveTaunt) ~= "boolean") then
            return false, "invalid taunt preservation"
        end
        if c.secondaryOnly ~= nil and (type(c.secondaryOnly) ~= "boolean"
            or (c.secondaryOnly and ((c.kind ~= "direct" and c.kind ~= "dot") or c.targetMode ~= "area"))) then
            return false, "invalid secondary-only damage"
        end
        if c.incomingHitCap ~= nil and (c.kind ~= "buff" or not S.Finite(c.incomingHitCap)
            or c.incomingHitCap <= 0 or c.incomingHitCap > 1) then return false, "invalid incoming hit cap" end
        if (c.noUltimate ~= nil and type(c.noUltimate) ~= "boolean")
            or (c.ignoreArmorDirect ~= nil and type(c.ignoreArmorDirect) ~= "boolean") then
            return false, "invalid combat restriction"
        end
        if c.weaponHeal ~= nil and (c.kind ~= "buff" or not validWeaponHeal(c.weaponHeal)) then return false, "invalid weapon healing" end
        if c.weaponProc ~= nil and (c.kind ~= "buff" or not validWeaponProc(c.weaponProc)) then return false, "invalid weapon proc" end
    if c.weaponCharges ~= nil and (c.kind ~= "buff" or not validWeaponCharges(c.weaponCharges)) then
            return false, "invalid weapon charges"
        end
        if c.stormRamp ~= nil and (c.kind ~= "buff" or not validStormRamp(c.stormRamp)) then
            return false, "invalid storm ramp"
        end
        if (c.linearRampMax and (c.linearRampMax < 0 or c.linearRampMax > 10))
            or (c.linearRampStep and (c.linearRampStep < 0 or c.linearRampStep > 5)) then return false, "invalid linear ramp" end
        if c.onHitUltimatePerTarget ~= nil and (c.onHitUltimatePerTarget ~= 10 or c.kind ~= "direct"
            or c.targetMode ~= "area") then return false, "invalid per-target ultimate" end
        if c.statusPulse ~= nil and (c.statusPulse ~= true or c.kind ~= "dot" or c.amount ~= 0
            or c.interval ~= 7.5 or c.duration ~= 30 or c.target ~= true or c.delay) then
            return false, "invalid elemental status pulse"
        end
        if c.statusOnTick ~= nil and ((c.statusOnTick ~= "fire" and c.statusOnTick ~= "bleed")
            or c.kind ~= "dot" or c.damageType ~= c.statusOnTick) then
            return false, "invalid forced tick status"
        end
        if c.runeDetonation ~= nil and (c.runeDetonation ~= true or c.kind ~= "direct"
            or not action.runePrime or c.delay ~= action.runePrime.delay) then return false, "invalid rune detonation" end
        if c.primaryMultiplier ~= nil and (not S.Finite(c.primaryMultiplier) or c.primaryMultiplier < 1
            or c.primaryMultiplier > 2 or (c.kind ~= "direct" and c.kind ~= "dot")) then
            return false, "invalid primary target multiplier"
        end
        if c.durationPerTarget ~= nil and (not S.Finite(c.durationPerTarget) or c.durationPerTarget <= 0
            or c.durationPerTarget > 5 or c.kind ~= "dot") then return false, "invalid target duration" end
        if c.maximumWhen ~= nil and (c.kind ~= "channel" or type(c.maximumWhen) ~= "string"
            or #c.maximumWhen > 128 or not c.linearRampMax) then return false, "invalid channel maximum" end
        if c.vinesCompletion ~= nil and (c.vinesCompletion ~= true or c.kind ~= "resource"
            or c.pool ~= "ultimate" or c.amount ~= 3 or c.delay ~= 10) then return false, "invalid vines completion" end
        if c.excludePreviousHeal ~= nil and (type(c.excludePreviousHeal) ~= "boolean" or c.kind ~= "heal"
            or c.targetMode ~= "lowest" or c.delay) then return false, "invalid heal selection" end
        if c.excludeSelf ~= nil and (type(c.excludeSelf) ~= "boolean" or (c.kind ~= "heal" and c.kind ~= "hot") or c.targetMode ~= "lowest") then
            return false, "invalid self exclusion"
        end
        if c.reactiveHeal ~= nil and (c.kind ~= "buff" or not validReactiveHeal(c.reactiveHeal)) then
            return false, "invalid reactive healing"
        end
        if c.channelHealing ~= nil and (type(c.channelHealing) ~= "boolean" or c.kind ~= "channel"
            or (c.targetMode ~= "group" and c.targetMode ~= "self") or not c.interval or not c.duration) then return false, "invalid healing channel" end
        if c.channelResources ~= nil then
            if c.kind ~= "channel" or not c.channelHealing or c.targetMode ~= "self" or type(c.channelResources) ~= "table" then
                return false, "invalid channel resources"
            end
            for pool, amount in pairs(c.channelResources) do
                if (pool ~= "magicka" and pool ~= "stamina") or not S.Finite(amount) or amount <= 0 or amount > 100000 then
                    return false, "invalid channel resource amount"
                end
            end
        end
        if c.channelStart ~= nil and (type(c.channelStart) ~= "boolean" or (c.kind ~= "buff" and c.kind ~= "shield") or not c.duration) then
            return false, "invalid channel-start buff"
        end
        if c.lowHealUltimate ~= nil or c.lowHealThreshold ~= nil then
            if c.kind ~= "heal" or not S.Finite(c.lowHealUltimate) or c.lowHealUltimate <= 0 or c.lowHealUltimate > 100
                or not S.Finite(c.lowHealThreshold) or c.lowHealThreshold <= 0 or c.lowHealThreshold > 1 then
                return false, "invalid low-health heal Ultimate"
            end
        end
        if c.refundOnHeal ~= nil then
            local r = c.refundOnHeal
            if c.kind ~= "heal" or type(r) ~= "table" or type(r.key) ~= "string" or #r.key > 128
                or (r.pool ~= "magicka" and r.pool ~= "stamina") or not S.Finite(r.threshold)
                or r.threshold <= 0 or r.threshold > 1 or not S.Finite(r.fraction) or r.fraction <= 0 or r.fraction > 1
                or not S.Finite(r.interval) or r.interval < 0.5 or not S.Finite(r.duration)
                or r.duration < r.interval or r.duration > 30 then return false, "invalid heal refund" end
        end
        if c.buffOnContact ~= nil and ((c.kind ~= "heal" and c.kind ~= "hot") or type(c.buffOnContact) ~= "boolean") then return false, "invalid contact buff" end
        if c.selfHealBonus ~= nil and ((c.kind ~= "heal" and c.kind ~= "hot") or not S.Finite(c.selfHealBonus) or c.selfHealBonus < 0 or c.selfHealBonus > 1) then return false, "invalid self healing bonus" end
        if c.onSelfHealBuffs ~= nil then
            if (c.kind ~= "heal" and c.kind ~= "hot") or type(c.onSelfHealBuffs) ~= "table" or #c.onSelfHealBuffs > 4 then return false, "invalid self heal buffs" end
            for _, buff in ipairs(c.onSelfHealBuffs) do
                if type(buff) ~= "table" or type(buff.name) ~= "string" or not S.Finite(buff.duration) or buff.duration <= 0 or buff.duration > 60 or not CombatCueEffects.NamedBuff(buff.name, buff.duration) then return false, "invalid self heal buff" end
            end
        end
        if c.onHealBuffs ~= nil then
            if (c.kind ~= "heal" and c.kind ~= "hot") or type(c.onHealBuffs) ~= "table" or #c.onHealBuffs > 4 then
                return false, "invalid heal buffs"
            end
            for _, buff in ipairs(c.onHealBuffs) do
                if type(buff) ~= "table" or type(buff.name) ~= "string" or not S.Finite(buff.duration)
                    or buff.duration <= 0 or buff.duration > 60
                    or not (CombatCueEffects.NamedBuff(buff.name, buff.duration) or buff.name == "minor heroism" or buff.name == "major heroism")
                    or (buff.below ~= nil and (not S.Finite(buff.below) or buff.below <= 0 or buff.below > 1)) then
                    return false, "invalid heal buff"
                end
            end
        end
        if c.onHealArmor ~= nil then
            local r = c.onHealArmor
            if c.kind ~= "heal" or type(r) ~= "table" or not S.Finite(r.fraction) or r.fraction <= 0
                or r.fraction > 1 or not S.Finite(r.duration) or r.duration < 1 or r.duration > 60 then
                return false, "invalid healing armor"
            end
        end
        if c.reactiveArmor ~= nil then
            local r = c.reactiveArmor
            if c.kind ~= "buff" or type(r) ~= "table" or r.breachDuration ~= 6
                or (r.cruxCooldown ~= nil and r.cruxCooldown ~= 5) then return false, "invalid reactive armor" end
        end
        if c.reactiveEclipse ~= nil then
            local r = c.reactiveEclipse
            if not validReactiveEclipse(r) or (r.mode == "heal" and c.kind ~= "buff")
                or (r.mode ~= "heal" and (c.kind ~= "debuff" or not c.target)) then
                return false, "invalid reactive eclipse"
            end
        end
        if c.healTargetKey ~= nil and ((c.kind ~= "heal" and c.kind ~= "hot") or type(c.healTargetKey) ~= "string"
            or #c.healTargetKey == 0 or #c.healTargetKey > 128 or c.targetMode ~= "lowest"
            or not S.Finite(c.healTargetDuration) or c.healTargetDuration < 1 or c.healTargetDuration > 60) then
            return false, "invalid locked heal target"
        end
        if c.healTargetSet ~= nil and (c.healTargetSet ~= true or not c.healTargetKey) then
            return false, "invalid locked heal target set"
        end
        if c.allyHealingBonus ~= nil and (c.kind ~= "heal" or c.targetMode ~= "group"
            or not S.Finite(c.allyHealingBonus) or c.allyHealingBonus < 0 or c.allyHealingBonus > 1
            or not S.Finite(c.allyNearFraction) or c.allyNearFraction < 0 or c.allyNearFraction > 1) then
            return false, "invalid nearby ally healing"
        end
        if not validDamageTakenByType(c.damageTakenByType) then return false, "invalid target damage types" end
        if not validRecovery(c.resourceRecovery) then return false, "invalid recovery effect" end
        if not validFlatRecovery(c.flatRecovery) then return false, "invalid flat recovery effect" end
        if c.onslaughtPercent ~= nil and (c.kind ~= "direct" or c.onslaughtPercent < 0.85
            or c.onslaughtPercent > 1 or c.onslaughtDuration ~= 8) then return false, "invalid Onslaught grant" end
        if c.mistProjectiles ~= nil and (c.kind ~= "buff" or c.key ~= "skill:mist:guard"
            or c.mistProjectiles ~= 3 or c.duration ~= 1) then return false, "invalid Mist Form guard" end
        if c.reflectProjectiles ~= nil and (c.kind ~= "buff" or c.reflectProjectiles ~= true or not c.autoBlock)
            then return false, "invalid projectile reflection" end
        if c.autoBlock ~= nil and (c.kind ~= "buff" or c.autoBlock ~= true or not c.duration or c.duration <= 0)
            then return false, "invalid automatic block" end
        if c.costOneHandShield ~= nil and (c.kind ~= "buff" or c.costOneHandShield ~= true or c.costReduction ~= 1)
            then return false, "invalid shield cost reduction" end
        if c.costFamilies ~= nil then
            if c.kind ~= "buff" or type(c.costFamilies) ~= "table" or not c.costReduction then return false, "invalid cost families" end
            for family, enabled in pairs(c.costFamilies) do
                if type(family) ~= "string" or enabled ~= true then return false, "invalid cost family" end
            end
        end
        if c.linkedDamageKey ~= nil and (c.kind ~= "heal" and c.kind ~= "hot"
            or type(c.linkedDamageKey) ~= "string" or #c.linkedDamageKey == 0 or #c.linkedDamageKey > 128) then
            return false, "invalid linked damage key"
        end
        if c.recordsDamageTick ~= nil and (type(c.recordsDamageTick) ~= "boolean"
            or c.recordsDamageTick and c.kind ~= "dot") then return false, "invalid damage tick tracking" end
        if c.statusBaseChance and (c.statusBaseChance < 0 or c.statusBaseChance > 1) then return false, "invalid status chance" end
        if c.flatMonsterDamage and (c.kind ~= "buff" or c.flatMonsterDamage < 0 or c.flatMonsterDamage > 1000) then
            return false, "invalid flat monster damage"
        end
        if c.necromancerOrDotBonus and (c.kind ~= "buff" or c.necromancerOrDotBonus < 0 or c.necromancerOrDotBonus > 0.5) then
            return false, "invalid sacrifice bonus"
        end
        if c.sacrificeArea ~= nil and type(c.sacrificeArea) ~= "boolean" then return false, "invalid sacrifice area" end
        if c.landslideExtra ~= nil and (type(c.landslideExtra) ~= "boolean" or (c.landslideExtra and c.kind ~= "dot")) then
            return false, "invalid Landslide trigger"
        end
        if c.directDamageBonus and (c.directDamageBonus < 0 or c.directDamageBonus > 1) then return false, "invalid direct damage bonus" end
        if c.projectileTakenMultiplier and (c.projectileTakenMultiplier < 0.1 or c.projectileTakenMultiplier > 1) then return false, "invalid projectile mitigation" end
        if c.areaTakenMultiplier and (c.areaTakenMultiplier < 0.1 or c.areaTakenMultiplier > 1) then return false, "invalid area mitigation" end
        if c.healthOrMagickaScale ~= nil and (c.healthOrMagickaScale ~= true or (c.kind ~= "shield" and c.kind ~= "heal"))
            or c.hybridScaleBaseline ~= nil and (not S.Finite(c.hybridScaleBaseline) or c.hybridScaleBaseline <= 0
                or not c.healthOrMagickaScale) then return false, "invalid hybrid scale" end
        if c.healthScaleBaseline and c.healthScaleBaseline <= 0 then return false, "invalid health scale baseline" end
        if c.resourceScaleBaseline and ((c.kind ~= "shield" and c.kind ~= "hot" and c.kind ~= "heal") or c.resourceScaleBaseline <= 0) then return false, "invalid resource scale baseline" end
        if c.endResource and (c.kind ~= "shield" or type(c.endResource) ~= "table"
            or c.endResource.kind ~= "resource" or (c.endResource.pool ~= "magicka" and c.endResource.pool ~= "stamina")
            or not S.Finite(c.endResource.amount) or c.endResource.amount <= 0) then return false, "invalid shield end resource" end
        if c.shieldHealthCap and (c.kind ~= "shield" or c.shieldHealthCap <= 0 or c.shieldHealthCap > 1) then return false, "invalid shield health cap" end
        if c.npcDelay and (c.kind ~= "direct" or not c.delay or c.npcDelay < c.delay or c.npcDelay > 30) then
            return false, "invalid NPC delay"
        end
        if c.healOnHitBarScaling ~= nil and (type(c.healOnHitBarScaling) ~= "boolean" or not c.healFlatOnHit) then
            return false, "invalid hit healing scale"
        end
        if (c.healPerAdditionalTarget or c.healAdditionalCap) and (c.kind ~= "direct" or not c.healFlatOnHit
            or not c.healPerAdditionalTarget or c.healPerAdditionalTarget < 0 or not c.healAdditionalCap
            or c.healAdditionalCap < 1 or c.healAdditionalCap > 7 or c.healAdditionalCap % 1 ~= 0) then
            return false, "invalid additional-target healing"
        end
        if c.maxTargets and (c.maxTargets < 1 or c.maxTargets > 8 or c.maxTargets % 1 ~= 0) then
            return false, "invalid target cap"
        end
        if c.guaranteedCritWindow and (c.guaranteedCritWindow <= 0 or c.guaranteedCritWindow > 30) then
            return false, "invalid guaranteed critical window"
        end
        if c.onHitFury then
            local f = c.onHitFury
            if c.kind ~= "direct" or type(f) ~= "table" or not S.Finite(f.threshold) or f.threshold <= 0 or f.threshold > 1
                or not S.Finite(f.window) or f.window <= 0 or f.window > 10 or type(f.explosion) ~= "table"
                or f.explosion.kind ~= "direct" or not S.Finite(f.explosion.amount) or f.explosion.amount <= 0
                or (f.refund and (not S.Finite(f.refund) or f.refund <= 0 or not S.Finite(f.refundWindow)
                    or f.refundWindow <= 0 or f.refundWindow > 10)) then return false, "invalid fury mark" end
        end
        if c.distanceBonus and (c.distanceBonus < 0 or c.distanceBonus > 2) then return false, "invalid distance bonus" end
        if c.distanceMeters and (c.distanceMeters < 1 or c.distanceMeters > 50) then return false, "invalid distance cap" end
        if c.ignoreArmor ~= nil and type(c.ignoreArmor) ~= "boolean" then return false, "invalid armor bypass" end
        if c.createsCorpse and ((c.kind ~= "direct" and not (c.kind == "buff" and c.necromancerOrDotBonus))
            or c.createsCorpse < 0.1 or c.createsCorpse > 60) then
            return false, "invalid corpse creation"
        end
        if c.heavyMonsterBonus and (c.heavyMonsterBonus < 0 or c.heavyMonsterBonus > 3) then return false, "invalid heavy bonus" end
        if c.offBalanceDuration and (c.offBalanceDuration <= 0 or c.offBalanceDuration > 15) then return false, "invalid off balance" end
        if (c.duration and c.duration < 0) or (c.delay and c.delay < 0)
            or (c.interval and c.interval < 0.1) then return false, "invalid effect timing" end
        if c.landingChance and (c.landingChance < 0 or c.landingChance > 1) then return false, "invalid landing chance" end
        if c.onHitDebuff ~= nil and (type(c.onHitDebuff) ~= "table" or type(c.onHitDebuff.name) ~= "string"
            or not S.Finite(c.onHitDebuff.duration) or c.onHitDebuff.duration <= 0 or c.onHitDebuff.duration > 60) then
            return false, "invalid hit debuff"
        end
        if c.onHitKillReward ~= nil then
            local reward = c.onHitKillReward
            if c.kind ~= "direct" or type(reward) ~= "table" or not S.Finite(reward.health)
                or reward.health <= 0 or not S.Finite(reward.duration) or reward.duration <= 0
                or reward.duration > 10 or (reward.key ~= nil and type(reward.key) ~= "string") then
                return false, "invalid hit kill reward" end
        end
        if c.deathReward ~= nil then
            local reward = c.deathReward
            if c.kind ~= "debuff" or not c.target or type(reward) ~= "table" or reward.fullHealth ~= true then
                return false, "invalid target death reward"
            end
            if reward.buff then
                local valid = S.ValidateAction({ key = "death-buff", bar = 1, effects = { reward.buff } })
                if not valid or reward.buff.kind ~= "buff" or not reward.buff.namedBuff then
                    return false, "invalid target death buff"
                end
            end
        end
        if c.onHitGrants ~= nil then
            local grants = c.onHitGrants
            ok, why = denseList(grants, "hit grants")
            if not ok or c.kind ~= "direct" or #grants > 4 then return false, why or "invalid hit grants" end
            for _, grant in ipairs(grants) do
                if type(grant) ~= "table" or (grant.kind ~= "dot" and grant.kind ~= "hot" and grant.kind ~= "buff" and grant.kind ~= "debuff")
                    or grant.onHitGrants or grant.onHitEffect or grant.onHitMechanic
                    or grant.delay or type(grant.key) ~= "string" then return false, "invalid hit grant" end
                local valid = S.ValidateAction({ key = "grant", bar = 1, effects = { grant } })
                if not valid then return false, "invalid hit grant" end
            end
        end
        if c.onHitHeal ~= nil then
            local h = c.onHitHeal
            if c.kind ~= "direct" or c.targetMode ~= "area" or type(h) ~= "table"
                or not S.Finite(h.amount) or h.amount <= 0 or not S.Finite(h.perTarget) or h.perTarget <= 0 or h.perTarget > 1
                or not S.Finite(h.cap) or h.cap < 1 or h.cap > 8 or h.cap % 1 ~= 0
                or not S.Finite(h.groupLimit) or h.groupLimit < 1 or h.groupLimit > 11 or h.groupLimit % 1 ~= 0 then
                return false, "invalid hit-scaled group healing"
            end
        end
        if c.onTargetHitBuff ~= nil then
            local r = c.onTargetHitBuff
            if c.kind ~= "debuff" or not c.target or type(r) ~= "table"
                or r.name ~= "minor expedition" or r.duration ~= 4 then return false, "invalid target-hit buff" end
        end
        if c.targetPowerBonus and (not c.target or c.targetPowerBonus < 0 or c.targetPowerBonus > 2000) then
            return false, "invalid target power bonus"
        end
        if c.targetPowerReduction and (not c.target or c.targetPowerReduction < 0 or c.targetPowerReduction > 2000) then
            return false, "invalid target power reduction"
        end
        if c.blockHealBonus and ((c.kind ~= "heal" and c.kind ~= "hot") or c.blockHealBonus < 0 or c.blockHealBonus > 3) then
            return false, "invalid block healing"
        end
        if c.guaranteedDirectCrit ~= nil and (c.kind ~= "buff" or type(c.guaranteedDirectCrit) ~= "boolean") then
            return false, "invalid direct critical buff"
        end
        if c.onHitEffect ~= nil then
            local h = c.onHitEffect
            if type(h) ~= "table" or h.kind ~= "debuff" or type(h.key) ~= "string"
                or not S.Finite(h.duration) or h.duration <= 0 or h.duration > 60
                or not S.Finite(h.damageMultiplier) or h.damageMultiplier < 1 or h.damageMultiplier > 5
                or (h.damageMultiplierPerStack ~= nil and (not S.Finite(h.damageMultiplierPerStack)
                    or h.damageMultiplierPerStack < 0 or h.damageMultiplierPerStack > 1)) then
                return false, "invalid hit effect"
            end
        end
        if c.onOffBalanceStack ~= nil then
            local m = c.onOffBalanceStack
            if c.kind ~= "direct" or type(m) ~= "table" or type(m.key) ~= "string" or #m.key > 128
                or type(m.gate) ~= "string" or #m.gate > 128 or not S.Finite(m.count)
                or m.count < 1 or m.count > 10 or m.count % 1 ~= 0 or not S.Finite(m.duration)
                or m.duration < 1 or m.duration > 60 or not S.Finite(m.cooldown)
                or m.cooldown < 1 or m.cooldown > 60 then return false, "invalid off-balance stacks" end
        end
        if c.onOffBalancePower ~= nil then
            local rule = c.onOffBalancePower
            if c.kind ~= "direct" or type(rule) ~= "table" or not S.Finite(rule.base) or rule.base <= 0 or rule.base > 5000
                or not S.Finite(rule.multiplier) or rule.multiplier < 1 or rule.multiplier > 5
                or not S.Finite(rule.duration) or rule.duration <= 0 or rule.duration > 60 then
                return false, "invalid Off Balance power"
            end
        end
        if c.onHitMechanic ~= nil then
            local m = c.onHitMechanic
            if type(m) ~= "table" or type(m.key) ~= "string" or not S.Finite(m.generate) or m.generate ~= 1
                or not S.Finite(m.cap) or m.cap < 1 or m.cap > 10 or m.cap % 1 ~= 0
                or not S.Finite(m.duration) or m.duration <= 0 or m.duration > 60
                or (m.onlyIfEmpty ~= nil and type(m.onlyIfEmpty) ~= "boolean")
                or (m.perTarget ~= nil and (m.perTarget ~= true or c.targetMode ~= "area")) then
                return false, "invalid hit mechanic"
            end
        end
        if c.mineHit ~= nil and (c.kind ~= "direct" or c.mineHit ~= true) then return false, "invalid mine hit" end
        if c.mineWard ~= nil and (c.kind ~= "shield" or c.mineWard ~= true) then return false, "invalid mine ward" end
        if c.onHitCostRefund ~= nil and (c.kind ~= "direct" or c.onHitCostRefund ~= "magicka") then
            return false, "invalid hit cost refund"
        end
        if c.onHitResources ~= nil then
            if (c.kind ~= "direct" and c.kind ~= "dot") or type(c.onHitResources) ~= "table" or #c.onHitResources > 3 then
                return false, "invalid hit resources"
            end
            for _, resource in ipairs(c.onHitResources) do
                if type(resource) ~= "table" or resource.kind ~= "resource"
                    or (resource.pool ~= "magicka" and resource.pool ~= "stamina" and resource.pool ~= "ultimate")
                    or not S.Finite(resource.amount) or resource.amount <= 0 or resource.amount > 10000 then
                    return false, "invalid hit resource"
                end
            end
        end
        if c.triggeredProc ~= nil then
            local p = c.triggeredProc
            if type(p) ~= "table" or c.kind ~= "buff" or type(c.key) ~= "string"
                or type(p.key) ~= "string" or type(p.name) ~= "string" or not S.Finite(p.cooldown)
                or p.cooldown < 0.5 or p.cooldown > 30 or type(p.trigger) ~= "table"
                or (p.trigger.event ~= "damage" and p.trigger.event ~= "heal") or p.trigger.activeEffect ~= c.key
                or type(p.activeBars) ~= "table" or type(p.effects) ~= "table" or #p.effects < 1 or #p.effects > 3 then
                return false, "invalid triggered skill proc"
            end
            local effect = p.effects[1]
            if type(effect) ~= "table" or (effect.kind ~= "direct" and effect.kind ~= "heal")
                or not S.Finite(effect.amount) or effect.amount <= 0 or not effect.isProc then
                return false, "invalid triggered skill effect"
            end
            for i = 2, #p.effects do
                local resource = p.effects[i]
                if type(resource) ~= "table" or resource.kind ~= "resource"
                    or (resource.pool ~= "magicka" and resource.pool ~= "stamina")
                    or not S.Finite(resource.amount) or resource.amount <= 0 or resource.amount > 10000 then
                    return false, "invalid triggered skill resource"
                end
            end
            if p.onTriggerMechanic then
                local m = p.onTriggerMechanic
                if type(m) ~= "table" or type(m.key) ~= "string" or m.generate ~= 1
                    or not S.Finite(m.cap) or m.cap < 1 or m.cap > 10 or m.cap % 1 ~= 0
                    or not S.Finite(m.duration) or m.duration <= 0 or m.duration > 60 then
                    return false, "invalid triggered skill mechanic"
                end
            end
        end
        if c.scaling ~= nil then
            ok, why = finiteFields(c.scaling, { "resource", "power", "health" }, "effect scaling")
            if not ok then return false, why end
        end
        if c.linkedHot ~= nil then
            ok, why = finiteFields(c.linkedHot, { "fraction", "interval", "duration" }, "linked heal")
            if not ok then return false, why end
            local h = c.linkedHot
            if type(h.key) ~= "string" or not h.fraction or h.fraction < 0 or h.fraction > 1
                or not h.interval or h.interval < 0.1 or not h.duration or h.duration <= 0
                or (h.targets ~= nil and h.targets ~= 1 and h.targets ~= 3) then
                return false, "invalid linked heal"
            end
        end
        if c.damageReturn ~= nil then
            local r = c.damageReturn
            if type(r) ~= "table" or (r.pool ~= "magicka" and r.pool ~= "stamina")
                or not S.Finite(r.fraction) or r.fraction <= 0 or r.fraction > 1
                or (c.kind ~= "direct" and c.kind ~= "dot") then return false, "invalid damage resource return" end
        end
        if c.execute ~= nil then
            ok, why = finiteFields(c.execute, { "threshold", "maxMultiplier" }, "effect execute")
            if not ok then return false, why end
            local curve = c.execute.curve
            if curve ~= nil then
                ok, why = denseList(curve, "execute curve")
                if not ok then return false, why end
                if #curve < 2 or #curve > 8 then return false, "invalid execute curve size" end
                local previous = -1
                for _, point in ipairs(curve) do
                    ok, why = finiteFields(point, { "health", "multiplier" }, "execute curve point")
                    if not ok then return false, why end
                    if not point.health or point.health < 0 or point.health > 1 or point.health <= previous
                        or not point.multiplier or point.multiplier < 1 or point.multiplier > 20 then
                        return false, "invalid execute curve point"
                    end
                    previous = point.health
                end
                if curve[#curve].multiplier ~= 1 then return false, "execute curve must end at baseline" end
            end
        end
    end
    if action.variants ~= nil then
        if variant then return false, "nested variants are unsupported" end
        ok, why = denseList(action.variants, "variants")
        if not ok then return false, why end
        for _, override in ipairs(action.variants) do
            if type(override) ~= "table" then return false, "invalid variant" end
            local candidate = { key = action.key, bar = action.bar }
            for key, value in pairs(override) do candidate[key] = value end
            ok, why = S.ValidateAction(candidate, true)
            if not ok then return false, why end
        end
    end
    return true
end
-- Validate equipment and passive proc definitions at the search boundary.
function S.ValidateProc(proc)
    if type(proc) ~= "table" or type(proc.effects) ~= "table" then return false, "missing proc effects" end
    if proc.pillagerRule ~= nil then
        local r, trigger = proc.pillagerRule, proc.trigger
        if type(r) ~= "table" or r.fraction ~= 0.02 or r.interval ~= 2 or r.duration ~= 10
            or r.radius ~= 12 or r.limit ~= 11 or r.cooldown ~= 45 or type(trigger) ~= "table"
            or trigger.event ~= "spend" or trigger.pool ~= "ultimate" or not trigger.inCombat
            or not trigger.ultimateAbility or #proc.effects ~= 0 then return false, "invalid Pillager rule" end
    end
    if proc.cleverRule ~= nil then
        local r = proc.cleverRule
        if type(r) ~= "table" or not S.Finite(r.power) or r.power <= 0 or r.power > 2000
            or not S.Finite(r.duration) or r.duration < 1 or r.duration > 60
            or type(proc.trigger) ~= "table" or proc.trigger.event ~= "manual-potion" then
            return false, "invalid Clever Alchemist rule"
        end
    end
    if proc.successionRule ~= nil then
        local r = proc.successionRule
        if type(r) ~= "table" or not S.Finite(r.power) or r.power <= 0 or r.power > 2000 or r.duration ~= 4
            or type(proc.trigger) ~= "table" or proc.trigger.event ~= "elemental-succession" then return false, "invalid Elemental Succession rule" end
    end
    if proc.karthRule ~= nil then
        local rule = proc.karthRule
        if type(rule) ~= "table" or not S.Finite(rule.amount) or rule.amount <= 0 or rule.amount > 5000
            or rule.interval ~= 1 or type(proc.trigger) ~= "table" or proc.trigger.event ~= "passive" then
            return false, "invalid Legacy of Karth rule"
        end
    end
    if proc.key ~= nil and type(proc.key) ~= "string" then return false, "invalid proc identity" end
    if proc.sulxanRule ~= nil then
        local rule = proc.sulxanRule
        if type(rule) ~= "table" or rule.rating ~= 2160 or rule.crit ~= 0.12 or rule.duration ~= 30
            or type(proc.trigger) ~= "table" or proc.trigger.event ~= "kill" or #proc.effects ~= 1
            or type(proc.effects[1]) ~= "table"
            or proc.effects[1].kind ~= "buff" or proc.effects[1].key ~= "set:sulxan:soul"
            or proc.effects[1].critRatingBonus ~= rule.rating or proc.effects[1].critBonus ~= rule.crit
            or proc.effects[1].duration ~= rule.duration or proc.effects[1].delay ~= 1 then
            return false, "invalid Sul-Xan soul rule"
        end
    end
    if proc.durationBonus ~= nil and (not S.Finite(proc.durationBonus) or proc.durationBonus < 0
        or proc.durationBonus > 1) then return false, "invalid duration bonus" end
    if proc.draugrkinRule ~= nil and not validDraugrkin(proc.draugrkinRule) then return false, "invalid Draugrkin rule" end
    if proc.titanbornRule ~= nil and not validTitanborn(proc.titanbornRule) then return false, "invalid Titanborn rule" end
    if proc.pyrebrandRule ~= nil then
        local r = proc.pyrebrandRule
        if type(r) ~= "table" or not S.Finite(r.light) or r.light <= 0 or r.light > 100000
            or not S.Finite(r.heavy) or r.heavy <= 0 or r.heavy > 100000
            or r.duration ~= 6 or r.cooldown ~= 10 or r.consume ~= 3 or r.execute ~= 2
            or r.threshold ~= 0.33 or r.bonus ~= 0.25 or not proc.trigger or proc.trigger.event ~= "pyrebrand" then
            return false, "invalid Pyrebrand rule"
        end
    end
    if proc.sergeantRule ~= nil then
        local rule = proc.sergeantRule
        if type(rule) ~= "table" or not S.Finite(rule.duration) or rule.duration <= 0 or rule.duration > 30
            or not S.Finite(rule.amount) or rule.amount <= 0 or rule.amount > 5000
            or not S.Finite(rule.cap) or rule.cap < 1 or rule.cap > 10 or rule.cap % 1 ~= 0 then
            return false, "invalid Sergeant's Focus rule"
        end
    end
    if proc.rallyingRule ~= nil then
        local r = proc.rallyingRule
        if type(r) ~= "table" then return false, "invalid Rallying Cry rule" end
        for _, field in ipairs({ "power", "resistance", "powerStep", "resistStep" }) do
            if not S.Finite(r[field]) or r[field] <= 0 then return false, "invalid Rallying Cry " .. field end
        end
        if r.power > 5000 or r.resistance > 10000 or r.powerStep > r.power or r.resistStep > r.resistance then
            return false, "invalid Rallying Cry bounds"
        end
    end
    if proc.seedRule ~= nil then
        local rule = proc.seedRule
        if type(rule) ~= "table" or not S.Finite(rule.cap) or rule.cap < 1 or rule.cap > 240 or rule.cap % 1 ~= 0
            or not S.Finite(rule.duration) or rule.duration < 0.1 or rule.duration > 30 then
            return false, "invalid seed rule"
        end
        for _, field in ipairs({ "baseCap", "extraStacks", "perMonster", "maxBonus", "monsters" }) do
            if rule[field] ~= nil and (not S.Finite(rule[field]) or rule[field] < 0 or rule[field] > 240) then
                return false, "invalid seed rule " .. field
            end
        end
    end
    if proc.zenRule ~= nil then
        local rule = proc.zenRule
        if type(rule) ~= "table" or not S.Finite(rule.duration) or rule.duration <= 0 or rule.duration > 60
            or not S.Finite(rule.perDot) or rule.perDot <= 0 or rule.perDot > 0.05
            or not S.Finite(rule.cap) or rule.cap < 1 or rule.cap > 10 or rule.cap % 1 ~= 0 then
            return false, "invalid Z'en rule"
        end
    end
    if proc.roaringRule ~= nil then
        local r = proc.roaringRule
        if type(r) ~= "table" or proc.key ~= "set:roaring-opportunist" or proc.cooldown ~= 22
            or r.spellPerSecond ~= 600 or r.magickaPerSecond ~= 6300 or r.maximum ~= 12
            or not proc.trigger or proc.trigger.event ~= "roaring-heavy" then return false, "invalid Roaring Opportunist rule" end
    end
    local ok, why = finiteFields(proc, { "cooldown", "readyAt", "delay" }, "proc")
    if not ok then return false, why end
    if not proc.cooldown or proc.cooldown < 0 or proc.cooldown > 300
        or (proc.readyAt and proc.readyAt < 0) or (proc.delay and proc.delay < 0) then return false, "invalid proc timing" end
    if proc.trigger ~= nil then
        ok, why = finiteFields(proc.trigger, { "chance", "minAmount", "maxDistance" }, "proc trigger")
        if not ok then return false, why end
        if (proc.trigger.chance and (proc.trigger.chance < 0 or proc.trigger.chance > 1))
            or (proc.trigger.minAmount and proc.trigger.minAmount < 0)
            or (proc.trigger.maxDistance and (proc.trigger.maxDistance <= 0 or proc.trigger.maxDistance > 100))
            or (proc.trigger.skillLineId ~= nil and (not S.Finite(proc.trigger.skillLineId) or proc.trigger.skillLineId <= 0))
            or (proc.trigger.onSkillDamage ~= nil and type(proc.trigger.onSkillDamage) ~= "boolean")
            or (proc.trigger.criticalAny ~= nil and type(proc.trigger.criticalAny) ~= "boolean")
            or (proc.trigger.weaponCritChance ~= nil and type(proc.trigger.weaponCritChance) ~= "boolean")
            or (proc.trigger.event ~= nil and type(proc.trigger.event) ~= "string") then return false, "invalid proc trigger" end
    end
    if proc.activeBars ~= nil then
        if type(proc.activeBars) ~= "table" then return false, "invalid proc bars" end
        for bar, active in pairs(proc.activeBars) do
            if (type(bar) ~= "number" and type(bar) ~= "string") or type(active) ~= "boolean" then
                return false, "invalid proc bar"
            end
        end
    end
    if proc.onTriggerMechanic ~= nil then
        local m = proc.onTriggerMechanic
        if type(m) ~= "table" or type(m.key) ~= "string" or m.generate ~= 1
            or not S.Finite(m.cap) or m.cap < 1 or m.cap > 10 or m.cap % 1 ~= 0
            or not S.Finite(m.duration) or m.duration <= 0 or m.duration > 60 then
            return false, "invalid proc mechanic"
        end
    end
    ok, why = S.ValidateAction({ key = "proc", bar = 1, effects = proc.effects })
    if not ok then return false, why end
    for _, effect in ipairs(proc.effects) do
        if effect.durationPerSpent and (not proc.trigger or proc.trigger.event ~= "spend" or proc.trigger.pool ~= "ultimate") then
            return false, "spend duration requires an ultimate-spend trigger"
        end
    end
    if proc.effectsByBar ~= nil then
        if type(proc.effectsByBar) ~= "table" then return false, "invalid per-bar proc effects" end
        for _, effects in pairs(proc.effectsByBar) do
            ok, why = S.ValidateAction({ key = "proc", bar = 1, effects = effects })
            if not ok or type(effects) ~= "table" then return false, why or "invalid per-bar proc effects" end
        end
    end
    if proc.monsterWeaponRule ~= nil then
        local r = proc.monsterWeaponRule
        if type(r) ~= "table" or not S.Finite(r.amount) or r.amount <= 0 or r.amount > 5000
            or not S.Finite(r.duration) or r.duration <= 0 or r.duration > 30 then return false, "invalid monster weapon rule" end
    end
    if proc.infallibleRule ~= nil and (type(proc.infallibleRule) ~= "table" or proc.infallibleRule.damage ~= 900
        or proc.infallibleRule.duration ~= 10) then return false, "invalid Infallible rule" end
    if proc.twiceRule ~= nil then
        local r = proc.twiceRule
        if type(r) ~= "table" or r.amount ~= 660 or r.duration ~= 5 or r.cap ~= 5 then return false, "invalid Twice-Fanged rule" end
    end
    for _, name in ipairs({ "stackRule", "boneRule", "kinrasRule", "tzogvinRule", "berserkRule", "kiltRule", "acuityRule" }) do
        local rule = proc[name]
        if rule ~= nil then
            ok, why = finiteFields(rule, { "duration", "interval", "cap", "amount", "delay", "immunity", "rating" }, name)
            if not ok then return false, why end
            if (rule.duration and rule.duration <= 0) or (rule.interval and rule.interval < 0.1)
                or (rule.cap and (rule.cap < 1 or rule.cap > 20 or rule.cap % 1 ~= 0)) then
                return false, "invalid " .. name
            end
            if name == "kiltRule" and (rule.duration ~= 20 or rule.cap ~= 10 or rule.loss ~= 5
                or not S.Finite(rule.crit) or rule.crit <= 0 or rule.crit > 0.05
                or not rule.rating or rule.rating <= 0 or rule.rating > 200) then return false, "invalid Kilt rule" end
            if name == "acuityRule" and (rule.duration ~= 4 or rule.cap ~= 5 or not S.Finite(rule.crit)
                or rule.crit <= 0 or rule.crit > 0.2 or not S.Finite(rule.lock) or rule.lock < 20 or rule.lock > 60) then
                return false, "invalid Acuity rule"
            end
        end
    end
    return true
end
-- Exact, bounded serialization of fields that affect future transitions.
-- If a state is too complex, skip deduplication for that state.
function S.FutureKey(state, ignoreSpendableCurrent)
    local fields = { "t", "bar", "pools", "effects", "pending", "stacks", "cooldowns", "procCooldowns",
        "procProbability", "procBranches", "shields", "groupPools", "targetDamage", "secondaryDamage", "secondaryEffects", "offBalanceUntil", "offBalanceImmuneUntil",
        "groupDeadCount", "resurrectionTargets", "resurrectionHealthBonus", "resurrectionUsed", "guardBond", "controlUntil", "controlUsed", "statusSequence", "dead", "randomState", "ultimateAttempts", "deathTriggered", "constitution", "cleanseEffects", "negativeEffects",
        "goliath", "scion", "overload", "frenzy", "mend", "heatCharge", "boneReady", "devoutGuardian", "calculatedDefense", "inkScribe", "manualBash", "manualBlock", "blockExhausted", "manualSprint", "sprintExhausted", "corpseExpiries", "selfCorpse", "graveLordUntil", "surpriseReadyAt", "burningReady", "combustion", "lastHealRecipient", "healTargets", "rewindHistory", "portalUsed", "resoluteDefense", "wildfire", "erudite", "steadfast", "malevolent", "veil", "cutthroat" }
    local future, seen, nodes = {}, {}, 0
    for _, field in ipairs(fields) do future[field] = state[field] end
    if ignoreSpendableCurrent then
        future.pools = {}
        for key, pool in pairs(state.pools or {}) do
            if key == "magicka" or key == "stamina" then
                local copy = {}
                for field, value in pairs(pool) do if field ~= "current" then copy[field] = value end end
                future.pools[key] = copy
            else future.pools[key] = pool end
        end
    end
    local function encode(value, depth)
        nodes = nodes + 1
        if nodes > 1200 or depth > 12 then return nil end
        local kind = type(value)
        if kind == "number" then return S.Finite(value) and ("n" .. string.format("%.17g", value) .. ";") or nil end
        if kind == "string" then
            if #value > 4096 then return nil end
            return "s" .. #value .. ":" .. value
        end
        if kind == "boolean" then return value and "t" or "f" end
        if kind == "nil" then return "z" end
        if kind ~= "table" or seen[value] then return nil end
        seen[value] = true
        local entries = {}
        for key, item in pairs(value) do
            local k, v = encode(key, depth + 1), encode(item, depth + 1)
            if not k or not v then seen[value] = nil; return nil end
            entries[#entries + 1] = k .. v
        end
        seen[value] = nil
        table.sort(entries)
        return "{" .. table.concat(entries) .. "}"
    end
    return encode(future, 0)
end

-- Park–Miller generator. State belongs to a rollout and is copied with it.
CombatCueProbability = {}
function CombatCueProbability.Roll(state, chance)
    if not S.Finite(chance) then return false end
    chance = S.Clamp(chance or 0, 0, 1)
    if chance <= 0 then return false end
    if chance >= 1 then return true end
    local seed = S.Finite(state.seed) and math.max(1, math.floor(state.seed)) or 1
    seed = (seed - 1) % 2147483646 + 1
    state.seed = (seed * 16807) % 2147483647
    return (state.seed - 1) / 2147483646 < chance
end

CombatCueResources = {}
local R = CombatCueResources
-- ESO combat recovery is commonly reported in two-second ticks. A tick phase
-- is optional and is used only by explicit sensitivity scenarios. Ordinary
-- forecasts retain the continuous estimate when the phase is unknown.
R.RecoveryPeriod = 2
local function hasTickPhase(pool)
    return S.Finite(pool.tickIn) and pool.tickIn > 0 and pool.tickIn <= R.RecoveryPeriod
end
function R.Advance(pools, seconds)
    if not S.Finite(seconds) or seconds <= 0 then return end
    for _, pool in pairs(pools) do
        local rate = pool.regen or 0
        if hasTickPhase(pool) then
            local first, period = pool.tickIn, R.RecoveryPeriod
            local ticks = seconds + 0.0000001 >= first
                and (1 + math.floor(math.max(0, seconds - first + 0.0000001) / period)) or 0
            pool.current = S.Clamp(pool.current + (rate > 0 and ticks * rate * period or rate * seconds), 0, pool.max)
            pool.tickIn = ticks > 0 and math.min(period, math.max(0.0000001, first + ticks * period - seconds))
                or first - seconds
        else
            pool.current = S.Clamp(pool.current + rate * seconds, 0, pool.max)
        end
    end
end
function R.CanPay(pools, costs)
    for key, cost in pairs(costs or {}) do
        if cost > 0 and (not pools[key] or pools[key].current < cost) then return false end
        if key == "health" and cost > 0 and pools[key] and pools[key].current <= cost then return false end
    end
    return true
end
-- Earliest affordability under constant recovery. Future procs and costs can change.
function R.TimeToAfford(pools, costs)
    local earliest, latest = 0, math.huge
    for key, cost in pairs(costs or {}) do
        if not S.Finite(cost) or cost < 0 then return nil end
        if cost > 0 then
            local pool = pools and pools[key]
            if not pool or not S.Finite(pool.current) or not S.Finite(pool.max) or pool.max <= 0
                or cost > pool.max or (key == "health" and cost >= pool.max) then return nil end
            local rate = pool.regen or 0
            if not S.Finite(rate) then return nil end
            local needed = cost + (key == "health" and 0.000001 or 0)
            if needed > pool.max then return nil end
            if pool.current < needed then
                if rate <= 0 then return nil end
                local delay = (needed - pool.current) / rate
                if hasTickPhase(pool) then
                    local ticks = math.ceil((needed - pool.current) / (rate * R.RecoveryPeriod) - 0.0000001)
                    delay = pool.tickIn + math.max(0, ticks - 1) * R.RecoveryPeriod
                end
                earliest = math.max(earliest, delay)
            elseif rate < 0 then
                latest = math.min(latest, (pool.current - needed) / -rate)
            end
        end
    end
    if earliest > latest then return nil end
    return earliest
end
function R.Pay(pools, costs)
    for key, cost in pairs(costs or {}) do
        if pools[key] then pools[key].current = S.Clamp(pools[key].current - cost, 0, pools[key].max) end
    end
end
-- Soft penalty only below the configured reserve. Actual unaffordable casts are rejected.
function R.Risk(pools, reserve)
    local risk = 0
    for key, pool in pairs(pools) do
        if key ~= "ultimate" and key ~= "health" and pool.max > 0 then
            local deficit = math.max(0, (reserve or 0) - pool.current / pool.max)
            risk = risk + deficit * deficit
        end
    end
    return risk
end
-- Integrate squared reserve deficits over time. Split at resource caps and
-- the reserve crossing so different cast lengths receive comparable costs.
function R.RiskIntegral(pools, reserve, seconds)
    reserve, seconds = S.Clamp(reserve or 0, 0, 1), math.max(0, seconds or 0)
    if reserve <= 0 or seconds <= 0 then return 0 end
    local total = 0
    for key, pool in pairs(pools) do
        if key ~= "health" and key ~= "ultimate" and pool.max > 0 and seconds > 0 then
            local initial, rate = pool.current / pool.max, (pool.regen or 0) / pool.max
            if hasTickPhase(pool) and rate > 0 then
                local a, step = math.max(0, reserve - initial), rate * R.RecoveryPeriod
                if a > 0 then
                    local first = math.min(seconds, pool.tickIn)
                    total = total + first * a * a
                    local rest = math.max(0, seconds - first)
                    local n = math.floor(rest / R.RecoveryPeriod)
                    local m = math.min(n, math.max(0, math.ceil(a / step) - 1))
                    -- Sum (a - k*step)^2 for the complete intervals below reserve.
                    total = total + R.RecoveryPeriod * (m * a * a - a * step * m * (m + 1)
                        + step * step * m * (m + 1) * (2 * m + 1) / 6)
                    local tail = math.max(0, a - (n + 1) * step)
                    total = total + (rest - n * R.RecoveryPeriod) * tail * tail
                end
            elseif initial < reserve or rate < 0 then
                local points = { 0, seconds }
                if rate ~= 0 then
                    for _, level in ipairs({ 0, reserve, 1 }) do
                        local t = (level - initial) / rate
                        if t > 0 and t < seconds then points[#points + 1] = t end
                    end
                end
                table.sort(points)
                local function deficit(t) return math.max(0, reserve - S.Clamp(initial + rate * t, 0, 1)) end
                for i = 2, #points do
                    local a, b = points[i - 1], points[i]
                    total = total + (b - a) / 6 * (deficit(a)^2 + 4 * deficit((a + b) / 2)^2 + deficit(b)^2)
                end
            end
        end
    end
    return total
end
function R.Forecast(pool, reserve, costPerSecond)
    if not pool or not pool.max or pool.max <= 0 then return nil end
    local drain = math.max(0, (costPerSecond or 0) - (pool.regen or 0))
    local floor = pool.max * math.max(0, math.min(1, reserve or 0))
    return { fraction = pool.current / pool.max, netDrain = drain,
        untilEmpty = pool.current <= 0 and 0 or (drain > 0 and pool.current / drain or nil),
        untilReserve = pool.current <= floor and 0 or (drain > 0 and (pool.current - floor) / drain or nil) }
end
-- Extrapolate the simulated net change, including recovery, refunds and caps.
-- Compare fractions when a bar swap changes the pool's maximum.
function R.ProjectedForecast(initial, final, reserve, seconds, spent)
    if not initial or not final or not S.Finite(seconds) or seconds <= 0
        or not S.Finite(initial.max) or initial.max <= 0 or not S.Finite(final.max) or final.max <= 0
        or not S.Finite(initial.current) or not S.Finite(final.current) then return nil end
    local change = (initial.current / initial.max * final.max - final.current) / seconds
    local forecast = R.Forecast(final, reserve, (final.regen or 0) + change)
    forecast.recordedSpendRate = math.max(0, spent or 0) / seconds
    forecast.netChangeRate = -change
    return forecast
end

-- Natural Ultimate gain follows a successful weapon attack. The hidden buff
-- is estimated from observed hits and independent projected weave attempts.
CombatCueUltimate = {}
local U = CombatCueUltimate
U.Duration, U.Rate = 8, 3
function U.Attempt(attempts, time, chance)
    chance = S.Clamp(chance or 0, 0, 1)
    for i = #attempts, 1, -1 do
        if attempts[i].time + U.Duration <= time then table.remove(attempts, i) end
    end
    if chance <= 0 then return end
    attempts[#attempts + 1] = { time = time, chance = chance }
    -- At most eight normal GCD attempts plus observed hits. Bound custom plans.
    if #attempts > 12 then table.remove(attempts, 1) end
end
function U.Advance(pool, attempts, from, untilTime, decisiveChance, enabled)
    if not pool or not attempts or #attempts == 0 or untilTime <= from then return 0 end
    -- Integrate the probability of at least one still-active attempt. Splitting
    -- at every expiry prevents credit beyond the hidden buff's estimated life.
    local points = { from, untilTime }
    for _, attempt in ipairs(attempts) do
        local expiry = attempt.time + U.Duration
        if attempt.time > from and attempt.time < untilTime then points[#points + 1] = attempt.time end
        if expiry > from and expiry < untilTime then points[#points + 1] = expiry end
    end
    table.sort(points)
    local gain = 0
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        local mid, inactive = (a + b) / 2, 1
        for _, attempt in ipairs(attempts) do
            if attempt.time <= mid and mid < attempt.time + U.Duration then inactive = inactive * (1 - attempt.chance) end
        end
        -- One base gain event per second can also trigger Decisive.
        if enabled ~= false then
            gain = gain + (b - a) * (U.Rate + S.Clamp(decisiveChance or 0, 0, 1)) * (1 - inactive)
        end
    end
    local before = pool.current
    pool.current = S.Clamp(pool.current + gain, 0, pool.max)
    for i = #attempts, 1, -1 do
        if attempts[i].time + U.Duration <= untilTime then table.remove(attempts, i) end
    end
    return pool.current - before
end

CombatCueEffects = {}
local E = CombatCueEffects
E.GroupBuffCache = {}
function E.Active(effect, t) return effect and effect.expires and effect.expires > t end
local namedGroups = {
    ["major berserk"] = "berserk", ["minor berserk"] = "berserk",
    ["major vulnerability"] = "vulnerability", ["minor vulnerability"] = "vulnerability",
    ["major protection"] = "protection", ["minor protection"] = "protection",
}
-- Named player buffs may originate from a group member or equipment.
local playerBuffs = {
    ["major brutality"] = { powerPercent = 0.20 }, ["minor brutality"] = { powerPercent = 0.10 },
    ["empower"] = { heavyMonsterBonus = 1.50 }, ["battle spirit"] = { battleSpirit = true },
    ["major berserk"] = { damageMultiplier = 1.10 }, ["minor berserk"] = { damageMultiplier = 1.05 },
    ["major evasion"] = { areaTakenMultiplier = 0.80 }, ["minor evasion"] = { areaTakenMultiplier = 0.90 },
    ["major protection"] = { damageTakenMultiplier = 0.90 }, ["minor protection"] = { damageTakenMultiplier = 0.95 },
    ["major resolve"] = { armorBonus = 5948 }, ["minor resolve"] = { armorBonus = 2974 },
    ["major force"] = { critBonus = 0.20 }, ["minor force"] = { critBonus = 0.10 },
    ["major courage"] = { powerBonus = 430 }, ["minor courage"] = { powerBonus = 215 },
    ["major slayer"] = { monsterDamageBonus = 0.10 }, ["minor slayer"] = { monsterDamageBonus = 0.05 },
    ["major aegis"] = { monsterTakenMultiplier = 0.90 }, ["minor aegis"] = { monsterTakenMultiplier = 0.95 },
    ["minor toughness"] = { maxHealthBonus = 0.1 },
    ["major mending"] = { healingDoneBonus = 0.16 }, ["minor mending"] = { healingDoneBonus = 0.08 },
    ["major vitality"] = { receivedBonus = 0.12 }, ["minor vitality"] = { receivedBonus = 0.06 },
    ["major defile"] = { receivedBonus = -0.12 }, ["minor defile"] = { receivedBonus = -0.06 },
    ["major expedition"] = { movementBonus = 0.30 }, ["minor expedition"] = { movementBonus = 0.15 },
    ["major savagery"] = { critChanceBonus = 0.12 }, ["major prophecy"] = { critChanceBonus = 0.12 },
    ["minor savagery"] = { critChanceBonus = 0.06 }, ["minor prophecy"] = { critChanceBonus = 0.06 },
    ["minor intellect"] = { resourceRecovery = { magicka = 0.15 } },
    ["minor endurance"] = { resourceRecovery = { stamina = 0.15 } },
    ["major endurance"] = { resourceRecovery = { stamina = 0.30 } },
    ["major fortitude"] = { resourceRecovery = { health = 0.30 } },
    ["minor fortitude"] = { resourceRecovery = { health = 0.15 } },
}
function E.NamedBuff(name, duration)
    if name == "major sorcery" then name = "major brutality"
    elseif name == "minor sorcery" then name = "minor brutality" end
    local definition = playerBuffs[name]
    if not definition or not S.Finite(duration) or duration <= 0 then return nil end
    local effect = { kind = "buff", key = (name:gsub(" ", "-")), trackName = name, duration = duration, namedBuff = true }
    for key, value in pairs(definition) do effect[key] = value end
    return effect
end
function E.IsNamedPower(name)
    return name == "major brutality" or name == "minor brutality" or name == "major sorcery" or name == "minor sorcery"
end
function E.PlayerBuffNames()
    return { "empower", "battle spirit", "major brutality", "minor brutality", "major sorcery", "minor sorcery", "major berserk", "minor berserk", "major protection", "minor protection",
        "major resolve", "minor resolve", "major force", "minor force", "major courage", "minor courage", "major evasion", "minor evasion",
        "major slayer", "minor slayer", "major aegis", "minor aegis",
        "minor toughness", "major mending", "minor mending", "major vitality", "minor vitality", "major defile", "minor defile", "major expedition", "minor expedition",
        "major savagery", "minor savagery", "major prophecy", "minor prophecy", "minor intellect", "minor endurance",
        "major endurance", "major fortitude", "minor fortitude" }
end
-- Identical named recovery buffs do not stack. Values are percentages of the
-- unbuffed recovery estimate, normalized against the observed live baseline.
function E.Recovery(effects, t, bar)
    local byName, result = {}, { health = 0, magicka = 0, stamina = 0 }
    for key, effect in pairs(effects or {}) do
        if E.Active(effect, t) and not effect.target and (not effect.slotted or not effect.activeBars or effect.activeBars[bar]) and effect.resourceRecovery then
            local name = effect.trackName or key
            local values = byName[name] or {}
            for _, pool in ipairs({ "health", "magicka", "stamina" }) do
                values[pool] = math.max(values[pool] or 0, effect.resourceRecovery[pool] or 0)
            end
            byName[name] = values
        end
    end
    for _, values in pairs(byName) do
        result.health = result.health + values.health
        result.magicka = result.magicka + values.magicka
        result.stamina = result.stamina + values.stamina
    end
    return result
end
function E.FlatRecovery(effects, t, bar)
    local result = { health = 0, magicka = 0, stamina = 0 }
    local groups = {}
    for _, effect in pairs(effects or {}) do
        if E.Active(effect, t) and not effect.target and (not effect.slotted or not effect.activeBars or effect.activeBars[bar]) and effect.flatRecovery then
            local group = effect.flatRecoveryGroup
            if group then
                local values = groups[group] or {}
                groups[group] = values
                for pool in pairs(result) do values[pool] = math.max(values[pool] or 0, effect.flatRecovery[pool] or 0) end
            else
                for pool in pairs(result) do result[pool] = result[pool] + (effect.flatRecovery[pool] or 0) end
            end
        end
    end
    for _, values in pairs(groups) do
        for pool in pairs(result) do result[pool] = result[pool] + (values[pool] or 0) end
    end
    return result
end
-- Movement utility is credited only during an explicitly requested window.
-- Duplicate sources of the same named buff do not stack.
function E.MovementSeconds(effects, from, untilTime, demandUntil)
    local ending = math.min(untilTime, demandUntil or 0)
    if ending <= from then return 0 end
    local groups = {}
    for _, effect in pairs(effects or {}) do
        local name = effect.trackName
        if not effect.target and effect.movementBonus and (name == "major expedition" or name == "minor expedition") then
            groups[name] = math.max(groups[name] or 0, math.max(0, math.min(ending, effect.expires or 0) - from))
        end
    end
    return (groups["major expedition"] or 0) * 0.30 + (groups["minor expedition"] or 0) * 0.15
end
-- Count distinct named Major/Minor buffs. Aliases merged by Update 51 count once.
local buffAliases = { ["major sorcery"] = "major brutality", ["minor sorcery"] = "minor brutality",
    ["major prophecy"] = "major savagery", ["minor prophecy"] = "minor savagery" }
local function buffTier(name)
    if type(name) ~= "string" then return nil end
    local canonical = buffAliases[name] or name
    local tier = canonical:match("^(major) ") or canonical:match("^(minor) ")
    return tier, canonical
end
-- Enemy buffs are tracked separately from the player's buff count.
function E.ObserveTargetBuffTiers(effects, names)
    for name, visible in pairs(names or {}) do
        local tier, canonical = buffTier(name)
        if tier and visible.buff and S.Finite(visible.remaining) and visible.remaining > 0 then
            effects["target-tier:" .. canonical] = { expires = visible.remaining, trackName = canonical,
                target = true, targetBuffTier = tier }
        end
    end
end
function E.ObserveBuffTiers(effects, names)
    for name, visible in pairs(names or {}) do
        local tier, canonical = buffTier(name)
        if tier and visible.buff and S.Finite(visible.remaining) and visible.remaining > 0 then
            local key = "observed-tier:" .. canonical
            local prior = effects[key]
            if not prior or prior.expires < visible.remaining then
                effects[key] = { expires = visible.remaining, trackName = canonical, namedBuff = true }
            end
        end
    end
end
-- Convert observable unit effects into snapshot-relative, recognized buffs.
function E.ObservedBuffs(names)
    local effects = {}
    for _, name in ipairs(E.PlayerBuffNames()) do
        local visible = names and names[name]
        if visible and S.Finite(visible.remaining) and visible.remaining > 0 then
            local buff = E.NamedBuff(name, visible.remaining)
            buff.expires = visible.remaining
            effects[buff.key] = buff
        end
    end
    return effects
end
local targetDebuffs = {
    ["major breach"] = { armorReduction = 5948 }, ["minor breach"] = { armorReduction = 2974 },
    ["cutthroat's focus"] = { damageMultiplier = 1.05 },
    ["major vulnerability"] = { damageMultiplier = 1.10 }, ["minor vulnerability"] = { damageMultiplier = 1.05 },
    ["major brittle"] = { targetCritBonus = 0.20 }, ["minor brittle"] = { targetCritBonus = 0.10 },
    ["minor uncertainty"] = { targetCritChanceReduction = 0.06 },
    ["minor enervation"] = { targetCritDamageReduction = 0.10 },
    ["major maim"] = { targetMaim = 0.10 }, ["minor maim"] = { targetMaim = 0.05 },
    ["major cowardice"] = { targetPowerReduction = 430 }, ["minor cowardice"] = { targetPowerReduction = 215 },
    ["major defile"] = { receivedBonus = -0.12 }, ["minor defile"] = { receivedBonus = -0.06 },
    ["minor lifesteal"] = {},
    ["minor magickasteal"] = {},
    ["flame weakness"] = { targetCritBonus = 0.05 }, ["shock weakness"] = { targetCritBonus = 0.05 },
    ["frost weakness"] = { targetCritBonus = 0.05 },
}
function E.NamedDebuff(name, duration)
    local definition = targetDebuffs[name]
    if not definition or not S.Finite(duration) or duration <= 0 then return nil end
    local effect = { kind = "debuff", key = (name:gsub(" ", "-")), trackName = name, duration = duration, target = true }
    for key, value in pairs(definition) do effect[key] = value end
    return effect
end
function E.TargetDebuffNames()
    return { "cutthroat's focus", "major breach", "minor breach", "major vulnerability", "minor vulnerability", "major brittle", "minor brittle",
        "minor uncertainty", "minor enervation",
        "major maim", "minor maim", "major cowardice", "minor cowardice", "major defile", "minor defile", "minor lifesteal", "minor magickasteal",
        "flame weakness", "shock weakness", "frost weakness" }
end
-- Preserve the probability of at least one recent qualifying hit.
function E.TriggeredDebuff(effects, name, duration, chance, now)
    if not S.Finite(chance) or chance <= 0 or not S.Finite(duration) or duration <= 0 or duration > 60 then return end
    local key = "triggered:" .. tostring(name)
    local effect = effects[key]
    if not effect or not effect.statusAttempts then
        effect = E.NamedDebuff(name, duration)
        if not effect then return end
        effect.statusAttempts, effects[key] = {}, effect
    end
    local attempts = {}
    for _, attempt in ipairs(effect.statusAttempts) do
        if attempt.expires > now then attempts[#attempts + 1] = attempt end
    end
    if #attempts >= 32 then table.remove(attempts, 1) end
    attempts[#attempts + 1] = { expires = now + duration, chance = S.Clamp(chance, 0, 1) }
    effect.statusAttempts, effect.expires = attempts, now + duration
end
-- Status procs have a four-second lifetime. Keep independent attempts so
-- repeated hits contribute their probability of at least one active proc.
E.StatusNames = { fire = "burning", cold = "chilled", shock = "concussed", poison = "poisoned",
    disease = "diseased", bleed = "hemorrhaging", magic = "overcharged", physical = "sundered" }
-- Track distinct status families for effects that depend on the target's status count.
function E.TrackStatus(effects, damageType, chance, now, duration)
    if not E.StatusNames[damageType] or not S.Finite(chance) or chance <= 0 then return end
    local key = "status-count:" .. damageType
    local effect = effects[key] or { statusCountFamily = damageType, statusAttempts = {}, target = true }
    local attempts = {}
    for _, attempt in ipairs(effect.statusAttempts) do
        if attempt.expires > now then attempts[#attempts + 1] = attempt end
    end
    if #attempts >= 32 then table.remove(attempts, 1) end
    local ending = now + (duration or 4)
    attempts[#attempts + 1] = { expires = ending, chance = S.Clamp(chance, 0, 1) }
    effect.statusAttempts, effect.expires = attempts, math.max(effect.expires or 0, ending)
    effects[key] = effect
end
function E.StatusProc(effects, damageType, chance, now, frostStaff, tundrasDuration)
    if not S.Finite(chance) or chance <= 0 then return end
    chance = S.Clamp(chance, 0, 1)
    local names = damageType == "physical" and { "minor breach", "sunderer" }
        or damageType == "shock" and { "minor vulnerability" }
        or damageType == "magic" and { "minor magickasteal" }
        or damageType == "cold" and (frostStaff and { "minor maim", "minor brittle" } or { "minor maim" }) or {}
    if damageType == "cold" and S.Finite(tundrasDuration) and tundrasDuration > 0 then
        names[#names + 1] = "major brittle"
    end
    for _, name in ipairs(names) do
        local duration = name == "major brittle" and tundrasDuration or 4
        local key = "status-buff:" .. name
        local effect = effects[key]
        if not effect or not effect.statusAttempts then
            effect = name == "sunderer" and { trackName = name, powerBonus = 100 }
                or E.NamedDebuff(name, duration)
            effect.statusAttempts, effects[key] = {}, effect
        end
        local attempts = {}
        for _, attempt in ipairs(effect.statusAttempts) do
            if attempt.expires > now then attempts[#attempts + 1] = attempt end
        end
        if #attempts >= 32 then table.remove(attempts, 1) end
        attempts[#attempts + 1] = { expires = now + duration, chance = chance }
        effect.statusAttempts, effect.expires = attempts, now + duration
    end
end
local function statusChance(effect, t)
    if not effect.statusAttempts then return 1 end
    local failure = 1
    for _, attempt in ipairs(effect.statusAttempts) do
        if attempt.expires > t then failure = failure * (1 - attempt.chance) end
    end
    return 1 - failure
end
function E.Chance(effects, name, t)
    local chance = 0
    for key, effect in pairs(effects) do
        local track = effect.trackName or (type(key) == "string" and key:gsub("-", " ") or "")
        if track == name and E.Active(effect, t) then chance = math.max(chance, statusChance(effect, t)) end
    end
    return chance
end
local function expectedStatus(effect, t)
    if not effect.statusAttempts then return effect end
    local chance, adjusted = statusChance(effect, t), {}
    for key, value in pairs(effect) do adjusted[key] = value end
    for _, key in ipairs({ "armorReduction", "targetCritBonus", "powerBonus", "targetMaim" }) do
        if effect[key] then adjusted[key] = effect[key] * chance end
    end
    if effect.damageMultiplier then adjusted.damageMultiplier = 1 + (effect.damageMultiplier - 1) * chance end
    return adjusted
end
-- Count distinct modeled skill DoTs on the current target. Ground coverage
-- and unobserved status DoTs remain assumptions.
function E.ZenDotCount(effects, t, cap)
    local count, seen = 0, {}
    for key, effect in pairs(effects or {}) do
        local tick = effect.component
        if E.Active(effect, t) and tick and tick.skillDot and not tick.isProc and not tick.pet and not tick.statusEffect then
            local source = effect.sourceId or key
            if not seen[source] then
                seen[source], count = true, count + 1
                if count >= (cap or 5) then return count end
            end
        end
    end
    return count
end
function E.ZenIntegral(effects, from, untilTime)
    local mark = effects and effects["set:zens:touch"]
    if not mark or not mark.zenRule or mark.expires <= from then return 0 end
    local ending = math.min(untilTime, mark.expires)
    if ending <= from then return 0 end
    local points = { from, ending }
    for _, effect in pairs(effects) do
        if effect.component and effect.component.skillDot and effect.expires > from and effect.expires < ending then
            points[#points + 1] = effect.expires
        end
    end
    table.sort(points)
    local total = 0
    for i = 1, #points - 1 do
        total = total + (points[i + 1] - points[i])
            * E.ZenDotCount(effects, points[i], mark.zenRule.cap) * mark.zenRule.perDot
    end
    return total
end
function E.Modifiers(effects, t, pools, bar, stacks)
    local result = { siegeReduction = 0, damageMultiplier = 1, healingMultiplier = 1, shieldMultiplier = 1, armorReduction = 0, powerMultiplier = 1, penetrationBonus = 0,
        armorBonus = 0, critResistanceBonus = 0, blockBonus = 0, damageTakenMultiplier = 1, petDamageMultiplier = 1, critBonus = 0, critChanceBonus = 0, powerBonus = 0,
        monsterDamageBonus = 0, monsterTakenMultiplier = 1, targetCritBonus = 0, heavyMonsterBonus = 0 }
    if stacks and CombatCueMechanics then
        result.cruxCount = math.min(3, CombatCueMechanics.Count(stacks, "name:crux", t))
    end
    local named, namedArmor, namedBreach, namedCrit, namedPower, namedSlayer, namedAegis, namedBrittle = {}, {}, {}, {}, {}, {}, {}, {}
    local powerTiers, namedPowerMultiplier = {}, 1
    local namedReceived, namedChance, statusCounts, namedMaim, namedWeakness = {}, {}, nil, {}, {}
    local namedTypeTaken, namedMending, healingDone = {}, {}, 0
    local namedEvasion, stormBonus = {}, nil
    local tierNames, majorBuffCount, minorBuffCount = {}, 0, 0
    local targetTierNames, targetMajor, targetMinor = {}, 0, 0
    for key, e in pairs(effects) do
        if E.Active(e, t) and (not e.slotted or not e.activeBars or e.activeBars[bar]) then
            if e.successionTrials and e.successionElement then
                local mass = 0
                for _, trial in ipairs(e.successionTrials) do
                    if trial.expires > t then mass = mass + trial.chance end
                end
                result.successionPower = result.successionPower or {}
                result.successionPower[e.successionElement] = (result.successionPower[e.successionElement] or 0)
                    + math.min(1, mass) * e.successionPower
            end
            result.siegeReduction = math.max(result.siegeReduction, e.siegeReduction or 0)
            if e.acuityBranches and CombatCueBonuses then
                local expected = CombatCueBonuses.AcuityAt(e.acuityBranches, t) * (e.acuityCrit or 0)
                result.critChanceBonus = result.critChanceBonus + expected
                result.acuityExpected, result.acuityBranches, result.acuityCrit, result.acuityTime =
                    expected, e.acuityBranches, e.acuityCrit, t
            end
            if e.landslide and CombatCuePassives then
                local bonus = CombatCuePassives.LandslideAt(e.landslide, t) * e.landslide.perStack
                if e.landslide.mastery then result.landslidePotency = 1 + bonus
                else result.landslideBonus = bonus end
            end
            if e.healthScaledBonus and pools and pools.health and pools.health.max > 0 then
                local ratio = S.Clamp(pools.health.current / pools.health.max, 0, 1)
                local bonus = e.healthScaledBonus * ratio
                result.damageMultiplier = result.damageMultiplier * (1 + bonus)
                result.damageTakenMultiplier = result.damageTakenMultiplier * (1 + bonus)
            end
            if e.target and e.targetPowerBonus then
                result.targetPowerBonus = math.max(result.targetPowerBonus or 0, e.targetPowerBonus)
            end
            if e.heatShock then
                local count = 0
                for _, expires in ipairs(e.heatShock.stacks) do if expires > t then count = count + 1 end end
                result.targetFlatDamage = (result.targetFlatDamage or 0) + count * e.heatShock.flat
            end
            result.flatMonsterDamage = (result.flatMonsterDamage or 0) + (e.flatMonsterDamage or 0)
            result.templarFlatDamage = math.max(result.templarFlatDamage or 0, e.templarFlatDamage or 0)
            result.monsterWeaponFlatBonus = (result.monsterWeaponFlatBonus or 0) + (e.monsterWeaponFlatBonus or 0)
            if not e.activeBars or e.activeBars[bar] then result.heavyMonsterFlatBonus = math.max(result.heavyMonsterFlatBonus or 0, e.heavyMonsterFlatBonus or 0) end
            result.heavyFlatBonus = math.max(result.heavyFlatBonus or 0, e.heavyFlatBonus or 0)
            result.necromancerOrDotBonus = math.max(result.necromancerOrDotBonus or 0, e.necromancerOrDotBonus or 0)
            if e.seaSerpentRule and e.activeBars and e.activeBars[bar] and pools and pools.health
                and pools.health.max > 0 and pools.health.current >= pools.health.max
                and not E.Active(effects["set:serpents-rebuke"] or {}, t) then
                result.damageTakenMultiplier = result.damageTakenMultiplier * (1 - e.seaSerpentRule.reduction)
            end
            if e.incomingHitCap then result.incomingHitCap = math.min(result.incomingHitCap or 1, e.incomingHitCap) end
            if e.noUltimate then result.noUltimate = true end
            if e.ignoreArmorDirect then result.ignoreArmorDirect = true end
            if e.autoBlock then result.autoBlock = true end
            result.blockBonus = math.max(result.blockBonus, e.blockBonus or 0)
            result.sacredGroundBlock = math.max(result.sacredGroundBlock or 0, e.sacredGroundBlock or 0)
            result.blockCostReduction = math.max(result.blockCostReduction or 0, e.blockCostReduction or 0)
            result.directDamageBonus = math.max(result.directDamageBonus or 0, e.directDamageBonus or 0)
            local areaName = e.trackName or (type(key) == "string" and key:gsub("-", " ") or "")
            if (areaName == "major evasion" or areaName == "minor evasion") and e.areaTakenMultiplier then
                namedEvasion[areaName] = math.min(namedEvasion[areaName] or 1, e.areaTakenMultiplier)
            else
                result.areaTakenMultiplier = math.min(result.areaTakenMultiplier or 1, e.areaTakenMultiplier or 1)
            end
            if e.reflectProjectiles then result.projectileTakenMultiplier = 0
            else result.projectileTakenMultiplier = math.min(result.projectileTakenMultiplier or 1, e.projectileTakenMultiplier or 1) end
            if e.statusCountFamily then
                statusCounts = statusCounts or {}
                statusCounts[e.statusCountFamily] = math.max(statusCounts[e.statusCountFamily] or 0, statusChance(e, t))
            end
            if e.trackName == "minor brittle" and e.target then
                result.minorBrittleChance = math.max(result.minorBrittleChance or 0, statusChance(e, t))
            end
            e = expectedStatus(e, t)
            local rule = e.resourceScaledMonster
            local pool = rule and pools and pools[rule.pool]
            if pool and pool.max > 0 and e.activeBars and e.activeBars[bar] then
                local missing = 1 - S.Clamp(pool.current / pool.max, 0, 1)
                result.monsterDamageBonus = result.monsterDamageBonus + rule.maximum
                    * S.Clamp(missing / math.max(0.01, 1 - rule.threshold), 0, 1)
            end
            if e.draugrkinRule and e.activeBars and e.activeBars[bar] then
                result.outgoingFlatDamage = (result.outgoingFlatDamage or 0) + e.draugrkinRule.damage
                result.draugrkinHealingPenalty = (result.draugrkinHealingPenalty or 0) + e.draugrkinRule.healing
            end
            if e.titanbornRule and e.activeBars and e.activeBars[bar] then
                local health = pools and pools.health
                local fraction = health and health.max > 0 and health.current / health.max or 1
                local factor = e.inCombat and (fraction < 0.5 and 4 or fraction < 0.75 and 2 or 1) or 1
                result.powerBonus = result.powerBonus + e.titanbornRule.power * factor
                result.penetrationBonus = result.penetrationBonus + e.titanbornRule.penetration * factor
            end
            rule = e.resourceScaledPower
            pool = rule and pools and pools[rule.pool]
            if pool and pool.max > 0 and e.activeBars and e.activeBars[bar] then
                local missing = 1 - S.Clamp(pool.current / pool.max, 0, 1)
                result.powerBonus = result.powerBonus + rule.maximum
                    * S.Clamp(missing / math.max(0.01, 1 - rule.threshold), 0, 1)
            end
            local name = e.trackName or (type(key) == "string" and key:gsub("-", " ") or "")
            if e.targetBuffTier and not targetTierNames[name] then
                targetTierNames[name] = true
                if e.targetBuffTier == "major" then targetMajor = targetMajor + 1
                elseif e.targetBuffTier == "minor" then targetMinor = targetMinor + 1 end
            end
            if e.namedBuff and not e.target then
                local tier, canonical = buffTier(name)
                if tier and not tierNames[canonical] then
                    tierNames[canonical] = true
                    if tier == "major" then majorBuffCount = majorBuffCount + 1 else minorBuffCount = minorBuffCount + 1 end
                end
            end
            if e.fatedDamageBonus then result.fatedDamageBonus = math.max(result.fatedDamageBonus or 0, e.fatedDamageBonus) end
            if e.cycleUnending then
                result.cycleUnending = e.cycleUnending
                local health = pools and pools.health
                result.playerHealth = health and health.max > 0 and S.Clamp(health.current / health.max, 0, 1) or 1
            end
            if name == "empower" then result.heavyMonsterBonus = math.max(result.heavyMonsterBonus, e.heavyMonsterBonus or 0) end
            if name == "battle spirit" or e.battleSpirit then result.battleSpirit = true end
            if e.stormRamp then
                local r = e.stormRamp
                local stacks = math.max(0, math.min(r.cap, math.floor((t - (e.appliedAt or 0)) / r.interval + 0.00001)))
                local bonus = stacks * (r.step or 0)
                local battleBonus = stacks * (r.battleStep or 0)
                stormBonus = { normal = math.max(type(stormBonus) == "table" and stormBonus.normal or 0, bonus),
                    battle = math.max(type(stormBonus) == "table" and stormBonus.battle or 0, battleBonus) }
            end
            if e.receivedBonus and not e.target then
                local previous = namedReceived[name]
                if not previous or math.abs(e.receivedBonus) > math.abs(previous) then
                    namedReceived[name] = e.receivedBonus
                end
            end
            local group = namedGroups[name]
            if group then
                local value
                if group == "protection" then
                    value = e.damageTakenMultiplier
                    result.damageMultiplier = result.damageMultiplier * (e.damageMultiplier or 1)
                else
                    value = e.damageMultiplier
                    result.damageTakenMultiplier = result.damageTakenMultiplier * (e.damageTakenMultiplier or 1)
                end
                if value then
                    local previous = named[name]
                    if not previous or math.abs(value - 1) > math.abs(previous - 1) then named[name] = value end
                end
            else
                result.damageMultiplier = result.damageMultiplier * (e.damageMultiplier or 1)
                result.damageTakenMultiplier = result.damageTakenMultiplier * (e.damageTakenMultiplier or 1)
            end
            result.healingMultiplier = result.healingMultiplier * (e.healingMultiplier or 1)
            if e.healingDoneBonus then
                if name == "major mending" or name == "minor mending" then
                    namedMending[name] = math.max(namedMending[name] or 0, e.healingDoneBonus)
                else healingDone = healingDone + e.healingDoneBonus end
            end
            result.shieldMultiplier = result.shieldMultiplier * (e.shieldMultiplier or 1)
            local breach = e.armorReduction
            if e.breachTrials and e.breachDuration and breach then
                local miss = 1
                for _, trial in ipairs(e.breachTrials) do
                    if trial.at + e.breachDuration > t then miss = miss * (1 - trial.chance) end
                end
                breach = breach * (1 - miss)
            end
            if (name == "major breach" or name == "minor breach") and breach then
                namedBreach[name] = math.max(namedBreach[name] or 0, breach)
            else
                result.armorReduction = result.armorReduction + (breach or 0)
            end
            if e.target and e.armorReductionPhysical then
                result.armorReductionPhysical = (result.armorReductionPhysical or 0) + e.armorReductionPhysical
            end
            if e.target and e.armorReductionSpell then
                result.armorReductionSpell = (result.armorReductionSpell or 0) + e.armorReductionSpell
            end
            if not e.target and e.armorBonusPhysical then
                result.armorBonusPhysical = (result.armorBonusPhysical or 0) + e.armorBonusPhysical
            end
            if not e.target and e.armorBonusSpell then
                result.armorBonusSpell = (result.armorBonusSpell or 0) + e.armorBonusSpell
            end
            if e.target and e.targetCritChanceReduction then
                result.targetCritChanceReduction = math.max(result.targetCritChanceReduction or 0, e.targetCritChanceReduction)
            end
            if e.target and e.targetCritDamageReduction then
                result.targetCritDamageReduction = math.max(result.targetCritDamageReduction or 0, e.targetCritDamageReduction)
            end
            result.powerMultiplier = result.powerMultiplier * (e.powerMultiplier or 1)
            local powerName = buffAliases[e.trackName] or e.trackName
            if e.powerPercent and (powerName == "major brutality" or powerName == "minor brutality") then
                powerTiers[powerName] = math.max(powerTiers[powerName] or 0, e.powerPercent)
                namedPowerMultiplier = namedPowerMultiplier * (e.powerMultiplier or 1)
            end
            result.penetrationBonus = result.penetrationBonus + (e.penetrationBonus or 0)
            result.timedPowerPercent = math.max(result.timedPowerPercent or 0, e.timedPowerPercent or 0)
            result.directPenetrationBonus = math.max(result.directPenetrationBonus or 0, e.directPenetrationBonus or 0)
            if e.onslaughtCrit then result.onslaughtCrit = true end
            result.classDamageBonus = math.max(result.classDamageBonus or 0, e.classDamageBonus or 0)
            result.fightersStaminaBonus = math.max(result.fightersStaminaBonus or 0, e.fightersStaminaBonus or 0)
            result.weaponAttackBonus = math.max(result.weaponAttackBonus or 0, e.weaponAttackBonus or 0)
            if (name == "major resolve" or name == "minor resolve") and e.armorBonus then
                namedArmor[name] = math.max(namedArmor[name] or 0, e.armorBonus)
            else
                result.armorBonus = result.armorBonus + (e.armorBonus or 0)
            end
            result.aegisArmor = math.max(result.aegisArmor or 0, e.aegisArmor or 0)
            result.maxResourceBonus = math.max(result.maxResourceBonus or 0, e.maxResourceBonus or 0)
            result.nothingWastedBonus = math.max(result.nothingWastedBonus or 0, e.nothingWastedBonus or 0)
            result.maxHealthBonus = math.max(result.maxHealthBonus or 0, e.maxHealthBonus or 0)
            result.maxMagickaBonus = math.max(result.maxMagickaBonus or 0, e.maxMagickaBonus or 0)
            result.maxStaminaBonus = math.max(result.maxStaminaBonus or 0, e.maxStaminaBonus or 0)
            result.critResistanceBonus = result.critResistanceBonus + (e.critResistanceBonus or 0)
            result.petDamageMultiplier = result.petDamageMultiplier * (e.petDamageMultiplier or 1)
            result.tormentorMultiplier = math.max(result.tormentorMultiplier or 1, e.tormentorMultiplier or 1)
            local chanceTier = (name == "major savagery" or name == "major prophecy") and "major"
                or (name == "minor savagery" or name == "minor prophecy") and "minor"
            if chanceTier and e.critChanceBonus then
                namedChance[chanceTier] = math.max(namedChance[chanceTier] or 0, e.critChanceBonus)
            else result.critChanceBonus = result.critChanceBonus + (e.critChanceBonus or 0) end
            if (name == "major force" or name == "minor force") and e.critBonus then
                namedCrit[name] = math.max(namedCrit[name] or 0, e.critBonus)
            else
                result.critBonus = result.critBonus + (e.critBonus or 0)
            end
            if (name == "major courage" or name == "minor courage" or name == "sunderer") and e.powerBonus then
                namedPower[name] = math.max(namedPower[name] or 0, e.powerBonus)
            else
                result.powerBonus = result.powerBonus + (e.powerBonus or 0)
            end
            if e.damageTakenByType then
                for damageType, value in pairs(e.damageTakenByType) do
                    local group = e.trackName
                    if group then
                        namedTypeTaken[damageType] = namedTypeTaken[damageType] or {}
                        namedTypeTaken[damageType][group] = math.max(namedTypeTaken[damageType][group] or 0, value)
                    else
                        result.damageTakenByType = result.damageTakenByType or {}
                        result.damageTakenByType[damageType] = (result.damageTakenByType[damageType] or 0) + value
                    end
                end
            end
            if (name == "major slayer" or name == "minor slayer") and e.monsterDamageBonus then
                namedSlayer[name] = math.max(namedSlayer[name] or 0, e.monsterDamageBonus)
            else
                if not e.activeBars or e.activeBars[bar] then
                    result.monsterDamageBonus = result.monsterDamageBonus + (e.monsterDamageBonus or 0)
                end
            end
            if (name == "major aegis" or name == "minor aegis") and e.monsterTakenMultiplier then
                namedAegis[name] = math.min(namedAegis[name] or 1, e.monsterTakenMultiplier)
            else
                result.monsterTakenMultiplier = result.monsterTakenMultiplier * (e.monsterTakenMultiplier or 1)
            end
            if (name == "major maim" or name == "minor maim") and e.targetMaim and e.target then
                namedMaim[name] = math.max(namedMaim[name] or 0, e.targetMaim)
            end
            if e.targetPowerReduction and e.target then
                result.targetPowerReductionByName = result.targetPowerReductionByName or {}
                local values = result.targetPowerReductionByName
                values[name] = math.max(values[name] or 0, e.targetPowerReduction)
            end
            if (name == "major brittle" or name == "minor brittle") and e.targetCritBonus then
                namedBrittle[name] = math.max(namedBrittle[name] or 0, e.targetCritBonus)
            elseif (name == "flame weakness" or name == "shock weakness" or name == "frost weakness") and e.targetCritBonus then
                namedWeakness[name] = math.max(namedWeakness[name] or 0, e.targetCritBonus)
            else
                result.targetCritBonus = result.targetCritBonus + (e.targetCritBonus or 0)
            end
        end
    end
    if statusCounts then
        result.chilledChance = statusCounts.cold or 0
        result.burningChance = statusCounts.fire or 0
        result.statusCount = 0
        for _, chance in pairs(statusCounts) do result.statusCount = result.statusCount + chance end
    end
    if type(stormBonus) == "table" then
        result.damageMultiplier = result.damageMultiplier * (1 + (result.battleSpirit and stormBonus.battle or stormBonus.normal))
    end
    for _, amount in pairs(namedEvasion) do result.areaTakenMultiplier = (result.areaTakenMultiplier or 1) * amount end
    result.namedPowerPercent, result.namedPowerMultiplier = 0, namedPowerMultiplier
    for _, amount in pairs(powerTiers) do result.namedPowerPercent = result.namedPowerPercent + amount end
    result.majorBuffCount, result.minorBuffCount = majorBuffCount, minorBuffCount
    result.targetMajorBuffCount, result.targetMinorBuffCount = targetMajor, targetMinor
    local bonuses = { berserk = 0, vulnerability = 0, protection = 0 }
    for _, amount in pairs(namedArmor) do result.armorBonus = result.armorBonus + amount end
    for _, amount in pairs(namedBreach) do result.armorReduction = result.armorReduction + amount end
    for _, amount in pairs(namedCrit) do result.critBonus = result.critBonus + amount end
    for _, amount in pairs(namedChance) do result.critChanceBonus = result.critChanceBonus + amount end
    for _, amount in pairs(namedPower) do result.powerBonus = result.powerBonus + amount end
    for damageType, groups in pairs(namedTypeTaken) do
        result.damageTakenByType = result.damageTakenByType or {}
        for _, amount in pairs(groups) do
            result.damageTakenByType[damageType] = (result.damageTakenByType[damageType] or 0) + amount
        end
    end
    for _, amount in pairs(namedSlayer) do result.monsterDamageBonus = result.monsterDamageBonus + amount end
    for _, amount in pairs(namedAegis) do result.monsterTakenMultiplier = result.monsterTakenMultiplier + amount - 1 end
    for _, amount in pairs(namedBrittle) do result.targetCritBonus = result.targetCritBonus + amount end
    for _, amount in pairs(namedWeakness) do result.targetCritBonus = result.targetCritBonus + amount end
    result.maxHealthBonus = (result.maxHealthBonus or 0) + (result.nothingWastedBonus or 0)
    result.timedPowerPercent = (result.timedPowerPercent or 0) + (result.nothingWastedBonus or 0)
    result.targetMaim = 0
    for _, amount in pairs(namedMaim) do result.targetMaim = result.targetMaim + amount end
    result.targetPowerReduction = 0
    for _, amount in pairs(result.targetPowerReductionByName or {}) do result.targetPowerReduction = result.targetPowerReduction + amount end
    for _, amount in pairs(namedMending) do healingDone = healingDone + amount end
    result.armorBonus = result.armorBonus + (result.aegisArmor or 0)
    result.healingMultiplier = result.healingMultiplier * math.max(0, 1 + healingDone)
    local received = 1
    for _, amount in pairs(namedReceived) do received = received + amount end
    if result.onslaughtCrit and not result.battleSpirit then result.critChanceBonus = result.critChanceBonus + 1 end
    result.receivedMultiplier = math.max(0, received)
    for name, value in pairs(named) do
        local group = namedGroups[name]
        bonuses[group] = bonuses[group] + value - 1
    end
    result.damageMultiplier = result.damageMultiplier * (1 + bonuses.berserk) * (1 + bonuses.vulnerability)
    local zen = effects["set:zens:touch"]
    if zen and zen.zenRule and E.Active(zen, t) then
        result.zenBonus = E.ZenDotCount(effects, t, zen.zenRule.cap) * zen.zenRule.perDot
        result.damageMultiplier = result.damageMultiplier * (1 + result.zenBonus)
    end
    result.damageTakenMultiplier = result.damageTakenMultiplier * (1 + bonuses.protection)
    return result
end
-- The snapshot describes the selected enemy. Other enemies have no observed
-- debuffs in this model, so retain player buffs and omit selected-target effects.
function E.OtherTargetModifiers(effects, t, pools, bar, debuffs, projected)
    local shared = {}
    for key, effect in pairs(effects or {}) do
        if not effect.target then shared[key] = effect end
    end
    for name, duration in pairs(debuffs or {}) do
        local effect = E.NamedDebuff(name, duration)
        if effect then
            effect.expires = duration
            shared["secondary:" .. name] = effect
        end
    end
    for key, effect in pairs(projected or {}) do shared["projected:" .. key] = effect end
    return E.Modifiers(shared, t, pools, bar)
end
-- Only common, observed debuffs are candidates. Actual purge eligibility is server controlled.
CombatCueCleanse = {}
local C = CombatCueCleanse
local cleansePriority = {
    ["major defile"] = 3, ["major maim"] = 3, ["major breach"] = 3, ["major vulnerability"] = 3,
    ["minor defile"] = 2, ["minor maim"] = 2, ["minor breach"] = 2, ["minor vulnerability"] = 2,
    ["major cowardice"] = 2, ["minor cowardice"] = 1,
}
function C.Rule(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local count = text:match("^cleanse yourself and your group, removing up to%s+(%d+)%s+negative effects immediately%.%s*$")
        or text:match("^embrace the power of death, removing up to%s+(%d+)%s+negative effects from yourself%.%s*while slotted,")
    count = tonumber(count)
    return count and count >= 1 and count <= 6 and count or nil
end
-- Track all visible debuffs for conditional passives without assuming purge eligibility.
function C.NegativeSnapshot(names)
    local effects, count = {}, 0
    for name, effect in pairs(names or {}) do
        if count < 128 and type(name) == "string" and #name <= 128 and effect.debuff
            and S.Finite(effect.remaining) and effect.remaining > 0 then
            effects[name] = { expires = effect.remaining }
            count = count + 1
        end
    end
    return effects
end
function C.Snapshot(names)
    local effects = {}
    for name, effect in pairs(names or {}) do
        if cleansePriority[name] and effect.debuff and S.Finite(effect.remaining) and effect.remaining > 0 then
            effects[name] = { expires = effect.remaining, priority = cleansePriority[name] }
        end
    end
    return effects
end
function C.Count(effects, now)
    local count = 0
    for _, effect in pairs(effects or {}) do if effect.expires > now then count = count + 1 end end
    return count
end
function C.Apply(state, limit)
    local candidates = {}
    for name, effect in pairs(state.cleanseEffects or {}) do
        if effect.expires > state.t then candidates[#candidates + 1] = { name = name, priority = effect.priority } end
    end
    table.sort(candidates, function(a, b)
        if a.priority == b.priority then return a.name < b.name end
        return a.priority > b.priority
    end)
    local removed = math.min(limit, #candidates)
    for i = 1, removed do
        local name = candidates[i].name
        state.cleanseEffects[name] = nil
        if state.negativeEffects then state.negativeEffects[name] = nil end
        for key, effect in pairs(state.effects or {}) do
            if not effect.target and effect.trackName == name then state.effects[key] = nil end
        end
    end
    -- A small heuristic utility credit represents a potential cleanse, with unknown severity.
    local health = state.pools and state.pools.health
    if health then state.utility = (state.utility or 0) + removed * health.max * 0.005 end
    return removed
end
-- Health history is target-specific. Healing, swaps and long gaps invalidate the estimate.
CombatCueLifetime = {}
local L = CombatCueLifetime
-- Player-owned effects on briefly retargeted enemies. Convert ESO frame times
-- to the advisor clock so an update cannot extend an effect by itself.
CombatCueTargetEffects = {}
local T = CombatCueTargetEffects
function T.Prefer(existing, candidate, preferOwned)
    if not existing then return true end
    if preferOwned and (existing.mine == true) ~= (candidate.mine == true) then return candidate.mine == true end
    return (candidate.expires or 0) > (existing.expires or 0)
end
function T.Observe(timer, id, change, began, ended, frameNow, now)
    if not timer or not S.Finite(id) or id <= 0 or not S.Finite(now) then return end
    timer.lastSeen = now
    timer.expires = timer.expires or {}
    if change == "faded" then timer[id], timer.expires[id] = nil, nil; return end
    if change ~= "gained" and change ~= "updated" then return end
    local validTimes = S.Finite(began) and S.Finite(ended) and S.Finite(frameNow) and ended > began and began >= 0
    if validTimes then
        if ended <= frameNow then timer[id], timer.expires[id] = nil, nil; return end
        timer[id] = now - math.max(0, frameNow - began)
        timer.expires[id] = now + ended - frameNow
    elseif change == "gained" or not timer[id] then
        timer[id], timer.expires[id] = now, nil
    end
    -- Bound each enemy's effect list, retaining the newest observations.
    local count, oldestId, oldest = 0, nil, math.huge
    for key, started in pairs(timer) do
        if type(key) == "number" and type(started) == "number" then
            if (timer.expires[key] and timer.expires[key] <= now) or (not timer.expires[key] and now - started > 60) then
                timer[key], timer.expires[key] = nil, nil
            else
                count = count + 1
                if started < oldest then oldestId, oldest = key, started end
            end
        end
    end
    if count > 64 and oldestId then timer[oldestId], timer.expires[oldestId] = nil, nil end
end
-- Only player-owned effect events establish taunt coverage. Unknown durations
-- use the ability's documented estimate and remain explicitly marked as such.
function T.ObserveTaunt(timer, id, change, ended, began, frameNow, now, name, known)
    if not timer or not S.Finite(id) or id <= 0 or not S.Finite(now) then return end
    local old = timer.taunt
    if change == "faded" then
        if old and old.id == id then timer.taunt = nil end
        return
    end
    if not known or (change ~= "gained" and change ~= "updated") then return end
    local valid = S.Finite(ended) and S.Finite(began) and S.Finite(frameNow)
        and began >= 0 and ended > began
    if valid and ended <= frameNow then
        if old and old.id == id then timer.taunt = nil end
        return
    end
    if not valid and change == "updated" and old and old.id == id then return end
    timer.taunt = { id = id, name = name, expires = valid and now + ended - frameNow or now + 15,
        estimated = not valid }
end
function T.TauntRemaining(timer, now)
    local taunt = timer and timer.taunt
    if not taunt or not S.Finite(now) or taunt.expires <= now then return nil end
    return taunt.expires - now, taunt
end
function T.TauntLines(timers, now)
    local rows = {}
    for id, timer in pairs(timers or {}) do
        local remaining, taunt = T.TauntRemaining(timer, now)
        if remaining then
            rows[#rows + 1] = { id = id, remaining = remaining, taunt = taunt }
        end
    end
    table.sort(rows, function(a, b)
        if a.remaining == b.remaining then return a.id < b.id end
        return a.remaining < b.remaining
    end)
    local lines = { "Observed own active taunts " .. #rows .. ". Unobserved enemies are unknown." }
    for _, row in ipairs(rows) do
        lines[#lines + 1] = string.format("Target %s | %s | %.1fs%s", tostring(row.id),
            tostring(row.taunt.name or "Taunt"), row.remaining, row.taunt.estimated and " estimated" or "")
    end
    return lines
end
function T.Started(timer, id, now)
    local started = timer and timer[id]
    if type(started) ~= "number" then return nil end
    local expires = timer.expires and timer.expires[id]
    if (expires and expires <= now) or (not expires and now - started > 60) then return nil end
    return started
end
function T.Remaining(timer, id, now, duration)
    local started = T.Started(timer, id, now)
    if not started then return nil end
    local expires = timer.expires and timer.expires[id]
    return math.max(0, (expires or (started + duration)) - now)
end
-- Unit IDs are transient. Retain a bounded session cache for short retargets.
function L.NewTargets() return { entries = {}, count = 0 } end
function L.Target(store, id, now)
    if not S.Finite(id) or id <= 0 or not S.Finite(now) then return nil end
    local entry = store.entries[id]
    if entry and now - entry.lastSeen > 30 then
        store.entries[id], store.count = nil, store.count - 1
        entry = nil
    end
    if not entry then
        if store.count >= 32 then
            local oldestId, oldestTime
            for key, row in pairs(store.entries) do
                if not oldestTime or row.lastSeen < oldestTime then oldestId, oldestTime = key, row.lastSeen end
            end
            if oldestId then store.entries[oldestId], store.count = nil, store.count - 1 end
        end
        entry = { history = {}, damage = 0 }
        store.entries[id], store.count = entry, store.count + 1
    end
    entry.lastSeen = now
    return entry
end
function L.RecordDamage(store, id, amount, now)
    if not S.Finite(amount) or amount <= 0 then return nil end
    local entry = L.Target(store, id, now)
    if entry then entry.damage = entry.damage + amount end
    return entry
end
-- Vitals are available only while the unit is under the reticle.
function L.ObserveVitals(entry, health, maxHealth, kind, now)
    if not entry or not S.Finite(health) or health < 0 or health > 1 or not S.Finite(maxHealth)
        or maxHealth <= 100 or not S.Finite(now) then return end
    entry.vitals = { health = health, maxHealth = maxHealth, kind = kind, time = now, damage = entry.damage }
end
-- Store only recognized debuffs while the enemy is under the reticle. These
-- observations expire independently of later retargets.
function L.ObserveDebuffs(entry, names, now, frameNow)
    if not entry or type(names) ~= "table" or not S.Finite(now) then return end
    local debuffs = {}
    for _, name in ipairs(CombatCueEffects.TargetDebuffNames()) do
        local visible = names[name]
        local remaining = visible and visible.remaining
        if visible and S.Finite(visible.expires) and S.Finite(frameNow) then
            remaining = visible.expires - frameNow
        end
        if S.Finite(remaining) and remaining > 0 and remaining <= 60 then
            debuffs[name] = now + remaining
        end
    end
    entry.debuffs = debuffs
end
-- Healing is recorded only for already tracked targets. Reported amounts may include overheal.
function L.RecordHealing(store, id, amount, now)
    if not S.Finite(id) or id <= 0 or not S.Finite(amount) or amount <= 0 or not S.Finite(now) then return end
    local entry = store.entries[id]
    if not entry or now - entry.lastSeen > 30 or now < entry.lastSeen then return end
    local events = entry.healingEvents or {}
    entry.healingEvents = events
    while #events > 0 and (now - events[1].time > 6 or #events >= 32) do table.remove(events, 1) end
    events[#events + 1] = { time = now, amount = amount }
end
function L.HealingEvidence(entry, now)
    local amount, count, age = 0, 0, nil
    if not entry or not S.Finite(now) then return amount, count, age end
    for _, event in ipairs(entry.healingEvents or {}) do
        local elapsed = now - event.time
        if elapsed >= 0 and elapsed <= 6 then
            amount, count = amount + event.amount, count + 1
            age = math.min(age or elapsed, elapsed)
        end
    end
    return amount, count, age
end
function L.Record(history, time, fraction, ownDamage)
    if not S.Finite(time) or not S.Finite(fraction) or fraction < 0 or fraction > 1 then return end
    local last = history[#history]
    if last and (time - last.time > 3 or fraction > last.health + 0.03) then
        for i = #history, 1, -1 do history[i] = nil end
        history.regimeAt, history.regimeReason = time, time - last.time > 3 and "gap" or "health increase"
    end
    local added = not history[#history] or time - history[#history].time >= 0.5
    if added then
        history[#history + 1] = { time = time, health = fraction, ownDamage = ownDamage }
    end
    while #history > 12 or (#history > 1 and time - history[1].time > 6) do table.remove(history, 1) end
    if added and L.PhaseEvidence then
        local pivot = L.PhaseEvidence(history)
        if pivot then
            for _ = 1, pivot - 1 do table.remove(history, 1) end
            history.regimeAt, history.regimeReason = time, "rate change"
        end
    end
end
local function median(values)
    table.sort(values)
    local n = #values
    if n == 0 then return nil end
    if n % 2 == 1 then return values[(n + 1) / 2] end
    return (values[n / 2] + values[n / 2 + 1]) / 2
end
-- Compare two adjacent windows of three intervals. A rate change can reflect
-- a phase, changing group damage, or movement. It does not identify the cause.
function L.PhaseEvidence(history)
    local n = #history
    if n < 7 then return nil end
    local first, pivot = n - 6, n - 3
    local function rate(a, b)
        local slopes = {}
        for i = a, b - 1 do
            local dt = history[i + 1].time - history[i].time
            if dt < 0.5 or dt > 3 then return nil end
            slopes[#slopes + 1] = (history[i].health - history[i + 1].health) / dt
        end
        return median(slopes)
    end
    local before, after = rate(first, pivot), rate(pivot, n)
    if not before or not after then return nil end
    local high, low = math.max(before, after), math.min(before, after)
    if high - low >= 0.015 and high >= math.max(0.001, low) * 2.5 then return pivot end
    return nil
end
function L.TrendStatus(history, now)
    if history.regimeAt and now - history.regimeAt < 3 then return history.regimeReason end
    if #history < 4 then return "warming up" end
    local rate, deviation = L.Trend(history)
    if not rate or rate <= 0 or deviation > rate * 1.5 then return "unstable" end
    return "stable"
end
-- Median pairwise slope reduces sensitivity to a single irregular health update.
function L.Trend(history)
    local slopes = {}
    for i = 1, #history - 1 do
        for j = i + 1, #history do
            local dt = history[j].time - history[i].time
            if dt >= 0.5 then slopes[#slopes + 1] = (history[i].health - history[j].health) / dt end
        end
    end
    local rate = median(slopes)
    if not rate then return nil end
    local deviations = {}
    for _, slope in ipairs(slopes) do deviations[#deviations + 1] = math.abs(slope - rate) end
    return rate, median(deviations) or 0
end
function L.Estimate(history)
    if #history < 4 then return nil end
    local first, last = history[1], history[#history]
    local dt, drop = last.time - first.time, first.health - last.health
    if dt < 1.5 or drop < 0.02 then return nil end
    local rate, deviation = L.Trend(history)
    if not rate or rate <= 0 or deviation > rate * 1.5 then return nil end
    return math.min(120, last.health / rate), deviation / rate
end
function L.ExternalRate(history, maxHealth)
    if not maxHealth or maxHealth <= 0 or #history < 4 then return nil end
    local first, last = history[1], history[#history]
    local dt = last.time - first.time
    if dt < 1.5 or first.ownDamage == nil or last.ownDamage == nil then return nil end
    local rate, deviation = L.Trend(history)
    if not rate or rate <= 0 or deviation > rate * 1.5 then return nil end
    local slopes = {}
    for i = 1, #history - 1 do
        for j = i + 1, #history do
            local a, b = history[i], history[j]
            local elapsed = b.time - a.time
            if elapsed >= 0.5 and a.ownDamage and b.ownDamage then
                local own = math.max(0, b.ownDamage - a.ownDamage) / maxHealth
                slopes[#slopes + 1] = (a.health - b.health - own) / elapsed
            end
        end
    end
    local center = median(slopes)
    if not center then return nil end
    local rate = math.max(0, center)
    if rate <= 0 then return rate end
    local deviations = {}
    for _, slope in ipairs(slopes) do deviations[#deviations + 1] = math.abs(slope - center) end
    return rate, math.min(1.5, (median(deviations) or 0) / rate)
end
function L.Health(target, t, dealt)
    if target.maxHealth and target.maxHealth > 0 then
        return math.max(0, (target.health or 1) - t * (target.externalRate or 0) - (dealt or 0) / target.maxHealth)
    end
    if target.lifetime and target.lifetime > 0 then
        return math.max(0, (target.health or 1) * (1 - t / target.lifetime))
    end
    return target.health or 1
end
function L.Expired(target, t, dealt)
    if target.maxHealth and target.maxHealth > 0 then return L.Health(target, t, dealt) <= 0 end
    return target.lifetime and t > target.lifetime or false
end
-- Approximate survival under a bounded range of observed health-loss rates.
-- Prefer the spread of external rates after subtracting observed player damage.
function L.Spread(target)
    local spread = target.externalRateUncertainty
    if spread == nil then spread = target.lifetimeUncertainty or 0 end
    return math.max(0, math.min(0.9, spread))
end
-- The spread is a heuristic derived from the recent median absolute deviation.
function L.Survival(target, t, dealt)
    local uncertainty = L.Spread(target)
    if uncertainty <= 0 then return L.Expired(target, t, dealt) and 0 or 1, L.Health(target, t, dealt) end
    local health, rate = target.health or 1, 0
    if target.maxHealth and target.maxHealth > 0 then
        health = health - (dealt or 0) / target.maxHealth
        rate = math.max(0, target.externalRate or 0)
    elseif target.lifetime and target.lifetime > 0 then
        rate = health / target.lifetime
    end
    if health <= 0 then return 0, 0 end
    if t <= 0 or rate <= 0 then return 1, health end
    local low, high = rate * (1 - uncertainty), rate * (1 + uncertainty)
    local upper = math.min(high, health / t)
    if upper <= low then return 0, 0 end
    local probability = math.max(0, math.min(1, (upper - low) / (high - low)))
    return probability, math.max(0, health - t * (low + upper) / 2)
end

CombatCueConfidence = {}
function CombatCueConfidence.Label(value)
    if value >= 0.8 then return "high" end
    if value >= 0.5 then return "medium" end
    return "low"
end

-- Recent simultaneous hits give a conservative, ability-specific area estimate.
CombatCueTargets = {}
local T = CombatCueTargets
function T.New() return { abilities = {}, count = 0 } end
function T.RecordRecent(recent, targetId, now)
    if not S.Finite(targetId) or targetId <= 0 or not S.Finite(now) then return end
    if not recent[targetId] then
        local count, oldestId, oldest = 0, nil, math.huge
        for id, seen in pairs(recent) do
            count = count + 1
            if seen < oldest then oldestId, oldest = id, seen end
        end
        if count >= 64 and oldestId then recent[oldestId] = nil end
    end
    recent[targetId] = now
end
function T.Record(store, abilityId, targetId, now)
    if not S.Finite(abilityId) or abilityId <= 0 or not S.Finite(targetId) or targetId <= 0 or not S.Finite(now) then return end
    local batch = store.abilities[abilityId]
    if not batch then
        if store.count >= 64 then
            local oldestId, oldest = nil, math.huge
            for id, row in pairs(store.abilities) do
                if (row.started or 0) < oldest then oldestId, oldest = id, row.started or 0 end
            end
            if not oldestId then return end
            store.abilities[oldestId], store.count = nil, store.count - 1
        end
        batch = {}
        store.abilities[abilityId], store.count = batch, store.count + 1
    end
    if not batch.started or now - batch.started > 0.25 then
        batch.started, batch.targets, batch.count = now, {}, 0
    end
    if not batch.targets[targetId] and batch.count < 8 then
        batch.targets[targetId], batch.count = true, batch.count + 1
    end
end
function T.Count(store, abilityId, targetId, now)
    local batch = store.abilities[abilityId]
    if not batch or not batch.started or now - batch.started > 4 or not batch.targets[targetId] then return 1 end
    return math.max(1, batch.count)
end
-- Build secondary target estimates only for recently hit units whose vitals were
-- actually observed. Unknown units retain the conservative count-only estimate.
function T.AreaTargets(store, abilityId, primaryId, now, lifetimeStore, primaryModel)
    local batch = store.abilities[abilityId]
    if not batch or not batch.started or now < batch.started or now - batch.started > 4
        or not batch.targets[primaryId] then return {} end
    local ids, rows = {}, {}
    for id in pairs(batch.targets) do if id ~= primaryId then ids[#ids + 1] = id end end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local entry = lifetimeStore.entries[id]
        local v = entry and entry.vitals
        if v and now >= v.time and now - v.time <= 4 then
            local rate = L.ExternalRate(entry.history, v.maxHealth) or 0
            local health = S.Clamp(v.health - math.max(0, entry.damage - v.damage) / v.maxHealth - rate * (now - v.time), 0, 1)
            local debuffs = {}
            for name, expires in pairs(entry.debuffs or {}) do
                if expires > now then debuffs[name] = expires - now end
            end
            rows[#rows + 1] = { id = id, health = health, maxHealth = v.maxHealth, kind = v.kind or primaryModel.kind,
                externalRate = rate, armor = primaryModel.armor, armorPhysical = primaryModel.armorPhysical,
                armorSpell = primaryModel.armorSpell, armorScenarios = primaryModel.armorScenarios,
                critResistance = primaryModel.critResistance, debuffs = debuffs }
        end
    end
    return rows
end
