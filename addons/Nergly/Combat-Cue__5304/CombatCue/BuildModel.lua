CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Provenance for gear bonuses. Live stats already contain active static bonuses.
-- Only differences between bars are applied to the live baseline.
CombatCue.Build = {}
local B = CombatCue.Build
local ledgerGear, ledgerLanguage, cachedLedger
local costGear, costLanguage, cachedCosts
function B.InvalidateLedger()
    ledgerGear, ledgerLanguage, cachedLedger = nil, nil, nil
    costGear, costLanguage, cachedCosts = nil, nil, nil
end
-- Live buff values are discovered after the per-bar snapshot is built.
-- Carry their baseline into every bar before simulation uses those stats.
-- Reconstruct the shared flat power before applying each bar's known percentage
-- sources. The live sheet already includes the active bar's percentages.
function B.ReconcilePowerBars(live, bars, ledger, active, namedByBar)
    if not ledger or not ledger[active] then return end
    local function powerTerms(rows)
        local terms = { flat = 0, percent = 0 }
        for _, row in ipairs(rows or {}) do
            if row.stat == "weaponDamage" or row.stat == "offHandPower" then terms.flat = terms.flat + row.value
            elseif row.stat == "mainWeaponPower" then terms.main = (terms.main or 0) + row.value
            elseif row.stat == "slottedPowerPercent" or row.stat == "armorPowerPercent" or row.stat == "powerPercent" then
                terms.percent = terms.percent + row.value
            end
        end
        return terms
    end
    local base = powerTerms(ledger[active])
    local named = namedByBar and namedByBar[active] or live.baselineNamedPowerPercent or 0
    local timed = live.baselineTimedPowerPercent or 0
    local baseMultiplier = math.max(0.01, 1 + base.percent + named + timed)
    live.baselineOtherPowerPercent = base.percent
    for bar, stats in pairs(bars or {}) do
        local current = powerTerms(ledger[bar])
        local currentNamed = namedByBar and namedByBar[bar] or named
        local multiplier = math.max(0.01, 1 + current.percent + currentNamed + timed)
        stats.baselineTimedPowerPercent = timed
        local flat = current.flat - base.flat
        if current.main and base.main then flat = flat + current.main - base.main end
        stats.weaponDamage = math.max(0, ((live.weaponDamage or 0) / baseMultiplier + flat) * multiplier)
        stats.spellDamage = math.max(0, ((live.spellDamage or 0) / baseMultiplier + flat) * multiplier)
        stats.baselineNamedPowerPercent = currentNamed
        stats.baselineOtherPowerPercent = current.percent
    end
end
-- Reconstruct Balanced Warrior after the ordinary power reconciliation.
-- Armor is estimated from the active sheet and the recognized bar armor delta.
function B.ReconcileBalancedWarrior(live, bars, ledger, active, namedByBar)
    local rule = CombatCue.Passives and CombatCue.Passives.Get().balancedWarrior
    if not rule or not ledger or not ledger[active] then return end
    local function terms(rows)
        local result = { armor = 0, percent = 0, slotPower = 0, powerPercent = 0 }
        for _, row in ipairs(rows or {}) do
            if row.stat == "armor" then result.armor = result.armor + row.value
            elseif row.stat == "balancedWarriorArmorPercent" then result.percent = result.percent + row.value
            elseif row.stat == "balancedWarriorSlotPower" then result.slotPower = result.slotPower + row.value
            elseif row.stat == "slottedPowerPercent" or row.stat == "armorPowerPercent" or row.stat == "powerPercent" then
                result.powerPercent = result.powerPercent + row.value
            end
        end
        return result
    end
    local base = terms(ledger[active])
    local physical, spell = live.armorPhysical or live.armor or 0, live.armorSpell or live.armor or 0
    local basePower = (physical + spell) * rule.armorScale + base.slotPower
    local function armor(value, current)
        return math.max(0, (value / math.max(0.01, 1 + base.percent) + current.armor - base.armor)
            * math.max(0.01, 1 + current.percent))
    end
    for bar, stats in pairs(bars or {}) do
        local current = terms(ledger[bar])
        stats.armor = armor(live.armor or physical, current)
        stats.armorPhysical, stats.armorSpell = armor(physical, current), armor(spell, current)
        local power = (stats.armorPhysical + stats.armorSpell) * rule.armorScale + current.slotPower
        local named = namedByBar and namedByBar[bar] or live.baselineNamedPowerPercent or 0
        local multiplier = math.max(0.01, 1 + current.powerPercent + named + (live.baselineTimedPowerPercent or 0))
        local delta = (power - basePower) * multiplier
        stats.weaponDamage = math.max(0, (stats.weaponDamage or 0) + delta)
        stats.spellDamage = math.max(0, (stats.spellDamage or 0) + delta)
        stats.balancedWarriorArmorScale = rule.armorScale
    end
end
-- Resource percentages share an additive baseline with flat item bonuses.
function B.ReconcileResourceBars(live, bars, ledger, active, petActive, permanentPetActive)
    if not ledger or not ledger[active] then return end
    local function terms(rows)
        local flat = { maxHealth = 0, maxMagicka = 0, maxStamina = 0 }
        local percent = { maxHealth = 0, maxMagicka = 0, maxStamina = 0 }
        for _, row in ipairs(rows or {}) do
            local key, value = row.stat, row.value
            if flat[key] then flat[key] = flat[key] + value
            elseif key == "maxMagickaStamina" then
                flat.maxMagicka, flat.maxStamina = flat.maxMagicka + value, flat.maxStamina + value
            elseif key == "maxHealthPercent" or key == "armorHealthPercent" or key == "slottedHealthPercent"
                or (key == "petHealthPercent" and permanentPetActive == true) then
                percent.maxHealth = percent.maxHealth + value
            elseif key == "maxMagickaPercent" or key == "slottedMagickaPercent"
                or (key == "petMagickaPercent" and petActive == true) then percent.maxMagicka = percent.maxMagicka + value
            elseif key == "maxStaminaPercent" or key == "slottedStaminaPercent" then percent.maxStamina = percent.maxStamina + value
            elseif key == "maxMagickaStaminaPercent" then
                percent.maxMagicka, percent.maxStamina = percent.maxMagicka + value, percent.maxStamina + value
            end
        end
        return flat, percent
    end
    local fields = { maxHealth = "baselineHealthPercent", maxMagicka = "baselineMagickaPercent", maxStamina = "baselineStaminaPercent" }
    local baseFlat, basePercent = terms(ledger[active])
    local bonus = live.baselineMaxResourceBonus or 0
    for field, baseline in pairs(fields) do live[baseline] = basePercent[field] end
    for bar, stats in pairs(bars or {}) do
        local flat, percent = terms(ledger[bar])
        for field, baseline in pairs(fields) do
            stats[field] = math.max(0, ((live[field] or 0) / math.max(0.01, 1 + basePercent[field] + bonus)
                + flat[field] - baseFlat[field]) * math.max(0.01, 1 + percent[field] + bonus))
            stats[baseline] = percent[field]
        end
    end
end
-- Recovery on the sheet includes visible named buffs and known armor or
-- slotted percentages. Keep the named baseline for the simulator to adjust
-- as those buffs expire or change bars.
function B.ReconcileRecoveryBars(live, bars, ledger, active)
    if not ledger or not ledger[active] then return end
    local fields = {
        health = { stat = "healthRecovery", percent = "healthRecoveryPercent", armor = "armorHealthRecovery",
            slotted = "slottedHealthRecoveryPercent", baseline = "baselineOtherHealthRecoveryPercent" },
        magicka = { stat = "magickaRecovery", percent = "magickaRecoveryPercent", armor = "armorMagickaRecovery",
            slotted = "slottedMagickaRecoveryPercent", baseline = "baselineOtherMagickaRecoveryPercent" },
        stamina = { stat = "staminaRecovery", percent = "staminaRecoveryPercent", armor = "armorStaminaRecovery",
            slotted = "slottedStaminaRecoveryPercent", baseline = "baselineOtherStaminaRecoveryPercent" },
    }
    local function terms(rows, field)
        local flat, percent = 0, 0
        for _, row in ipairs(rows or {}) do
            if row.stat == field.stat then flat = flat + row.value
            elseif row.stat == field.percent or row.stat == field.armor or row.stat == field.slotted then
                percent = percent + row.value
            end
        end
        return flat, percent
    end
    for pool, field in pairs(fields) do
        local baseFlat, basePercent = terms(ledger[active], field)
        local named = (live.baselineResourceRecovery or {})[pool] or 0
        live[field.baseline] = basePercent
        for bar, stats in pairs(bars or {}) do
            local flat, percent = terms(ledger[bar], field)
            stats[field.stat] = math.max(0, ((live[field.stat] or 0) / math.max(0.01, 1 + basePercent + named)
                + flat - baseFlat) * math.max(0.01, 1 + percent + named))
            stats[field.baseline] = percent
        end
    end
end
function B.SyncBaselines(live, bars, ledger, active, namedByBar, petActive, permanentPetActive)
    for _, stats in pairs(bars or {}) do
        for _, key in ipairs({ "baselinePowerMultiplier", "baselineNamedPowerPercent", "baselinePowerBonus", "baselinePenetrationBonus", "baselineCritBonus", "baselineCritChanceBonus",
            "baselineArmorBonus", "baselineTakenMultiplier", "baselineMonsterTakenMultiplier", "baselineMaxResourceBonus", "baselineResourceRecovery", "baselineFlatRecovery" }) do stats[key] = live[key] end
    end
    B.ReconcilePowerBars(live, bars, ledger, active, namedByBar)
    B.ReconcileBalancedWarrior(live, bars, ledger, active, namedByBar)
    B.ReconcileResourceBars(live, bars, ledger, active, petActive, permanentPetActive)
    B.ReconcileRecoveryBars(live, bars, ledger, active)
end
local conditionalGear, conditionalLanguage, conditionalBars
local function clean(s)
    return string.lower(s or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
end
local function num(s) return s and tonumber((s:gsub(",", ""))) end
-- Flat jewelry cost glyphs are already reflected in GetSlotAbilityCost.
-- Record their provenance without subtracting them from those costs again.
function B.CostGlyph(description)
    local text = clean(description)
    local pool, raw = text:match("^reduces?%s+([%a%s,]+)%s+cost of [%a%s]+ by%s+([%d,]+)")
    local amount = num(raw)
    if not pool or not amount or amount <= 0 then return nil end
    pool = pool:gsub("%s+", " ")
    if pool == "magicka" then return "magickaCostFlat", amount end
    if pool == "stamina" then return "staminaCostFlat", amount end
    if pool == "health, magicka, and stamina" or pool == "health, magicka and stamina" then
        return "skillCostFlat", amount
    end
end
function B.MoraScribeRule(description)
    local text = clean(description)
    local major, cap, minor, minorCap = text:match("^increase your critical chance by%s+([%d,]+) for every major buff active on you, up to%s+([%d,]+) critical chance[%.!]%s*increase your critical damage done by%s+([%d%.]+)%% for every minor buff active on you, up to%s+([%d%.]+)%% critical damage done[%.!]?%s*$")
    major, cap, minor, minorCap = num(major), num(cap), tonumber(minor), tonumber(minorCap)
    if not major or not cap or not minor or not minorCap or major <= 0 or cap < major or cap > 10000
        or minor <= 0 or minorCap < minor or minorCap > 100 then return nil end
    return { perMajor = major, majorCap = cap, perMinor = minor / 100, minorCap = minorCap / 100 }
end
function B.MoraScribeValues(rule, majorCount, minorCount)
    if not rule or not CombatCue.State.Finite(majorCount) or not CombatCue.State.Finite(minorCount) then return 0, 0 end
    return math.min(rule.majorCap, math.max(0, majorCount) * rule.perMajor),
        math.min(rule.minorCap, math.max(0, minorCount) * rule.perMinor)
end
function B.PaleOrderRule(description)
    local text = clean(description)
    local fraction, reduction = text:match("^restore%s+([%d%.]+)%% of the damage you deal as health[%.!]%s*this value is decreased by%s+([%d%.]+)%% per ally you are grouped with[%.!]%s*you cannot be healed by anyone but yourself, your pets, or your companions[%.!]?%s*$")
    fraction, reduction = tonumber(fraction), tonumber(reduction)
    if not fraction or not reduction or fraction <= 0 or fraction > 100 or reduction <= 0 or reduction > fraction then return nil end
    return { fraction = fraction / 100, perAlly = reduction / 100 }
end
function B.PaleOrderFraction(rule, allies)
    if not rule or not CombatCue.State.Finite(allies) or allies < 0 then return 0 end
    return math.max(0, rule.fraction - rule.perAlly * math.min(11, math.floor(allies)))
end
-- Ansuul's second bonus requires an observed interrupt during combat.
function B.AnsuulRule(description)
    local text = clean(description)
    local base, extra, duration = text:match("^increases your damage done against monsters by%s+([%d%.]+)%%[%.!]%s*when you interrupt a target while in combat, you increase your damage done against monsters by an additional%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    base, extra, duration = tonumber(base), tonumber(extra), tonumber(duration)
    if not base or not extra or not duration or base <= 0 or base > 1e2 or extra <= 0
        or extra > 1e2 or duration <= 0 or duration > 120 then return nil end
    return { base = base / 100, extra = extra / 100, duration = duration }
end
function B.NightMotherRule(description)
    local text = clean(description)
    local armor, duration = text:match("^when you deal critical damage you apply major breach to the enemy, reducing their physical and spell resistance by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]?%s*$")
    armor, duration = num(armor), tonumber(duration)
    if armor ~= 5948 or duration ~= 4 then return nil end
    return { armor = armor, duration = duration }
end
-- Match a complete unconditional bonus. A phrase inside a conditional
-- description cannot establish permanent DoT or channel damage.
function B.PeriodicSetBonus(description)
    local text = clean(description)
    local raw = text:match("^increase%s+the damage your damage over time and channeled attacks do by%s+([%d%.]+)%%%s*[%.!]?%s*$")
        or text:match("^increases%s+your damage over time and channeled attacks' damage by%s+([%d%.]+)%%%s*[%.!]?%s*$")
    local value = raw and tonumber(raw)
    if not value or value <= 0 or value > 100 then return nil end
    return value / 100
end
-- A direct-damage bonus against monsters must not become a general
-- monster or direct-damage bonus when the equipped bar changes.
function B.DirectMonsterRule(description)
    local text = clean(description):gsub("%s+", " ")
    local raw = text:match("^increase your direct damage done to monsters by%s+([%d%.]+)%%%s*[%.!]?%s*$")
        or text:match("^increases your direct damage done to monsters by%s+([%d%.]+)%%%s*[%.!]?%s*$")
    local value = raw and tonumber(raw)
    if not value or value <= 0 or value > 100 then return nil end
    return value / 100
end
function B.HighlandRule(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local static = text:match("^adds%s+([%d,]+)%s+critical chance[,%.!]%s*")
    if static then text = text:gsub("^adds%s+[%d,]+%s+critical chance[,%.!]%s*", "", 1) end
    local rating = text:match("^while in combat, each second you stand still grants you a stack of sentinel's eye, increasing your critical chance by%s+([%d,]+)%s+per stack, stacking up to 3 times[%.!]%s*each second you move, one stack is removed[%.!]%s*using charge and teleport abilities does not remove stacks, and exiting combat will remove all stacks of sentinel's eye[%.!]?%s*$")
    rating, static = num(rating), static and num(static) or 0
    if not rating or rating <= 0 or rating > 2000 or not static or static > 5000 then return nil end
    return { rating = rating, cap = 3, static = static }
end
local damageNames = { magic = "magic", flame = "fire", frost = "cold", shock = "shock",
    physical = "physical", bleed = "bleed", poison = "poison", disease = "disease" }
function B.TypePower(description)
    local text = clean(description)
    local amount, first, second = text:match("^adds%s+([%d,]+)%s+weapon and spell damage to your%s+(%a+)%s+and%s+(%a+)%s+damage abilities%s*[%.!]?%s*$")
    if not amount then
        amount, first = text:match("^adds%s+([%d,]+)%s+weapon and spell damage to your%s+(%a+)%s+damage abilities%s*[%.!]?%s*$")
    end
    amount = num(amount)
    if not amount or amount <= 0 or not damageNames[first] or (second and not damageNames[second]) then return nil end
    return amount, damageNames[first], second and damageNames[second]
end
function B.ClassPower(description)
    local text = clean(description)
    local value = num(text:match("^adds%s+([%d,]+)%s+weapon and spell damage to your class abilities[%.!]?%s*$"))
    return value and value > 0 and value <= 5000 and value or nil
end
function B.FrostbiteRule(description)
    local text = clean(description)
    local frost, chilled, brittle = text:match("^increases your damage done with frost abilities by%s+([%d%.]+)%%[%.!]%s*increases your damage done against chilled enemies by%s+([%d%.]+)%%[%.!]%s*increases your damage done against enemies afflicted with minor brittle by%s+([%d%.]+)%%[%.!]?%s*$")
    frost, chilled, brittle = tonumber(frost), tonumber(chilled), tonumber(brittle)
    if not frost or not chilled or not brittle or frost <= 0 or chilled <= 0 or brittle <= 0
        or frost > 100 or chilled > 100 or brittle > 100 then return nil end
    return { frost = frost / 100, chilled = chilled / 100, brittle = brittle / 100 }
end
-- New Moon Acolyte combines a static stat and an ability-cost penalty.
function B.NewMoonRule(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local power, cost = text:match("^adds%s+([%d,]+)%s+weapon and spell damage[%.!]%s*increases the cost of your active abilities by%s+([%d%.]+)%%[%.!]?%s*$")
    power, cost = num(power), tonumber(cost)
    if not power or power <= 0 or power > 600 or cost ~= 5 then return nil end
    return { power = power, cost = cost / 100 }
end
function B.NewMoonCost(gear, bar, english)
    if not english then return 0 end
    for _, set in pairs(gear and gear.bars and gear.bars[bar] and gear.bars[bar].sets or {}) do
        if CombatCue.Equipment.SetAvailable(set) and clean(set.name) == "new moon acolyte" then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    local rule = B.NewMoonRule(bonus.description)
                    if rule then return rule.cost end
                end
            end
        end
    end
    return 0
end
-- GetSlotAbilityCost is treated as already including the bar's set penalty.
-- Store a pre-penalty baseline so the simulator can apply the penalty once.
function B.NormalizeNewMoon(action, cost)
    if not action or not cost or cost <= 0 or action.frenzyToggle then return end
    for pool, amount in pairs(action.costs or {}) do action.costs[pool] = amount / (1 + cost) end
    action.abilityCostIncrease = cost
end
-- Vicious Serpent combines a static stat, a stamina discount and a kill refund.
function B.ViciousSerpentRule(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local power, discount, refund, duration, speed = text:match(
        "^adds%s+([%d,]+)%s+weapon and spell damage,%s*reduces the cost of your stamina abilities by%s+([%d%.]+)%%[%.!]%s*when an enemy you have recently damaged dies,%s*you restore%s+([%d,]+)%s+stamina and gain major expedition for%s+([%d%.]+)%s+seconds,%s*increasing your movement speed by%s+([%d%.]+)%%[%.!]%s*these effects can occur once every second[%.!]?%s*$")
    power, discount, refund, duration, speed = num(power), tonumber(discount), num(refund), tonumber(duration), tonumber(speed)
    if not power or power <= 0 or power > 600 or discount ~= 8 or not refund or refund <= 0 or refund > 10000
        or duration ~= 8 or speed ~= 30 then return nil end
    return { power = power, discount = discount / 100, refund = refund, duration = duration }
end
function B.ViciousSerpentCost(gear, bar, english)
    if not english then return 0 end
    for _, set in pairs(gear and gear.bars and gear.bars[bar] and gear.bars[bar].sets or {}) do
        if CombatCue.Equipment.SetAvailable(set) and clean(set.name) == "vicious serpent" then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    local rule = B.ViciousSerpentRule(bonus.description)
                    if rule then return rule.discount end
                end
            end
        end
    end
    return 0
end
-- Slot costs are assumed to include the currently active set discount.
function B.NormalizeViciousSerpent(action, discount)
    if not action or action.frenzyToggle or not discount or discount <= 0 then return end
    if action.costs and action.costs.stamina then
        action.costs.stamina = action.costs.stamina / (1 - discount)
        action.staminaAbilityCostDiscount = discount
    end
end
-- False God's Devotion has a Magicka discount alongside its kill refund.
function B.FalseGodCostRule(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    text = text:gsub("you have recently damaged", "you recently damaged")
    local rawPower, remainder = text:match("^adds%s+([%d,]+)%s+weapon and spell damage,%s*(.*)$")
    local power = num(rawPower)
    if rawPower then
        if not power or power <= 0 or power > 600 then return nil end
        text = remainder
    end
    local discount, refund, duration, speed = text:match(
        "^reduces the cost of your magicka abilities by%s+([%d%.]+)%%[%.!]%s*when an enemy you recently damaged dies,%s*you restore%s+([%d,]+)%s+magicka and gain major expedition for%s+([%d%.]+)%s+seconds,%s*increasing your movement speed by%s+([%d%.]+)%%[%.!]%s*these effects can occur once every second[%.!]?%s*$")
    discount, refund, duration, speed = tonumber(discount), num(refund), tonumber(duration), tonumber(speed)
    if discount ~= 8 or not refund or refund <= 0 or refund > 10000 or duration ~= 8 or speed ~= 30 then return nil end
    return { discount = discount / 100, refund = refund, power = power }
end
function B.FalseGodCost(gear, bar, english)
    if not english then return 0 end
    for _, set in pairs(gear and gear.bars and gear.bars[bar] and gear.bars[bar].sets or {}) do
        local name = clean(set.name)
        if CombatCue.Equipment.SetAvailable(set) and (name == "false god's devotion" or name == "perfected false god's devotion") then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    local rule = B.FalseGodCostRule(bonus.description)
                    if rule then return rule.discount end
                end
            end
        end
    end
    return 0
end
function B.NormalizeFalseGod(action, discount)
    if not action or action.frenzyToggle or not discount or discount <= 0 then return end
    if action.costs and action.costs.magicka then
        action.costs.magicka = action.costs.magicka / (1 - discount)
        action.magickaAbilityCostDiscount = discount
    end
end
-- Equipment snapshots are replaced on invalidation. Parse set costs once per
-- snapshot and bar, rather than once per candidate ability on every update.
function B.SetCosts(gear, bar, english)
    if gear ~= costGear or english ~= costLanguage or not cachedCosts then
        costGear, costLanguage, cachedCosts = gear, english, {}
    end
    if not cachedCosts[bar] then
        cachedCosts[bar] = { newMoon = B.NewMoonCost(gear, bar, english),
            vicious = B.ViciousSerpentCost(gear, bar, english), falseGod = B.FalseGodCost(gear, bar, english) }
    end
    return cachedCosts[bar]
end
function B.ParseStatic(description)
    local text = clean(description)
    local highland = B.HighlandRule(description)
    if highland and highland.static > 0 then return "critRating", highland.static end
    -- Impenetrable also describes durability, which has no combat-stat effect.
    local resistance, durability = text:match("^increases critical resistance by%s+([%d,]+)%s+and this item takes%s+([%d%.]+)%% less durability damage[%.!]?%s*$")
    local critRes = resistance and num(resistance)
    if critRes and critRes > 0 and critRes <= 1000 and tonumber(durability) == 50 then return "critResistance", critRes end
    local added = tonumber(text:match("^adds%s+([%d%.]+)%% healing taken%s*[%.!]?%s*$"))
    if added and added > 0 and added <= 100 then return "healingTaken", added / 100 end
    local done = tonumber(text:match("^adds%s+([%d%.]+)%% healing done%s*[%.!]?%s*$"))
    if done and done > 0 and done <= 100 then return "healingDone", done / 100 end
    if text:find("your heavy attacks deal an additional", 1, true) and CombatCue.Bonuses and CombatCue.Bonuses.Infallible then
        local rule = CombatCue.Bonuses.Infallible(description)
        if rule then return "critRating", rule.staticCritical end
    end
    if text:find("when you deal damage, your offensive penetration is increased by", 1, true)
        and CombatCue.Bonuses and CombatCue.Bonuses.TwiceFanged then
        local rule = CombatCue.Bonuses.TwiceFanged(description)
        if rule and rule.staticPenetration then return "pen", rule.staticPenetration end
    end
    -- Match the entire sentence. Additional clauses can make a stat conditional.
    local raw, subject = text:match("^adds%s+([%d,]+)%s+([%a%s]+)[%.!]?%s*$")
    local percent
    if not raw then
        subject, raw, percent = text:match("^increases%s+([%a%s]+)%s+by%s+([%d,%.]+)(%%?)[%.!]?%s*$")
    end
    if not subject or not raw then return nil end
    subject = subject:gsub("^your%s+", ""):gsub("%s+$", "")
    local value = num(raw)
    if not value or value <= 0 then return nil end
    if percent == "%" then
        if value > 100 then return nil end
        if subject == "healing done" then return "healingDone", value / 100 end
        if subject == "healing taken" then return "healingTaken", value / 100 end
        if subject == "critical" or subject == "critical chance" or subject == "weapon and spell critical" then
            return "crit", value / 100
        end
        return nil
    end
    local stats = {
        ["critical resistance"] = "critResistance", ["weapon and spell damage"] = "weaponDamage",
        ["critical chance"] = "critRating", ["critical chance rating"] = "critRating",
        ["weapon and spell critical"] = "critRating", ["weapon and spell critical rating"] = "critRating",
        ["offensive penetration"] = "pen", ["physical and spell penetration"] = "pen", ["armor and spell penetration"] = "pen",
        ["maximum magicka"] = "maxMagicka",
        ["maximum stamina"] = "maxStamina", ["maximum health"] = "maxHealth",
        armor = "armor", ["physical and spell resistance"] = "armor",
        ["spell resistance and physical resistance"] = "armor", ["physical resistance and spell resistance"] = "armor",
        ["health recovery"] = "healthRecovery", ["magicka recovery"] = "magickaRecovery", ["stamina recovery"] = "staminaRecovery",
    }
    return stats[subject], value
end
-- Triune supplies three separate flat resources. Require the complete tooltip
-- so a conditional or unrelated effect cannot be mistaken for a static trait.
function B.JewelryResources(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local a, av, b, bv, c, cv = text:match("^increases maximum (%a+) by ([%d,]+), maximum (%a+) by ([%d,]+), and maximum (%a+) by ([%d,]+)[%.!]?%s*$")
    if not a then return nil end
    local names = { health = "maxHealth", magicka = "maxMagicka", stamina = "maxStamina" }
    local result = {}
    for name, raw in pairs({ [a] = av, [b] = bv, [c] = cv }) do
        local stat, value = names[name], num(raw)
        if not stat or not value or value <= 0 or value > 10000 then return nil end
        result[stat] = value
    end
    if not result.maxHealth or not result.maxMagicka or not result.maxStamina then return nil end
    return result
end
function B.JewelryEnchantBonus(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local raw = text:match("^increases jewelry enchantment effectiveness by ([%d%.]+)%%[%.!]?%s*$")
        or text:match("^increases the effect of this item's enchantment by ([%d%.]+)%%[%.!]?%s*$")
    local value = tonumber(raw)
    return value and value > 0 and value <= 100 and value / 100 or nil
end
-- Some set bonuses combine a flat stat with a permanent named buff.
-- Match the full tooltip before extracting either part.
function B.PermanentSetRule(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local prefix, name, explanation = text:match("^(.-)gain%s+([%a%s]+)%s+at all times,%s*(.-)[%.!]?%s*$")
    if not name then prefix, name, explanation = text:match("^(.-)gain%s+([%a%s]+),%s*(.-)[%.!]?%s*$") end
    if not name then return nil end
    local stat, value
    if prefix ~= "" then
        local flat = prefix:match("^(.+),%s*$")
        if not flat then return nil end
        stat, value = B.ParseStatic(flat)
        if not stat then return nil end
    end
    local explanations = {
        ["major savagery"] = { "increasing your weapon and spell critical rating by 2629", "increasing weapon and spell critical by 2629" },
        ["major prophecy"] = { "increasing your weapon and spell critical rating by 2629", "increasing spell critical by 2629" },
        ["minor savagery"] = { "increasing your weapon and spell critical rating by 1314" },
        ["minor prophecy"] = { "increasing your weapon and spell critical rating by 1314" },
        ["major berserk"] = { "increasing your damage done by 10%" },
        ["minor berserk"] = { "increasing your damage done by 5%" },
        ["major slayer"] = { "increasing your damage done to monsters by 10%", "increasing your damage done to dungeon, trial, and arena monsters by 10%" },
        ["minor slayer"] = { "increasing your damage done to monsters by 5%", "increasing your damage done to dungeon, trial, and arena monsters by 5%" },
        ["major aegis"] = { "reducing damage taken from monsters by 10%", "reducing your damage taken from dungeon, trial, and arena monsters by 10%" },
        ["minor aegis"] = { "reducing damage taken from monsters by 5%", "reducing your damage taken from dungeon, trial, and arena monsters by 5%" },
        ["major protection"] = { "reducing your damage taken by 10%" }, ["minor protection"] = { "reducing your damage taken by 5%" },
        ["major courage"] = { "increasing your weapon and spell damage by 430" }, ["minor courage"] = { "increasing your weapon and spell damage by 215" },
        ["major resolve"] = { "increasing your physical and spell resistance by 5948" }, ["minor resolve"] = { "increasing your physical and spell resistance by 2974" },
        ["major force"] = { "increasing your critical damage by 20%" }, ["minor force"] = { "increasing your critical damage by 10%" },
        ["major mending"] = { "increasing your healing done by 16%" }, ["minor mending"] = { "increasing your healing done by 8%" },
        ["minor fortitude"] = { "increasing your health recovery by 15%" },
        ["minor intellect"] = { "increasing your magicka recovery by 15%" }, ["minor endurance"] = { "increasing your stamina recovery by 15%" },
    }
    local valid = false
    if CombatCue.Effects and CombatCue.Effects.NamedBuff(name, 1) then
        for _, expected in ipairs(explanations[name] or {}) do if explanation == expected then valid = true; break end end
    end
    if not valid then return nil end
    return { name = name, stat = stat, value = value }
end
function B.CriticalDamage(description)
    local text = clean(description)
    local pct = tonumber(text:match("^increases%s+your%s+critical damage and critical healing%s+by%s+([%d%.]+)%%[%.!]?%s*$"))
    return pct and pct > 0 and pct <= 100 and pct / 100 or nil
end
function B.Bloodthirsty(description)
    local text = clean(description)
    if not text:find("under", 1, true) or not text:find("weapon and spell damage", 1, true) then return nil end
    local threshold = tonumber(text:match("under%s+(%d+)%%%s+health"))
    local maximum = num(text:match("up to%s+([%d,]+)"))
    if threshold and maximum and threshold > 0 and threshold <= 100 then return maximum, threshold / 100 end
end
function B.Charged(description)
    local text = clean(description)
    if not text:find("chance to apply status effects", 1, true) then return nil end
    local pct = tonumber(text:match("by%s+([%d%.]+)%%"))
    return pct and pct / 100 or nil
end
function B.Decisive(description)
    local text = clean(description)
    if not text:find("when you gain ultimate", 1, true) then return nil end
    local pct = tonumber(text:match("([%d%.]+)%% chance to gain 1 additional ultimate"))
    return pct and pct <= 100 and pct / 100 or nil
end
function B.HeartlandRule(description)
    local text = clean(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local raw = text:match("^increases? the effectiveness of your weapon traits by ([%d%.]+)%%[%.!]%s*this does not affect ornate or intricate traits[%.!]?%s*$")
        or text:match("^increases? the effectiveness of your weapon traits by ([%d%.]+)%%[%.!]?%s*$")
    local value = tonumber(raw)
    return value and value > 0 and value <= 100 and value / 100 or nil
end
function B.HeartlandBonus(data)
    for _, set in pairs(data and data.sets or {}) do
        if clean(set.name) == "heartland conqueror" and CombatCue.Equipment.SetAvailable(set) then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    return B.HeartlandRule(bonus.description) or 0
                end
            end
        end
    end
    return 0
end
function B.ArmorTrait(description)
    local text = clean(description)
    local pct = tonumber(text:match("by%s+([%d%.]+)%%"))
    if not pct or pct <= 0 or pct > 100 then return nil end
    if text:find("effect of your mundus stone", 1, true) or text:find("mundus stone effects", 1, true) then
        return "mundusEffect", pct / 100
    end
    if text:find("armor value", 1, true) then return "reinforcedArmorPercent", pct / 100 end
    if text:find("cost of block", 1, true) then return "blockCostReduction", pct / 100 end
    if text:find("roll dodge", 1, true) and text:find("sprint", 1, true) then return "movementCostReduction", pct / 100 end
end
-- Armor Infused affects the glyph on this piece, including a shield.
function B.OakfatherRule(description)
    local text = clean(description):gsub("%s+", " ")
    local pen, power = text:match("^gain%s+([%d,]+)%s+offensive penetration against enemies for each major buff they have active[%.!]%s*gain%s+([%d,]+)%s+weapon and spell damage against enemies for each minor buff they have active[%.!]?%s*$")
    pen, power = num(pen), num(power)
    if not pen or not power or pen <= 0 or pen > 2000 or power <= 0 or power > 500 then return nil end
    return { penetration = pen, power = power }
end
function B.NecropotenceRule(description)
    local text = clean(description):gsub("%s+", " ")
    local raw = text:match("^while you have a summoned combat pet active your max magicka is increased by%s+([%d%.]+)%%%s*[%.!]?%s*$")
        or text:match("^while you have a summoned combat pet active your maximum magicka is increased by%s+([%d%.]+)%%%s*[%.!]?%s*$")
    local value = raw and tonumber(raw)
    if not value or value <= 0 or value > 30 then return nil end
    return value / 100
end
function B.ArmorEnchantBonus(description)
    local text = clean(description)
    local pct = tonumber(text:match("^increases?%s+armor enchantment effect by%s+([%d%.]+)%%%s*[%.!]?%s*$"))
        or tonumber(text:match("^increases?%s+the effect of armor enchantments by%s+([%d%.]+)%%%s*[%.!]?%s*$"))
    if not pct or pct <= 0 or pct > 100 then return nil end
    return pct / 100
end
function B.MundusLines(ledger)
    local lines, indices = {}, {}
    do
        indices = { GetUnitActiveMundusStoneBuffIndices("player") }
    end
    for i = 1, #indices do
        local index = indices[i]
        if type(index) == "number" and index > 0 then
            local name, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", index)
            if id then
                local stone = GetAbilityMundusStoneType(id)
                lines[#lines + 1] = "Mundus · " .. tostring(name or id) .. " · type " .. tostring(stone or "unknown")
            end
        end
    end
    if #lines == 0 then lines[1] = "Mundus · no active stone identified by the available API" end
    for bar, entries in pairs(ledger or {}) do
        local bonus = 0
        for _, row in ipairs(entries) do if row.stat == "mundusEffect" then bonus = bonus + row.value end end
        lines[#lines + 1] = string.format("Bar %s · Divines amplification %.1f%% · included in live stats", tostring(bar), bonus * 100)
    end
    return lines
end
function B.Ledger(gear, english)
    if gear == ledgerGear and english == ledgerLanguage then return cachedLedger end
    local result = {}
    for bar, data in pairs(gear.bars or {}) do
        local entries = {}
        result[bar] = entries
        local heartland = english and B.HeartlandBonus(data) or 0
        local function add(sourceType, sourceId, stat, value, extra)
            if not stat or not value then return end
            local row = { sourceType = sourceType, sourceId = sourceId, stat = stat, value = value,
                includedInLiveStats = true, conditional = false, provenance = "derived from item tooltip" }
            for k, v in pairs(extra or {}) do row[k] = v end
            local set = sourceType == "set" and data.sets and data.sets[sourceId]
            if set and set.suppressionUnknown then
                row.suppressionUncertain, row.estimated = true, true
            end
            if row.slot and (sourceType == "trait" or sourceType == "armor enchant" or sourceType == "jewelry enchant") then
                for _, item in ipairs(data.items or {}) do
                    if item.slotName == row.slot then
                        local category = sourceType == "trait" and "trait" or "enchant"
                        local kind
                        if category == "trait" then kind = item.traitSuppression else kind = item.enchantSuppression end
                        if CombatCue.Equipment.SuppressionState(kind, category) == "unknown" then
                            row.suppressionUncertain, row.estimated = true, true
                        end
                        break
                    end
                end
            end
            entries[#entries + 1] = row
        end
        for _, item in ipairs(data.items) do
            if english then
                local jewelry = item.slotName == "NECK" or item.slotName == "RING1" or item.slotName == "RING2"
                local traitDescription = CombatCue.Equipment.BonusUsable(item.traitSuppression, "trait") and item.traitDescription or nil
                local bt, threshold
                if jewelry then bt, threshold = B.Bloodthirsty(traitDescription) end
                local charged = B.Charged(traitDescription)
                local decisive = item.bar and B.Decisive(traitDescription)
                local armorTrait, armorValue = B.ArmorTrait(traitDescription)
                local resources = jewelry and B.JewelryResources(traitDescription)
                local jewelryInfused = jewelry and B.JewelryEnchantBonus(traitDescription)
                if resources then
                    for stat, value in pairs(resources) do
                        add("trait", item.id, stat, value, { slot = item.slotName, provenance = "Triune resource tooltip" })
                    end
                elseif jewelryInfused then
                    -- The effect is recorded with this item's enchantment below.
                elseif bt then
                    add("trait", item.id, "bloodthirsty", bt, { conditional = true, threshold = threshold,
                        includedInLiveStats = false, slot = item.slotName })
                elseif charged then
                    add("trait", item.id, "statusChanceBonus", charged, { slot = item.slotName })
                elseif decisive then
                    add("trait", item.id, "decisiveChance", decisive, { slot = item.slotName, conditional = true,
                        includedInLiveStats = false })
                elseif armorTrait then
                    add("trait", item.id, armorTrait, armorValue, { slot = item.slotName,
                        conditional = armorTrait == "blockCostReduction" or armorTrait == "movementCostReduction" })
                else
                    local stat, value = B.ParseStatic(traitDescription)
                    add("trait", item.id, stat, value, { slot = item.slotName })
                end
                -- Only amplify recognized combat traits on weapons. Shield traits
                -- are armor traits, even though shields occupy a weapon slot.
                if heartland > 0 and item.bar and not (WEAPONTYPE_SHIELD and item.weaponType == WEAPONTYPE_SHIELD) then
                    local stat, value = B.ParseStatic(traitDescription)
                    if charged then stat, value = "statusChanceBonus", charged
                    elseif decisive then stat, value = "decisiveChance", decisive end
                    if stat == "pen" or stat == "critRating" or stat == "crit" or stat == "armor"
                        or stat == "healingDone" or stat == "statusChanceBonus" or stat == "decisiveChance" then
                        add("set trait", item.id, stat, value * heartland, { slot = item.slotName, estimated = true,
                            provenance = "Heartland Conqueror weapon-trait amplification" })
                    end
                end
                local shield = item.bar and WEAPONTYPE_SHIELD and item.weaponType == WEAPONTYPE_SHIELD
                if not item.bar or shield then
                    local description = CombatCue.Equipment.BonusUsable(item.enchantSuppression, "enchant") and item.enchantDescription or nil
                    local stat, value = B.ParseStatic(description)
                    local costStat, costValue = B.CostGlyph(description)
                    add(jewelry and "jewelry enchant" or "armor enchant", item.enchantId, stat, value, { slot = item.slotName })
                    local infused = jewelryInfused or (not jewelry and B.ArmorEnchantBonus(traitDescription))
                    if stat and value and infused then
                        add(jewelry and "jewelry trait" or "armor trait", item.id, stat, value * infused, { slot = item.slotName,
                            estimated = true, provenance = "Infused scaling; assumes the item-link glyph is unscaled" })
                    end
                    if costStat then
                        add("jewelry enchant", item.enchantId, costStat, costValue, { slot = item.slotName,
                            includedInSlotCosts = true, includedInLiveStats = false, provenance = "item tooltip; live slot cost is authoritative" })
                        if infused then
                            add(jewelry and "jewelry trait" or "armor trait", item.id, costStat, costValue * infused, {
                                slot = item.slotName, estimated = true, includedInSlotCosts = true, includedInLiveStats = false,
                                provenance = "Infused scaling estimate; live slot cost is authoritative" })
                        end
                    end
                end
            end
            if item.slotName == "MAIN_HAND" or item.slotName == "BACKUP_MAIN" then
                if item.weaponPower and item.weaponPower > 0 then
                    add("weapon", item.id, "mainWeaponPower", item.weaponPower,
                        { slot = item.slotName, estimated = true })
                end
            end
            if item.bar and WEAPONTYPE_SHIELD and item.weaponType == WEAPONTYPE_SHIELD and (item.armor or 0) > 0 then
                add("shield", item.id, "armor", item.armor, { slot = item.slotName, estimated = true,
                    provenance = "item armor rating, including observable trait effects" })
            end
        end
        for _, row in ipairs(CombatCue.Passives and CombatCue.Passives.OffHandLedger(data) or {}) do
            add(row.sourceType, row.sourceId, row.stat, row.value, { slot = row.slot, estimated = true,
                provenance = "off-hand weapon power and purchased passive" })
        end
        if english then
            for _, passive in ipairs(CombatCue.Passives and CombatCue.Passives.StaticLedger() or {}) do
                add("passive", passive.sourceId, passive.stat, passive.value, {
                    conditional = passive.stat == "petHealthPercent",
                    provenance = passive.stat == "petHealthPercent" and "permanent summoned combat pet condition"
                        or "unconditional purchased passive tooltip, included in live stats" })
            end
            for _, passive in ipairs(CombatCue.Passives and CombatCue.Passives.WeaponLedger(gear, bar) or {}) do
                add("passive", passive.sourceId, passive.stat, passive.value, { slot = passive.slot,
                    provenance = "derived from passive tooltip and equipped weapon" })
            end
            for _, passive in ipairs(CombatCue.Passives and CombatCue.Passives.SlottedLedger(bar) or {}) do
                add(passive.sourceType or "passive", passive.sourceId, passive.stat, passive.value, { slot = passive.slot,
                    conditional = passive.stat == "stormVoicePerUltimate" or passive.stat == "slottedShieldBonus",
                    includedInLiveStats = passive.stat ~= "stormVoicePerUltimate" and passive.stat ~= "slottedShieldBonus",
                    provenance = passive.stat == "slottedShieldBonus" and "passive tooltip and active-bar shield tooltip baseline"
                        or "derived from passive tooltip and slotted skill lines" })
            end
            for _, passive in ipairs(CombatCue.Passives and CombatCue.Passives.ArmorLedger(data) or {}) do
                add("passive", passive.sourceId, passive.stat, passive.value, { slot = passive.slot,
                    conditional = true, provenance = "armor pieces and purchased passive tooltip" })
            end
            for id, set in pairs(data.sets) do
                for _, bonus in pairs(set.bonuses) do
                    if bonus.active then
                        local stat, value = B.ParseStatic(bonus.description)
                        local permanent = B.PermanentSetRule(bonus.description)
                        if permanent then stat, value = permanent.stat, permanent.value end
                        local newMoon = clean(set.name) == "new moon acolyte" and bonus.required == 5
                            and not bonus.perfected and B.NewMoonRule(bonus.description)
                        if newMoon then
                            stat, value = "weaponDamage", newMoon.power
                            add("set", id, "skillCostIncrease", newMoon.cost, { required = 5, conditional = true,
                                includedInSlotCosts = true, includedInLiveStats = false,
                                provenance = "New Moon Acolyte five-piece ability cost penalty" })
                        end
                        local vicious = clean(set.name) == "vicious serpent" and bonus.required == 5
                            and not bonus.perfected and B.ViciousSerpentRule(bonus.description)
                        if vicious then
                            stat, value = "weaponDamage", vicious.power
                            add("set", id, "staminaSkillCostDiscount", vicious.discount, { required = 5, conditional = true,
                                includedInSlotCosts = true, includedInLiveStats = false,
                                provenance = "Vicious Serpent five-piece stamina ability discount" })
                        end
                        local name = clean(set.name)
                        local falseGod = (name == "false god's devotion" or name == "perfected false god's devotion")
                            and bonus.required == 5 and not bonus.perfected and B.FalseGodCostRule(bonus.description)
                        if falseGod then
                            if falseGod.power then stat, value = "weaponDamage", falseGod.power end
                            add("set", id, "magickaSkillCostDiscount", falseGod.discount, { required = 5, conditional = true,
                                includedInSlotCosts = true, includedInLiveStats = false,
                                provenance = "False God's Devotion five-piece magicka ability discount" })
                        end
                        add("set", id, stat, value, { required = bonus.required })
                        if clean(set.name) == "necropotence" and bonus.required == 5 then
                            local value = B.NecropotenceRule(bonus.description)
                            if value then add("set", id, "petMagickaPercent", value, { required = 5,
                                conditional = true, provenance = "summoned combat pet condition" }) end
                        end
                        local critical = B.CriticalDamage(bonus.description)
                        if critical then add("set", id, "critDamage", critical, { required = bonus.required }) end
                        local classPower = B.ClassPower(bonus.description)
                        if classPower then add("set", id, "classPower", classPower, { required = bonus.required,
                            conditional = true, includedInLiveStats = false, provenance = "class ability power from set tooltip" }) end
                        if clean(set.name) == "draugrkin's grip" and bonus.required == 5 and CombatCue.Bonuses then
                            local draugrkin = CombatCue.Bonuses.Draugrkin(bonus.description)
                            if draugrkin then
                                for _, field in ipairs({ "damage", "healing" }) do
                                    add("set", id, "draugrkin:" .. field, draugrkin.draugrkinRule[field], {
                                        required = bonus.required, conditional = true, includedInLiveStats = false,
                                        provenance = "flat damage and healing penalty from tooltip, halved against Battle Spirit" })
                                end
                            end
                        end
                        if clean(set.name) == "titanborn strength" and bonus.required == 5 and CombatCue.Bonuses then
                            local titan = CombatCue.Bonuses.Titanborn(bonus.description)
                            if titan then
                                for _, field in ipairs({ "power", "penetration" }) do
                                    add("set", id, "titanborn:" .. field, titan.titanbornRule[field], {
                                        required = bonus.required, conditional = true,
                                        provenance = "base value from tooltip, scaled by combat health" })
                                end
                            end
                        end
                        if clean(set.name) == "frostbite" and bonus.required == 5 then
                            local frostbite = B.FrostbiteRule(bonus.description)
                            if frostbite then
                                for stat, value in pairs(frostbite) do
                                    add("set", id, "frostbite:" .. stat, value, { required = bonus.required,
                                        conditional = true, includedInLiveStats = false, provenance = "Frostbite set tooltip" })
                                end
                            end
                        end
                        if clean(set.name) == "tide-born wildstalker" and bonus.required == 5
                            and CombatCue.Equipment.SetAvailable(set) then
                            local value = B.DirectMonsterRule(bonus.description)
                            if value then add("set", id, "directMonsterDamage", value, { required = 5,
                                conditional = true, includedInLiveStats = false,
                                provenance = "Tide-Born Wildstalker direct damage against monsters" }) end
                        end
                        if clean(set.name) == "highland sentinel" and bonus.required == 5 and CombatCue.Equipment.SetAvailable(set) then
                            local rule = B.HighlandRule(bonus.description)
                            if rule then add("set", id, "highland:critical", rule.rating, { required = 5,
                                conditional = true, includedInLiveStats = false,
                                provenance = "Highland Sentinel critical rating per stationary stack" }) end
                        end
                    end
                end
            end
        end
    end
    ledgerGear, ledgerLanguage, cachedLedger = gear, english, result
    return result
end
local function totals(entries)
    local out = { bloodthirsty = 0 }
    for _, row in ipairs(entries or {}) do
        if row.stat == "bloodthirsty" then
            -- Different thresholds need separate handling.
            out.bloodthirsty = out.bloodthirsty + row.value
            out.bloodthirstyThreshold = row.threshold
        else out[row.stat] = (out[row.stat] or 0) + row.value end
    end
    return out
end
function B.PerBar(live, active, gear, english, petActive, permanentPetActive)
    local ledger = B.Ledger(gear, english)
    local base = totals(ledger[active])
    local bars = {}
    for bar, entries in pairs(ledger) do
        local current, stats = totals(entries), CombatCue.State.Copy(live)
        local function delta(key) return (current[key] or 0) - (base[key] or 0) end
        stats.provenance = stats.provenance or {}
        for _, key in ipairs({ "weaponDamage", "spellDamage", "physicalPen", "spellPen", "physicalCrit",
            "spellCrit", "maxHealth", "maxMagicka", "maxStamina", "armor", "critResistance", "healthRecovery", "magickaRecovery", "staminaRecovery" }) do
            stats.provenance[key] = bar == active and (stats.provenance[key] or "live baseline")
                or "live baseline plus estimated bar delta"
        end
        stats.provenance.bloodthirsty, stats.provenance.statusChanceBonus = "conditional item tooltip", "item tooltip"
        -- The active sheet already includes Necropotence when the pet is active.
        -- Unknown presence leaves the baseline untouched and is reported.
        stats.physicalPen = math.max(0, (live.physicalPen or 0) + delta("pen"))
        stats.spellPen = math.max(0, (live.spellPen or 0) + delta("pen"))
        for _, key in ipairs({ "armor", "critResistance",
            "healthRecovery", "magickaRecovery", "staminaRecovery" }) do
            stats[key] = math.max(0, (live[key] or 0) + delta(key))
        end
        stats.armorPhysical = math.max(0, (live.armorPhysical or live.armor or 0) + delta("armor"))
        stats.armorSpell = math.max(0, (live.armorSpell or live.armor or 0) + delta("armor"))
        if current.petHealthPercent or base.petHealthPercent then
            stats.provenance.maxHealth = permanentPetActive == nil and "permanent pet condition unknown; live baseline retained"
                or (bar == active and "live baseline" or "estimated permanent-pet bar delta")
        end
        if current.petMagickaPercent or base.petMagickaPercent then
            stats.provenance.maxMagicka = petActive == nil and "pet condition unknown; live baseline retained"
                or (bar == active and "live baseline" or "estimated pet-dependent bar delta")
        end
        stats.statusChanceBonus = current.statusChanceBonus or 0
        stats.statusDamageBonus = current.statusDamageBonus or 0
        if CombatCue.Passives then CombatCue.Passives.BloodMagicStats(stats, live) end
        stats.maturationDuration = CombatCue.Passives and CombatCue.Passives.Get().maturationDuration
        stats.healingTides = CombatCue.Passives and CombatCue.Passives.Get().healingTides or 0
        stats.passiveBlockBonus = CombatCue.Passives and CombatCue.Passives.BlockBonus() or 0
        stats.curativeCurse = CombatCue.Passives and CombatCue.Passives.Get().curativeCurse or 0
        stats.mendingMax = CombatCue.Passives and CombatCue.Passives.Get().mendingMax or 0
        stats.energized = CombatCue.Passives and CombatCue.Passives.Get().energized or 0
        stats.decisiveChance = math.min(1, current.decisiveChance or 0)
        stats.stormVoicePerUltimate = current.stormVoicePerUltimate
        stats.fanBurningChance, stats.fanBurningDamage = current.fanBurningChance, current.fanBurningDamage
        local crit = delta("crit")
        stats.critRatingScale = math.max(0, (GetCriticalStrikeChance(1000) - GetCriticalStrikeChance(0)) / 100000)
        local assassin = CombatCue.Passives and CombatCue.Passives.Get().masterAssassin
        stats.flankingCrit = assassin and ((stats.critRatingScale or 0) > 0
            and assassin.rating * stats.critRatingScale or assassin.chance) or 0
        if delta("critRating") ~= 0 then
            crit = crit + (GetCriticalStrikeChance((math.abs(delta("critRating")))) - GetCriticalStrikeChance(0)) / 100
                * (delta("critRating") < 0 and -1 or 1)
        end
        stats.physicalCrit = math.max(0, math.min(1, (live.physicalCrit or 0) + crit))
        stats.spellCrit = math.max(0, math.min(1, (live.spellCrit or 0) + crit))
        stats.critMultiplier = (live.critMultiplier or 1.5) + delta("critDamage")
        -- The active tooltip is the baseline. Apply only the estimated
        -- change in healing done when forecasting the other bar.
        stats.healingDoneRatio = (1 + (current.healingDone or 0) + (current.slottedHealingDonePercent or 0))
            / (1 + (base.healingDone or 0) + (base.slottedHealingDonePercent or 0))
        -- Shield tooltips use the active bar as their observed baseline.
        stats.slottedShieldRatio = (1 + (current.slottedShieldBonus or 0)) / (1 + (base.slottedShieldBonus or 0))
        stats.slottedDamageRatio = (1 + (current.slottedDamageDonePercent or 0)) / (1 + (base.slottedDamageDonePercent or 0))
        stats.slottedDamageTakenRatio = (1 - (current.slottedDamageTakenReduction or 0)) / (1 - (base.slottedDamageTakenReduction or 0))
        -- Healing received is conditional and is applied to the recipient's heal.
        stats.setHealingReceived = current.healingTaken or 0
        stats.slottedHealingReceived = current.slottedHealingReceivedPercent or 0
        stats.greenBalanceHealing = current.slottedGreenBalanceHealing or 0
        stats.greenBalanceLineId = CombatCue.Passives and CombatCue.Passives.Get().greenBalanceLineId or nil
        stats.bloodthirsty, stats.bloodthirstyThreshold = current.bloodthirsty, current.bloodthirstyThreshold
        stats.livePowerBaseline = math.max(live.weaponDamage or 0, live.spellDamage or 0)
            + math.max(live.maxMagicka or 0, live.maxStamina or 0) / 10.5
        stats.liveWeaponPowerBaseline = math.max(live.weaponDamage or 0, live.spellDamage or 0)
        bars[bar] = stats
    end
    B.ReconcilePowerBars(live, bars, ledger, active)
    B.ReconcileBalancedWarrior(live, bars, ledger, active)
    B.ReconcileResourceBars(live, bars, ledger, active, petActive, permanentPetActive)
    B.ReconcileRecoveryBars(live, bars, ledger, active)
    return bars, ledger
end
function B.ConditionalSets(gear, bar, english)
    if conditionalGear ~= gear or conditionalLanguage ~= english then
        conditionalGear, conditionalLanguage, conditionalBars = gear, english, {}
    end
    if conditionalBars[bar] then return conditionalBars[bar] end
    local result = {}
    conditionalBars[bar] = result
    if not english then return result end
    for _, set in pairs(gear.bars[bar] and gear.bars[bar].sets or {}) do
        for _, bonus in pairs(set.bonuses) do
            if bonus.active then
                local text = clean(bonus.description)
                local power, first, second = B.TypePower(bonus.description)
                local classPower = B.ClassPower(bonus.description)
                if classPower then result.classPower = (result.classPower or 0) + classPower end
                if clean(set.name) == "frostbite" and bonus.required == 5 then
                    result.frostbite = B.FrostbiteRule(bonus.description)
                end
                if power then
                    result.typePower = result.typePower or {}
                    result.typePower[first] = (result.typePower[first] or 0) + power
                    if second and second ~= first then result.typePower[second] = (result.typePower[second] or 0) + power end
                    if first == "magic" then result.magicPower = (result.magicPower or 0) + power end
                end
                local name = clean(set.name)
                if name == "oakfather's retribution" and bonus.required == 5 then
                    result.oakfather = B.OakfatherRule(bonus.description)
                end
                if (name == "mora scribe's thesis" or name == "perfected mora scribe's thesis") and bonus.required == 5 then
                    result.moraScribe = B.MoraScribeRule(bonus.description)
                end
                if name == "night mother's gaze" and bonus.required == 5 then
                    result.nightMother = B.NightMotherRule(bonus.description)
                end
                if name == "ring of the pale order" and bonus.required == 1 then
                    result.paleOrder = B.PaleOrderRule(bonus.description)
                end
                if (name == "ansuul's torment" or name == "perfected ansuul's torment") and bonus.required == 5 then
                    local rule = B.AnsuulRule(bonus.description)
                    if rule then result.monsterDamage = (result.monsterDamage or 0) + rule.base end
                end
                if name == "tide-born wildstalker" and bonus.required == 5 and CombatCue.Equipment.SetAvailable(set) then
                    result.directMonsterDamage = B.DirectMonsterRule(bonus.description)
                end
                if name == "highland sentinel" and bonus.required == 5 and CombatCue.Equipment.SetAvailable(set) then
                    result.highland = B.HighlandRule(bonus.description)
                end
                local periodic = B.PeriodicSetBonus(bonus.description)
                if periodic then
                    result.periodic = (result.periodic or 0) + periodic
                    result.channel = (result.channel or 0) + periodic
                end
                -- This mythic has a combined stat and conditional effect. The
                -- penetration and Minor Force are already in the live baseline.
                local name = clean(set.name)
                if name == "velothi ur-mage's amulet" then
                    local monster = tonumber(text:match("damage done to monsters by%s+([%d%.]+)%%"))
                    local reduction = tonumber(text:match("damage done with light and heavy attacks by%s+([%d%.]+)%%"))
                    if monster and reduction and monster <= 100 and reduction <= 100 then
                        result.monsterDamage = (result.monsterDamage or 0) + monster / 100
                        result.lightHeavyMultiplier = 1 - reduction / 100
                    end
                end
            end
        end
    end
    return result
end
function B.Lines(ledger)
    local lines = {}
    for bar, entries in pairs(ledger or {}) do
        for _, row in ipairs(entries) do
            lines[#lines + 1] = string.format("Bar %s · %s %s · %s %.3f · %s", tostring(bar), row.sourceType,
                tostring(row.sourceId or "?"), row.stat, row.value,
                row.includedInSlotCosts and "included in live slot costs when applicable" or
                    (row.conditional and "conditional" or "included in live stats"))
        end
    end
    table.sort(lines)
    return lines
end
