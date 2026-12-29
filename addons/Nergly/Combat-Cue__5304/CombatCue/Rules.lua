CombatCue = CombatCue or {}
local CombatCue = CombatCue
CombatCue.Rules = {}
local Rules = CombatCue.Rules
-- Update these values when ESO changes Major or Minor Breach.
Rules.breachValues = { major = 5948, minor = 2974 }
function Rules.EstimateResistance(assumed, physicalPen, spellPen, major, minor)
    local breach = (major and Rules.breachValues.major or 0) + (minor and Rules.breachValues.minor or 0)
    return math.max(0, assumed - math.min(physicalPen, spellPen) - breach)
end

Rules.kinds = {
    auto = true, spammable = true, dot = true, debuff = true,
    execute = true, heal = true, groupheal = true, shield = true,
    buff = true, offensive = true, defensive = true, taunt = true,
    resource = true, ultimate = true, ignore = true,
}
Rules.profiles = {
    solo =   { heal = 55, shield = 70, groupheal = 45, execute = 25, resource = 25,
               weights = { heal=112, groupheal=95, shield=84, defensive=78, offensive=76,
                   taunt=50, debuff=80, dot=70, buff=65, resource=60, ultimate=88, execute=100, spammable=40 } },
    dps =    { heal = 35, shield = 45, groupheal = 30, execute = 25, resource = 20,
               weights = { heal=110, groupheal=85, shield=75, defensive=58, offensive=86,
                   taunt=0, debuff=78, dot=74, buff=70, resource=58, ultimate=90, execute=102, spammable=40 } },
    tank =   { heal = 65, shield = 80, groupheal = 45, execute = 25, resource = 35,
               weights = { heal=116, groupheal=90, shield=103, defensive=96, offensive=58,
                   taunt=105, debuff=87, dot=56, buff=76, resource=82, ultimate=72, execute=60, spammable=40 } },
    healer = { heal = 65, shield = 65, groupheal = 75, execute = 25, resource = 35,
               weights = { heal=118, groupheal=110, shield=83, defensive=78, offensive=72,
                   taunt=0, debuff=65, dot=52, buff=82, resource=80, ultimate=85, execute=55, spammable=35 } },
    pvp =    { heal = 70, shield = 80, groupheal = 55, execute = 30, resource = 30,
               weights = { heal=118, groupheal=95, shield=105, defensive=98, offensive=84,
                   taunt=0, debuff=77, dot=65, buff=75, resource=76, ultimate=92, execute=103, spammable=40 } },
}
-- Dungeon and trial profiles share the DPS baseline and can be tuned separately.
local function copyDps()
    local source, result = Rules.profiles.dps, { weights = {} }
    for key, value in pairs(source) do if key ~= "weights" then result[key] = value end end
    for key, value in pairs(source.weights) do result.weights[key] = value end
    return result
end
Rules.profiles.dungeon = copyDps()
Rules.profiles.trial = copyDps()
Rules.profiles.trial.weights.buff = 78
Rules.profiles.trial.weights.debuff = 70
Rules.profiles.custom = { heal = 55, shield = 70, groupheal = 45, execute = 25, resource = 25, weights = {} }
for key, value in pairs(Rules.profiles.solo.weights) do Rules.profiles.custom.weights[key] = value end
Rules.profileOrder = { "solo", "dps", "dungeon", "trial", "tank", "healer", "pvp", "custom" }
Rules.customDefaults = { damage = 100, healing = 80, survival = 100, utility = 100, resource = 80, taunt = 0, risk = 100 }
local function customWeight(weights, key)
    local value = type(weights) == "table" and tonumber(weights[key]) or Rules.customDefaults[key]
    if not value or value ~= value then value = Rules.customDefaults[key] end
    return math.max(0, math.min(300, value)) / 100
end
function Rules.TauntEnabled(profile, weights)
    return profile == "tank" or (profile == "custom" and customWeight(weights, "taunt") > 0)
end
function Rules.Profile(name, weights)
    local profile = Rules.profiles[name] or Rules.profiles.solo
    if name ~= "custom" then return profile end
    local result = { weights = {} }
    for key, value in pairs(profile) do if key ~= "weights" then result[key] = value end end
    for key, value in pairs(profile.weights) do result.weights[key] = value end
    result.weights.taunt = Rules.TauntEnabled(name, weights) and 50 or 0
    return result
end
function Rules.Objective(name, weights)
    if name == "custom" then
        return { damageWeight = customWeight(weights, "damage"), healingWeight = customWeight(weights, "healing"),
            survivalWeight = customWeight(weights, "survival"), utilityWeight = customWeight(weights, "utility"),
            resourceScale = customWeight(weights, "resource"), tauntScale = customWeight(weights, "taunt"),
            uncertaintyWeight = math.min(0.5, 0.08 * customWeight(weights, "risk")) }
    end
    return { damageWeight = (name == "tank" or name == "healer") and 0.35 or 1,
        healingWeight = name == "healer" and 1.5 or (name == "tank" and 1.2 or (name == "pvp" and 1.2 or 0.8)),
        survivalWeight = name == "tank" and 1.5 or (name == "healer" and 1.3 or (name == "pvp" and 1.2 or (name == "solo" and 1 or 0.3))),
        utilityWeight = 1, resourceScale = 0.8, tauntScale = name == "tank" and 1 or 0,
        earlyDamageWeight = name == "pvp" and 0.25 or 0,
        uncertaintyWeight = name == "pvp" and 0.20 or (name == "tank" and 0.10 or 0.08) }
end

local function contains(text, word)
    return string.find(text, word, 1, true) ~= nil
end
local debuffFamilies = { "major breach", "minor breach", "major vulnerability", "minor vulnerability",
    "major cowardice", "minor cowardice", "major maim", "minor maim", "major brittle", "minor brittle",
    "major defile", "minor defile", "minor lifesteal", "minor magickasteal" }
local buffFamilies = { "major resolve", "minor resolve", "major protection", "minor protection",
    "major brutality", "minor brutality", "major sorcery", "minor sorcery", "major savagery",
    "minor savagery", "major prophecy", "minor prophecy", "major force", "minor force",
    "major berserk", "minor berserk", "major courage", "minor courage", "major heroism", "minor heroism",
    "major mending", "minor mending", "major vitality", "minor vitality", "major evasion", "minor evasion",
    "major expedition", "minor expedition", "major slayer", "minor slayer" }
local function findFamily(text, families)
    for _, family in ipairs(families) do if contains(text, family) then return family end end
end

-- The result is a hint. Users can override any ability by its ID.
function Rules.Inspect(description, tankRole, healerRole, damageRole, ultimate, english)
    local text = english and string.lower(description or "") or ""
    text = string.gsub(text, "|c%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    local info = { kind = damageRole and "spammable" or "ignore",
        group = contains(text, "allies") or contains(text, "group members") }
    if ultimate then info.kind = "ultimate"; return info end
    local damage = contains(text, "damage")
    local debuffFamily = findFamily(text, debuffFamilies)
    local buffFamily = findFamily(text, buffFamilies)
    if damage and contains(text, "health") and
        (contains(text, "below") or contains(text, "less than") or contains(text, "missing health")) then
        info.kind = "execute"
        local number = string.match(text, "below%s+(%d+)%s*%%") or
            string.match(text, "less than%s+(%d+)%s*%%") or
            string.match(text, "under%s+(%d+)%s*%%")
        local n = tonumber(number)
        if n and n >= 1 and n <= 100 then info.execute = n end
    elseif contains(text, "taunt") then info.kind = "taunt"
    elseif debuffFamily or contains(text, "reduces their resistance") then info.kind = "debuff"
    elseif contains(text, "damage shield") or contains(text, "shield that absorbs") then info.kind = "shield"
    elseif contains(text, "reduces your damage taken") or contains(text, "reduces damage taken") then
        info.kind = "defensive"
    elseif contains(text, "increases your weapon and spell damage") or contains(text, "increases your weapon damage") then
        info.kind = "offensive"
    elseif damage and (string.find(text, "over %d+[%d%.]* seconds") or
        string.find(text, "every %d+[%d%.]* second")) then info.kind = "dot"
    elseif (healerRole and not damageRole) or (contains(text, "heal") and not damage) then
        info.kind = info.group and "groupheal" or "heal"
    elseif contains(text, "restore") and (contains(text, "magicka") or contains(text, "stamina")) and not damage then
        info.kind = "resource"
        if contains(text, "magicka") and not contains(text, "stamina") then info.resource = "magicka"
        elseif contains(text, "stamina") and not contains(text, "magicka") then info.resource = "stamina" end
    elseif buffFamily or contains(text, "grants major") or contains(text, "grants minor") then
        if contains(text, "resolve") or contains(text, "protection") then info.kind = "defensive"
        elseif contains(text, "sorcery") or contains(text, "brutality") or contains(text, "prophecy") then
            info.kind = "offensive"
        else info.kind = "buff" end
    elseif damage then info.kind = "spammable"
    end
    if info.kind == "debuff" then info.family = debuffFamily
    elseif info.kind == "buff" or info.kind == "offensive" or info.kind == "defensive" then info.family = buffFamily end
    return info
end

-- A nil score means there is no reason to recommend this ability now.
function Rules.Evaluate(kind, state, profile, options)
    if not state.usable or kind == "ignore" then return nil end
    local weight = profile.weights[kind]
    if not weight or weight <= 0 then return nil end
    local threshold = options.threshold
    local reason
    if options.cleanse then
        if (state.cleanseCount or 0) <= 0 then return nil end
        return weight, string.format("%d potentially removable debuff(s) are visible.", state.cleanseCount)
    end
    if kind == "heal" then
        if state.playerHealth > (threshold or profile.heal) then return nil end
        if state.active and state.playerHealth > 25 then return nil end
        reason = string.format("Your health is %.0f%%. A self-heal may help.", state.playerHealth)
    elseif kind == "groupheal" then
        if state.groupHealth > (threshold or profile.groupheal) then
            if state.playerHealth > (threshold or profile.heal) then return nil end
        end
        reason = string.format("Lowest nearby group health is %.0f%%.", state.groupHealth)
    elseif kind == "shield" then
        if state.playerHealth > (threshold or profile.shield) or state.active then return nil end
        reason = string.format("Your health is %.0f%%. Consider a shield.", state.playerHealth)
    elseif kind == "resource" then
        if state.resource > (threshold or profile.resource) then return nil end
        reason = string.format("%s is at %.0f%%.", state.resourceName, state.resource)
    elseif kind == "execute" then
        if not state.hostile then return nil end
        if state.targetHealth > (threshold or options.execute or profile.execute) then return nil end
        reason = string.format("Target is at %.0f%% health, within the execute threshold.", state.targetHealth)
    elseif kind == "taunt" or kind == "dot" or kind == "debuff" or kind == "buff" or
        kind == "offensive" or kind == "defensive" then
        if (kind == "taunt" or kind == "dot" or kind == "debuff") and not state.hostile then return nil end
        if state.active then return nil end
        if state.remaining and state.remaining > 0 then
            reason = string.format("%s expires in %.1f seconds.", options.label, state.remaining)
        else
            reason = options.label .. (state.observed and " is not visible." or " may need refreshing.")
        end
    elseif kind == "ultimate" then
        if not state.hostile then return nil end
        reason = "Ultimate appears usable. Consider your burst timing."
    elseif kind == "spammable" then
        if not state.hostile then return nil end
        reason = state.offBalance and "Target appears off balance. Use your filler ability." or
            "No higher-priority action is due. Use your filler ability."
    else
        return nil
    end
    return weight, reason
end
