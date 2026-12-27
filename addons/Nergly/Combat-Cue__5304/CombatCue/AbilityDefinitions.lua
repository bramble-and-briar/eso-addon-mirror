-- Definitions can contain several effects and explicit mechanic rules.
-- Register before combat, or edit CustomModels.lua for a local build.
CombatCueDefinitions = { registered = {}, revision = 0 }
local A = CombatCueDefinitions
function A.Register(key, definition)
    A.registered[key] = CombatCueState and CombatCueState.Copy(definition) or definition
    A.revision = A.revision + 1
end
local damageTypes = {
    physical = "physical", poison = "poison", disease = "disease", bleed = "bleed",
    flame = "fire", frost = "cold", shock = "shock", magic = "magic",
}
local function clean(text)
    text = string.lower(text or "")
    text = string.gsub(text, "|c%x%x%x%x%x%x", "")
    return string.gsub(text, "|r", "")
end
function A.Hits(description)
    local hits = {}
    for amount, damageType in string.gmatch(clean(description), "(%d[%d,]*)%s+(%a+)%s+damage") do
        if not damageTypes[damageType] then return nil end
        hits[#hits + 1] = { amount = tonumber((string.gsub(amount, ",", ""))), damageType = damageTypes[damageType] }
    end
    return hits
end
-- Tooltip extraction deliberately rejects ambiguous multi-hit and conditional text.
-- An authored definition can describe those abilities without guessing.
function A.FromTooltip(description, kind, castSeconds, channeled)
    local text = clean(description)
    if kind == "groupheal" and not channeled and not text:find(" over ", 1, true)
        and not text:find(" every ", 1, true) and not text:find(" when ", 1, true)
        and not text:find(" if ", 1, true) then
        -- Only explicit nearby group heals are modeled. Directional, ground and
        -- conditional heals remain with the conservative legacy advisor.
        local count, amount = text:match("heals you and up to%s+(%d+)%s+nearby allies for%s+(%d[%d,]*)%s+health")
        if not amount then amount = text:match("heals you and nearby allies for%s+(%d[%d,]*)%s+health") end
        local hits = A.Hits(description)
        if amount and hits and #hits == 0 then
            return { effects = { { kind = "heal", amount = tonumber((amount:gsub(",", ""))),
                targetMode = "group", selfHeal = true, groupLimit = math.min(12, tonumber(count) or 1) } },
                cast = castSeconds or 0, source = "tooltip", confidence = 0.35 }
        end
    end
    if kind == "execute" and not channeled then
        local threshold = tonumber(string.match(text, "below%s+(%d+)%% health")
            or string.match(text, "less than%s+(%d+)%% health"))
        local percent = tonumber(string.match(text, "up to%s+(%d+)%% more damage")
            or string.match(text, "(%d+)%% more damage"))
        local hits = A.Hits(description)
        if threshold and percent and hits and #hits == 1 and not string.find(text, " over ", 1, true) then
            local hit = hits[1]
            hit.kind, hit.execute = "direct", { threshold = threshold / 100, maxMultiplier = 1 + percent / 100,
                step = not string.find(text, "up to", 1, true) }
            return { effects = { hit }, cast = castSeconds or 0, source = "execute tooltip", confidence = 0.35 }
        end
    end
    if not channeled and kind == "shield" then
        local amount, duration = string.match(text, "absorbs%s+up to%s+(%d[%d,]*)%s+damage for%s+([%d%.]+)%s+seconds")
        if not amount then
            amount, duration = string.match(text, "absorbs%s+(%d[%d,]*)%s+damage for%s+([%d%.]+)%s+seconds")
        end
        if amount and duration and tonumber(duration) and tonumber(duration) <= 30 then
            return { effects = { { kind = "shield", amount = tonumber((string.gsub(amount, ",", ""))),
                duration = tonumber(duration) } }, cast = castSeconds or 0, source = "tooltip", confidence = 0.4 }
        end
    end
    if not channeled and kind == "heal" and not string.find(text, " every ", 1, true)
        and not string.find(text, " over ", 1, true) and not string.find(text, " if ", 1, true)
        and not string.find(text, " when ", 1, true) then
        local amount = string.match(text, "heals you for%s+(%d[%d,]*)%s+health")
            or string.match(text, "heal yourself for%s+(%d[%d,]*)%s+health")
        if amount then
            return { effects = { { kind = "heal", amount = tonumber((string.gsub(amount, ",", ""))) } },
                cast = castSeconds or 0, source = "tooltip", confidence = 0.4 }
        end
    end
    if not channeled and kind == "taunt" then
        -- Radiate is an ally-activated synergy and is outside the caster's action.
        local ownText = text:match("^(.-)an ally targeting") or text:match("^(.-)up to %d+ allies targeting") or text
        local duration = tonumber((string.match(ownText, "taunt.-for%s+([%d%.]+)%s+seconds")))
        local hits = A.Hits(ownText)
        if duration and duration > 0 and duration <= 30 and hits and #hits <= 1 then
            local effects = { { kind = "taunt", key = "taunt", duration = duration, target = true, trackName = "taunt" } }
            if hits[1] then
                local hit = { kind = "direct", amount = hits[1].amount, damageType = hits[1].damageType }
                if hit.damageType == "cold" and ownText:find("applying the chilled status effect", 1, true) then
                    hit.statusBaseChance, hit.targetMode = 1, "single"
                end
                effects[#effects + 1] = hit
            end
            for _, family in ipairs({ { "major breach", "major-breach", "major" }, { "minor breach", "minor-breach", "minor" } }) do
                if string.find(text, family[1], 1, true) then
                    effects[#effects + 1] = { kind = "debuff", key = family[2], duration = duration,
                        armorReduction = CombatCueRules.breachValues[family[3]], target = true, trackName = family[1] }
                end
            end
            for _, family in ipairs({ "major vulnerability", "minor vulnerability", "major maim", "minor maim" }) do
                if string.find(text, family, 1, true) then
                    local debuffDuration = tonumber(ownText:match(family .. " for%s+([%d%.]+)%s+seconds")) or duration
                    local debuff = CombatCueEffects.NamedDebuff(family, debuffDuration)
                    if debuff then effects[#effects + 1] = debuff end
                end
            end
            return { effects = effects, cast = castSeconds or 0, source = "tooltip", confidence = 0.4 }
        end
    end
    if channeled or (kind ~= "spammable" and kind ~= "dot" and kind ~= "ultimate") then return nil end
    local hits = A.Hits(description)
    if not hits then return nil end
    if #hits ~= 1 or not hits[1].amount or hits[1].amount <= 0 then return nil end
    for _, word in ipairs({ " if ", " when ", " chance ", " additional ", " twice", " times",
        " up to ", " increased ", " increases ", " based on ", " per ", " after " }) do
        if string.find(" " .. text .. " ", word, 1, true) then return nil end
    end
    local component = hits[1]
    local every, duration = string.match(text, "every%s+([%d%.]+)%s+seconds?%s+for%s+([%d%.]+)%s+seconds?")
    if every and duration then
        every, duration = tonumber(every), tonumber(duration)
        if not every or not duration or every <= 0 or duration < every or duration > 60 then return nil end
        component.kind, component.interval, component.duration = "dot", every, duration
    else
        local totalDuration = string.match(text, "damage%s+over%s+([%d%.]+)%s+seconds?")
        if totalDuration then
            totalDuration = tonumber(totalDuration)
            if not totalDuration or totalDuration < 1 or totalDuration > 60 then return nil end
            component.kind, component.duration, component.interval = "dot", totalDuration, 1
            component.amount = component.amount / math.floor(totalDuration)
        elseif kind == "dot" or string.find(text, "every ", 1, true) or string.find(text, " over ", 1, true) then
            return nil
        else
            component.kind = "direct"
        end
    end
    if string.find(text, "all enemies", 1, true) or string.find(text, "enemies nearby", 1, true) then
        component.targetMode = "area"
    elseif (component.kind == "direct" or component.kind == "dot") and (string.find(text, "an enemy", 1, true)
        or string.find(text, "your target", 1, true)) then
        component.targetMode = "single"
    end
    return { effects = { component }, cast = castSeconds or 0, source = "tooltip", confidence = 0.45 }
end
-- Scribing can combine independently described effects. Parse only explicit,
-- unconditional sentences and reject ambiguous damage clauses.
-- Contingency arms a later costly ability. An immediate tooltip forecast
-- would credit effects before the trigger occurs.
local contingencyIds = { [217528] = true, [222285] = true, [222678] = true,
    [240148] = true, [240149] = true, [240150] = true }
function A.IsContingency(id)
    return type(id) == "number" and contingencyIds[id % 10000000] == true
end
function A.PaidCost(costs)
    if type(costs) ~= "table" then return false end
    for _, pool in ipairs({ "health", "magicka", "stamina", "ultimate" }) do
        if type(costs[pool]) == "number" and costs[pool] > 0 then return true end
    end
    return false
end
function A.ObserveContingency(record, id, model, costs, now)
    if not CombatCueState.Finite(now) then return nil end
    if A.IsContingency(id) then
        if not model or not model.contingency then return nil end
        return { expires = now + 20, sourceId = id, effects = CombatCueState.Copy(model.contingency.effects) }
    end
    if not record or record.expires <= now or type(costs) ~= "table" or A.PaidCost(costs) then return nil end
    return record
end
function A.RestoreContingency(effects, record, now)
    if not record or not CombatCueState.Finite(now) or record.expires <= now then return end
    effects["skill:ulfsild:armed"] = { expires = record.expires - now,
        contingency = { sourceId = record.sourceId, effects = CombatCueState.Copy(record.effects) } }
end
local function isTorchbearer(id)
    if type(id) ~= "number" then return false end
    id = id % 10000000
    return id == 217607 or (id >= 217630 and id <= 217649) or id == 219658
        or id == 219873 or id == 220531 or id == 223292
end
local function craftedDamageSentence(sentence)
    local tail = sentence:match("^%s*deals%s+[%d,]+%s+%a+%s+damage(.-)%s*$")
        or sentence:match("^%s*you deal%s+[%d,]+%s+%a+%s+damage(.-)%s*$")
    if not tail then return false end
    tail = tail:match("^%s*(.-)%s*$")
    for _, target in ipairs({ "to an enemy", "to the enemy", "to enemies", "to all enemies",
        "to nearby enemies", "to enemies nearby", "to all nearby enemies", "to your target" }) do
        if tail == target then tail = ""; break end
        if tail:sub(1, #target + 1) == target .. " " then tail = tail:sub(#target + 2); break end
        if tail:sub(-#target - 1) == " " .. target then tail = tail:sub(1, -#target - 2); break end
    end
    return tail == "" or tail:match("^over%s+[%d%.]+%s+seconds?$") ~= nil
        or tail:match("^every%s+[%d%.]+%s+seconds?%s+for%s+[%d%.]+%s+seconds?$") ~= nil
end
function A.FromCraftedTooltip(description, castSeconds, channeled, abilityId)
    if channeled then return nil end
    if type(abilityId) == "number" and contingencyIds[abilityId % 10000000] then return nil end
    local text = clean(description)
    text = string.gsub(text, "|n", "\n")
    -- Elemental Explosion grants a shield after a hit and scales with
    -- additional enemies. Preserve the other independently parsed effects.
    local prefix, shield, duration, bonus = text:match(
        "^(.-)if an enemy was hit, grants you a damage shield that absorbs ([%d,]+) damage for ([%d%.]+) seconds%.%s*each additional enemy hit increases the shield's strength by ([%d%.]+)%%%s*[%.!]?%s*$")
    if prefix then
        shield, duration, bonus = tonumber((shield:gsub(",", ""))), tonumber(duration), tonumber(bonus)
        if not shield or shield <= 0 or not duration or duration <= 0 or duration > 30
            or not bonus or bonus <= 0 or bonus > 100 then return nil end
        prefix = prefix:gsub("[%s%.!]+$", "")
        local model = #prefix > 0 and A.FromCraftedTooltip(prefix, castSeconds, false, abilityId) or nil
        if #prefix > 0 and not model then return nil end
        model = model or { effects = {}, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.2 }
        if #model.effects >= 6 then return nil end
        model.effects[#model.effects + 1] = { kind = "shield", amount = shield, duration = duration,
            requiresEnemyHit = true, shieldPerAdditionalTarget = bonus / 100 }
        model.partialHitCondition = true
        return model
    end
    -- Reflection immunity is a scope note on the leashing scripts.
    text = text:gsub("%.%s*this attack cannot be reflected[%.!]?%s*$", ".")
    -- Some source and client tooltips append this scope note. It describes
    -- script targeting and adds no separate combat effect.
    text = text:gsub("%.%s*beneficial signature and affix scripts only apply to you%.?%s*$", ".")
    text = text:gsub("%.%s*beneficial signature and affix scripts apply to you and your allies%.?%s*$", ".")
    text = text:gsub("%.%s*beneficial signature and affix scripts apply to you or an ally%.?%s*$", ".")
    text = text:gsub("%.%s*now requires a target to cast and beneficial signature and affix scripts only apply to you%.?%s*$", ".")
    -- Crowd control is valued only for the selected susceptible target.
    -- Rooting and displacement do not prevent attacks, so remain unscored.
    local controlAmount, controlType, controlTarget, control, controlTime = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to%s+(.+)%s+and%s+(%a+)%s+them for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    local pushAmount, pushType, pushTarget, pushDistance = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to%s+(.+),?%s+and knocks them back%s+([%d%.]+)%s+meters[%.!]?%s*$")
    local stunAfterPush
    if not pushAmount then
        pushAmount, pushType, pushTarget, pushDistance, stunAfterPush = text:match(
            "^deals%s+([%d,]+)%s+(%a+)%s+damage to%s+(.+)%s+and knocks them back%s+([%d%.]+)%s+meters and stuns them for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    end
    if pushAmount then controlAmount, controlType, controlTarget, control, controlTime = nil, nil, nil, nil, nil end
    if control and control ~= "stuns" and control ~= "fears" and control ~= "immobilizes" then controlAmount = nil end
    -- The existing single-target stun path fully models this case.
    if control == "stuns" and controlTarget == "an enemy" then controlAmount = nil end
    if controlAmount or pushAmount then
        local amount = tonumber((((controlAmount or pushAmount) or ""):gsub(",", "")))
        local dtype, target = controlType or pushType, controlTarget or pushTarget
        local duration = tonumber(controlTime or stunAfterPush)
        local distance = tonumber(pushDistance)
        local area = target == "enemies" or target == "all enemies"
        local single = target == "an enemy"
        if not amount or amount <= 0 or not damageTypes[dtype] or (not area and not single)
            or (control and control ~= "stuns" and control ~= "fears" and control ~= "immobilizes")
            or ((controlTime or stunAfterPush) and not duration)
            or (duration and (duration < 1 or duration > 6))
            or (pushAmount and (not distance or distance <= 0 or distance > 15)) then return nil end
        local effect = { kind = "direct", amount = amount, damageType = damageTypes[dtype],
            targetMode = area and "area" or "single" }
        if control == "stuns" or control == "fears" or stunAfterPush then effect.controlDuration = duration end
        return { effects = { effect }, cast = castSeconds or 0, source = "scribed tooltip",
            confidence = 0.2, partialControl = true }
    end
    local enchanted, enchantedType, enchantedDuration = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage over%s+([%d%.]+)%s+seconds to the enemy%.%s*this effect can trigger your weapon enchantment[%.!]?%s*$")
    if enchanted then
        enchanted, enchantedDuration = tonumber((enchanted:gsub(",", ""))), tonumber(enchantedDuration)
        if not enchanted or enchanted <= 0 or not damageTypes[enchantedType] or enchantedDuration ~= 10 then return nil end
        return { effects = { { kind = "dot", amount = enchanted / 5, damageType = damageTypes[enchantedType],
            targetMode = "single", duration = enchantedDuration, interval = 2, scribedWeaponEnchant = true } },
            cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.3, estimatedDotTicks = true }
    end
    local returnHeal = text:match(
        "^heals you for%s+([%d,]+)%s+health on return, scaling off your max health[%.!]?%s*$")
    if returnHeal then
        local amount = tonumber((returnHeal:gsub(",", "")))
        if not amount or amount <= 0 then return nil end
        return { effects = { { kind = "heal", amount = amount, delay = 0.5,
            healHealthScaling = true, powerScaling = false } }, cast = castSeconds or 0,
            source = "scribed tooltip", confidence = 0.25, estimatedReturnHeal = true }
    end
    local fieldDuration, fieldAmount, fieldType, snare = text:match(
        "^leave behind a field of caltrops for%s+([%d%.]+)%s+seconds, dealing%s+([%d,]+)%s+(%a+)%s+damage every second and reducing enemy movement speed by%s+([%d%.]+)%%%s*[%.!]?%s*$")
    if fieldDuration then
        fieldDuration, fieldAmount, snare = tonumber(fieldDuration),
            tonumber((fieldAmount:gsub(",", ""))), tonumber(snare)
        local fieldInterval = 1
        if not fieldDuration or fieldDuration < 1 or fieldDuration > 30 or not fieldAmount or fieldAmount <= 0
            or not damageTypes[fieldType] or not fieldInterval or fieldInterval < 1 or fieldInterval > fieldDuration
            or fieldDuration % fieldInterval ~= 0 or not snare or snare <= 0 or snare > 100 then return nil end
        return { effects = { { kind = "dot", amount = fieldAmount, damageType = damageTypes[fieldType],
            targetMode = "area", duration = fieldDuration, interval = fieldInterval } }, cast = castSeconds or 0,
            source = "scribed tooltip", confidence = 0.2, partialSnare = true }
    end
    local returnDamage, returnType, returnStun = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to an enemy and stuns them and enemies between you and them for%s+([%d%.]+)%s+seconds on return[%.!]?%s*$")
    local pullDamage, pullType = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to an enemy and pulls them and enemies between you and them to you on return[%.!]?%s*$")
    if returnDamage or pullDamage then
        local amount = tonumber(((returnDamage or pullDamage):gsub(",", "")))
        local dtype, duration = returnType or pullType, tonumber(returnStun)
        if not amount or amount <= 0 or not damageTypes[dtype]
            or (returnStun and (not duration or duration < 1 or duration > 6)) then return nil end
        -- Return-path control is unscored until its timing and targets can be observed.
        return { effects = { { kind = "direct", amount = amount, damageType = damageTypes[dtype],
            targetMode = "single" } }, cast = castSeconds or 0, source = "scribed tooltip",
            confidence = 0.2, partialReturnControl = true }
    end
    local dispelDamage, dispelType, shieldCount = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to all enemies%.%s*removes up to%s+([%d,]+)%s+damage shield effect from enemy players[%.!]?%s*$")
    if dispelDamage then
        local amount = tonumber((dispelDamage:gsub(",", "")))
        if not amount or amount <= 0 or not damageTypes[dispelType] or tonumber(shieldCount) ~= 1 then return nil end
        return { effects = { { kind = "direct", amount = amount, damageType = damageTypes[dispelType],
            targetMode = "area" } }, cast = castSeconds or 0, source = "scribed tooltip",
            confidence = 0.2, partialShieldRemoval = true }
    end
    -- Torchbearer sweeps three times during its cast. The exact hit phase
    -- and cone coverage are estimated until they can be measured in client.
    local sweep, sweepType = text:match("^deals%s+([%d,]+)%s+(%a+)%s+damage to enemies with each sweep[%.!]?%s*$")
    local sweepHeal = text:match("^heals you and your allies for%s+([%d,]+)%s+health with each sweep[%.!]?%s*$")
    if sweep or sweepHeal then
        if not isTorchbearer(abilityId) then return nil end
        local amount = tonumber(((sweep or sweepHeal):gsub(",", "")))
        local duration = castSeconds and castSeconds > 0 and castSeconds or 2
        if not amount or amount <= 0 or duration < 1 or duration > 4 or (sweep and not damageTypes[sweepType]) then return nil end
        local effect = { kind = "channel", amount = amount, duration = duration * 0.8,
            interval = duration * 0.3, firstTick = duration * 0.2 }
        if sweep then
            effect.damageType, effect.targetMode, effect.damageClass = damageTypes[sweepType], "area", "direct"
        else
            effect.channelHealing, effect.targetMode, effect.selfHeal = true, "group", true
            effect.groupLimit, effect.groupCoverage, effect.periodicHeal = 1, 0.5, true
        end
        return { effects = { effect }, cast = duration, allowPartialChannel = true,
            source = "scribed tooltip", confidence = 0.25, estimatedSweeps = true }
    end
    local knifeFirst, knifeType, knifeBurst, burstType = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to an enemy and%s+([%d,]+)%s+(%a+)%s+damage to enemies around them[%.!]?%s*$")
    if knifeFirst then
        knifeFirst, knifeBurst = tonumber((knifeFirst:gsub(",", ""))), tonumber((knifeBurst:gsub(",", "")))
        if not knifeFirst or knifeFirst <= 0 or not knifeBurst or knifeBurst <= 0
            or not damageTypes[knifeType] or not damageTypes[burstType] then return nil end
        return { effects = {
            { kind = "direct", amount = knifeFirst, damageType = damageTypes[knifeType], targetMode = "single" },
            { kind = "direct", amount = knifeBurst, damageType = damageTypes[burstType], targetMode = "area", delay = 0.5 },
        }, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.25, estimatedExplosion = true }
    end
    local vaultDamage, vaultType, vaultDuration = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to enemies and taunts one of them to attack you for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    if vaultDamage then
        vaultDamage, vaultDuration = tonumber((vaultDamage:gsub(",", ""))), tonumber(vaultDuration)
        if not vaultDamage or vaultDamage <= 0 or not damageTypes[vaultType]
            or not vaultDuration or vaultDuration <= 0 or vaultDuration > 30 then return nil end
        return { effects = {
            { kind = "direct", amount = vaultDamage, damageType = damageTypes[vaultType], targetMode = "area" },
            { kind = "taunt", key = "taunt", trackName = "taunt", target = true, duration = vaultDuration },
        }, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.3 }
    end
    -- Only own observed taunts are available. Pulling and other players' taunts
    -- remain unknown, so the forecast preserves an existing observed taunt.
    local leashText = text:gsub("%.%s*this attack cannot be reflected[%.!]?%s*$", ".")
    local leashDamage, leashType, leashDuration = leashText:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to an enemy, pulls them to you, and taunts them for%s+([%d%.]+)%s+seconds if they are not already taunted[%.!]?%s*$")
    if leashDamage then
        leashDamage, leashDuration = tonumber((leashDamage:gsub(",", ""))), tonumber(leashDuration)
        if not leashDamage or leashDamage <= 0 or not damageTypes[leashType]
            or not leashDuration or leashDuration <= 0 or leashDuration > 30 then return nil end
        return { effects = {
            { kind = "direct", amount = leashDamage, damageType = damageTypes[leashType], targetMode = "single" },
            { kind = "taunt", key = "taunt", trackName = "taunt", target = true, duration = leashDuration, preserveTaunt = true },
        }, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.2, partialTaunt = true }
    end
    local tauntDamage, tauntType, smashDuration = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to enemies and taunts the initial target to attack you for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    if tauntDamage then
        tauntDamage, smashDuration = tonumber((tauntDamage:gsub(",", ""))), tonumber(smashDuration)
        if not tauntDamage or tauntDamage <= 0 or not damageTypes[tauntType]
            or not smashDuration or smashDuration <= 0 or smashDuration > 30 then return nil end
        return { effects = {
            { kind = "direct", amount = tauntDamage, damageType = damageTypes[tauntType], targetMode = "area" },
            { kind = "taunt", key = "taunt", trackName = "taunt", target = true, duration = smashDuration },
        }, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.3 }
    end
    -- Sage's Remedy reports total healing. Its regular ticks occur every
    -- two seconds, with the first tick phase estimated until live validation.
    local heal, healDuration = text:match("^heals for%s+([%d,]+)%s+health over%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    if heal then
        heal, healDuration = tonumber((heal:gsub(",", ""))), tonumber(healDuration)
        if not heal or heal <= 0 or not healDuration or healDuration < 2 or healDuration > 30
            or healDuration % 2 ~= 0 then return nil end
        return { effects = { { kind = "hot", amount = heal / (healDuration / 2),
            duration = healDuration, interval = 2 } }, cast = castSeconds or 0,
            source = "scribed tooltip", confidence = 0.3, estimatedHealTicks = true }
    end
    -- Shield Throw can bounce to two different nearby enemies. Each bounce
    -- has its own damage amount and cannot hit the primary target again.
    local initial, initialType, bounceCount, bounce, bounceType, last, lastType = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to an enemy and bounces up to%s+(%d+)%s+times to random nearby enemies, dealing%s+([%d,]+)%s+(%a+)%s+damage and%s+([%d,]+)%s+(%a+)%s+damage[%.!]?%s*$")
    if initial then
        initial, bounce, last = tonumber((initial:gsub(",", ""))), tonumber((bounce:gsub(",", ""))), tonumber((last:gsub(",", "")))
        if tonumber(bounceCount) ~= 2 or not initial or initial <= 0 or not bounce or bounce <= 0 or not last or last <= 0
            or not damageTypes[initialType] or not damageTypes[bounceType] or not damageTypes[lastType] then return nil end
        return { effects = {
            { kind = "direct", amount = initial, damageType = damageTypes[initialType], targetMode = "single" },
            { kind = "direct", amount = bounce, damageType = damageTypes[bounceType], targetMode = "area",
                secondaryOnly = true, maxTargets = 2, delay = 0.15 },
            { kind = "direct", amount = last, damageType = damageTypes[lastType], targetMode = "area",
                secondaryOnly = true, secondaryOrdinal = 2, maxTargets = 3, delay = 0.3 },
        }, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.25, estimatedBounce = true }
    end
    -- Traveling Knife's return crosses secondary enemies only. The path
    -- through a pack is unknown, so use a conservative landing estimate.
    local first, firstType, second, secondType = text:match(
        "^deals%s+([%d,]+)%s+(%a+)%s+damage to an enemy and%s+([%d,]+)%s+(%a+)%s+damage to enemies between you and them on return[%.!]?%s*$")
    if first then
        first, second = tonumber((first:gsub(",", ""))), tonumber((second:gsub(",", "")))
        if not first or first <= 0 or not second or second <= 0 or not damageTypes[firstType]
            or not damageTypes[secondType] then return nil end
        return { effects = {
            { kind = "direct", amount = first, damageType = damageTypes[firstType], targetMode = "single" },
            { kind = "direct", amount = second, damageType = damageTypes[secondType], targetMode = "area",
                secondaryOnly = true, delay = 0.5, landingChance = 0.5 },
        }, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.25, estimatedReturnPath = true }
    end
    -- A group shield includes the caster. Ally absorption requires observed
    -- net Health loss and uses estimated coverage.
    local groupShield, replacements = text:gsub("^grants you and your allies a damage shield that absorbs ",
        "grants you a damage shield that absorbs ")
    if replacements == 0 then
        groupShield, replacements = text:gsub("^grants a damage shield to you and your allies that absorbs ",
            "grants you a damage shield that absorbs ")
    end
    if replacements > 0 then
        local amount, duration, cap = groupShield:match("^grants you a damage shield that absorbs ([%d,]+) damage for ([%d%.]+) seconds, scaling off the higher of your max health or magicka and capped at ([%d%.]+)%% of your max health%.?%s*$")
        if not amount then amount, duration = groupShield:match("^grants you a damage shield that absorbs ([%d,]+) damage for ([%d%.]+) seconds%.?%s*$") end
        local value, seconds, percent = tonumber(((amount or ""):gsub(",", ""))), tonumber(duration), tonumber(cap)
        if not value or value <= 0 or not seconds or seconds < 1 or seconds > 30
            or (cap and (not percent or percent <= 0 or percent > 100)) then return nil end
        return { effects = { { kind = "shield", amount = value, duration = seconds,
            healthOrMagickaScale = cap and true or nil, shieldHealthCap = percent and percent / 100 or nil,
            groupShield = true, groupCoverage = 0.5 } },
            cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.25, estimatedGroupShield = true }
    end
    local targetedWard = text:gsub("^grants you or an ally a damage shield that absorbs ", "grants you a damage shield that absorbs ")
    if targetedWard ~= text then
        local amount, duration, cap = targetedWard:match("^grants you a damage shield that absorbs ([%d,]+) damage for ([%d%.]+) seconds, scaling off the higher of your max health or magicka and capped at ([%d%.]+)%% of your max health%.?%s*$")
        if not amount then amount, duration = targetedWard:match("^grants you a damage shield that absorbs ([%d,]+) damage for ([%d%.]+) seconds%.?%s*$") end
        local value, seconds, percent = tonumber(((amount or ""):gsub(",", ""))), tonumber(duration), tonumber(cap)
        if not value or value <= 0 or not seconds or seconds < 1 or seconds > 30
            or (cap and (not percent or percent <= 0 or percent > 100)) then return nil end
        return { effects = { { kind = "shield", amount = value, duration = seconds, targetedShield = true,
            healthOrMagickaScale = cap and true or nil, shieldHealthCap = percent and percent / 100 or nil,
            groupCoverage = 0.5, selfCoverage = 0.5 } }, cast = castSeconds or 0, source = "scribed tooltip",
            confidence = 0.25, estimatedManualTarget = true, estimatedGroupShield = true }
    end
    local stun = text:match("and stuns for%s+([%d%.]+)%s+seconds?%.?%s*$")
        or text:match("and stuns them for%s+([%d%.]+)%s+seconds?%.?%s*$")
    stun = tonumber(stun)
    if stun and stun >= 1 and stun <= 6 and text:find("to an enemy", 1, true) then
        text = text:gsub("%s+and stuns them for%s+[%d%.]+%s+seconds?%.?%s*$", ".")
            :gsub("%s+and stuns for%s+[%d%.]+%s+seconds?%.?%s*$", ".")
    else stun = nil end
    -- Split only explicit, independently understood clauses. Remaining
    -- conjunctions still cause rejection below.
    for _, verb in ipairs({ "applies", "afflicts", "inflicts", "grants you" }) do
        text = text:gsub(verb .. " ([%a]+ [%a]+) and ([%a]+ [%a]+) for ([%d%.]+) seconds?", function(first, second, duration)
            local a, b
            if verb == "grants you" then
                a, b = CombatCueEffects.NamedBuff(first, tonumber(duration)), CombatCueEffects.NamedBuff(second, tonumber(duration))
            else
                a, b = CombatCueEffects.NamedDebuff(first, tonumber(duration)), CombatCueEffects.NamedDebuff(second, tonumber(duration))
            end
            if not a or not b then return verb .. " " .. first .. " and " .. second .. " for " .. duration .. " seconds" end
            return verb .. " " .. first .. " for " .. duration .. " seconds\n"
                .. verb .. " " .. second .. " for " .. duration .. " seconds"
        end)
    end
    text = text:gsub(" and heals you for ", "\nheals you for ")
        :gsub(" and grants you ", "\ngrants you ")
        :gsub(" and applies ", "\napplies ")
        :gsub(" and inflicts ", "\ninflicts ")
        :gsub(" and taunts them for ", "\ntaunts them for ")
    local guardText = text:gsub("heals you and your allies for ", "heals you plus your allies for ")
    for _, word in ipairs({ " if ", " when ", " while ", " after ", " chance ", " based on ", " per ",
        " for each ", " additional ", " instead ", " then ", " but ", " and ", " your next " }) do
        if string.find(" " .. guardText .. " ", word, 1, true) then return nil end
    end
    for _, fragment in ipairs({ "knock", "immobiliz", "stun", "snare", "interrupt", "teleport",
        "synerg", "summon", "restores", "reducing", "increasing", "slowing", "each sweep", "on return",
        "scaling off", "scales off", "to attackers" }) do
        if text:find(fragment, 1, true) then return nil end
    end
    -- Protect decimal points while splitting sentences.
    text = string.gsub(text, "(%d)%.(%d)", "%1\1%2")
    text = text:match("^%s*(.-)%s*$")
    local effects, manualTarget, periodicTicks = {}, false, false
    for sentence in string.gmatch(text, "[^%.!?\n]+") do
        sentence = string.gsub(sentence, "\1", ".")
        local previous = #effects
        local hits = A.Hits(sentence)
        if not hits or #hits > 1 then return nil end
        if #hits == 1 then
            if not craftedDamageSentence(sentence) then return nil end
            local damage = A.FromTooltip(sentence, "spammable", 0, false)
            if not damage then return nil end
            local tick = damage.effects[1]
            -- Lingering Torment's 10- and 20-second forms tick every two
            -- seconds. The tooltip amount is the full duration total.
            if tick.kind == "dot" and sentence:find("damage over ", 1, true)
                and (tick.duration == 10 or tick.duration == 20) then
                tick.amount, tick.interval, periodicTicks = tick.amount * 2, 2, true
            end
            if sentence:match("to enemies%s*$") or sentence:match("to nearby enemies%s*$") then
                damage.effects[1].targetMode = "area"
            end
            effects[#effects + 1] = damage.effects[1]
        end
        local heal = A.FromTooltip(sentence, "heal", 0, false)
        if heal then effects[#effects + 1] = heal.effects[1] end
        local targetedHeal = sentence:match("^%s*heals you or an ally for%s+([%d,]+)%s+health%s*$")
        if targetedHeal then
            local amount = tonumber((targetedHeal:gsub(",", "")))
            if not amount or amount <= 0 then return nil end
            effects[#effects + 1] = { kind = "heal", amount = amount, targetMode = "lowest",
                groupLimit = 1, groupCoverage = 0.5, selfCoverage = 0.5 }
            manualTarget = true
        end
        local groupHeal = sentence:match("^%s*heals you and your allies for%s+([%d,]+)%s+health%s*$")
        if groupHeal then
            -- The tooltip gives no recipient cap. Score one observed ally.
            effects[#effects + 1] = { kind = "heal", amount = tonumber((groupHeal:gsub(",", ""))),
                targetMode = "group", selfHeal = true, groupLimit = 1, groupCoverage = 0.5 }
        end
        local shield = A.FromTooltip(sentence, "shield", 0, false)
        if shield and not (sentence:find("you gain a damage shield", 1, true)
            or sentence:find("grants you a damage shield", 1, true)) then return nil end
        if shield then effects[#effects + 1] = shield.effects[1] end
        local taunt = tonumber(sentence:match("^%s*taunts them for%s+([%d%.]+)%s+seconds?%s*$"))
        if taunt and #effects > 0 and taunt > 0 and taunt <= 30 then
            effects[#effects + 1] = { kind = "taunt", key = "taunt", trackName = "taunt", target = true, duration = taunt }
        end
        for _, name in ipairs(CombatCueEffects.TargetDebuffNames()) do
            local applies = sentence:find("applies", 1, true) or sentence:find("afflict", 1, true)
                or sentence:find("inflict", 1, true)
            if applies and string.find(sentence, name, 1, true) then
                local duration = tonumber(string.match(sentence, name .. ".-for%s+([%d%.]+)%s+seconds?"))
                if not duration or duration <= 0 or duration > 120 then return nil end
                effects[#effects + 1] = CombatCueEffects.NamedDebuff(name, duration)
            end
        end
        for _, name in ipairs(CombatCueEffects.PlayerBuffNames()) do
            if sentence:find("you gain " .. name, 1, true) or sentence:find("grants you " .. name, 1, true)
                or sentence:find("granting you " .. name, 1, true) then
                local duration = tonumber(string.match(sentence, name .. ".-for%s+([%d%.]+)%s+seconds?"))
                if not duration or duration <= 0 or duration > 120 then return nil end
                effects[#effects + 1] = CombatCueEffects.NamedBuff(name, duration)
            end
        end
        for _, name in ipairs({ "major heroism", "minor heroism" }) do
            if sentence:find("you gain " .. name, 1, true) or sentence:find("grants you " .. name, 1, true)
                or sentence:find("granting you " .. name, 1, true) then
                local duration = tonumber(sentence:match(name .. ".-for%s+([%d%.]+)%s+seconds?"))
                if not duration or duration < 1.5 or duration > 60 then return nil end
                effects[#effects + 1] = A.Heroism(name, duration)
            end
        end
        -- An unknown sentence can contain a second effect. Never silently
        -- assign only the recognized part of a crafted combination.
        if #effects ~= previous + 1 or #effects > 6 then return nil end
    end
    if #effects == 0 then return nil end
    if stun then
        if #effects ~= 1 or effects[1].kind ~= "direct" then return nil end
        effects[1].controlDuration = stun
    end
    return { effects = effects, cast = castSeconds or 0, source = "scribed tooltip", confidence = 0.35,
        estimatedManualTarget = manualTarget or nil, estimatedDotTicks = periodicTicks or nil }
end
-- Accept simple independent sentences only when every sentence is understood.
-- Conditional or directional effects remain with the conservative fallback.
function A.FromCompoundTooltip(description, castSeconds, channeled)
    if channeled then return nil end
    local text = clean(description):gsub("|n", "\n")
    for _, word in ipairs({ " if ", " when ", " while ", " chance ", " based on ", " per ", " for each ",
        " after ", " additional ", " nearby allies", " synergy", " instead " }) do
        if string.find(" " .. text .. " ", word, 1, true) then return nil end
    end
    text = string.gsub(text, "(%d)%.(%d)", "%1\1%2")
    local effects = {}
    for sentence in string.gmatch(text, "[^%.!?\n]+") do
        sentence = string.gsub(sentence, "\1", "."):match("^%s*(.-)%s*$")
        if sentence ~= "" then
            local hits = A.Hits(sentence)
            if not hits or #hits > 1 then return nil end
            local part
            if #hits == 1 and not sentence:find("heal", 1, true) and not sentence:find("shield", 1, true) then
                part = A.FromTooltip(sentence, "spammable", 0, false)
            elseif sentence:match("^heals you for") or sentence:match("^you heal yourself for") then
                part = A.FromTooltip(sentence, "heal", 0, false)
            elseif sentence:match("^you gain a damage shield") then
                part = A.FromTooltip(sentence, "shield", 0, false)
            end
            if not part or #part.effects ~= 1 then return nil end
            effects[#effects + 1] = part.effects[1]
            if #effects > 4 then return nil end
        end
    end
    if #effects < 2 then return nil end
    return { effects = effects, cast = castSeconds or 0, source = "compound tooltip", confidence = 0.35 }
end
-- Heroism grants periodic Ultimate. Only explicit unconditional self grants
-- are recognized; tick phase is estimated from the start of the effect.
function A.Heroism(name, duration)
    local major = name == "major heroism"
    if not major and name ~= "minor heroism" then return nil end
    return { kind = "resource", key = "heroism:" .. (major and "major" or "minor"), trackName = name,
        pool = "ultimate", amount = major and 3 or 1, interval = 1.5, duration = duration, decisiveEligible = true, namedBuff = true }
end
function A.WithHeroism(model, description, castSeconds)
    local text = " " .. clean(description)
    if text:find(" when ", 1, true) or text:find(" if ", 1, true) or text:find(" while ", 1, true)
        or text:find(" after ", 1, true) or text:find(" instead ", 1, true) then return model end
    if not model and (text:find(" damage", 1, true) or text:find(" heal", 1, true)
        or text:find(" shield", 1, true) or text:find(" resistance", 1, true)
        or text:find(" cost", 1, true) or text:find(" restore", 1, true)) then return nil end
    for _, name in ipairs({ "major heroism", "minor heroism" }) do
        local duration = tonumber(text:match("grants you " .. name .. " for%s+([%d%.]+)%s+seconds"))
            or tonumber(text:match("you gain " .. name .. " for%s+([%d%.]+)%s+seconds"))
            or tonumber(text:match("granting you " .. name .. " for%s+([%d%.]+)%s+seconds"))
        if duration and duration >= 1.5 and duration <= 60 then
            model = model or { effects = {}, cast = castSeconds or 0, source = "heroism tooltip", confidence = 0.4 }
            local effect = A.Heroism(name, duration)
            local exists = false
            for _, current in ipairs(model.effects or {}) do if current.key == effect.key then exists = true end end
            if not exists then model.effects[#model.effects + 1] = effect end
        end
    end
    return model
end
-- Attach only explicit, unconditional self grants. Conditional, ally-only
-- and ground-triggered grants need an authored model.
function A.WithNamedBuffs(model, description, castSeconds)
    local text = clean(description)
    local padded = " " .. text .. " "
    for _, word in ipairs({ " when ", " if ", " while ", " after ", " instead ", " chance ", " per " }) do
        if padded:find(word, 1, true) then return model end
    end
    for _, name in ipairs(CombatCueEffects.PlayerBuffNames()) do
        local duration = tonumber(text:match("grants you " .. name .. " for%s+([%d%.]+)%s+seconds?"))
            or tonumber(text:match("you gain " .. name .. " for%s+([%d%.]+)%s+seconds?"))
            or tonumber(text:match("granting you " .. name .. " for%s+([%d%.]+)%s+seconds?"))
        if name == "major expedition" or name == "minor expedition" then
            duration = duration or tonumber(text:match("you and your group gain " .. name .. " for%s+([%d%.]+)%s+seconds?"))
            local speed, seconds = text:match("granting " .. name .. " to you and your group, increasing your movement speed by%s+([%d%.]+)%% for%s+([%d%.]+)%s+seconds?")
            if tonumber(speed) == (name == "major expedition" and 30 or 15) then duration = duration or tonumber(seconds) end
        end
        if duration and duration >= 1 and duration <= 60 then
            -- Without another modeled component, accept only a single
            -- standalone grant with its explanatory stat sentence.
            local standalone = text:match("^you gain " .. name .. " for%s+[%d%.]+%s+seconds?[%.!]?$")
            if not standalone then
                standalone = text:match("^you gain " .. name .. " for%s+[%d%.]+%s+seconds?, increasing your "
                    .. "[%a%s]+ by%s+[%d,%.]+%%%s*[%.!]?$")
            end
            if not standalone and (name == "major expedition" or name == "minor expedition") then
                standalone = text:match("^.-granting " .. name .. " to you and your group, increasing your movement speed by%s+[%d%.]+%% for%s+[%d%.]+%s+seconds?[%.!]?%s*$")
            end
            if model or standalone then
                model = model or { effects = {}, cast = castSeconds or 0, source = "named buff tooltip", confidence = 0.4 }
                local effect = CombatCueEffects.NamedBuff(name, duration)
                local exists = false
                for _, current in ipairs(model.effects or {}) do
                    if current.key == effect.key or current.trackName == name then exists = true end
                end
                if not exists then model.effects[#model.effects + 1] = effect end
            end
        end
    end
    return model
end
local function withBuffs(model, description, castSeconds)
    return A.WithNamedBuffs(A.WithHeroism(model, description, castSeconds), description, castSeconds)
end
-- Bind tooltip amounts to the observed build before simulation, including
-- payloads stored by Contingency. The baseline stays with the cast snapshot.
function A.BindVitalScales(action, stats)
    if not action or not stats then return end
    for _, component in ipairs(action.effects or {}) do
        if component.healHealthScaling then
            component.healthScaleBaseline = stats.maxHealth
            if component.kind == "heal" or component.kind == "hot" or component.kind == "shield" then
                component.powerScaling = false
            end
        end
        if component.healthDamageScaling then component.healthScaleBaseline = stats.maxHealth end
        if component.healthOrMagickaScale then
            component.hybridScaleBaseline = math.max(stats.maxHealth or 0, stats.maxMagicka or 0)
        end
    end
    if action.contingency then A.BindVitalScales(action.contingency, stats) end
end
function A.Resolve(id, key, info, description, castSeconds, channeled, english, crafted)
    local authored = A.registered[key] or (not crafted and A.registered[id])
    if authored then return CombatCueState.Copy(authored) end
    if not english then return nil end
    if crafted then
        local parseId = id
        if A.IsContingency(id) then parseId = nil end
        local model = A.FromCraftedTooltip(description, castSeconds, channeled, parseId)
        if model then
            model = withBuffs(model, description, castSeconds)
            if A.IsContingency(id) then
                model.contingency = { sourceId = id, effects = model.effects }
                model.effects = { { kind = "buff", key = "skill:ulfsild:armed", duration = 20 } }
                model.estimatedContingency = true
            end
            return model
        end
        return nil
    end
    if CombatCuePatch51 and not crafted then
        local patchModel = CombatCuePatch51.Build(id, description, castSeconds, channeled, info.duration)
        if patchModel then return withBuffs(patchModel, description, castSeconds) end
        -- A known family has additional mechanics that a generic tooltip can
        -- silently omit. A rejected template must use the legacy advisor.
        if CombatCuePatch51.Family(id) then return nil end
    end
    if not crafted then
        local compound = A.FromCompoundTooltip(description, castSeconds, channeled)
        if compound then return withBuffs(compound, description, castSeconds) end
    end
    local model = A.FromTooltip(description, info.kind, castSeconds, channeled)
    return withBuffs(model, description, castSeconds)
end
