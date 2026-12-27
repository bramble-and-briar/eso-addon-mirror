-- Quantitative estimates. Values from tooltips are already scaled by ESO.
CombatCueDamage = {}
local D = CombatCueDamage
local function clamp(x, a, b) return math.max(a, math.min(b, x or a)) end

-- Optional measured health points allow a bounded piecewise curve. No patch
-- model uses a curve without an explicit definition.
function D.ExecuteMultiplier(execute, health)
    local curve = execute.curve
    if curve and #curve >= 2 then
        if health <= curve[1].health then return curve[1].multiplier end
        for i = 2, #curve do
            local left, right = curve[i - 1], curve[i]
            if health <= right.health then
                local fraction = (health - left.health) / (right.health - left.health)
                return left.multiplier + (right.multiplier - left.multiplier) * fraction
            end
        end
        return 1
    end
    local threshold = clamp(execute.threshold or 0.25, 0.001, 1)
    if health >= threshold then return 1 end
    local scale = execute.step and 1 or (1 - health / threshold)
    return 1 + ((execute.maxMultiplier or 1) - 1) * scale
end

function D.Critical(normal, chance, multiplier)
    return math.max(0, normal or 0) * (1 + clamp(chance, 0, 1) * math.max(0, (multiplier or 1) - 1))
end
-- Critical resistance reduces the bonus portion of a critical hit. The
-- rating conversion is an estimate and the target value is an assumption.
local function moraValues(stats, modifiers)
    if not modifiers or modifiers.majorBuffCount == nil then return 0, 0 end
    local rule = (stats.conditionalSets or {}).moraScribe
    if not rule then return 0, 0 end
    local rating, critical = CombatCueBuild.MoraScribeValues(rule, modifiers.majorBuffCount, modifiers.minorBuffCount)
    return rating * (stats.critRatingScale or 0), critical
end
-- Clamp each Acuity branch before averaging so excess critical chance is lost
-- only in the branches where the cap is reached.
local function boundedCrit(chance, modifiers)
    if not modifiers or not modifiers.acuityBranches then return clamp(chance, 0, 1) end
    local base, total = chance - (modifiers.acuityExpected or 0), 0
    for _, branch in ipairs(modifiers.acuityBranches) do
        local bonus = branch.expires > (modifiers.acuityTime or 0) and branch.count * (modifiers.acuityCrit or 0) or 0
        total = total + clamp(base + bonus, 0, 1) * branch.weight
    end
    return clamp(total, 0, 1)
end
function D.CritMultiplier(component, stats, target, modifiers)
    local healing = component.kind == "heal" or component.kind == "hot"
    local finesse = (stats.champion or {}).finesse or 0
    if stats.liveCritIncludesFinesse and not component.critMultiplier then finesse = 0 end
    local value = (component.critMultiplier or stats.critMultiplier or 1.5) + finesse
        - (stats.baselineCritBonus or 0) + ((modifiers or {}).critBonus or 0)
    if not healing then
        local _, moraCritical = moraValues(stats, modifiers)
        value = value + moraCritical + ((modifiers or {}).targetCritBonus or 0)
        if target and target.kind == "player" then value = value - (stats.masteryCritPvpAdjustment or 0) end
    end
    value = math.max(1, math.min(stats.critCap or 2.25, value))
    if not healing then
        value = math.max(1, value - math.max(0, (target or {}).critResistance or 0) / 6600)
    end
    return value
end
function D.CritChance(component, stats, target, modifiers)
    if component.canCrit == false then return 0 end
    if component.critChance ~= nil then return clamp(component.critChance, 0, 1) end
    local physical = component.damageType == "physical" or component.damageType == "poison"
        or component.damageType == "disease" or component.damageType == "bleed"
    local chance = (physical and stats.physicalCrit or stats.spellCrit) or stats.critChance or 0
    local moraChance = moraValues(stats, modifiers)
    chance = chance + moraChance + ((modifiers or {}).critChanceBonus or 0) - (stats.baselineCritChanceBonus or 0)
        + (component.critRatingBonus or 0) * (stats.critRatingScale or 0)
    if target and target.flanking then chance = chance + (stats.flankingCrit or 0) end
    local knell = stats.deathKnell
    if knell and target and (target.health or 1) < knell.threshold then chance = chance + knell.chance end
    return boundedCrit(chance, modifiers)
end
function D.HealCritChance(component, stats, modifiers)
    if component.canCrit == false then return 0 end
    if component.critChance ~= nil then return clamp(component.critChance, 0, 1) end
    local near = stats.nearDeath and stats.nearDeath.chance or 0
    local missing = 1 - clamp((modifiers or {}).healTargetHealth or 1, 0, 1)
    return boundedCrit(math.max(stats.physicalCrit or 0, stats.spellCrit or 0)
        + ((modifiers or {}).critChanceBonus or 0) - (stats.baselineCritChanceBonus or 0)
        + moraValues(stats, modifiers) + near * missing, modifiers)
end
-- Update 51 base chances. Unknown classifications and light/heavy attacks
-- are excluded. Skill-specific exceptions require an explicit override.
function D.StatusChance(component, stats)
    if component.lightAttack or component.heavyAttack or component.statusEffect then return 0 end
    local base = component.statusBaseChance
    if not base then
        if component.procSource == "enchantment" then base = 0.20
        elseif component.damageClass == "periodic" and component.statusTargetMode then
            base = component.statusTargetMode == "area" and 0.01 or 0.03
        elseif component.damageClass == "direct" and component.targetMode then
            base = component.targetMode == "area" and 0.05 or 0.10
        end
    end
    local cp = stats.champion or {}
    local martial = component.damageType == "physical" or component.damageType == "poison"
        or component.damageType == "disease" or component.damageType == "bleed"
    local magical = component.damageType == "magic" or component.damageType == "fire"
        or component.damageType == "cold" or component.damageType == "shock"
    local statusBonus = martial and (cp.battleMastery or 0) or magical and (cp.flawlessRitual or 0) or 0
    local fan = component.damageType == "fire" and (stats.fanBurningChance or 0) or 0
    local glacial = component.damageType == "cold" and (stats.glacialChilledChance or 0) or 0
    return clamp((base or 0) * (1 + (stats.statusChanceBonus or 0) + statusBonus + fan + glacial), 0, 1)
end
-- Update 51 coefficients for immediate status hits.
local statusCoefficients = {
    physical = { 0.0164, 0.173 }, magic = { 0.0164, 0.173 },
    cold = { 0.0164, 0.173 }, shock = { 0.0164, 0.173 }, disease = { 0.015, 0.157 },
}
function D.StatusComponent(component)
    local c = statusCoefficients[component.damageType]
    if not c or component.statusEligible == false or component.statusEffect or component.lightAttack
        or component.heavyAttack then return nil end
    return { kind = "direct", damageType = component.damageType, scaling = { resource = c[1], power = c[2] },
        statusEffect = true, isProc = true, procSource = "status" }
end
function D.StatusDot(component)
    if component.statusEligible == false or component.statusEffect or component.lightAttack or component.heavyAttack then return nil end
    local resource, power
    if component.damageType == "fire" then resource, power = 0.045, 0.47
    elseif component.damageType == "poison" then resource, power = 0.03, 0.311
    elseif component.damageType == "bleed" then resource, power = 0.036, 0.376
    else return nil end
    local tick = { kind = "direct", damageType = component.damageType, damageClass = "periodic",
        scaling = { resource = resource / 3, power = power / 3 }, statusEffect = true,
        isProc = true, procSource = "status" }
    if component.damageType == "poison" then tick.execute = { threshold = 1, maxMultiplier = 2 } end
    return tick
end

-- ESO character armor and NPC armor use different conversion rates.
-- Values are configurable assumptions; enemy armor is not exposed reliably.
function D.Resistance(armor, penetration, reduction, targetKind)
    local effective = math.max(0, (armor or 0) - math.max(0, penetration or 0) - math.max(0, reduction or 0))
    local perPercent = targetKind == "player" and 660 or 500
    local mitigation = math.min(0.5, effective / (perPercent * 100))
    return effective, mitigation
end

-- Scenarios are explicit assumptions, never an inferred armor measurement.
-- Equal weights are a comparison heuristic when no evidence is available.
function D.Mitigation(target, penetration, reduction, damageType)
    local bonus = CombatCuePvp.ArmorBonus(target)
    local family = D.ResistanceType(damageType)
    local typed = family == "physical" and target.armorPhysical or (family == "spell" and target.armorSpell or nil)
    local armor = typed or target.armor
    if armor ~= nil then
        local _, value = D.Resistance(armor + bonus, penetration, reduction, target.kind)
        return value
    end
    local total, weight = 0, 0
    for _, scenario in ipairs(target.armorScenarios or {}) do
        local w = math.max(0, scenario.weight or 1)
        local _, value = D.Resistance((scenario.armor or 0) + bonus, penetration, reduction, target.kind)
        total, weight = total + value * w, weight + w
    end
    return weight > 0 and total / weight or 0
end

function D.ResistanceType(damageType)
    if damageType == "physical" or damageType == "poison" or damageType == "disease" or damageType == "bleed" then
        return "physical"
    end
    if damageType == "fire" or damageType == "cold" or damageType == "shock" or damageType == "magic" then
        return "spell"
    end
    return nil
end
function D.Penetration(damageType, stats)
    local kind = D.ResistanceType(damageType)
    if kind == "physical" then return stats.physicalPen or 0 end
    if kind == "spell" then return stats.spellPen or 0 end
    return nil
end
-- Approximation for a Weapon/Spell Damage percentage buff. This is a
-- power-stat change, so its effect on a typical resource-scaled skill is smaller.
function D.PowerBuffMultiplier(stats, percent, alreadyActive)
    local power = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
    local resource = math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
    local p = math.max(0, percent or 0)
    local unbuffed = alreadyActive and power / (1 + p) or power
    local base = unbuffed + resource
    if base <= 0 then return 1 end
    return (unbuffed * (1 + p) + resource) / base
end
-- Named Major and Minor Brutality add their percentages. Normalize against
-- the live sheet once, then apply the currently projected tiers.
function D.PowerFactor(stats, modifiers)
    local baseline = stats.baselineNamedPowerPercent or 0
    local other = stats.baselineOtherPowerPercent or 0
    local current = modifiers.namedPowerPercent or baseline
    local timed = stats.baselineTimedPowerPercent or 0
    local currentTimed = modifiers.timedPowerPercent or 0
    local power = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
    local resource = math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
    local denominator = power + resource
    local named = denominator > 0 and (power / math.max(0.01, 1 + other + baseline + timed)
        * (1 + other + current + currentTimed) + resource) / denominator or 1
    return (modifiers.powerMultiplier or 1) / (modifiers.namedPowerMultiplier or 1)
        / (stats.baselinePowerMultiplier or 1) * named
end
-- A resource buff adds to known permanent and slotted percentages on the sheet.
local resourcePercentFields = { health = "baselineHealthPercent", magicka = "baselineMagickaPercent", stamina = "baselineStaminaPercent" }
function D.ResourceRatio(stats, bonus, pool, healthBonus, poolBonus)
    local key = resourcePercentFields[pool]
    local other = key and stats[key] or 0
    local health = pool == "health" and (healthBonus or 0) or 0
    local baselineHealth = pool == "health" and (stats.baselineMaxHealthBonus or 0) or 0
    local baselinePool = pool == "magicka" and (stats.baselineMaxMagickaBonus or 0)
        or pool == "stamina" and (stats.baselineMaxStaminaBonus or 0) or 0
    return math.max(0.01, 1 + other + (bonus or 0) + health + (poolBonus or 0))
        / math.max(0.01, 1 + other + (stats.baselineMaxResourceBonus or 0) + baselineHealth + baselinePool)
end

local function powerDelta(stats, modifiers, targetBonus)
    local base = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
        + math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
    if base <= 0 then return 1 end
    local armorPower = ((modifiers.armorBonus or 0) - (stats.baselineArmorBonus or 0))
        * (stats.balancedWarriorArmorScale or 0) * 2
    return math.max(0, 1 + ((modifiers.powerBonus or 0) - (stats.baselinePowerBonus or 0) + (targetBonus or 0) + armorPower) / base)
end

-- Sticky effects can retain offensive scaling while critical chance, penetration
-- and target modifiers continue to change.
local offenseFields = { "weaponDamage", "spellDamage", "maxMagicka", "maxStamina", "livePowerBaseline",
    "liveWeaponPowerBaseline", "baselineMaxResourceBonus", "baselineHealthPercent", "baselineMagickaPercent", "baselineStaminaPercent",
    "baselineNamedPowerPercent", "baselineOtherPowerPercent", "baselineTimedPowerPercent",
    "baselinePowerMultiplier", "baselinePowerBonus" }
local offenseModifierFields = { "powerBonus", "powerMultiplier", "namedPowerMultiplier", "namedPowerPercent", "timedPowerPercent",
    "maxResourceBonus", "successionPower" }
-- Captures can also arrive through custom models or restored simulation state.
function D.ValidOffense(captured)
    local function numbers(row)
        if type(row) ~= "table" then return false end
        local count = 0
        for key, value in pairs(row) do
            count = count + 1
            if count > 64 or type(key) ~= "string" or not CombatCueState.Finite(value) then return false end
        end
        return true
    end
    if type(captured) ~= "table" or not numbers(captured.stats) or type(captured.modifiers) ~= "table"
        or type(captured.sets) ~= "table" then return false end
    local modifiers, sets = captured.modifiers, captured.sets
    for key, value in pairs(modifiers) do
        if key == "successionPower" then
            if not numbers(value) then return false end
        elseif not CombatCueState.Finite(value) then return false end
    end
    for key, value in pairs(sets) do
        if key == "typePower" then
            if not numbers(value) then return false end
        elseif not CombatCueState.Finite(value) then return false end
    end
    return true
end
function D.CaptureOffense(stats, modifiers)
    local captured = { stats = {}, modifiers = {}, sets = {} }
    for _, key in ipairs(offenseFields) do captured.stats[key] = stats[key] end
    for _, key in ipairs(offenseModifierFields) do
        local value = (modifiers or {})[key]
        captured.modifiers[key] = type(value) == "table" and CombatCueState.Copy(value) or value
    end
    local sets = stats.conditionalSets or {}
    captured.sets = { typePower = sets.typePower and CombatCueState.Copy(sets.typePower),
        magicPower = sets.magicPower, classPower = sets.classPower }
    return captured
end

-- A component can use an ESO-scaled tooltip amount or explicit coefficients.
-- Scaling coefficients are only applied to explicitly unscaled components.
-- Bastion affects shield strength before a shield's Health cap.
function D.ShieldChampionFactor(stats)
    return 1 + math.max(0, math.min(0.15, ((stats or {}).champion or {}).bastion or 0))
end
function D.Amount(component, stats, target, modifiers)
    local m = modifiers or {}
    local powerM, powerSets = m, stats.conditionalSets or {}
    if component.offenseSnapshot then
        local captured = component.offenseSnapshot
        local hybrid = {}
        for key, value in pairs(stats) do hybrid[key] = value end
        for _, key in ipairs(offenseFields) do hybrid[key] = captured.stats[key] end
        stats, powerM, powerSets = hybrid, captured.modifiers, captured.sets
    end
    -- Tooltips use the live maximum. Apply only the change from that baseline.
    if math.abs((powerM.maxResourceBonus or 0) - (stats.baselineMaxResourceBonus or 0)) > 0.00001
        or math.abs((powerM.maxHealthBonus or 0) - (stats.baselineMaxHealthBonus or 0)) > 0.00001
        or math.abs((powerM.maxMagickaBonus or 0) - (stats.baselineMaxMagickaBonus or 0)) > 0.00001
        or math.abs((powerM.maxStaminaBonus or 0) - (stats.baselineMaxStaminaBonus or 0)) > 0.00001 then
        local healthRatio = D.ResourceRatio(stats, powerM.maxResourceBonus, "health", powerM.maxHealthBonus)
        local magickaRatio = D.ResourceRatio(stats, powerM.maxResourceBonus, "magicka", nil, powerM.maxMagickaBonus)
        local staminaRatio = D.ResourceRatio(stats, powerM.maxResourceBonus, "stamina", nil, powerM.maxStaminaBonus)
        local adjusted = {}
        for key, value in pairs(stats) do adjusted[key] = value end
        adjusted.maxHealth, adjusted.maxMagicka, adjusted.maxStamina = stats.maxHealth and stats.maxHealth * healthRatio or nil,
            (stats.maxMagicka or 0) * magickaRatio, (stats.maxStamina or 0) * staminaRatio
        stats = adjusted
    end
    local critMultiplier = D.CritMultiplier(component, stats, target, m)
    local amount = component.amount or 0
    local eye = stats.eyeExploitation
    local championPower = CombatCueBonuses and CombatCueBonuses.ChampionPower(component, stats) or 0
    local eyePower = 0
    if eye and component.powerScaling ~= false then
        local healing = component.kind == "heal" or component.kind == "hot" or component.kind == "shield"
        local health = healing and (m.healTargetHealth or 1) or (target.health or 1)
        local battleSpirit = healing and m.battleSpirit or (not healing and target.kind == "player")
        eyePower = eyePower + eye.power * (1 - clamp(health, 0, 1)) * (battleSpirit and 0.5 or 1)
    end
    local wild = stats.wildAdaptation
    if wild and component.powerScaling ~= false then
        eyePower = eyePower + math.min(wild.cap, wild.perStatus * math.max(0, m.statusCount or 0))
    end
    local health = clamp(target.health or 1, 0, 1)
    local conditionalPower = 0
    if component.kind ~= "heal" and component.kind ~= "hot" and component.kind ~= "shield"
        and (stats.bloodthirstyThreshold or 0) > 0 and health < stats.bloodthirstyThreshold then
        conditionalPower = (stats.bloodthirsty or 0) * (1 - health / stats.bloodthirstyThreshold)
    end
    if component.weaponPowerScaling and (stats.liveWeaponPowerBaseline or 0) > 0 then
        amount = amount * (math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
            + eyePower + championPower + conditionalPower) / stats.liveWeaponPowerBaseline
    end
    if component.scaling then
        local s = component.scaling
        amount = amount + (s.resource or 0) * math.max(stats.maxMagicka or 0, stats.maxStamina or 0)
            + (s.power or 0) * (math.max(stats.weaponDamage or 0, stats.spellDamage or 0) + eyePower
                + championPower + (not component.barScaling and conditionalPower or 0))
            + (s.health or 0) * (stats.maxHealth or 0)
    end
    if component.barScaling and component.powerScaling ~= false and not component.weaponPowerScaling then
        local base = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
            + math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
        local extraPower = eyePower + (component.scaling and 0 or championPower)
        if base > 0 then amount = amount * (1 + extraPower / base) end
    end
    if (component.kind == "heal" or component.kind == "hot" or component.kind == "shield")
        and component.healthScaleBaseline and component.healthScaleBaseline > 0 then
        amount = amount * (stats.maxHealth or component.healthScaleBaseline) / component.healthScaleBaseline
    end
    if component.hybridScaleBaseline and component.hybridScaleBaseline > 0 then
        amount = amount * math.max(stats.maxHealth or 0, stats.maxMagicka or 0) / component.hybridScaleBaseline
    end
    if component.healthDamageScaling and component.healthScaleBaseline and component.healthScaleBaseline > 0 then
        amount = amount * (stats.maxHealth or component.healthScaleBaseline) / component.healthScaleBaseline
    end
    if component.resourceScaleBaseline and component.resourceScaleBaseline > 0 then
        amount = amount * math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / component.resourceScaleBaseline
    end
    if component.armorScaleBaseline and component.armorScaleBaseline > 0 then
        amount = amount * math.max(0, (stats.armor or component.armorScaleBaseline)
            + (m.armorBonus or 0) - (stats.baselineArmorBonus or 0)) / component.armorScaleBaseline
    end
    if component.missingHealthHealBonus then
        amount = amount * (1 + component.missingHealthHealBonus * (1 - clamp(m.healTargetHealth or 1, 0, 1)))
    end
    if component.kind == "shield" and component.missingHealthShieldBonus then
        amount = amount * (1 + component.missingHealthShieldBonus * (1 - clamp(m.healTargetHealth or 1, 0, 1)))
    end
    if component.missingHealthDamageBonus then
        amount = amount * (1 + component.missingHealthDamageBonus * (1 - clamp(component.playerHealth or 1, 0, 1)))
    end
    if component.playerHealthBonus then
        -- Assumes the displayed base tooltip excludes the conditional bonus.
        amount = amount * (1 + math.max(0, component.playerHealthBonus) * clamp(component.playerHealth or 1, 0, 1))
    end
    local sets = stats.conditionalSets or {}
    local typePower = (powerSets.typePower and powerSets.typePower[component.damageType])
        or (component.damageType == "magic" and powerSets.magicPower) or 0
    if not component.applyConditionalSets then typePower = 0 end
    if component.lightAttack or component.heavyAttack then typePower = 0 end
    if component.applyConditionalSets and not component.isProc then
        typePower = typePower + ((powerM.successionPower or {})[component.damageType] or 0)
    end
    local classPower = not component.lightAttack and not component.heavyAttack and component.classSkill and (component.applyConditionalSets or component.barScaling)
        and (powerSets.classPower or 0) or 0
    if not component.isProc and component.powerScaling ~= false and typePower + classPower > 0 then
        local base = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
            + math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
        if base > 0 then amount = amount * (1 + (typePower + classPower) / base) end
    end
    if component.barScaling and component.powerScaling ~= false then
        local baseline = stats.livePowerBaseline or 0
        if baseline > 0 then
            local power = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
            local resource = math.max(stats.maxMagicka or 0, stats.maxStamina or 0) / 10.5
            amount = amount * (power + resource + conditionalPower) / baseline
        end
    end
    if component.statusEffect and component.damageType == "cold" and (stats.glacialChilledPowerBaseline or 0) > 0 then
        amount = amount + (stats.glacialChilledDamage or 0)
            * math.max(stats.weaponDamage or 0, stats.spellDamage or 0) / stats.glacialChilledPowerBaseline
    end
    if component.kind ~= "heal" and component.kind ~= "hot" and component.kind ~= "shield" then
        local templar = component.classSkill and component.skillClassName == "templar" and not component.isProc and not component.statusEffect
            and (m.templarFlatDamage or 0) or 0
        local flat = ((m.outgoingFlatDamage or 0) + templar) * (target.kind == "player" and 0.5 or 1)
        amount = amount + ((m.targetFlatDamage or 0) + flat) * (component.flatDamageWeight or 1)
    end
    if target.kind == "npc" and (component.lightAttack or component.heavyAttack) then
        amount = amount + (m.monsterWeaponFlatBonus or 0)
    end
    if component.heavyAttack then
        amount = amount + (m.heavyFlatBonus or 0)
        if target.kind == "npc" then amount = amount + (m.heavyMonsterFlatBonus or 0) end
    end
    if target.kind == "npc" and component.kind ~= "heal" and component.kind ~= "hot" and component.kind ~= "shield" then
        amount = amount + (m.flatMonsterDamage or 0)
    end
    if component.execute then
        amount = amount * D.ExecuteMultiplier(component.execute, health)
    end
    if component.kind == "shield" then
        if component.powerScaling == true then
            amount = amount * D.PowerFactor(stats, powerM) * powerDelta(stats, powerM)
        end
        amount = amount * D.ShieldChampionFactor(stats)
        if component.shieldHealthCap and stats.maxHealth then
            amount = math.min(amount, stats.maxHealth * component.shieldHealthCap)
        end
        return math.max(0, amount * (m.shieldMultiplier or 1) * (m.landslidePotency or 1) * (stats.slottedShieldRatio or 1))
    end
    if component.kind == "heal" then
        -- Tooltip-scaled heals use the same power changes as damage. Damage-linked
        -- and fixed heals lack barScaling and already carry their final amount.
        if component.barScaling and component.powerScaling ~= false then
            amount = amount * D.PowerFactor(stats, powerM) * powerDelta(stats, powerM)
        end
        if component.canCrit ~= false then
            amount = D.Critical(amount, D.HealCritChance(component, stats, m),
                critMultiplier)
        end
        local champion = CombatCueBonuses and CombatCueBonuses.ChampionBonus(component, stats, target) or 0
        local barHealing = component.barScaling and (stats.healingDoneRatio or 1) or 1
        local green = component.skillLineId and component.skillLineId == stats.greenBalanceLineId
            and (stats.greenBalanceHealing or 0) or 0
        local mending = (stats.mendingMax or 0) * (1 - clamp(m.healTargetHealth or 1, 0, 1))
        local tides = (stats.healingTides or 0) * (m.cruxCount or 0)
        return math.max(0, amount * (m.healingMultiplier or 1) * (1 + champion + green + mending + tides + (m.curativeCurse or 0)) * barHealing
            * (m.landslidePotency or 1) * CombatCuePvp.HealFactor(stats))
    end
    if component.canCrit ~= false then
        local chance = D.CritChance(component, stats, target, m)
        amount = D.Critical(amount, chance, critMultiplier)
    end
    local oakfather = sets.oakfather or {}
    local oakPen = (oakfather.penetration or 0) * (m.targetMajorBuffCount or 0)
    local oakPower = (oakfather.power or 0) * (m.targetMinorBuffCount or 0)
    local pen = D.Penetration(component.damageType, stats)
    if pen then
        local statusPen = ((stats.champion or {}).forceOfNature or 0) * math.max(0, m.statusCount or 0)
        pen = math.max(0, pen + (m.penetrationBonus or 0) + statusPen + oakPen - (stats.baselinePenetrationBonus or 0))
    end
    local directDamage = (component.damageClass or (component.kind == "dot" and "periodic" or "direct")) == "direct"
    if pen and directDamage then pen = pen + (m.directPenetrationBonus or 0) end
    if pen and stats.dismemberPen then
        local active = m.dismemberActive
        if active == nil then active = (stats.dismemberBaseline or 0) > 0 end
        pen = math.max(0, pen + (active and stats.dismemberPen or 0) - (stats.dismemberBaseline or 0))
    end
    -- Penetrating Magic only ignores spell resistance for Destruction Staff abilities.
    if pen and component.destructionSkill and (component.damageType == "fire" or component.damageType == "cold"
        or component.damageType == "shock" or component.damageType == "magic") then
        pen = pen + ((stats.staffBonus or {}).penetratingMagic or 0)
    end
    local mitigation = 0
    if pen ~= nil and component.ignoreArmor ~= true and not (m.ignoreArmorDirect and directDamage) then
        local resistanceType = D.ResistanceType(component.damageType)
        local typedReduction = resistanceType == "physical" and (m.armorReductionPhysical or 0) or (m.armorReductionSpell or 0)
        mitigation = D.Mitigation(target, pen, (m.armorReduction or 0) + typedReduction, component.damageType)
    end
    local power = component.powerScaling == false and 1 or D.PowerFactor(stats, powerM)
    if component.powerScaling ~= false then
        power = power * powerDelta(stats, powerM, (m.targetPowerBonus or 0) + oakPower)
    end
    local champion = CombatCueBonuses and CombatCueBonuses.ChampionBonus(component, stats, target) or 0
    local pet = component.pet and (m.petDamageMultiplier or 1) or 1
    if component.petFamily == "tormentor" and (target.health or 1) > 0.5 then
        pet = pet * (m.tormentorMultiplier or 1)
    end
    local weaponBonus, staff = 0, stats.staffBonus or {}
    if component.statusEffect then weaponBonus = staff.status or 0
    elseif component.applyWeaponPassive then
        if component.channelHit then weaponBonus = staff.channel or 0
        elseif component.damageClass == "periodic" or component.kind == "dot" then weaponBonus = staff.periodic or 0
        else weaponBonus = staff.direct or 0 end
    end
    local setBonus = (target.kind == "npc" and (m.monsterDamageBonus or 0) or 0) + (m.landslideBonus or 0)
    if component.statusEffect then setBonus = setBonus + (stats.statusDamageBonus or 0) end
    if component.statusEffect and component.damageType == "fire" then setBonus = setBonus + (stats.fanBurningDamage or 0) end
    if (component.lightAttack or component.heavyAttack or component.weaponSkill)
        and not component.isProc and not component.statusEffect then
        setBonus = setBonus + (m.weaponAttackBonus or 0)
    end
    if component.fightersStamina and not component.isProc and not component.statusEffect then
        setBonus = setBonus + (m.fightersStaminaBonus or 0)
    end
    if component.classSkill and not component.isProc and not component.statusEffect then
        setBonus = setBonus + (m.classDamageBonus or 0)
    end
    local damageClass = component.damageClass or ((component.kind == "dot" or component.kind == "hot") and "periodic" or "direct")
    if (component.classSkill and component.skillClassName == "necromancer")
        or damageClass == "periodic" then setBonus = setBonus + (m.necromancerOrDotBonus or 0) end
    if damageClass == "direct" then setBonus = setBonus + (m.directDamageBonus or 0) end
    if damageClass == "direct" and target.kind == "npc" then
        setBonus = setBonus + (sets.directMonsterDamage or 0)
    end
    setBonus = setBonus + (m.fatedDamageBonus or 0) * (target.kind == "player" and 0.5 or 1)
    if m.cycleUnending then
        local cap = target.kind == "player" and m.cycleUnending.pvpCap or m.cycleUnending.cap
        setBonus = setBonus + math.min(cap or 0, math.max(0, (m.playerHealth or 1) - health))
    end
    if component.damageType == "cold" then setBonus = setBonus + (stats.frostDamageBonus or 0) end
    if component.damageType == "physical" or component.damageType == "shock" then setBonus = setBonus + (stats.energized or 0) end
    if stats.amplitudeStep and stats.amplitudeStep > 0 then
        setBonus = setBonus + math.floor((health + 0.00000001) / stats.amplitudeStep) * 0.01
    end
    if not component.isProc and (component.targetMode == "area" or component.damageClass == "periodic"
        or component.kind == "dot") and not component.channelHit then
        setBonus = setBonus + (stats.worldInRuin or 0)
    end
    if not component.channelHit and (component.damageClass == "periodic" or component.kind == "dot") then
        setBonus = setBonus + (stats.rapidRot or 0)
    end
    if component.heavyAttack and target.kind == "npc" and not m.battleSpirit then
        setBonus = setBonus + (m.heavyMonsterBonus or 0)
    end
    if component.applyConditionalSets then
        local frostbite = sets.frostbite
        if frostbite then
            if component.damageType == "cold" and not component.isProc and not component.statusEffect then
                setBonus = setBonus + frostbite.frost
            end
            setBonus = setBonus + frostbite.chilled * (m.chilledChance or 0)
                + frostbite.brittle * (m.minorBrittleChance or 0)
        end
        if component.channelHit then setBonus = setBonus + (sets.channel or 0)
        elseif component.damageClass == "periodic" or component.kind == "dot" then setBonus = setBonus + (sets.periodic or 0) end
        -- NPC is the available proxy for a monster. The API does not
        -- reliably identify every monster type.
        if target.kind == "npc" then setBonus = setBonus + (sets.monsterDamage or 0) end
    end
    local attackMultiplier = 1
    if component.applyConditionalSets and (component.lightAttack or component.heavyAttack) then
        attackMultiplier = sets.lightHeavyMultiplier or 1
    end
    local typedTaken = (m.damageTakenByType or {})[component.damageType] or 0
    local slotted = component.barScaling and (stats.slottedDamageRatio or 1) or 1
    return math.max(0, amount * (1 - mitigation) * (m.damageMultiplier or 1) * (1 + typedTaken) * power * (1 + champion) * pet * slotted
        * (1 + weaponBonus + setBonus) * attackMultiplier * (m.landslidePotency or 1)
        * CombatCuePvp.DamageFactor(component, target))
end
