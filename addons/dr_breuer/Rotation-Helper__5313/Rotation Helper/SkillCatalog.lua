RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Skills = {}
RH.SkillCatalog = Skills

-- Classification runs on bar refresh, never in the recommendation loop.
-- Explicit Catalog policies (corpses, stacks, Overload...) always take priority.
local byId, byName, records = {}, {}, RH.SkillCatalogData or {}
local localized, cache = false, {}
local KIND = {direct = "spammable", dot = "dot", burst = "burst", pet = "summon",
    buff = "buff", heal = "buff", utility = "spammable", execute = "execute", ultimate = "ultimate"}
local PRIORITY = {direct = 10, dot = 70, burst = 70, pet = 75, buff = 80,
    heal = 0, utility = 0, execute = 60, ultimate = 90}

local function Normalize(name)
    if type(name) ~= "string" then return "" end
    name = name:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^[^%s]*", "")
        :gsub("’", "'"):gsub("^%s+", ""):gsub("%s+$", "")
    return zo_strlower and zo_strlower(name) or string.lower(name)
end

for _, record in ipairs(records) do
    byName[Normalize(record[2])] = record
    for _, id in ipairs(record[3]) do byId[id] = record end
end

local function Localize()
    if localized or not GetAbilityName then return end
    localized = true
    for _, record in ipairs(records) do
        for _, id in ipairs(record[3]) do
            if not DoesAbilityExist or DoesAbilityExist(id) then
                local name = Normalize(GetAbilityName(id, "player"))
                if name ~= "" then byName[name] = record; break end
            end
        end
    end
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

-- Summon presence and pet activation are different abilities. These are only
-- the summon families; Volatile Pulse/Tormentor Enrage have their own timers.
local PETS = {
    ["summon unstable familiar"] = {23304,30631,30636,30641},
    ["summon volatile familiar"] = {23316,30664,30669,30674},
    ["summon unstable clannfear"] = {23319,30647,30652,30657},
    ["summon winged twilight"] = {24613,30581,30584,30587},
    ["summon twilight tormentor"] = {24636,30592,30595,30598},
    ["summon twilight matriarch"] = {24639,30618,30622,30626},
}
local PET_ACTIVATION = {
    [23316] = 77187, [77182] = 77187,
    [24636] = 77354, [77140] = 77354,
}
local BURST = { [24326] = 6, [24328] = 6, [24330] = 12, [24331] = 12,
    [86009] = 9, [86015] = 9, [86019] = 6,
    [39425] = 10, [41990] = 10, [42012] = 10, -- 0.11.78: Trapping Webs family
    [28308] = 4 } -- Shattering Spines
-- 0.11.80/81: where the game's ability duration is not the effect we keep up
-- (checked against the 12.1.7 tooltips): a 4 s immobilize/snare instead of
-- the 5 s DoT, a leftover 59 s instead of Major Breach's 20 s, or none at all.
local FIXED_DURATION = {
    [20252] = 5,  -- Burning Talons: DoT 5 s (immobilize 4 s)
    [38701] = 5,  -- Acid Spray: DoT 5 s (game says 4 s)
    [36968] = 20, -- Piercing Mark: Major Breach 20 s (game says 59 s)
    [85999] = 10, -- Cutting Dive: bleed 10 s (game gives none)
    [25493] = 5,  -- Lotus Fan: DoT 5 s (game gives none)
}
local GRIM = { ["grim focus"] = {61905, 5}, ["merciless resolve"] = {61920, 5},
    ["relentless focus"] = {61928, 4} }
local HEAL_PETS = { ["spirit mender"] = true, ["spirit guardian"] = true, ["intensive mender"] = true }
local HEAL_ULTIMATES = {
    ["rite of passage"] = true, ["remembrance"] = true, ["practiced incantation"] = true,
    ["secluded grove"] = true, ["enchanted forest"] = true, ["healing thicket"] = true,
    ["reanimate"] = true, ["renewing animation"] = true, ["animate blastbones"] = true,
    ["vitalizing glyphic"] = true, ["glyphic of the tides"] = true, ["resonating glyphic"] = true,
    ["panacea"] = true, ["life giver"] = true, ["light's champion"] = true,
    ["barrier"] = true, ["reviving barrier"] = true, ["replenishing barrier"] = true, ["soul siphon"] = true,
}
local PET_ULTIMATES = {
    ["feral guardian"] = true, ["eternal guardian"] = true, ["wild guardian"] = true,
    ["summon storm atronach"] = true, ["greater storm atronach"] = true, ["summon charged atronach"] = true,
}

-- Damage skills cast on or around the player ("Self" or "Area", range 0 in
-- the game's own data): as a prebuff they need no target. In combat nothing
-- changes, they still wait for one. Blade Cloak is in Catalog.lua.
local SELF_CAST = {}
for _, name in ipairs({
    -- 0.11.114: strengthen the next Light or Heavy Attacks.
    "crystal weapon", "imbue weapon", "elemental weapon", "crushing weapon",
    -- 0.11.115: damage around the player while they last.
    "lightning form", "boundless storm", "solar barrage", "arctic blast", "inferno", "incinerate",
    -- 0.11.115: go off a few seconds after the cast.
    "scorch", "deep fissure", "subterranean assault", "proximity detonation", "daedric mines",
}) do SELF_CAST[name] = true end
-- 0.11.118 (user request): those that keep hitting for a while are prebuffs by
-- default, like Hurricane and Blade Cloak in Catalog.lua: a first list, a
-- newly slotted skill and "Otomatik sırala" put them there as well. The ones
-- that go off once stay out: without an enemy beside the player they are lost.
local SELF_LASTING = {["lightning form"] = true, ["boundless storm"] = true, ["solar barrage"] = true,
    ["arctic blast"] = true, ["inferno"] = true, ["incinerate"] = true}

local function Make(role, id, record, source, confidence)
    local rule = {kind = KIND[role] or "spammable", role = role, priority = PRIORITY[role] or 10,
        known = true, classificationSource = source, classificationConfidence = confidence,
        minRecast = 1, requiresTarget = role == "direct" or role == "dot" or role == "burst" or role == "execute"}
    local duration = GetAbilityDuration and GetAbilityDuration(id, nil, "player") or 0
    rule.duration = math.max(0, tonumber(duration) or 0) / 1000
    if role == "heal" or role == "utility" then rule.autoRotation = false end
    if role == "buff" or role == "pet" then rule.prebuff = true end
    local petName = record and Normalize(record[2])
    if petName and SELF_CAST[petName] then rule.selfCast = true end
    if petName and SELF_LASTING[petName] then rule.prebuff = true end
    local pet = petName and (PETS[petName] or PETS["summon " .. petName])
    if petName and HEAL_PETS[petName] then rule.autoRotation = false end
    if role == "ultimate" and petName then
        if HEAL_ULTIMATES[petName] then rule.autoRotation, rule.role = false, "heal"
        elseif PET_ULTIMATES[petName] then rule.role = "pet" end
    end
    if pet then
        rule.permanentPet, rule.petEffectIds = true, pet
        rule.duration, rule.preserveDuration, rule.autoRotation = 3600, true, false
        local activation = PET_ACTIVATION[id] or PET_ACTIVATION[pet[1]]
        if activation then
            local live = GetAbilityDuration and GetAbilityDuration(activation, nil, "player") or 0
            rule.petActivation = {kind = "dot", duration = live > 0 and live / 1000 or 20,
                effectIds = {activation}}
            rule.autoRotation = true
        end
    end
    if role == "burst" then
        -- Native first-phase timers may be shorter than the final explosion.
        local full = BURST[id]
        if not full and record then
            for _, alias in ipairs(record[3]) do if BURST[alias] then full = BURST[alias]; break end end
        end
        if full then rule.duration, rule.fullBurstDuration = full, full end
        rule.refreshBefore = 0
    end
    if FIXED_DURATION[id] and not pet then
        rule.duration, rule.preserveDuration = FIXED_DURATION[id], true
    end
    if role == "execute" then rule.executeThreshold = 25 end -- Damage.SetThresholds reckons the real one
    if petName == "crystal weapon" then
        -- 0.11.116 (user request): the next three Light Attacks hit harder,
        -- and one goes with every skill: due again as every third skill.
        rule.castInterval, rule.requiresTarget = 3, true
    end
    local grim = petName and GRIM[petName]
    if grim then
        -- The spectral bow is not an ordinary repeatable Direct attack.
        -- Read its own native counter; do not use Bound's configurable4-8 rule.
        rule.stackEffectIds, rule.minStacks = {grim[1]}, grim[2]
        rule.maxStacks, rule.consumeStacks = 10, grim[2]
    end
    if IsAbilityUltimate and IsAbilityUltimate(id) then
        rule.kind = "ultimate"
        -- Keep pet/DoT as descriptive role; the engine still spends Ultimate.
    end
    return rule
end

-- 0.11.116: a buff that adds nothing to damage (armor, shields, evasion). It
-- can be a prebuff, but the addon does not put it into a rotation itself.
function Skills.IsDefensive(rule, id)
    local facts = RH.SkillFacts or {}
    return rule.kind == "buff" and rule.known == true and not rule.toggle and not rule.buffChoices
        and rule.classificationSource ~= "native" and facts[id] == nil
end

-- 0.11.117: a scribed skill's own description and role can be silent about
-- its damage; the focus script the player chose is not ("Frost Damage",
-- "Multi-Target"). Returns the text of its active scripts, focus first, and
-- whether the focus deals damage. English clients only, like all tooltip
-- reading; elsewhere what the skill was measured to deal decides (Profile).
function Skills.ScribedText(id)
    local craftedId = GetAbilityCraftedAbilityId and GetAbilityCraftedAbilityId(id)
    if not craftedId or craftedId == 0 or not GetCraftedAbilityActiveScriptIds then return nil end
    local texts, damage = {}, false
    for index, script in ipairs({GetCraftedAbilityActiveScriptIds(craftedId)}) do
        if script and script ~= 0 then
            local name = GetCraftedAbilityScriptDisplayName and GetCraftedAbilityScriptDisplayName(script) or ""
            local text = GetCraftedAbilityScriptDescription and GetCraftedAbilityScriptDescription(craftedId, script) or ""
            texts[#texts + 1] = tostring(text)
            if index == 1 then
                local focus = (Normalize(name) .. " " .. Normalize(text)):gsub("damage shield", "shield")
                damage = focus:find("damage", 1, true) ~= nil or focus:find("multi%-target") ~= nil
            end
        end
    end
    return table.concat(texts, "\n"), damage
end

local function Native(id)
    if not GetAbilityName or (DoesAbilityExist and not DoesAbilityExist(id)) then return end
    if IsAbilityPassive and IsAbilityPassive(id) then return {kind = "ignore", role = "passive", known = false} end
    local name = GetAbilityName(id, "player")
    if not name or name == "" or not GetAbilityRoles then return end
    local tank, heal, damage = GetAbilityRoles(id)
    if IsAbilityUltimate and IsAbilityUltimate(id) then return Make("ultimate", id, nil, "native", "high") end
    -- The game has no public pet/direct/DoT enum. Damage-role and duration
    -- alone do not prove DoT: a direct hit can also grant a buff or debuff.
    local description = GetAbilityDescription and GetAbilityDescription(id, nil, "player") or ""
    local text = Normalize(description)
    local role, confidence = "direct", "low"
    local english = not GetCVar or GetCVar("language.2") == "en"
    local channel = GetAbilityCastInfo and GetAbilityCastInfo(id, nil, "player")
    local duration = GetAbilityDuration and GetAbilityDuration(id, nil, "player") or 0
    local frequency = GetAbilityFrequencyMS and GetAbilityFrequencyMS(id, "player") or 0
    if english and text ~= "" then
        -- A damage shield is not damage dealt. Restrict periodic matching to
        -- the same sentence, so a direct hit + a periodic heal stays Direct.
        local damageText = text:gsub("damage shield", "shield")
        local hasDamage = damageText:find("damage", 1, true)
        local overtime = damageText:find("damage[^%.\n]- over ") or damageText:find("damage[^%.\n]- every ")
        local delayed = damageText:find("explod[^%.\n]- after ")
        if delayed and hasDamage and not channel then role, confidence = "burst", "medium"
        elseif overtime and hasDamage then role, confidence = "dot", "medium"
        elseif not hasDamage and (text:find("heal", 1, true) or text:find("restore health", 1, true)) then
            role, confidence = "heal", "medium"
        elseif not hasDamage and (text:find("gain major ", 1, true) or text:find("grant major ", 1, true)) then
            role, confidence = "buff", "medium"
        elseif not hasDamage and heal and not damage then role, confidence = "heal", "medium"
        elseif not hasDamage and tank and not damage then role, confidence = "utility", "medium"
        elseif not hasDamage and not damage then role = "utility" end
    elseif heal and not damage then role, confidence = "heal", "medium"
    elseif tank and not damage then role, confidence = "utility", "medium"
    elseif damage and not channel and (frequency or 0) > 0 and duration > 1000 then
        role, confidence = "dot", "medium"
    elseif not damage then role = "utility" end
    if english and role == "utility" then
        local _, hits = Skills.ScribedText(id)
        if hits then role, confidence = "direct", "medium" end
    end
    return Make(role, id, nil, "native", confidence)
end

function Skills.BeginRefresh()
    -- Scribing, ranks and patched live durations can change without a relog.
    cache = {}
end

function Skills.Resolve(id)
    id = tonumber(id)
    if not id or id <= 0 then return end
    if cache[id] ~= nil then return cache[id] and Copy(cache[id]) or nil end
    local record = byId[id]
    -- The active-button form can have a different name/ID from its summon.
    if not record and PET_ACTIVATION[id] then
        record = byName[PET_ACTIVATION[id] == 77187 and "summon volatile familiar" or "summon twilight tormentor"]
    end
    if not record and GetAbilityName then
        Localize()
        record = byName[Normalize(GetAbilityName(id, "player"))]
    end
    local rule = record and Make(record[1], id, record, "catalog", "high") or Native(id)
    if rule and record and record[1] == "buff" then rule.defensive = Skills.IsDefensive(rule, id) or nil end
    if rule and tostring((RH.SkillFacts or {})[id] or ""):find("manual", 1, true) then rule.autoRotation = false end
    cache[id] = rule or false
    return rule and Copy(rule) or nil
end

function Skills.GetCoverage()
    local count, ids = 0, 0
    for _ in ipairs(records) do count = count + 1 end
    for _ in pairs(byId) do ids = ids + 1 end
    return count, ids
end
