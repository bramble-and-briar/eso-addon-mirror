-- Provisional Update 51 damage glyph model. Unknown glyphs and poisons stay unmodeled.
CombatCueEnchants = {}
local E = CombatCueEnchants
local observed, cachedGear, cachedEnglish, templates = {}, nil, nil, {}
local types = { physical = true, fire = true, cold = true, shock = true, poison = true, disease = true, magic = true }
-- Accept complete descriptions only. Unknown additional effects must not be
-- discarded when estimating a compound poison.
local function poisonNumber(raw)
    return raw and tonumber((raw:gsub(",", "")))
end
local function parsePoisonClause(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local slow, speed, movementDuration = text:match(
        "^%s*inflicts hindrance to your target and grants you major expedition, reducing their movement speed by%s+([%d%.]+)%%%s+and increasing your movement speed by%s+([%d%.]+)%%%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if slow then
        slow, speed, movementDuration = tonumber(slow), tonumber(speed), tonumber(movementDuration)
        if slow ~= 40 or speed ~= 30 or not movementDuration or movementDuration < 1 or movementDuration > 15 then return nil end
        local buff = CombatCueEffects.NamedBuff("major expedition", movementDuration)
        buff.isProc, buff.procSource, buff.unscoredTargetMovement = true, "poison", true
        return { buff }
    end
    local verb, debuffName, buffName, critDown, critUp, critDuration = text:match(
        "^%s*(%a+)%s+(minor uncertainty) on your target and grants you (minor %a+), reducing their weapon and spell critical by%s+([%d,]+)%s+and increasing your weapon and spell critical by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if debuffName then
        critDown, critUp, critDuration = poisonNumber(critDown), poisonNumber(critUp), tonumber(critDuration)
        if (verb ~= "inflicts" and verb ~= "applies") or (buffName ~= "minor savagery" and buffName ~= "minor prophecy")
            or critDown ~= 1314 or critUp ~= 1314 or not critDuration or critDuration < 1 or critDuration > 15 then return nil end
        local debuff = CombatCueEffects.NamedDebuff(debuffName, critDuration)
        local buff = CombatCueEffects.NamedBuff(buffName, critDuration)
        debuff.isProc, debuff.procSource, buff.isProc, buff.procSource = true, "poison", true, "poison"
        return { debuff, buff }
    end
    verb, debuffName, buffName, critDown, critUp, critDuration = text:match(
        "^%s*(%a+)%s+(minor enervation) on your target and grants you (minor force), reducing their critical damage by%s+([%d%.]+)%%%s+and increasing your critical damage by%s+([%d%.]+)%%%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if debuffName then
        critDown, critUp, critDuration = tonumber(critDown), tonumber(critUp), tonumber(critDuration)
        if (verb ~= "inflicts" and verb ~= "applies") or critDown ~= 10 or critUp ~= 10
            or not critDuration or critDuration < 1 or critDuration > 15 then return nil end
        local debuff = CombatCueEffects.NamedDebuff(debuffName, critDuration)
        local buff = CombatCueEffects.NamedBuff(buffName, critDuration)
        debuff.isProc, debuff.procSource, buff.isProc, buff.procSource = true, "poison", true, "poison"
        return { debuff, buff }
    end
    local targetType, reductionRaw, selfType, bonusRaw, pairedDuration = text:match(
        "^%s*reduces your target's%s+(%a+)%s+resistance by%s+([%d,]+)%s+and increases your%s+(%a+)%s+resistance by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if targetType then
        local reduction, bonus, duration = poisonNumber(reductionRaw), poisonNumber(bonusRaw), tonumber(pairedDuration)
        if (targetType ~= "physical" and targetType ~= "spell") or selfType ~= targetType
            or not reduction or reduction <= 0 or reduction > 10000 or not bonus or bonus <= 0 or bonus > 10000
            or not duration or duration < 1 or duration > 15 then return nil end
        local debuff = { kind = "debuff", key = "poison:resistance:" .. targetType, target = true,
            duration = duration, isProc = true, procSource = "poison" }
        local buff = { kind = "buff", key = "poison:self-resistance:" .. selfType,
            duration = duration, isProc = true, procSource = "poison" }
        if targetType == "physical" then debuff.armorReductionPhysical, buff.armorBonusPhysical = reduction, bonus
        else debuff.armorReductionSpell, buff.armorBonusSpell = reduction, bonus end
        return { debuff, buff }
    end
    local resistance, reductionRaw, resistanceDuration = text:match(
        "^%s*reduces your target's%s+(%a+)%s+resistance by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if resistance then
        local reduction = poisonNumber(reductionRaw)
        resistanceDuration = tonumber(resistanceDuration)
        if (resistance ~= "physical" and resistance ~= "spell") or not reduction or reduction <= 0 or reduction > 10000
            or not resistanceDuration or resistanceDuration < 1 or resistanceDuration > 15 then return nil end
        local effect = { kind = "debuff", key = "poison:resistance:" .. resistance, target = true,
            duration = resistanceDuration, isProc = true, procSource = "poison" }
        if resistance == "physical" then effect.armorReductionPhysical = reduction else effect.armorReductionSpell = reduction end
        return { effect }
    end
    local vulnerability, protection, guardDuration = text:match(
        "^%s*inflicts minor vulnerability on your target and grants you minor protection, increasing the damage your victim takes by%s+([%d%.]+)%% and reducing your damage taken by%s+([%d%.]+)%%%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if vulnerability then
        guardDuration = tonumber(guardDuration)
        if tonumber(vulnerability) ~= 5 or tonumber(protection) ~= 5 or not guardDuration or guardDuration < 1 or guardDuration > 15 then return nil end
        local debuff = CombatCueEffects.NamedDebuff("minor vulnerability", guardDuration)
        local buff = CombatCueEffects.NamedBuff("minor protection", guardDuration)
        debuff.isProc, debuff.procSource, buff.isProc, buff.procSource = true, "poison", true, "poison"
        return { debuff, buff }
    end
    local defile, vitality, healingDuration = text:match(
        "^%s*inflicts minor defile on your target and grants you minor vitality, reducing their healing received and damage shield strength by%s+([%d%.]+)%% while increasing yours by%s+([%d%.]+)%%%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if defile then
        healingDuration = tonumber(healingDuration)
        if tonumber(defile) ~= 6 or tonumber(vitality) ~= 6 or not healingDuration or healingDuration < 1 or healingDuration > 15 then return nil end
        local debuff = CombatCueEffects.NamedDebuff("minor defile", healingDuration)
        local buff = CombatCueEffects.NamedBuff("minor vitality", healingDuration)
        debuff.isProc, debuff.procSource, buff.isProc, buff.procSource = true, "poison", true, "poison"
        return { debuff, buff }
    end
    local reduction, increase, powerDuration = text:match(
        "^%s*inflicts minor cowardice on your target and grants you minor brutality, reducing their weapon and spell damage by%s+([%d,]+)%s+and increasing your weapon and spell damage by%s+([%d%.]+)%%%s+for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if reduction then
        reduction, increase, powerDuration = poisonNumber(reduction), tonumber(increase), tonumber(powerDuration)
        if reduction ~= 215 or increase ~= 10 or not powerDuration or powerDuration < 1 or powerDuration > 10 then return nil end
        local buff = CombatCueEffects.NamedBuff("minor brutality", powerDuration)
        local debuff = CombatCueEffects.NamedDebuff("minor cowardice", powerDuration)
        buff.isProc, buff.procSource, debuff.isProc, debuff.procSource = true, "poison", true, "poison"
        return { buff, debuff }
    end
    local drained, cost, restored, pool, duration = text:match(
        "^%s*drains%s+(%a+)%s+from your target, increasing the cost of their%s+%a+%s+abilities by%s+([%d%.]+)%%,?%s+and restores%s+([%d,]+)%s+(%a+)%s+to you per second for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    if drained then
        cost, restored, duration = tonumber(cost), poisonNumber(restored), tonumber(duration)
        if drained ~= pool or (pool ~= "magicka" and pool ~= "stamina") or not cost or cost <= 0 or cost > 100
            or not restored or restored <= 0 or not duration or duration < 1 or duration > 10
            or not text:find("cost of their " .. pool .. " abilities", 1, true) then return nil end
        -- Enemy ability costs cannot be observed. Only the player's return is scored.
        return { { kind = "resource", key = "poison:restore:" .. pool, pool = pool, amount = restored,
            interval = 1, duration = duration, isProc = true, procSource = "poison" } }
    end
    local raw, seconds = text:match("^%s*deals%s+([%d,]+)%s+poison damage per second for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    local heal
    if not raw then
        raw, heal, seconds = text:match("^%s*deals%s+([%d,]+)%s+poison damage per second to your target and restores%s+([%d,]+)%s+health per second to you for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    end
    if not raw then
        raw, heal, seconds = text:match("^%s*drains health from your target, dealing%s+([%d,]+)%s+poison damage to your target and restoring%s+([%d,]+)%s+health to you per second for%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$")
    end
    local amount, health = poisonNumber(raw), poisonNumber(heal)
    seconds = tonumber(seconds)
    if not amount or not seconds or amount <= 0 or seconds < 1 or seconds > 10
        or (heal and (not health or health <= 0)) then return nil end
    local effects = { { kind = "dot", key = "poison:damage", amount = amount, damageType = "poison",
        duration = seconds, interval = 1, powerScaling = false, isProc = true, procSource = "poison", recordsDamageTick = health ~= nil } }
    if health then
        effects[2] = { kind = "hot", key = "poison:healing", amount = health, duration = seconds,
            interval = 1, canCrit = false, powerScaling = false, isProc = true, procSource = "poison healing", linkedDamageKey = "poison:damage" }
    end
    return effects
end
-- Each clause must be recognized in full. Preserve the distinct durations of
-- up to three alchemical effects and reject unknown or duplicate clauses.
function E.PoisonEffects(description)
    if type(description) ~= "string" or #description > 1800 then return nil end
    local text = string.lower(description):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n"):gsub("\r", "\n")
    local effects, keys, position, clauses = {}, {}, 1, 0
    while position <= #text do
        local stop = text:find("%.%s+", position)
        local newline = text:find("\n", position, true)
        if newline and (not stop or newline < stop) then stop = newline end
        local clause = text:sub(position, stop and stop - 1 or #text):gsub("%s+", " "):match("^%s*(.-)%s*$")
        if clause ~= "" then
            clauses = clauses + 1
            if clauses > 3 then return nil end
            local parsed = parsePoisonClause(clause)
            if not parsed then return nil end
            for _, effect in ipairs(parsed) do
                if keys[effect.key] then return nil end
                keys[effect.key], effects[#effects + 1] = true, effect
            end
        end
        if not stop then break end
        position = stop + 1
    end
    return #effects > 0 and effects or nil
end
function E.Poison(description)
    local effects = E.PoisonEffects(description)
    return effects and effects[1] or nil
end
function E.PoisonDurationBonus(description)
    local text = string.lower(description or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local seconds = tonumber(text:match("^%s*increases the duration of your alchemical poisons by%s+([%d%.]+)%s+seconds?%s*[%.!]?%s*$"))
    return seconds == 4 and seconds or nil
end
local function poisonDurationBonus(bar, english)
    if not english then return 0 end
    for _, set in pairs(bar.sets or {}) do
        if not set.suppressed and string.lower(set.name or "") == "assassin's guile" then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    return E.PoisonDurationBonus(bonus.description) or 0
                end
            end
        end
    end
    return 0
end
function E.Invalidate(keepPoison)
    -- Poison shares a character cooldown across bars. Slot-keyed glyphs may
    -- refer to a different item after a build change, so discard those observations.
    local poisonAt = keepPoison and observed["poison:shared"]
    observed, cachedGear, cachedEnglish, templates = {}, nil, nil, {}
    if poisonAt then observed["poison:shared"] = poisonAt end
end
function E.Infused(item, heartland)
    if not ITEM_TRAIT_TYPE_WEAPON_INFUSED or item.trait ~= ITEM_TRAIT_TYPE_WEAPON_INFUSED
        or CombatCueEquipment.Suppressed(item.traitSuppression) then return 1, 1 end
    local text = string.lower(item.traitDescription or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local effect = tonumber(text:match("weapon enchantment effect by%s+([%d%.]+)%%"))
    local cooldown = tonumber(text:match("enchantment cooldown by%s+([%d%.]+)%%"))
    -- The glyph magnitude is amplified by Heartland. Its effect on the
    -- cooldown is uncertain, so retain the observed trait's cooldown value.
    return 1 + math.min(100, math.max(0, effect or 0)) / 100 * (1 + (heartland or 0)),
        1 - math.min(95, math.max(0, cooldown or 50)) / 100
end
function E.Procs(gear, english, now)
    if cachedGear == gear and cachedEnglish == english then
        local result = {}
        for key, template in pairs(templates) do
            local proc = {}
            for k, v in pairs(template) do proc[k] = v end
            proc.readyAt = math.max(0, (observed[key] or -math.huge) + proc.cooldown - now)
            result[key] = proc
        end
        return result
    end
    local result = {}
    cachedGear, cachedEnglish = gear, english
    if not english then templates = result; return result end
    for bar, data in pairs(gear.bars or {}) do
        local poisonExtension = poisonDurationBonus(data, english)
        local heartland = CombatCueBuild and CombatCueBuild.HeartlandBonus(data) or 0
        local poisoned = false
        for _, item in ipairs(data.items) do if item.poison and item.poison.present then poisoned = true end end
        for _, item in ipairs(data.items) do
            local poison = item.poison
            local effects = poison and poison.present and not CombatCueEquipment.Suppressed(poison.suppression)
                and (not poison.count or poison.count > 0)
                and E.PoisonEffects(poison.description)
            if effects then
                -- The poison's tooltip gives its base duration. The set extends
                -- each modeled component on the bar that applies the poison.
                if poisonExtension > 0 then
                    for _, effect in ipairs(effects) do effect.duration = effect.duration + poisonExtension end
                end
                local key = "poison:shared"
                local proc = result[key] or { key = key, name = "Weapon poison", cooldown = 10,
                    readyAt = math.max(0, (observed[key] or -math.huge) + 10 - now),
                    activeBars = {}, names = {}, effectsByBar = {}, effects = effects,
                    trigger = { poison = true, chance = 0.20 } }
                proc.activeBars[bar], proc.effectsByBar[bar] = true, effects
                for _, effect in ipairs(effects) do
                    if effect.kind == "hot" or effect.kind == "heal" then proc.expectedHealing = true end
                    if effect.kind == "resource" then proc.expectedResource = true end
                end
                for _, name in pairs({ poison.name, poison.effectName }) do
                    if name and name ~= "" then proc.names[string.lower(name)] = true end
                end
                result[key] = proc
            end
        end
        for _, item in ipairs(data.items) do
            if not poisoned and item.bar and item.hasEnchant and not CombatCueEquipment.Suppressed(item.enchantSuppression)
                and not (item.charges and item.charges <= 0)
                and not (item.poison and item.poison.present) and item.enchantDescription then
                local effectScale, cooldownScale = E.Infused(item, heartland)
                local text = string.lower(item.enchantDescription):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
                local hits = CombatCueDefinitions.Hits(text)
                local powerRaw, powerDuration = text:match("weapon and spell damage by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds")
                if not powerRaw then
                    powerRaw, powerDuration = text:match("weapon damage and spell damage by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds")
                end
                local power = powerRaw and tonumber((powerRaw:gsub(",", "")))
                local duration = tonumber(powerDuration)
                local crushRaw, crushDuration = text:match("target's physical and spell resistance by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds")
                local crush = crushRaw and tonumber((crushRaw:gsub(",", "")))
                local crushSeconds = tonumber(crushDuration)
                if crush and crushSeconds and crushSeconds > 0 and crushSeconds <= 10
                    and not text:find(" when ", 1, true) and not text:find(" if ", 1, true) then
                    local key, cooldown = "enchant:" .. item.slotName, 10 * cooldownScale
                    local proc = { key = key, name = item.enchantName, cooldown = cooldown, armorGlyph = true,
                        readyAt = math.max(0, (observed[key] or -math.huge) + cooldown - now),
                        activeBars = { [bar] = true }, trigger = { enchantment = true },
                        effects = { { kind = "debuff", key = "enchant:crushing", duration = crushSeconds,
                            armorReduction = crush * effectScale, target = true, isProc = true } } }
                    if result[key] then result[key].activeBars[bar] = true else result[key] = proc end
                elseif power and duration and duration > 0 and duration <= 10
                    and not text:find(" when ", 1, true) and not text:find(" if ", 1, true) then
                    local key = "enchant:" .. item.slotName
                    local cooldown = 10 * cooldownScale
                    local proc = { key = key, name = item.enchantName, cooldown = cooldown, powerGlyph = true,
                        readyAt = math.max(0, (observed[key] or -math.huge) + cooldown - now),
                        activeBars = { [bar] = true }, trigger = { enchantment = true },
                        effects = { { kind = "buff", key = "enchant:weapon-power", duration = duration,
                            powerBonus = power * effectScale, isProc = true, procSource = "enchantment" } } }
                    if result[key] then result[key].activeBars[bar] = true else result[key] = proc end
                -- Restrict damage glyphs to straightforward direct hits.
                elseif hits and #hits == 1 and types[hits[1].damageType]
                    and text:match("^%s*deals%s+[%d,]+%s+%a+%s+damage") and not text:find(" when ", 1, true)
                    and not text:find(" if ", 1, true) then
                    local key = "enchant:" .. item.slotName
                    local cooldown = 4 * cooldownScale
                    local proc = { key = key, name = item.enchantName, cooldown = cooldown,
                        readyAt = math.max(0, (observed[key] or -math.huge) + cooldown - now),
                        activeBars = { [bar] = true }, trigger = { enchantment = true },
                        effects = { { kind = "direct", amount = hits[1].amount * effectScale, damageType = hits[1].damageType,
                            powerScaling = false, isProc = true, procSource = "enchantment" } } }
                    local restore, pool = text:match("restores%s+([%d,]+)%s+(magicka)")
                    if not restore then restore, pool = text:match("restores%s+([%d,]+)%s+(stamina)") end
                    if restore and pool then
                        proc.effects[#proc.effects + 1] = { kind = "resource", pool = pool,
                            amount = tonumber((restore:gsub(",", ""))) * effectScale, isProc = true }
                    end
                    if result[key] then result[key].activeBars[bar] = true else result[key] = proc end
                end
            end
        end
    end
    templates = result
    return result
end
function E.VisibleCrusher(procs, names)
    local visible = names and (names["crusher"] or names["crusher enchantment"] or names["crushing"])
    if not visible or not visible.mine or not visible.remaining or visible.remaining <= 0 then return nil end
    local amount, duration, count = nil, nil, 0
    for _, proc in pairs(procs or {}) do
        if proc.armorGlyph and proc.effects and proc.effects[1] then
            local effect = proc.effects[1]
            if amount and (amount ~= effect.armorReduction or duration ~= effect.duration) then return nil end
            amount, duration, count = effect.armorReduction, effect.duration, count + 1
        end
    end
    if not amount then return nil end
    return { amount = amount, duration = duration, remaining = math.min(duration, visible.remaining), count = count }
end
function E.VisiblePower(procs, names)
    local visible = names and names["weapon damage enchantment"]
    if not visible or not visible.remaining or visible.remaining <= 0 then return nil end
    local amount, duration, count = nil, nil, 0
    for _, proc in pairs(procs or {}) do
        if proc.powerGlyph and proc.effects and proc.effects[1] then
            local effect = proc.effects[1]
            if amount and (amount ~= effect.powerBonus or duration ~= effect.duration) then return nil end
            amount, duration, count = effect.powerBonus, effect.duration, count + 1
        end
    end
    if not amount then return nil end
    return { amount = amount, duration = duration, remaining = math.min(duration, visible.remaining), count = count }
end
function E.Observe(procs, name, now)
    if not name or name == "" then return end
    local match
    for key, proc in pairs(procs or {}) do
        if proc.trigger and ((proc.trigger.enchantment and proc.name
            and string.lower(proc.name) == string.lower(name))
            or (proc.trigger.poison and proc.names and proc.names[string.lower(name)])) then
            if match then return end
            match = key
        end
    end
    if match then observed[match] = now end
end
