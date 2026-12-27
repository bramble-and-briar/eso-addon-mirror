-- Conditional build bonuses and supported equipment procs.
CombatCueBonuses = {}
local B = CombatCueBonuses
B.registered, B.revision = {}, 0
local sulxanObservation, sulxanPickup = nil, false
local cleverObservation
local roaringHeavyAt
local setSources = {
    ["viper's sting"] = "vipers-sting",
    ["heartland conqueror"] = "heartland-conqueror",
    ["clever alchemist"] = "clever-alchemist",
    ["elemental succession"] = "elemental-succession",
    ["legacy of karth"] = "legacy-of-karth",
    ["assassin's guile"] = "assassins-guile",
    ["sul-xan's torment"] = "sul-xans-torment", ["perfected sul-xan's torment"] = "perfected-sul-xans-torment",
    ["new moon acolyte"] = "new-moon-acolyte",
    ["vicious serpent"] = "vicious-serpent",
    ["oakfather's retribution"] = "oakfathers-retribution",
    necropotence = "necropotence",
    ["draugrkin's grip"] = "draugrkins-grip",
    ["titanborn strength"] = "titanborn-strength",
    ["spell strategist"] = "spell-strategist",
    ["saxhleel champion"] = "saxhleel-champion", ["perfected saxhleel champion"] = "perfected-saxhleel-champion",
    ["pillager's profit"] = "pillagers-profit", ["perfected pillager's profit"] = "perfected-pillagers-profit",
    ["master architect"] = "master-architect", ["war machine"] = "war-machine",
    tremorscale = "tremorscale",
    ["claw of yolnahkriin"] = "claw-of-yolnahkriin", ["perfected claw of yolnahkriin"] = "perfected-claw-of-yolnahkriin",
    ["markyn ring of majesty"] = "markyn-ring-of-majesty",
    ["pearlescent ward"] = "pearlescent-ward", ["perfected pearlescent ward"] = "perfected-pearlescent-ward",
    ["sea-serpent's coil"] = "sea-serpents-coil",
    ["mechanical acuity"] = "mechanical-acuity",
    ["innate axiom"] = "innate-axiom", frostbite = "frostbite",
    ["harpooner's wading kilt"] = "harpooners-wading-kilt",
    zaan = "zaan",
    ["berserking warrior"] = "berserking-warrior",
    ["armor of truth"] = "armor-of-truth",
    ["stuhn's favor"] = "stuhns-favor",
    ["burning spellweave"] = "burning-spellweave",
    ["elemental catalyst"] = "elemental-catalyst",
    ["mora scribe's thesis"] = "mora-scribes-thesis", ["perfected mora scribe's thesis"] = "perfected-mora-scribes-thesis",
    ["ring of the pale order"] = "ring-of-the-pale-order", ["oakensoul ring"] = "oakensoul-ring",
    ["the morag tong"] = "the-morag-tong",
    ["ansuul's torment"] = "ansuuls-torment", ["perfected ansuul's torment"] = "perfected-ansuuls-torment",
    ["tide-born wildstalker"] = "tide-born-wildstalker",
    ["highland sentinel"] = "highland-sentinel",
    ["roaring opportunist"] = "roaring-opportunist", ["perfected roaring opportunist"] = "perfected-roaring-opportunist",
    ["aegis caller"] = "aegis-caller",
    ["whorl of the depths"] = "whorl-of-the-depths", ["perfected whorl of the depths"] = "whorl-of-the-depths",
    ["way of fire"] = "way-of-fire",
    ["powerful assault"] = "powerful-assault",
    ["sergeant's mail"] = "sergeants-mail",
    ["storm master"] = "storm-master", ["noble duelist's silks"] = "noble-duelists-silks",
    ["infallible mage"] = "infallible-mage",
    ["twice-fanged serpent"] = "twice-fanged-serpent",
    ["queen's elegance"] = "queens-elegance",
    ["undaunted infiltrator"] = "undaunted-infiltrator", ["undaunted unweaver"] = "undaunted-unweaver",
    ["spell power cure"] = "spell-power-cure",
    toothrow = "toothrow", slimecraw = "slimecraw",
    ["pillar of nirn"] = "pillar-of-nirn", briarheart = "briarheart", stormfist = "stormfist",
    selene = "selene",
    ["jorvuld's guidance"] = "jorvulds-guidance",
    ["spectral cloak"] = "spectral-cloak", ["perfected spectral cloak"] = "perfected-spectral-cloak",
    ["merciless charge"] = "merciless-charge", ["perfected merciless charge"] = "perfected-merciless-charge",
    ["crushing wall"] = "crushing-wall", ["perfected crushing wall"] = "crushing-wall",
    ["eye of the grasp"] = "eye-of-the-grasp", velidreth = "velidreth", defiler = "defiler", ["night mother's gaze"] = "night-mothers-gaze",
    ["deadly strike"] = "deadly-strike", ["war maiden"] = "war-maiden",
    ["velothi ur-mage's amulet"] = "velothi-ur-mages-amulet",
    ["arms of relequen"] = "arms-of-relequen", ["perfected arms of relequen"] = "perfected-arms-of-relequen",
    ["bahsei's mania"] = "bahseis-mania", ["perfected bahsei's mania"] = "perfected-bahseis-mania",
    ["coral riptide"] = "coral-riptide", ["perfected coral riptide"] = "perfected-coral-riptide",
    ["hexos' ward"] = "hexos-ward",
    ["venomous smite"] = "venomous-smite",
    ["shadow of the red mountain"] = "shadow-of-the-red-mountain",
    ["false god's devotion"] = "false-gods-devotion", ["perfected false god's devotion"] = "perfected-false-gods-devotion",
    ["witchman armor"] = "witchman-armor",
    ["dead-water's guile"] = "dead-waters-guile",
    ["silks of the sun"] = "silks-of-the-sun", ["netch's touch"] = "netchs-touch",
    ["strength of the automaton"] = "strength-of-the-automaton", ["swamp raider"] = "swamp-raider",
    ["kjalnar's nightmare"] = "kjalnars-nightmare",
    ["rallying cry"] = "rallying-cry",
    ["kinras's wrath"] = "kinrass-wrath",
    ["tzogvin's warband"] = "tzogvins-warband",
    ["nerien'eth"] = "nerieneth",
    ["runecarver's blaze"] = "runecarvers-blaze",
    ["azureblight reaper"] = "azureblight-reaper",
    ["pyrebrand"] = "pyrebrand",
    ["z'en's redress"] = "zens-redress",
    ["disciplined slash"] = "disciplined-slash", ["perfected disciplined slash"] = "perfected-disciplined-slash",
}
function B.SetSource(name)
    local key = string.lower(name or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local slug = setSources[key]
    if not slug then return nil end
    return { patch = "Update 51 target", status = "provisional", url = "https://eso-hub.com/en/sets/" .. slug }
end
function B.SourceLines()
    local lines = {}
    for name in pairs(setSources) do
        local source = B.SetSource(name)
        lines[#lines + 1] = name .. " · " .. source.url .. " · provisional"
    end
    table.sort(lines)
    return lines
end
function B.RegisterSet(setId, definition)
    if not CombatCueState.Finite(setId) or setId <= 0 or setId % 1 ~= 0 then return false, "invalid set ID" end
    local valid, reason = CombatCueState.ValidateProc(definition)
    if not valid then return false, reason end
    if definition.pieces ~= nil and (not CombatCueState.Finite(definition.pieces) or definition.pieces < 1
        or definition.pieces > 12 or definition.pieces % 1 ~= 0) then return false, "invalid set piece count" end
    if #definition.effects == 0 then return false, "missing set effects" end
    B.registered[setId] = CombatCueState.Copy(definition)
    B.revision = B.revision + 1
    if B.Invalidate then B.Invalidate() end
    return true
end
local champion, setsByBar, triggered, championRows, championPassives = nil, {}, {}, {}, {}
local championTriggered = {}
local boneObservations = {}
local zenObservations = {}
local strategistObservations = {}
local ansuulUntil = 0
local acuityObservation
local setsLanguage
local queensLight
local twiceObserved
local arenaGear, arenaLanguage, arenaBars
function B.Invalidate()
    queensLight, twiceObserved = nil, nil
    roaringHeavyAt = nil
    ansuulUntil = 0
    champion, setsByBar, setsLanguage, boneObservations, zenObservations = nil, {}, nil, {}, {}
end
function B.ResetObservations()
    cleverObservation = nil
    roaringHeavyAt = nil
    sulxanObservation, sulxanPickup = nil, false
    queensLight, twiceObserved = nil, nil
    ansuulUntil = 0
    acuityObservation = nil
    triggered, championTriggered, boneObservations, zenObservations = {}, {}, {}, {}
    strategistObservations = {}
    B.pillagerObserved = {}
    B.roaringGroupObserved = {}
end
function B.ChampionRows() B.Champion(); return championRows end
function B.ChampionPassives() B.Champion(); return championPassives end
local function plain(text)
    return string.lower(string.gsub(text or "", "|c%x%x%x%x%x%x", "")):gsub("|r", "")
end
-- Passive CP values are read from the current bonus text. Static pool and
-- penetration bonuses are already in the live character-sheet baseline.
function B.ChampionPassiveRule(name, description)
    name, description = plain(name), plain(description)
    local rules = {
        piercing = { phrase = "offensive penetration", category = "penetration", live = true },
        ["tireless discipline"] = { phrase = "max stamina", category = "resource", live = true },
        ["eldritch insight"] = { phrase = "max magicka", category = "resource", live = true },
        ["quick recovery"] = { phrase = "healing received", category = "healingReceived", percent = true },
        preparation = { phrase = "damage taken from non-player attacks", category = "mitigation", percent = true, live = true },
        hardy = { phrase = "damage you take from martial attacks", category = "mitigation", percent = true, live = true },
        ["elemental aegis"] = { phrase = "damage you take from magical attacks", category = "mitigation", percent = true, live = true },
        ironclad = { phrase = "damage taken from direct damage attacks", category = "mitigation", percent = true, live = true },
        unassailable = { phrase = "damage taken by area of effect attacks", category = "mitigation", percent = true, live = true },
        mighty = { phrase = "weapon and spell damage to martial attacks", category = "mighty" },
        ["war mage"] = { phrase = "weapon and spell damage to magical attacks", category = "warMage" },
        ["untamed aggression"] = { phrase = "weapon and spell damage", category = "power", live = true },
    }
    local rule = rules[name]
    local raw = (rule and rule.percent and description:match("([%d%.]+)%%"))
        or description:match("([%d,]+)") or ""
    local value = tonumber((raw:gsub(",", "")))
    if not rule or not value or value <= 0 or not description:find(rule.phrase, 1, true)
        or (rule.percent and not description:find("%%")) then return nil end
    return { category = rule.category, value = rule.percent and value / 100 or value, includedInLive = rule.live == true }
end
-- Current bonus text can contain the earned total or a per-stage value.
function B.ChampionPercentRule(description, points, step, ceiling)
    local text = plain(description)
    local percent = tonumber(text:match("([%d%.]+)%%"))
    if not percent or percent <= 0 or percent > 100 then return nil end
    if text:find("per stage", 1, true) then
        if not points or not step or step <= 0 then return nil end
        local stages = math.floor(math.min(50, points) / step)
        if stages < 1 then return nil end
        percent = percent * stages
    end
    return percent <= (ceiling or 100) and percent / 100 or nil
end
function B.ChampionPowerRule(description, scope, points)
    local text = plain(description):gsub("%s+$", "")
    local value, subject = text:match("^grants%s+([%d,]+)%s+weapon and spell damage to your%s+([%a%s]+)%s+per stage[%.!]?%s*$")
    if value then
        local stages = math.floor(math.min(50, points or 0) / 10)
        value = tonumber((value:gsub(",", "")))
        if subject ~= scope or not value or value <= 0 or value > 100 or stages < 1 then return nil end
        return value * stages
    end
    value, subject = text:match("^grants%s+([%d,]+)%s+weapon and spell damage to your%s+([%a%s]+)[%.!]?%s*$")
    value = value and tonumber((value:gsub(",", "")))
    if subject ~= scope or not value or value <= 0 or value > 500 or not points or points < 10 then return nil end
    return value
end
function B.StatusChampionRule(description, scope, points)
    local text = plain(description)
    if scope ~= "martial" and scope ~= "magical" then return nil end
    if not text:find("^increases your chance to apply a " .. scope .. " status effect by") then return nil end
    local value = B.ChampionPercentRule(description, points, 10, 300)
    return value and value <= 3 and value or nil
end
function B.ForceOfNatureRule(description, points)
    local text = plain(description):gsub("%s+$", "")
    if not points or points < 50 then return nil end
    local raw = text:match("^increases your offensive penetration by%s+([%d,]+)%s+for every status effect your target has[%.!]?%s*$")
    local value = raw and tonumber((raw:gsub(",", "")))
    return value and value > 0 and value <= 2000 and value or nil
end
function B.FightingFinesseRule(description, points)
    local text = plain(description)
    if not text:find("^increases your critical damage and critical healing")
        and not text:find("^increases your critical damage and healing") then return nil end
    local value = B.ChampionPercentRule(description, points, 25)
    return value and value <= 0.2 and value or nil
end
function B.WardMasterRule(description, points)
    if not points or points < 10 then return nil end
    local text = plain(description)
    if not text:find("^reduces your damage taken by") or not text:find("while bracing and under the effects of a damage shield", 1, true) then return nil end
    local value = B.ChampionPercentRule(description, points, 10, 10)
    return value and value <= 0.10 and value or nil
end
function B.PainsRefugeRule(description, points)
    local text = plain(description):gsub("%s+$", "")
    if not points or points < 50 then return nil end
    local percent, count, cap = text:match("^reduces your damage taken by ([%d%.]+)%% for every (%d+) negative effects active on you, up to a maximum of ([%d%.]+)%%[%.!]?%s*$")
    percent, count, cap = tonumber(percent), tonumber(count), tonumber(cap)
    if percent ~= 2 or count ~= 2 or cap ~= 20 then return nil end
    return { per = percent / 100, count = count, cap = cap / 100 }
end
function B.SalveRule(description)
    local text = plain(description)
    if not text:find("remove a harmful effect", 1, true) then return nil end
    local amount = text:match("for%s+([%d,]+)%s+health")
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    amount = amount and tonumber((amount:gsub(",", "")))
    if not amount or amount <= 0 or not cooldown or cooldown < 1 then return nil end
    return { amount = amount, cooldown = cooldown }
end
function B.Champion()
    if champion then return champion end
    champion = {}
    championRows, championPassives = {}, {}
    if not GetAssignableChampionBarStartAndEndSlots or not HOTBAR_CATEGORY_CHAMPION
        or not GetChampionSkillCurrentBonusText then return champion end
    local names = { masteratarms = "direct", thaumaturge = "periodic", deadlyaim = "single", bitingaura = "area",
        weaponsexpert = "weaponAttacks",
        focusedmending = "healingSingle", swiftrenewal = "healingPeriodic", soothingtide = "healingArea" }
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first or 1, last or 0 do
        local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
        if id and id > 0 then
            local name = string.gsub(plain(GetChampionSkillName(id)), "%W", "")
            local category = names[name]
            local modeled
            if category then
                local points = GetNumPointsSpentOnChampionSkill(id) or 0
                local description = plain(GetChampionSkillCurrentBonusText(id, 0))
                local step = (category == "direct" or category == "periodic" or category == "single" or category == "area") and 25 or 10
                local percent = B.ChampionPercentRule(description, points, step)
                if percent then champion[category] = percent; modeled = category end
            end
            local points = GetNumPointsSpentOnChampionSkill(id) or 0
            local description = GetChampionSkillCurrentBonusText(id, 0) or ""
            local row = { id = id, name = GetChampionSkillName(id), points = points, description = description }
            championRows[#championRows + 1] = row
            if name == "wrathfulstrikes" or name == "rejuvenator" then
                local scope = name == "wrathfulstrikes" and "damaging abilities" or "healing abilities"
                local value = B.ChampionPowerRule(description, scope, points)
                if value then
                    champion[name == "wrathfulstrikes" and "wrathful" or "rejuvenator"] = value
                    modeled = scope .. " power"
                end
            end
            if name == "blessed" then
                local text = plain(description)
                local value = text:find("^increases your healing done by") and B.ChampionPercentRule(description, points, 10)
                if value then champion.blessed, modeled = value, "healing done" end
            end
            if name == "bastion" then
                local text = plain(description)
                local value = text:find("^increases the effectiveness of your damage shields and damage against shielded enemies by")
                    and B.ChampionPercentRule(description, points, 10, 15)
                if value and value <= 0.15 then
                    champion.bastion, modeled = value, "damage shield strength and shielded-target estimate"
                end
            end
            if name == "battlemastery" or name == "flawlessritual" then
                local scope = name == "battlemastery" and "martial" or "magical"
                local value = B.StatusChampionRule(description, scope, points)
                if value then
                    champion[name == "battlemastery" and "battleMastery" or "flawlessRitual"] = value
                    modeled = scope .. " status chance"
                end
            end
            if name == "forceofnature" then
                champion.forceOfNature = B.ForceOfNatureRule(description, points)
                if champion.forceOfNature then modeled = "status-dependent penetration" end
            end
            if name == "fightingfinesse" then
                champion.finesse = B.FightingFinesseRule(description, points)
                if champion.finesse then modeled = "critical damage and healing" end
            end
            if name == "exploiter" then
                local pct = B.ChampionPercentRule(description, points, 10)
                if pct and plain(description):find("off balance", 1, true) then champion.exploiter = pct; modeled = "exploiter" end
            end
            if name == "reavingblows" then
                local pct = B.ChampionPercentRule(description, points, 10)
                if pct and plain(description):find("direct damage", 1, true)
                    and plain(description):find("of the damage done", 1, true) then
                    champion.reavingBlows, modeled = pct, "direct healing proc"
                end
            end
            if name == "wardmaster" then
                champion.wardMaster = B.WardMasterRule(description, points)
                if champion.wardMaster then modeled = "bracing shield mitigation" end
            end
            if name == "painsrefuge" then
                champion.painsRefuge = B.PainsRefugeRule(description, points)
                if champion.painsRefuge then modeled = "negative-effect mitigation" end
            end
            if name == "salveofrenewal" then
                champion.salve = B.SalveRule(description)
                if champion.salve then modeled = "cleanse healing proc" end
            end
            row.modeled = modeled
        end
    end
    if GetNumChampionDisciplines and GetNumChampionDisciplineSkills and GetChampionSkillId
        and GetChampionSkillType and CHAMPION_SKILL_TYPE_NORMAL then
        for discipline = 1, GetNumChampionDisciplines() do
            for index = 1, GetNumChampionDisciplineSkills(discipline) do
                local id = GetChampionSkillId(discipline, index)
                if id and id > 0 and GetChampionSkillType(id) == CHAMPION_SKILL_TYPE_NORMAL then
                    local points = GetNumPointsSpentOnChampionSkill(id) or 0
                    if points > 0 then
                        local name, description = GetChampionSkillName(id), GetChampionSkillCurrentBonusText(id, 0) or ""
                        local rule = B.ChampionPassiveRule(name, description)
                        championPassives[#championPassives + 1] = { id = id, name = name, points = points,
                            description = description, modeled = rule and rule.category, rule = rule }
                        if rule and rule.category == "healingReceived" then champion.healingReceived = rule.value end
                        if rule and (rule.category == "mighty" or rule.category == "warMage") then
                            if points >= 30 and rule.value <= 500 then champion[rule.category] = rule.value
                            else championPassives[#championPassives].modeled = nil end
                        end
                    end
                end
            end
        end
    end
    return champion
end
-- Ability models opt in to Champion bonuses after identifying their source.
-- Conditional power is absent from the general character-sheet baseline.
-- Proc, status and weapon-attack treatment is left to their dedicated models.
function B.MarkAbilityChampion(component, depth)
    if type(component) ~= "table" or (depth or 0) > 4 or component.isProc or component.statusEffect then return end
    local kind = component.kind
    if kind == "direct" or kind == "dot" or kind == "channel" or kind == "heal" or kind == "hot" or kind == "summon" then
        component.applyChampion = true
    end
    for _, child in ipairs(component.onHitGrants or {}) do B.MarkAbilityChampion(child, (depth or 0) + 1) end
    if component.onHitFury then B.MarkAbilityChampion(component.onHitFury.explosion, (depth or 0) + 1) end
    if component.endHeal then B.MarkAbilityChampion(component.endHeal, (depth or 0) + 1) end
end
function B.ChampionPower(component, stats)
    if not component.applyChampion or component.isProc or component.statusEffect
        or component.lightAttack or component.heavyAttack or component.powerScaling == false
        or not (component.barScaling or component.scaling) then return 0 end
    local cp = stats.champion or {}
    if component.kind == "heal" or component.kind == "hot" then return cp.rejuvenator or 0 end
    if component.kind ~= "direct" and component.kind ~= "dot" and component.kind ~= "channel" and component.kind ~= "summon" then return 0 end
    local typePower = (component.damageType == "physical" or component.damageType == "poison"
        or component.damageType == "disease" or component.damageType == "bleed") and (cp.mighty or 0)
        or (component.damageType == "magic" or component.damageType == "fire" or component.damageType == "cold"
        or component.damageType == "shock") and (cp.warMage or 0) or 0
    return (cp.wrathful or 0) + typePower
end
function B.ChampionBonus(component, stats, target)
    local cp = stats.champion or {}
    local healing = component.kind == "heal" or component.kind == "hot"
    local conditional = not healing and component.applyConditionalChampion and target and target.offBalance and (cp.exploiter or 0) or 0
    if not healing and component.kind ~= "shield" and target then
        conditional = conditional + (cp.bastion or 0) * math.max(0, math.min(0.5, target.bastionShieldChance or 0))
    end
    -- Observed weapon attacks are normalized using the same bonus applied in simulation.
    if component.applyWeaponChampion and (component.lightAttack or component.heavyAttack) then
        return (cp.weaponAttacks or 0) + conditional
    end
    local healingDone = healing and (cp.blessed or 0) or 0
    if not component.applyChampion then return conditional + healingDone end
    -- Channel classification varies by ability. Leave unknown channels unclassified.
    local class = component.damageClass
    if not class and not component.channelHit and component.kind ~= "channel" then
        class = (component.kind == "dot" or component.kind == "hot") and "periodic" or "direct"
    end
    if healing then
        local bonus = class and (cp[class == "periodic" and "healingPeriodic" or "healingDirect"] or 0) or 0
        if component.targetMode == "area" then bonus = bonus + (cp.healingArea or 0) end
        if component.targetMode == "single" then bonus = bonus + (cp.healingSingle or 0) end
        return bonus + conditional + healingDone
    end
    local bonus = (class and cp[class]) or 0
    if component.targetMode == "single" or component.targetMode == "area" then bonus = bonus + (cp[component.targetMode] or 0) end
    return bonus + conditional
end
-- A shielded damage event proves absorption at that instant, but exposes
-- neither remaining capacity nor duration. Keep a short, decaying estimate.
function B.ObserveTargetShield(observation, targetId, event, now)
    if not targetId or targetId <= 0 or not now or now < 0 then return observation end
    if event == "shielded" then return { targetId = targetId, time = now } end
    if event == "health" and observation and observation.targetId == targetId
        and now > observation.time + 0.05 then return nil end
    return observation
end
function B.TargetShieldEvidence(observation, targetId, now)
    if not observation or observation.targetId ~= targetId or not now or now < observation.time then return 0 end
    return math.max(0, math.min(1, 1 - (now - observation.time)))
end
function B.TargetShieldChance(evidenceFor, elapsed)
    return 0.5 * math.max(0, math.min(1, (evidenceFor or 0) - math.max(0, elapsed or 0)))
end
function B.Pillar(description)
    local text = plain(description)
    if not string.find(text, "when you deal damage", 1, true)
        or not string.find(text, "fissure", 1, true) or not string.find(text, "bleed", 1, true) then return nil end
    local hits = CombatCueDefinitions.Hits(description)
    local delay = tonumber(string.match(text, "after%s+([%d%.]+)%s+seconds?"))
    local duration = tonumber(string.match(text, "damage over%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(string.match(text, "once every%s+([%d%.]+)%s+seconds"))
    if not hits or #hits ~= 2 or hits[1].damageType ~= "bleed" or hits[2].damageType ~= "bleed"
        or not delay or not duration or not cooldown or delay < 0.1 or delay > 10
        or duration < 2 or duration > 30 or cooldown < 1 or cooldown > 60 then return nil end
    -- The tooltip gives total bleed damage. Two-second ticks are an estimate.
    return { key = "set:pillar", name = "pillar of nirn", cooldown = cooldown, delay = delay, effects = {
        { kind = "direct", amount = hits[1].amount, damageType = hits[1].damageType, delay = delay,
            targetMode = "area", weaponPowerScaling = true, isProc = true, procSource = "set" },
        { kind = "dot", key = "set:pillar:bleed", amount = hits[2].amount / math.floor(duration / 2),
          damageType = hits[2].damageType, duration = duration, interval = 2, delay = delay,
          targetMode = "area", weaponPowerScaling = true, isProc = true, procSource = "set" },
    } }
end
-- Accept only a complete, unconditional single-target proc sentence.
-- Unknown clauses, geometry, chance and resource conditions require a dedicated model.
function B.TooltipProc(description)
    local text = plain(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    text = text:gsub(" damage to your target%.", " damage.")
    local condition, amount, damage, cooldown = text:match(
        "^when you deal (.-), you deal an additional%s+([%d,]+)%s+(%a+)%s+damage%.%s*this effect can occur once every%s+([%d%.]+)%s+seconds and scales off the higher of your weapon or spell damage%.?$")
    cooldown = tonumber(cooldown)
    amount = amount and tonumber((amount:gsub(",", "")))
    local hits = CombatCueDefinitions.Hits(description)
    if not condition or not amount or amount <= 0 or not cooldown or cooldown < 0.5 or cooldown > 60
        or not hits or #hits ~= 1 or hits[1].amount ~= amount then return nil end
    local trigger = { event = "damage" }
    if condition == "damage with a light or heavy attack" then trigger.weaponAttack = true
    elseif condition == "direct damage" then trigger.damageClass = "direct"
    else
        local types = { ["flame damage"] = "fire", ["frost damage"] = "cold", ["shock damage"] = "shock",
            ["poison damage"] = "poison", ["disease damage"] = "disease", ["magic damage"] = "magic",
            ["physical damage"] = "physical", ["bleed damage"] = "bleed" }
        trigger.damageType = types[condition]
        if not trigger.damageType then return nil end
    end
    if not hits[1].damageType then return nil end
    return { cooldown = cooldown, trigger = trigger, effects = {
        { kind = "direct", amount = amount, damageType = hits[1].damageType, targetMode = "single",
            weaponPowerScaling = true, isProc = true, canCrit = false, procSource = "set" } } }
end
function B.WayOfFire(description)
    local text = plain(description)
    if not text:find("when you deal damage with a light or heavy attack", 1, true)
        or not text:find("deal an additional", 1, true) then return nil end
    local hits = CombatCueDefinitions.Hits(description)
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not hits or #hits ~= 1 or hits[1].damageType ~= "fire"
        or not cooldown or cooldown < 0.5 or cooldown > 60 then return nil end
    return { key = "set:way-of-fire", name = "way of fire", cooldown = cooldown,
        trigger = { event = "damage", weaponAttack = true }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "fire",
                targetMode = "single", isProc = true, weaponPowerScaling = true, procSource = "set" },
        } }
end
function B.Whorl(description)
    local text = plain(description)
    if not text:find("when you deal damage with a light attack", 1, true)
        or not text:find("whirlpool", 1, true) then return nil end
    local hits = CombatCueDefinitions.Hits(description)
    local dot = tonumber(text:match("damage over%s+([%d%.]+)%s+seconds"))
    local pool = tonumber(text:match("whirlpool.-for%s+([%d%.]+)%s+seconds"))
    local interval = tonumber(text:match("damage every%s+([%d%.]+)%s+second"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not hits or #hits ~= 2 or hits[1].damageType ~= "cold" or hits[2].damageType ~= "cold"
        or not dot or dot < 2 or dot > 30 or not pool or pool < 1 or pool > 30
        or not interval or interval < 0.1 or interval > pool or not cooldown or cooldown < dot + pool or cooldown > 60 then return nil end
    return { key = "set:whorl", name = "whorl of the depths", cooldown = cooldown, observeDamageDelay = 2,
        trigger = { lightAttack = true }, effects = {
            { kind = "dot", key = "set:whorl:target", amount = hits[1].amount / math.floor(dot / 2),
                damageType = "cold", duration = dot, interval = 2, targetMode = "single",
                isProc = true, weaponPowerScaling = true, procSource = "set" },
            { kind = "dot", key = "set:whorl:pool", amount = hits[2].amount,
                damageType = "cold", duration = pool, interval = interval, delay = dot, targetMode = "area",
                isProc = true, weaponPowerScaling = true, procSource = "set" },
        } }
end
local martial = { physical = true, poison = true, disease = true, bleed = true }
function B.VipersSting(description)
    local text = plain(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local amount, duration, cooldown = text:match("^when you deal damage with a martial melee attack, you deal an additional ([%d,]+) poison damage over ([%d%.]+) seconds%.%s*this effect can occur once every ([%d%.]+) seconds and scales off the higher of your weapon or spell damage%.?$")
    amount, duration, cooldown = tonumber(((amount or ""):gsub(",", ""))), tonumber(duration), tonumber(cooldown)
    if not amount or amount <= 0 or duration ~= 4 or cooldown ~= 4 then return nil end
    return { key = "set:vipers-sting", name = "viper's sting", cooldown = cooldown, observeDamageDelay = 1,
        trigger = { event = "damage", martialMelee = true }, effects = {
            { kind = "dot", key = "set:vipers-sting:poison", amount = amount / 4,
                damageType = "poison", duration = duration, interval = 1, targetMode = "single",
                isProc = true, weaponPowerScaling = true, procSource = "set" },
        } }
end
function B.MartialMelee(damageType, range)
    return martial[damageType] == true and type(range) == "number" and range > 0 and range <= 700
end
function B.MeleeWeapon(bar)
    local melee = {}
    for _, name in ipairs({ "WEAPONTYPE_AXE", "WEAPONTYPE_HAMMER", "WEAPONTYPE_SWORD", "WEAPONTYPE_DAGGER",
        "WEAPONTYPE_TWO_HANDED_AXE", "WEAPONTYPE_TWO_HANDED_HAMMER", "WEAPONTYPE_TWO_HANDED_SWORD" }) do
        local value = _G[name]
        if value then melee[value] = true end
    end
    local gear = CombatCueEquipment.Bar(bar)
    for _, item in ipairs(gear and gear.items or {}) do
        if (item.slotName == "MAIN_HAND" or item.slotName == "BACKUP_MAIN") and melee[item.weaponType] then return true end
    end
    return false
end
function B.FrostWeapon(bar)
    if not WEAPONTYPE_FROST_STAFF then return false end
    local gear = CombatCueEquipment.Bar(bar)
    for _, item in ipairs(gear and gear.items or {}) do
        if (item.slotName == "MAIN_HAND" or item.slotName == "BACKUP_MAIN")
            and item.weaponType == WEAPONTYPE_FROST_STAFF then return true end
    end
    return false
end
function B.OverwhelmingSurge(description)
    local text = plain(description)
    local duration = tonumber(text:match("every 1 second for%s+([%d%.]+)%s+seconds"))
    local fraction = tonumber(text:match("([%d%.]+)%% of the damage you deal this way is restored"))
    local cooldown = tonumber(text:match("occur%s+every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if not text:find("when you deal damage with a class ability", 1, true)
        or not text:find("within 8 meters of you", 1, true) or not text:find("as magicka", 1, true)
        or not duration or duration < 1 or duration > 12 or duration % 1 ~= 0
        or not fraction or fraction <= 0 or fraction > 100 or not cooldown or cooldown < duration or cooldown > 60
        or not hits or #hits ~= 1 or hits[1].damageType ~= "shock" or hits[1].amount <= 0 then return nil end
    return { key = "set:overwhelming-surge", name = "overwhelming surge", cooldown = cooldown,
        trigger = { event = "damage", classAbility = true }, effects = {
            { kind = "dot", key = "set:overwhelming-surge:aura", amount = hits[1].amount, damageType = "shock",
                duration = duration, interval = 1, targetMode = "area", isProc = true, weaponPowerScaling = true,
                procSource = "set", damageReturn = { pool = "magicka", fraction = fraction / 100 } },
        } }
end
function B.AegisCaller(description)
    local text = plain(description)
    if not text:find("critical damage with a martial melee attack", 1, true)
        or not text:find("considered pet damage", 1, true) then return nil end
    local duration = tonumber(text:match("lesser aegis for%s+([%d%.]+)%s+seconds"))
    local delay = tonumber(text:match("after%s+([%d%.]+)%s+seconds"))
    local interval = tonumber(text:match("damage every%s+([%d%.]+)%s+second"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if not duration or duration > 30 or not delay or delay < 0.1 or not interval or interval < 0.1
        or duration < delay + interval or not cooldown or cooldown < duration or cooldown > 60
        or not hits or #hits ~= 1 or hits[1].damageType ~= "bleed" then return nil end
    -- The first estimated tick occurs after the wind-up.
    return { key = "set:aegis-caller", name = "aegis caller", observeName = "lesser aegis",
        observeDamageDelay = delay, cooldown = cooldown,
        trigger = { critical = true, martialMelee = true }, effects = {
            { kind = "dot", key = "set:aegis-caller:spin", amount = hits[1].amount, damageType = "bleed",
                delay = math.max(0, delay - interval), duration = duration - delay + interval,
                interval = interval, targetMode = "area", pet = true, isProc = true,
                weaponPowerScaling = true, procSource = "set" } } }
end
local oakensoulNames = {
    "minor berserk", "minor courage", "major brutality", "major savagery", "minor force",
    "minor protection", "major resolve", "minor mending", "minor fortitude", "minor intellect",
    "minor endurance", "minor heroism", "minor slayer", "minor aegis", "empower",
}
function B.OakensoulRule(description)
    local text = plain(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local list = text:match("^while equipped, you are unable to swap between your primary and backup weapon sets and gain (.+)%.%s*$")
    if not list then return nil end
    local expected, seen, count = {}, {}, 0
    for _, name in ipairs(oakensoulNames) do expected[name] = true end
    list = list:gsub(" and ", ", ")
    for name in list:gmatch("[^,]+") do
        name = name:gsub("^%s+", ""):gsub("%s+$", "")
        if not expected[name] or seen[name] then return nil end
        seen[name], count = true, count + 1
    end
    if count ~= #oakensoulNames then return nil end
    return oakensoulNames
end
function B.OakensoulActive(gear, bar, english)
    if not english then return nil end
    for _, set in pairs(gear and gear.bars and gear.bars[bar] and gear.bars[bar].sets or {}) do
        if not set.suppressed and plain(set.name) == "oakensoul ring" then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 1 then return B.OakensoulRule(bonus.description) end
            end
        end
    end
end
-- These permanent bonuses are reconstructed from the equipped set tooltip.
-- The live sheet already includes its static stat and recovery bonuses.
-- Permanent set buffs follow the equipped bar and share the named-buff
-- stacking rules with skill and group sources.
function B.ApplyPermanentSets(snapshot, gear, english, active)
    local current, buffs = {}, {}
    if not english then return current end
    for bar, data in pairs(gear and gear.bars or {}) do
        for _, set in pairs(data.sets or {}) do
            if not set.suppressed then
                for _, bonus in pairs(set.bonuses or {}) do
                    local rule = bonus.active and CombatCueBuild.PermanentSetRule(bonus.description)
                    if rule then
                        local effect = buffs[rule.name]
                        if not effect then
                            effect = CombatCueEffects.NamedBuff(rule.name, 120)
                            effect.expires, effect.slotted, effect.activeBars = 1000000, true, {}
                            buffs[rule.name] = effect
                        end
                        effect.activeBars[bar] = true
                        if bar == active then current[rule.name] = true end
                    end
                end
            end
        end
    end
    snapshot.effects = snapshot.effects or {}
    for name, effect in pairs(buffs) do snapshot.effects["set:permanent:" .. name] = effect end
    return current
end
function B.ApplyOakensoul(snapshot, names)
    if not names then return end
    snapshot.effects = snapshot.effects or {}
    for _, name in ipairs(names) do
        local buff = CombatCueEffects.NamedBuff(name, 120)
        local key = buff and buff.key or (name:gsub(" ", "-"))
        local effect = snapshot.effects[key] or {}
        if buff then
            for field, value in pairs(buff) do
                if field ~= "kind" and field ~= "duration" and field ~= "key" then effect[field] = value end
            end
        end
        effect.expires, effect.trackName, effect.namedBuff = 120, name, true
        snapshot.effects[key] = effect
        if name == "minor heroism" then
            local hero = CombatCueDefinitions.Heroism(name, 120)
            local active = snapshot.effects[hero.key]
            if active then
                active.expires = 120
                active.trackName, active.namedBuff = name, true
            else
                snapshot.effects[hero.key] = { expires = 120, nextTick = hero.interval, interval = hero.interval,
                    component = hero, multiplier = 1, trackName = name, namedBuff = true }
            end
        end
    end
end
-- The live sheet already includes any visible Sentinel's Eye stacks.
-- Remove that baseline once before projecting stacks on either bar.
function B.ConfigureHighland(snapshot, observed)
    local active = snapshot.stats and (snapshot.stats.conditionalSets or {}).highland
    local any = active ~= nil
    for _, stats in pairs(snapshot.statsByBar or {}) do
        any = any or (stats.conditionalSets or {}).highland ~= nil
    end
    if not any then return end
    local count = active and snapshot.inCombat and observed and
        math.min(active.cap, math.max(0, math.floor(observed.stacks or 1))) or 0
    snapshot.highland = { stacks = count }
    local seen = {}
    local function normalize(stats)
        if not stats or seen[stats] then return end
        seen[stats] = true
        stats.baselineCritChanceBonus = (stats.baselineCritChanceBonus or 0)
            + count * (active and active.rating or 0) * (stats.critRatingScale or 0)
    end
    normalize(snapshot.stats)
    for _, stats in pairs(snapshot.statsByBar or {}) do normalize(stats) end
end
function B.SyncHighland(state)
    local h = state.highland
    if not h then return end
    local rule = state.stats and (state.stats.conditionalSets or {}).highland
    local key = "set:highland-sentinel:eye"
    if not rule or not state.inCombat then
        h.stacks, h.nextTick = 0, nil
        state.effects[key] = nil
        return
    end
    h.nextTick = h.nextTick or (state.t + 1)
    if h.stacks > 0 then
        state.effects[key] = { expires = state.horizon + 1, critChanceBonus =
            h.stacks * rule.rating * (state.stats.critRatingScale or 0) }
    else state.effects[key] = nil end
end
function B.TickHighland(state)
    local h = state.highland
    if not h or not h.nextTick or h.nextTick > state.t + 0.000001 then return end
    local rule = state.stats and (state.stats.conditionalSets or {}).highland
    if not rule or not state.inCombat then B.SyncHighland(state); return end
    if h.nextTick <= math.max(state.moveUntil or 0, h.movingUntil or 0) then h.stacks = math.max(0, h.stacks - 1)
    else h.stacks = math.min(rule.cap, h.stacks + 1) end
    h.nextTick = h.nextTick + 1
    B.SyncHighland(state)
end
function B.ConfigureOakfather(snapshot, names)
    for _, stats in pairs(snapshot.statsByBar or {}) do
        if stats.conditionalSets and stats.conditionalSets.oakfather then
            CombatCueEffects.ObserveTargetBuffTiers(snapshot.effects, names)
            return
        end
    end
end
function B.ConfigureMora(snapshot, names)
    local active = snapshot.stats and snapshot.stats.conditionalSets and snapshot.stats.conditionalSets.moraScribe
    local any = active ~= nil
    for _, stats in pairs(snapshot.statsByBar or {}) do
        any = any or (stats.conditionalSets and stats.conditionalSets.moraScribe ~= nil)
    end
    if not any then return end
    -- Update 51 explicitly excludes this conditional bonus from the character
    -- sheet. Apply it only during combat calculations on the equipped bar.
    CombatCueEffects.ObserveBuffTiers(snapshot.effects, names)
end
function B.MoragTong(description)
    local text = plain(description)
    local percent, duration = text:match("^when you deal direct damage, you cause the enemy to take%s+([%d%.]+)%% more damage from poison and disease attacks for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    percent, duration = tonumber(percent), tonumber(duration)
    if not percent or percent <= 0 or percent > 100 or not duration or duration <= 0 or duration > 30 then return nil end
    return { key = "set:morag-tong", name = "the morag tong", cooldown = 0,
        moragRule = { bonus = percent / 100, duration = duration }, trigger = { damageClass = "direct" },
        effects = { { kind = "debuff", key = "set:morag-tong:debuff", trackName = "the morag tong",
            duration = duration, target = true, damageTakenByType = { poison = percent / 100, disease = percent / 100 } } } }
end
-- A visible target debuff may have been applied by another group member.
-- Restore it only when the equipped tooltip supplies a recognized rule.
function B.RestoreMoragTong(state, names)
    local proc = state.procs and state.procs["set:morag-tong"]
    local visible = names and (names["the morag tong"] or names["morag tong"])
    if not proc or not proc.moragRule or not visible or not visible.debuff or not visible.remaining
        or visible.remaining <= 0 then return end
    local effect = CombatCueState.Copy(proc.effects[1])
    effect.expires = math.min(proc.moragRule.duration, visible.remaining)
    state.effects[effect.key] = effect
end
function B.Ansuul(description)
    local rule = CombatCueBuild.AnsuulRule(description)
    if not rule then return nil end
    return { key = "set:ansuul", name = "ansuul's torment", cooldown = 0, ansuulRule = rule,
        trigger = { event = "interrupt" }, effects = {
            { kind = "buff", key = "set:ansuul:interrupt", duration = rule.duration, monsterDamageBonus = rule.extra } } }
end
-- Interrupts are observed from the player combat event. Enemy cast state is
-- unavailable, so future interrupts are never assumed by the search.
function B.ObserveAnsuulInterrupt(bar, english, now, inCombat)
    if not inCombat then return false end
    local proc = B.Sets(bar, english)["set:ansuul"]
    if not proc or not proc.ansuulRule then return false end
    ansuulUntil = now + proc.ansuulRule.duration
    return true
end
function B.RestoreAnsuul(state, now)
    local proc = state.procs and state.procs["set:ansuul"]
    if not proc or not proc.ansuulRule or ansuulUntil <= now then return end
    state.effects["set:ansuul:interrupt"] = { expires = ansuulUntil - now, activeBars = proc.activeBars,
        monsterDamageBonus = proc.ansuulRule.extra }
end
function B.SpellPowerCure(description)
    local text = plain(description)
    local duration, listed = text:match("^when you overheal yourself or an ally, you give the target major courage for%s+([%d%.]+) seconds which increases their weapon and spell damage by%s+([%d,]+)[%.!]?%s*$")
    -- Major Courage uses the shared named-buff definition and never stacks.
    duration, listed = tonumber(duration), listed and tonumber((listed:gsub(",", "")))
    if not duration or duration <= 0 or duration > 30 or listed ~= 430 then return nil end
    local buff = CombatCueEffects.NamedBuff("major courage", duration)
    return { key = "set:spell-power-cure", name = "spell power cure", cooldown = 0,
        trigger = { event = "overheal" }, effects = { buff } }
end
function B.MonsterWeaponSet(description, name)
    local text = plain(description)
    local amount, duration, cooldown
    if name == "storm master" then
        amount, duration, cooldown = text:match("^when you deal critical damage with a fully%-charged heavy attack, your light and heavy attacks deal an additional%s+([%d,]+) damage to monsters for%s+([%d%.]+) seconds[%.!]%s*this effect can occur once every%s+([%d%.]+) seconds[%.!]?%s*$")
    elseif name == "noble duelist's silks" then
        amount, duration, cooldown = text:match("^when you deal damage with a light or heavy attack in melee range, you increase the damage of your light and heavy attacks against monsters by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]%s*this effect can occur once every%s+([%d%.]+) seconds[%.!]?%s*$")
    end
    amount, duration, cooldown = amount and tonumber((amount:gsub(",", ""))), tonumber(duration), tonumber(cooldown)
    if not amount or amount <= 0 or amount > 5000 or not duration or duration <= 0 or duration > 30
        or not cooldown or cooldown < 1 or cooldown > duration then return nil end
    local key = "set:" .. name:gsub("'", ""):gsub(" ", "-")
    return { key = key, name = name, cooldown = cooldown, effects = {}, trigger = { event = "monster-weapon-set" },
        monsterWeaponRule = { amount = amount, duration = duration } }
end
function B.RestoreMonsterWeapon(state, name, observed)
    local key = "set:" .. name:gsub("'", ""):gsub(" ", "-")
    local proc = state.procs and state.procs[key]
    local rule = proc and proc.monsterWeaponRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    local remaining = math.min(rule.duration, observed.remaining)
    state.effects[key .. ":weapon"] = { expires = remaining, monsterWeaponFlatBonus = rule.amount }
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[key] = math.max(0, proc.cooldown - (rule.duration - remaining))
    return true
end
function B.ProjectMonsterWeapon(state, component, landing, critical)
    if component.isProc or not (component.lightAttack or component.heavyAttack) then return end
    for _, key in ipairs({ "set:storm-master", "set:noble-duelists-silks" }) do
        local proc = state.procs and state.procs[key]
        local rule = proc and proc.monsterWeaponRule
        local eligible = key == "set:storm-master" and component.fullyChargedHeavy
            or key == "set:noble-duelists-silks" and state.assumeWeaponMelee
        if rule and eligible and proc.activeBars and proc.activeBars[state.bar]
            and state.t >= (state.procCooldowns[key] or 0) then
            local chance = math.max(0, math.min(1, landing * (key == "set:storm-master" and critical or 1)))
            local success
            if state.randomState then success = CombatCueProbability.Roll(state.randomState, chance)
            else
                local cumulative = 1 - (1 - (state.procProbability[key] or 0)) * (1 - chance)
                state.procProbability[key] = cumulative
                success = cumulative >= (state.procConfidence or 0.8)
            end
            if success then
                state.procProbability[key] = 0
                state.procCooldowns[key] = state.t + proc.cooldown
                state.effects[key .. ":weapon"] = { expires = state.t + rule.duration, monsterWeaponFlatBonus = rule.amount, projected = true }
            end
        end
    end
end
function B.Infallible(description)
    local text = plain(description)
    local crit, damage, duration, percent = text:match("^adds%s+([%d,]+)%s+critical chance,%s*your heavy attacks deal an additional%s+([%d,]+)%s+damage to monsters[%.!]%s*enemies you damage with fully%-charged heavy attacks are afflicted with minor vulnerability for%s+([%d%.]+)%s+seconds, increasing their damage taken by%s+([%d%.]+)%%[%.!]?%s*$")
    crit, damage, duration, percent = crit and tonumber((crit:gsub(",", ""))), damage and tonumber((damage:gsub(",", ""))), tonumber(duration), tonumber(percent)
    if crit ~= 657 or damage ~= 900 or duration ~= 10 or percent ~= 5 then return nil end
    return { key = "set:infallible-mage", name = "infallible mage", cooldown = 0, effects = {},
        trigger = { event = "infallible-heavy" }, infallibleRule = { damage = damage, duration = duration },
        staticCritical = crit }
end
function B.RestoreInfallible(state)
    local proc = state.procs and state.procs["set:infallible-mage"]
    if not proc or not proc.infallibleRule then return false end
    state.effects[proc.key .. ":heavy"] = { expires = 1000000, slotted = true, activeBars = proc.activeBars,
        heavyMonsterFlatBonus = proc.infallibleRule.damage }
    return true
end
function B.InfallibleDebuff(state, component)
    local proc = state.procs and state.procs["set:infallible-mage"]
    if not proc or not proc.infallibleRule or not proc.activeBars or not proc.activeBars[state.bar]
        or not component.fullyChargedHeavy or component.isProc then return nil end
    local debuff = CombatCueEffects.NamedDebuff("minor vulnerability", proc.infallibleRule.duration)
    debuff.key, debuff.namedBuff = "set:infallible-mage:vulnerability", true
    return debuff
end
function B.TwiceFanged(description)
    local text = plain(description)
    local static, rest = text:match("^adds%s+([%d,]+)%s+offensive penetration[%,%.!]%s*(when .+)$")
    if rest then text = rest end
    local amount, duration, cap, cooldown = text:match("^when you deal damage, your offensive penetration is increased by%s+([%d,]+) for%s+([%d%.]+) seconds, stacking up to%s+(%d+) times[%.!]%s*this effect can occur once every%s+([%d%.]+) seconds[%.!]?%s*$")
    if not amount then
        amount, duration, cap = text:match("^when you deal damage, your offensive penetration is increased by%s+([%d,]+) for%s+([%d%.]+) seconds, stacking up to%s+(%d+) times[%.!]%s*this effect can occur once every half second[%.!]?%s*$")
        if amount then cooldown = 0.5 end
    end
    amount, duration, cap, cooldown = amount and tonumber((amount:gsub(",", ""))), tonumber(duration), tonumber(cap), tonumber(cooldown)
    static = static and tonumber((static:gsub(",", "")))
    if amount ~= 660 or duration ~= 5 or cap ~= 5 or cooldown ~= 0.5 or (static and static ~= 2305) then return nil end
    return { key = "set:twice-fanged-serpent", name = "twice-fanged serpent", cooldown = cooldown, effects = {},
        trigger = { event = "twice-fanged-damage" }, twiceRule = { amount = amount, duration = duration, cap = cap },
        staticPenetration = static }
end
function B.ObserveTwiceFanged(bar, english, now)
    local proc = B.Sets(bar, english)["set:twice-fanged-serpent"]
    if not proc or not CombatCueState.Finite(now) then return end
    local rule = proc.twiceRule
    if twiceObserved and now < twiceObserved.ready then return end
    local count = twiceObserved and twiceObserved.expires > now and twiceObserved.count or 0
    twiceObserved = { count = math.min(rule.cap, count + 1), expires = now + rule.duration, ready = now + proc.cooldown }
end
function B.RestoreTwiceFanged(state, now)
    local proc = state.procs and state.procs["set:twice-fanged-serpent"]
    if not proc or not twiceObserved or now >= twiceObserved.expires then return nil end
    local remaining = twiceObserved.expires - now
    state.stacks = state.stacks or {}
    state.stacks[proc.key] = { count = twiceObserved.count, expires = remaining }
    state.effects[proc.key .. ":penetration"] = { expires = remaining, penetrationBonus = twiceObserved.count * proc.twiceRule.amount }
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[proc.key] = math.max(0, twiceObserved.ready - now)
    return twiceObserved.count * proc.twiceRule.amount
end
function B.ProjectTwiceFanged(state, component, chance)
    local proc = state.procs and state.procs["set:twice-fanged-serpent"]
    local rule = proc and proc.twiceRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or component.isProc or component.pet or chance <= 0
        or state.t < (state.procCooldowns[proc.key] or 0) then return end
    CombatCueMechanics.GenerateChance(state.stacks, proc.key, math.min(1, chance), rule.cap, state.t, state.procConfidence or 0.8)
    local stack = state.stacks[proc.key]
    stack.expires = state.t + rule.duration
    state.procCooldowns[proc.key] = state.t + proc.cooldown
    state.effects[proc.key .. ":penetration"] = { expires = stack.expires, penetrationBonus = stack.count * rule.amount, projected = true }
end
function B.Queens(description)
    local text = plain(description)
    local window, discount, empower = text:match("^when you use a light attack you reduce the health, magicka, or stamina cost of your next active ability cast within%s+([%d%.]+) seconds by%s+([%d%.]+)%%[%.!]%s*when you use a fully%-charged heavy attack you gain empower for%s+([%d%.]+) seconds, increasing the damage of your heavy attacks against monsters by 150%%[%.!]%s*each of these effects can occur once every second[%.!]?%s*$")
    window, discount, empower = tonumber(window), tonumber(discount), tonumber(empower)
    if window ~= 2 or discount ~= 10 or empower ~= 3 then return nil end
    return { key = "set:queens-elegance", name = "queen's elegance", cooldown = 1,
        trigger = { event = "damage", lightAttack = true }, effects = {
            { kind = "buff", key = "set:queens-elegance:discount", duration = window,
                costReduction = discount / 100, consumeOnNonUltimate = true } } }
end
function B.QueensHeavy(state, component)
    local proc = state.procs and state.procs["set:queens-elegance"]
    local key = "set:queens-elegance:heavy"
    if not proc or not proc.activeBars or not proc.activeBars[state.bar] or not component.fullyChargedHeavy
        or component.isProc or state.t < (state.procCooldowns[key] or 0) then return nil end
    state.procCooldowns[key] = state.t + 1
    return CombatCueEffects.NamedBuff("empower", 3)
end
function B.ObserveQueensLight(bar, english, now)
    local proc = B.Sets(bar, english)["set:queens-elegance"]
    if not proc or not CombatCueState.Finite(now) then return end
    if not queensLight or now - queensLight >= 0.9 then queensLight = now end
end
function B.ObserveQueensCast(isUltimate)
    if not isUltimate then queensLight = nil end
end
function B.QueensRemaining(now)
    if queensLight and now >= queensLight and now < queensLight + 2 then return queensLight + 2 - now end
end
function B.NormalizeQueensCost(action, now)
    if not B.QueensRemaining(now) or action.isUltimate or action.kind == "ultimate" or ((action.costs or {}).ultimate or 0) > 0 then return end
    for pool, cost in pairs(action.costs or {}) do
        if pool == "health" or pool == "magicka" or pool == "stamina" then action.costs[pool] = cost / 0.9 end
    end
end
function B.RestoreQueens(state, now)
    local proc = state.procs and state.procs["set:queens-elegance"]
    local remaining = B.QueensRemaining(now)
    if not proc or not remaining then return false end
    state.effects["set:queens-elegance:discount"] = { expires = remaining, costReduction = 0.1,
        consumeOnNonUltimate = true, projected = true }
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[proc.key] = math.max(0, 1 - (2 - remaining))
    return true
end
function B.UndauntedWeapon(description, name)
    local pools = { ["undaunted infiltrator"] = "magicka", ["undaunted unweaver"] = "stamina" }
    local pool = pools[name]
    if not pool then return nil end
    local cost, raw, duration = plain(description):match("^when you use an ability that costs (%a+) while in combat, you increase the damage of your light and heavy attacks against monsters by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]?%s*$")
    local amount = raw and tonumber((raw:gsub(",", "")))
    duration = tonumber(duration)
    if cost ~= pool or not amount or amount <= 0 or amount > 5000 or not duration or duration <= 0 or duration > 30 then return nil end
    local key = "set:" .. name:gsub(" ", "-")
    return { key = key, name = name, cooldown = 0, trigger = { event = "ability-cost", pool = pool, inCombat = true },
        effects = { { kind = "buff", key = key .. ":weapon", trackName = name, duration = duration,
            monsterWeaponFlatBonus = amount } } }
end
function B.RestoreUndauntedWeapon(state, name, observed)
    local proc = state.procs and state.procs["set:" .. name:gsub(" ", "-")]
    local buff = proc and proc.effects and proc.effects[1]
    if not buff or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    state.effects[buff.key] = { expires = math.min(buff.duration, observed.remaining), monsterWeaponFlatBonus = buff.monsterWeaponFlatBonus }
    return true
end
function B.Sergeant(description)
    local text = plain(description)
    local duration, amount, cooldown, cap = text:match("^when you deal damage with a heavy attack, you gain a stack of sergeant's focus for%s+([%d%.]+) seconds, increasing the damage of your heavy attacks by%s+([%d,]+) per stack[%.!]%s*this effect can occur once every%s+([%d%.]+) seconds and stacks up to%s+(%d+) times[%.!]?%s*$")
    duration, amount, cooldown, cap = tonumber(duration), amount and tonumber((amount:gsub(",", ""))), tonumber(cooldown), tonumber(cap)
    if not duration or duration <= 0 or duration > 30 or not amount or amount <= 0 or amount > 5000
        or not cooldown or cooldown < 0.1 or cooldown > duration or not cap or cap < 1 or cap > 10 then return nil end
    return { key = "set:sergeants-mail", name = "sergeant's focus", cooldown = cooldown,
        trigger = { event = "sergeant-heavy" }, effects = {}, sergeantRule = { duration = duration, amount = amount, cap = cap } }
end
function B.RestoreSergeant(state, observed)
    local proc = state.procs and state.procs["set:sergeants-mail"]
    local rule = proc and proc.sergeantRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    local count = math.min(rule.cap, math.max(1, observed.stacks or 1))
    local remaining = math.min(rule.duration, observed.remaining)
    state.stacks = state.stacks or {}
    state.stacks[proc.key] = { count = count, expires = remaining }
    state.effects["set:sergeants-mail:focus"] = { expires = remaining, heavyFlatBonus = count * rule.amount }
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[proc.key] = math.max(0, proc.cooldown - (rule.duration - remaining))
    return true
end
function B.ProjectSergeant(state, component, chance)
    local proc = state.procs and state.procs["set:sergeants-mail"]
    local rule = proc and proc.sergeantRule
    if not rule or not component.heavyAttack or component.isProc or not proc.activeBars
        or not proc.activeBars[state.bar] or chance <= 0 or state.t < (state.procCooldowns[proc.key] or 0) then return end
    CombatCueMechanics.GenerateChance(state.stacks, proc.key, math.min(1, chance), rule.cap, state.t, state.procConfidence or 0.8)
    local stack = state.stacks[proc.key]
    stack.expires = state.t + rule.duration
    state.procCooldowns[proc.key] = state.t + proc.cooldown
    state.effects["set:sergeants-mail:focus"] = { expires = stack.expires, heavyFlatBonus = stack.count * rule.amount, projected = true }
end
function B.PowerfulAssault(description)
    local text = plain(description)
    local radius, power, duration = text:match("^when you cast an assault ability while in combat, you and up to 5 group members within%s+([%d%.]+)%s+meters gain%s+([%d,]+) weapon and spell damage for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    radius, power, duration = tonumber(radius), power and tonumber((power:gsub(",", ""))), tonumber(duration)
    if not radius or radius <= 0 or radius > 40 or not power or power <= 0 or power > 5000
        or not duration or duration <= 0 or duration > 60 then return nil end
    -- The player's buff is deterministic. Group recipients and their range are not projected.
    return { key = "set:powerful-assault", name = "powerful assault", cooldown = 0,
        trigger = { event = "ability", assaultSkill = true, inCombat = true },
        effects = { { kind = "buff", key = "set:powerful-assault:power", duration = duration, powerBonus = power } } }
end
function B.RestorePowerfulAssault(state, observed)
    local proc = state.procs and state.procs["set:powerful-assault"]
    local buff = proc and proc.effects and proc.effects[1]
    if not buff or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    state.effects[buff.key] = { expires = math.min(buff.duration, observed.remaining), powerBonus = buff.powerBonus }
    return true
end
function B.SpellStrategist(description)
    local text = plain(description)
    -- The tooltip orders duration before power.
    local seconds, raw, ready = text:match("^when you deal damage with a light attack, you place a mark over your target for%s+([%d%.]+)%s+seconds, granting you%s+([%d,]+)%s+weapon and spell damage against your marked target%.%s*this effect can occur every%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    local amount = raw and tonumber((raw:gsub(",", "")))
    seconds, ready = tonumber(seconds), tonumber(ready)
    if not amount or amount <= 0 or amount > 2000 or not seconds or seconds <= 0 or seconds > 30
        or not ready or ready <= 0 or ready > 60 then return nil end
    return { key = "set:spell-strategist", name = "spell strategist", cooldown = ready,
        trigger = { event = "damage", lightAttack = true }, effects = {
            { kind = "debuff", key = "set:spell-strategist:mark", trackName = "spell strategist",
                target = true, duration = seconds, targetPowerBonus = amount } } }
end
function B.ObserveSpellStrategist(target, bar, english, now)
    if not CombatCueState.Finite(target) or target <= 0 or not CombatCueState.Finite(now) then return end
    local proc = B.Sets(bar, english)["set:spell-strategist"]
    if not proc or not proc.effects[1] then return end
    local key, effect = proc.key, proc.effects[1]
    if triggered[key] and now - triggered[key] < proc.cooldown - 0.1 then return end
    triggered[key] = now
    local count, oldest, oldestTime = 0, nil, math.huge
    for id, row in pairs(strategistObservations) do
        if row.expires <= now then strategistObservations[id] = nil
        else
            count = count + 1
            if row.expires < oldestTime then oldest, oldestTime = id, row.expires end
        end
    end
    if not strategistObservations[target] and count >= 16 and oldest then strategistObservations[oldest] = nil end
    strategistObservations[target] = { expires = now + effect.duration }
end
function B.RestoreSpellStrategist(snapshot, target, now)
    local row = target and strategistObservations[target]
    local proc = snapshot.procs and snapshot.procs["set:spell-strategist"]
    local effect = proc and proc.effects[1]
    if not row or not effect or row.expires <= now then return false end
    snapshot.effects[effect.key] = { expires = row.expires - now, target = true,
        trackName = effect.trackName, targetPowerBonus = effect.targetPowerBonus }
    return true
end
function B.Briarheart(description)
    local text = plain(description)
    if not text:find("when you deal critical damage", 1, true) then return nil end
    local raw = text:match("weapon and spell damage by%s+([%d,]+)")
    local power = raw and tonumber((raw:gsub(",", "")))
    local duration = tonumber(text:match("for%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not power or not duration or not cooldown or duration > 30 or cooldown > 60 then return nil end
    return { key = "set:briarheart", name = "briarheart", cooldown = cooldown,
        trigger = { critical = true }, effects = {
            { kind = "buff", key = "set:briarheart:power", duration = duration, powerBonus = power }
        } }
end
function B.BriarheartHeal(description)
    local text = plain(description)
    if not text:find("while this effect is active", 1, true)
        or not text:find("dealing critical damage heals you", 1, true) then return nil end
    local raw = text:match("heals you for%s+([%d,]+)%s+health")
    local amount = raw and tonumber((raw:gsub(",", "")))
    if not amount or not B.Briarheart(description) then return nil end
    -- The displayed heal scales with the higher maximum resource. Its
    -- coefficient and critical eligibility are not exposed by this tooltip.
    return { key = "set:briarheart:heal", name = "briarheart heal", cooldown = 0,
        trigger = { critical = true, activeEffect = "set:briarheart:power", persistWhileActive = true },
        effects = { { kind = "heal", amount = amount, canCrit = false, isProc = true, procSource = "set healing" } } }
end
function B.CleverAlchemist(description)
    local text = plain(description):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local power, duration = text:match("^when you drink a potion during combat you feel a rush of energy, increasing your weapon and spell damage by%s+([%d,]+)%s+for%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    power, duration = power and tonumber((power:gsub(",", ""))), tonumber(duration)
    if not power or power <= 0 or power > 2000 or not duration or duration < 1 or duration > 60 then return nil end
    return { power = power, duration = duration }
end
function B.CleverAvailable(english)
    if not english then return false end
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY or 1, HOTBAR_CATEGORY_BACKUP or 2 }) do
        if B.Sets(bar, english)["set:clever-alchemist"] then return true end
    end
    return false
end
function B.CleverPotion(state)
    local proc = state.procs and state.procs["set:clever-alchemist"]
    local rule = proc and proc.cleverRule
    if not state.inCombat or not rule or not proc.activeBars or not proc.activeBars[state.bar] then return false end
    state.effects["set:clever-alchemist:power"] = { expires = state.t + rule.duration, powerBonus = rule.power, projected = true }
    return true
end
function B.ObserveCleverPotion(bar, english, now, inCombat)
    if not english or not inCombat or not CombatCueState.Finite(now) then return false end
    local proc = B.Sets(bar, english)["set:clever-alchemist"]
    if not proc or not proc.cleverRule then return false end
    cleverObservation = { expires = now + proc.cleverRule.duration, power = proc.cleverRule.power }
    return true
end
function B.RestoreClever(state, visible, now)
    local proc = state.procs and state.procs["set:clever-alchemist"]
    local rule = proc and proc.cleverRule
    local remaining, power
    if visible and rule and CombatCueState.Finite(visible.remaining) and visible.remaining > 0 then
        remaining, power = math.min(rule.duration, visible.remaining), rule.power
    elseif cleverObservation and CombatCueState.Finite(now) and cleverObservation.expires > now then
        remaining, power = cleverObservation.expires - now, cleverObservation.power
    end
    if not remaining then return false end
    state.effects["set:clever-alchemist:power"] = { expires = remaining, powerBonus = power }
    return true
end
function B.ScheduleClever(state, plan, now)
    if not state.inCombat or not state.procs or not state.procs["set:clever-alchemist"]
        or not plan or not CombatCueState.Finite(plan.time) or not CombatCueState.Finite(now) then return end
    local delay = plan.time - now
    if delay <= 0 or delay > 15 then return end
    state.pending = state.pending or {}
    state.pending[#state.pending + 1] = { time = delay, sourceId = "set:clever-alchemist",
        component = { kind = "cleverPotion" } }
end
function B.Spellweave(description)
    local text = plain(description)
    text = text:gsub("these effects can occur once every", "this effect can occur once every")
    local power, duration, cooldown = text:match("^when you deal damage with a flame damage ability, you apply the burning status effect to the enemy and increase your weapon and spell damage by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]%s*this effect can occur once every%s+([%d%.]+) seconds[%.!]?%s*$")
    power, duration, cooldown = power and tonumber((power:gsub(",", ""))), tonumber(duration), tonumber(cooldown)
    if not power or power <= 0 or power > 5000 or not duration or duration <= 0
        or duration > 60 or not cooldown or cooldown < duration or cooldown > 300 then return nil end
    return { key = "set:burning-spellweave", name = "burning spellweave", cooldown = cooldown,
        trigger = { event = "spellweave" }, effects = {},
        spellweaveRule = { power = power, duration = duration } }
end
function B.ElementalCatalyst(description)
    local text = plain(description)
    local duration, critical = text:match("^whenever you deal flame, shock, or frost damage, you apply a stack of flame, shock, or frost weakness to the enemy for%s+([%d%.]+) seconds, respective to the damage type dealt[%.!]%s*each stack of an elemental weakness increases critical damage taken by%s+([%d%.]+)%%[%.!]?%s*$")
    if not duration then
        duration, critical = text:match("^whenever you deal flame, shock, or frost damage, you apply a stack of flame, shock, or frost weakness to the enemy for%s+([%d%.]+) seconds, respective to the damage type dealt[%.!]%s*each stack of an elemental weakness increases critical damage taken by%s+([%d%.]+)%%[%.!]%s*an enemy can only have one stack of each elemental weakness at a time[%.!]?%s*$")
    end
    duration, critical = tonumber(duration), tonumber(critical)
    if not duration or duration <= 0 or duration > 30 or not critical or critical <= 0 or critical > 20 then return nil end
    return { key = "set:elemental-catalyst", name = "elemental catalyst", cooldown = 0,
        trigger = { event = "elemental-catalyst" }, effects = {},
        catalystRule = { duration = duration, critical = critical / 100 } }
end
function B.ElementalSuccession(description)
    local text = plain(description)
    local power, duration = text:match("^whenever you deal flame, shock, or frost damage, you gain%s+([%d,]+) weapon and spell damage for flame, shock, or frost damage for%s+([%d%.]+) seconds[%.!]%s*each effect is picked randomly and an effect that is already active cannot refresh[%.!]?%s*$")
    power, duration = power and tonumber((power:gsub(",", ""))), tonumber(duration)
    if not power or power <= 0 or power > 2000 or duration ~= 4 then return nil end
    return { key = "set:elemental-succession", name = "elemental succession", cooldown = 0,
        trigger = { event = "elemental-succession" }, effects = {},
        successionRule = { power = power, duration = duration } }
end
local successionElements = { "fire", "shock", "cold" }
function B.ProjectElementalSuccession(state, component, chance)
    local proc = state.procs and state.procs["set:elemental-succession"]
    local rule = proc and proc.successionRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or component.isProc or component.pet
        or component.secondaryOnly or (component.damageType ~= "fire" and component.damageType ~= "shock" and component.damageType ~= "cold")
        or not CombatCueState.Finite(chance) or chance <= 0 then return end
    chance = math.min(1, chance)
    local selected
    if state.randomState then
        if not CombatCueProbability.Roll(state.randomState, chance) then return end
        selected = CombatCueProbability.Roll(state.randomState, 1 / 3) and "fire"
            or (CombatCueProbability.Roll(state.randomState, 1 / 2) and "shock" or "cold")
    end
    for _, element in ipairs(successionElements) do
        if not selected or selected == element then
            local key = "set:elemental-succession:" .. element
            local old, trials, active = state.effects[key], {}, 0
            for _, trial in ipairs(old and old.successionTrials or {}) do
                if trial.expires > state.t then
                    trials[#trials + 1] = { expires = trial.expires, chance = trial.chance }
                    active = active + trial.chance
                end
            end
            local added = math.max(0, 1 - active) * (selected and 1 or chance / 3)
            if added > 0.000001 then
                -- Round expiry up to a tenth of a second to bound distinct trial times.
                local expires = math.ceil((state.t + rule.duration) * 10 - 0.000001) / 10
                local last = trials[#trials]
                if last and last.expires == expires then last.chance = last.chance + added
                else trials[#trials + 1] = { expires = expires, chance = added } end
                state.effects[key] = { expires = expires, projected = true, successionElement = element,
                    successionPower = rule.power, successionTrials = trials }
            end
        end
    end
end
local weakness = { fire = "flame weakness", shock = "shock weakness", cold = "frost weakness" }
function B.ProjectElementalCatalyst(state, component, chance)
    local proc = state.procs and state.procs["set:elemental-catalyst"]
    local rule = proc and proc.catalystRule
    local name = weakness[component.damageType]
    local bar = state.bar
    if not rule or not name or not proc.activeBars or not proc.activeBars[bar]
        or component.isProc or component.statusEffect or component.pet or chance <= 0 then return end
    chance = math.min(1, chance)
    if state.randomState then chance = CombatCueProbability.Roll(state.randomState, chance) and 1 or 0 end
    if chance <= 0 then return end
    CombatCueEffects.TriggeredDebuff(state.effects, name, rule.duration, chance, state.t)
    local effect = state.effects["triggered:" .. name]
    if effect then effect.targetCritBonus = rule.critical end
end
-- The bonus persists through a bar swap. Only a successful non-proc Flame
-- ability can activate it, and uncertain hits must meet the proc threshold.
function B.ProjectSpellweave(state, component, chance)
    local proc = state.procs and state.procs["set:burning-spellweave"]
    local rule = proc and proc.spellweaveRule
    local bar = state.bar
    if not rule or not proc.activeBars or not proc.activeBars[bar] or component.damageType ~= "fire"
        or component.isProc or component.statusEffect or component.pet or chance < (state.procConfidence or 0.8)
        or state.t < (state.procCooldowns[proc.key] or proc.readyAt or 0) then return false end
    state.procCooldowns[proc.key] = state.t + proc.cooldown
    state.effects["set:burning-spellweave:power"] = { expires = state.t + rule.duration,
        powerBonus = rule.power, projected = true }
    return true
end
function B.RestoreSpellweave(state, observed)
    local proc = state.procs and state.procs["set:burning-spellweave"]
    local rule = proc and proc.spellweaveRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    local remaining = math.min(rule.duration, observed.remaining)
    state.effects["set:burning-spellweave:power"] = { expires = remaining, powerBonus = rule.power }
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[proc.key] = math.max(state.procCooldowns[proc.key] or 0, proc.readyAt or 0,
        proc.cooldown - rule.duration + remaining)
    return true
end
function B.ArmorOfTruth(description)
    local text = plain(description)
    local power, duration = text:match("^when you deal damage to an enemy who is off balance, your weapon and spell damage are increased by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]?%s*$")
    power, duration = power and tonumber((power:gsub(",", ""))), tonumber(duration)
    if not power or power <= 0 or power > 5000 or not duration or duration <= 0 or duration > 60 then return nil end
    return { key = "set:armor-of-truth", name = "armor of truth", cooldown = 0,
        trigger = { event = "armor-of-truth" }, effects = {}, truthRule = { power = power, duration = duration } }
end
function B.ProjectArmorOfTruth(state, component, chance)
    local proc = state.procs and state.procs["set:armor-of-truth"]
    local rule = proc and proc.truthRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or (state.offBalanceUntil or 0) <= state.t
        or component.isProc or component.statusEffect or component.pet or chance < (state.procConfidence or 0.8) then return false end
    state.effects["set:armor-of-truth:power"] = { expires = state.t + rule.duration, powerBonus = rule.power, projected = true }
    return true
end
function B.RestoreArmorOfTruth(state, observed)
    local proc = state.procs and state.procs["set:armor-of-truth"]
    local rule = proc and proc.truthRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    state.effects["set:armor-of-truth:power"] = { expires = math.min(rule.duration, observed.remaining), powerBonus = rule.power }
    return true
end
function B.StuhnsFavor(description)
    local text = plain(description)
    local penetration, duration = text:match("^when you deal damage to an enemy who is off balance, your offensive penetration is increased by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]?%s*$")
    if not penetration then
        penetration, duration = text:match("^when you deal damage to an enemy who is off balance, your physical and spell penetration is increased by%s+([%d,]+) for%s+([%d%.]+) seconds[%.!]?%s*$")
    end
    penetration, duration = penetration and tonumber((penetration:gsub(",", ""))), tonumber(duration)
    if not penetration or penetration <= 0 or penetration > 15000 or not duration or duration <= 0 or duration > 60 then return nil end
    return { key = "set:stuhns-favor", name = "stuhn's favor", cooldown = 0,
        trigger = { event = "stuhns-favor" }, effects = {},
        stuhnsRule = { penetration = penetration, duration = duration } }
end
function B.ProjectStuhns(state, component, chance)
    local proc = state.procs and state.procs["set:stuhns-favor"]
    local rule = proc and proc.stuhnsRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or (state.offBalanceUntil or 0) <= state.t
        or component.isProc or component.statusEffect or component.pet or chance < (state.procConfidence or 0.8) then return false end
    state.effects["set:stuhns-favor:penetration"] = { expires = state.t + rule.duration,
        penetrationBonus = rule.penetration, projected = true }
    return true
end
function B.RestoreStuhns(state, observed)
    local proc = state.procs and state.procs["set:stuhns-favor"]
    local rule = proc and proc.stuhnsRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return false end
    state.effects["set:stuhns-favor:penetration"] = { expires = math.min(rule.duration, observed.remaining),
        penetrationBonus = rule.penetration }
    return true
end
function B.Stormfist(description)
    local text = plain(description)
    local chance = tonumber(text:match("when you deal damage, you have a%s+([%d%.]+)%%%s+chance"))
    local interval, duration = text:match("every%s+([%d%.]+)%s+seconds?%s+for%s+([%d%.]+)%s+seconds")
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    interval, duration = tonumber(interval), tonumber(duration)
    if not chance or chance <= 0 or chance > 100 or not interval or interval < 0.1 or not duration
        or duration > 20 or not cooldown or cooldown > 60 or not hits or #hits ~= 2 then return nil end
    return { key = "set:stormfist", name = "stormfist", cooldown = cooldown,
        trigger = { event = "damage", chance = chance / 100 }, effects = {
            { kind = "dot", key = "set:stormfist:shock", amount = hits[1].amount,
                damageType = hits[1].damageType, interval = interval, duration = duration,
                targetMode = "area", isProc = true, procSource = "set" },
            { kind = "direct", amount = hits[2].amount, damageType = hits[2].damageType,
                delay = duration, targetMode = "area", isProc = true, procSource = "set" },
        } }
end
function B.Selene(description)
    local text = plain(description)
    if not text:find("when you deal martial melee damage", 1, true)
        or not text:find("closest enemy in front of you", 1, true)
        or text:find("chance", 1, true) then return nil end
    local delay = tonumber(text:match("after%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if delay ~= 1.3 or cooldown ~= 6 or not hits or #hits ~= 1 or hits[1].damageType ~= "physical" then return nil end
    return { key = "set:selene", name = "selene", cooldown = cooldown, observeDamageDelay = delay,
        trigger = { event = "damage", martialMelee = true }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "physical", delay = delay,
                targetMode = "single", isProc = true, weaponPowerScaling = true, procSource = "set" } } }
end
function B.Jorvuld(description)
    local text = plain(description)
    if not text:find("while in combat", 1, true)
        or not text:find("duration of all major buffs, minor buffs, and damage shields", 1, true)
        or not text:find("you apply to yourself and allies", 1, true) then return nil end
    local percent = tonumber(text:match("by%s+([%d%.]+)%%"))
    if percent ~= 40 then return nil end
    return { key = "set:jorvuld", name = "jorvuld's guidance", cooldown = 0, effects = {},
        trigger = { event = "never" }, durationBonus = percent / 100 }
end
-- Duration is fixed when the wearer applies an eligible effect.
function B.ExtendedDuration(state, component, duration)
    if not duration or not state.inCombat or component.target or component.slotted then return duration end
    local name = component.trackName or ""
    local eligible = component.kind == "shield" or (component.namedBuff
        and (name:match("^major ") or name:match("^minor ")))
    local set = state.procs and state.procs["set:jorvuld"]
    if eligible and set and set.activeBars and set.activeBars[state.bar] then
        return duration * (1 + (set.durationBonus or 0))
    end
    return duration
end

function B.Zaan(description)
    local text = plain(description)
    if not text:find("critical damage with a light or heavy attack", 1, true)
        or not text:find("tether", 1, true) or not text:find("increasing by 100%% per tick") then return nil end
    local chance = tonumber(text:match("([%d%.]+)%%%s+chance"))
    local duration = tonumber(text:match("tether.-for%s+([%d%.]+)%s+seconds"))
    local range = tonumber(text:match("within%s+([%d%.]+)%s+meters"))
    local interval = tonumber(text:match("damage every%s+([%d%.]+)%s+second"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if not chance or chance <= 0 or chance > 100 or not duration or duration < 1 or duration > 10
        or range ~= 8 or interval ~= 1 or not cooldown or cooldown < duration or cooldown > 60
        or not hits or #hits ~= 1 or hits[1].damageType ~= "fire" then return nil end
    local ticks = math.floor(duration / interval)
    return { key = "set:zaan", name = "zaan", cooldown = cooldown, observeDamageDelay = interval,
        trigger = { event = "damage", weaponAttack = true, critical = true, chance = chance / 100 },
        effects = { { kind = "dot", key = "set:zaan:tether", amount = hits[1].amount, damageType = "fire",
            duration = duration, interval = interval, linearRampStep = 1, linearRampMax = ticks - 1,
            targetMode = "single", isProc = true, weaponPowerScaling = true, procSource = "set", statusOnTick = "fire" } } }
end
-- The client does not expose reliable continuous tether distance. Require an
-- explicit assumption before crediting the set in the forecast.
function B.ConfigureZaan(snapshot, withinRange)
    if not withinRange and snapshot.procs then snapshot.procs["set:zaan"] = nil end
end

function B.VenomousSmite(description)
    local text = plain(description)
    if not text:find("dealing critical damage inflicts hunter's venom", 1, true) then return nil end
    local duration = tonumber(text:match("hunter's venom on your enemy for%s+([%d%.]+)%s+seconds"))
    local interval = tonumber(text:match("every%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if not duration or duration < 2 or duration > 30 or not interval or interval < 0.5 or interval > duration
        or not cooldown or cooldown < 1 or cooldown > 60 or not hits or #hits ~= 1
        or hits[1].damageType ~= "poison" or not text:find("to your target and enemies within", 1, true) then return nil end
    return { key = "set:venomous-smite", name = "hunter's venom", cooldown = cooldown,
        trigger = { event = "damage", critical = true }, effects = {
            { kind = "dot", key = "set:venomous-smite:venom", amount = hits[1].amount, damageType = "poison",
                interval = interval, duration = duration, targetMode = "area", isProc = true, procSource = "set" },
        } }
end
function B.EyeOfGrasp(description)
    local text = plain(description)
    local amount, cooldown = text:match("^when you deal critical damage, generate%s+(%d+)%s+ultimate[%.!]%s*this effect can occur once every%s+([%d%.]+)%s+seconds[%.!]?%s*$")
    amount, cooldown = tonumber(amount), tonumber(cooldown)
    if amount ~= 7 or cooldown ~= 5 then return nil end
    return { key = "set:eye-of-the-grasp", name = "eye of the grasp", cooldown = cooldown,
        expectedResource = true, trigger = { event = "damage", critical = true },
        effects = { { kind = "resource", pool = "ultimate", amount = amount,
            decisiveEligible = true, expectedResource = true } } }
end
-- Independent critical-hit trials estimate Breach uptime for the equipped
-- bar. Named Breach sources share the same resistance reduction ceiling.
function B.ProjectNightMother(state, component, chance)
    local rule = (state.stats.conditionalSets or {}).nightMother
    if not rule or component.isProc or component.statusEffect or component.pet or chance <= 0 then return end
    local key = "set:night-mother:breach"
    local effect = state.effects[key]
    local trials = {}
    for _, trial in ipairs(effect and effect.breachTrials or {}) do
        if trial.at + rule.duration > state.t then trials[#trials + 1] = trial end
    end
    if #trials >= 32 then table.remove(trials, 1) end
    trials[#trials + 1] = { at = state.t, chance = math.min(1, chance) }
    state.effects[key] = { expires = state.t + rule.duration, target = true, trackName = "major breach",
        armorReduction = rule.armor, breachTrials = trials, breachDuration = rule.duration, projected = true }
end
-- Directional proc geometry is unknown. Credit one hit on the selected
-- target only when the player explicitly assumes the cone connects.
function B.DirectionalSet(description, name)
    local text = plain(description)
    local velidreth = name == "velidreth"
    if not velidreth and name ~= "defiler" then return nil end
    local hits = CombatCueDefinitions.Hits(description)
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not hits or #hits ~= 1 or not cooldown or not text:find("in front of", 1, true)
        or not text:find("scales off the higher of your weapon or spell damage", 1, true) then return nil end
    local chance, delay, damageType
    if velidreth then
        chance = tonumber(text:match("([%d%.]+)%%%s+chance"))
        delay = tonumber(text:match("after%s+([%d%.]+)%s+seconds?"))
        damageType = "disease"
        if chance ~= 20 or delay ~= 1 or cooldown ~= 8 or not text:find("3 disease spores", 1, true) then return nil end
    else
        if not text:find("when you deal critical damage", 1, true)
            or not text:find("summon a hunger", 1, true) or cooldown ~= 5 then return nil end
        damageType, delay = "poison", 0.5
    end
    if hits[1].damageType ~= damageType then return nil end
    return { key = "set:" .. name, name = name, cooldown = cooldown, delay = delay,
        trigger = { event = "damage", chance = chance and chance / 100 or nil, critical = not velidreth },
        effects = { { kind = "direct", amount = hits[1].amount, damageType = damageType, delay = delay,
            targetMode = "single", weaponPowerScaling = true, isProc = true, procSource = "set" } } }
end
function B.ConfigureDirectional(snapshot, enabled)
    if not enabled and snapshot.procs then
        snapshot.procs["set:velidreth"], snapshot.procs["set:defiler"] = nil, nil
    end
end
function B.RedMountain(description)
    local text = plain(description)
    if not text:find("when you deal damage with a weapon", 1, true)
        or not text:find("spawn a volcano", 1, true) then return nil end
    local delay = tonumber(text:match("erupts after%s+([%d%.]+)%s+seconds?"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if not delay or delay < 0.1 or delay > 5 or not cooldown or cooldown < delay or cooldown > 60
        or not hits or #hits ~= 1 or hits[1].damageType ~= "fire" then return nil end
    return { key = "set:red-mountain", name = "shadow of the red mountain", cooldown = cooldown, delay = delay,
        trigger = { event = "damage", weaponDamage = true }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "fire", delay = delay,
                targetMode = "single", isProc = true, procSource = "set" },
        } }
end

function B.Nerieneth(description)
    local text = plain(description)
    if not text:find("when you deal direct damage", 1, true)
        or not text:find("lich crystal", 1, true)
        or not text:find("to all enemies within", 1, true) then return nil end
    local chance = tonumber(text:match("([%d%.]+)%%%s+chance"))
    local delay = tonumber(text:match("explodes after%s+([%d%.]+)%s+seconds?"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds?"))
    local hits = CombatCueDefinitions.Hits(description)
    if not chance or chance <= 0 or chance > 100 or not delay or delay < 0.1 or delay > 10
        or not cooldown or cooldown < 1 or cooldown > 60 or not hits or #hits ~= 1
        or hits[1].damageType ~= "magic" then return nil end
    return { key = "set:nerieneth", name = "nerien'eth", cooldown = cooldown, delay = delay,
        trigger = { event = "damage", damageClass = "direct", chance = chance / 100 }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "magic", delay = delay,
                targetMode = "area", isProc = true, procSource = "set" },
        } }
end
function B.Runecarver(description)
    local text = plain(description)
    if not text:find("damage over time effects", 1, true)
        or not text:find("every third damage tick", 1, true) then return nil end
    local hits = CombatCueDefinitions.Hits(description)
    if not hits or #hits ~= 1 or hits[1].damageType ~= "fire" or hits[1].amount <= 0 then return nil end
    return { key = "set:runecarver", name = "runecarver's blaze", cooldown = 0,
        trigger = { event = "skill-dot-tick" }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "fire", isProc = true,
                statusEligible = false, weaponPowerScaling = true, procSource = "set" } } }
end
function B.Pyrebrand(description)
    local text = plain(description)
    local duration = tonumber(text:match("damage over%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local consume = tonumber(text:match("consume up to%s+(%d+)%s+stacks"))
    local execute = tonumber(text:match("up to%s+([%d%.]+)%% more damage"))
    local threshold = tonumber(text:match("below%s+([%d%.]+)%% health"))
    local bonus = tonumber(text:match("increases by%s+([%d%.]+)%% per stack"))
    local hits = CombatCueDefinitions.Hits(description)
    if not text:find("your light attacks", 1, true) or not text:find("your wildfire embers", 1, true)
        or not text:find("fully-charged heavy attacks", 1, true) or duration ~= 6 or cooldown ~= 10
        or consume ~= 3 or execute ~= 200 or threshold ~= 33 or bonus ~= 25
        or not hits or #hits ~= 2 or hits[1].damageType ~= "fire" or hits[2].damageType ~= "fire"
        or hits[1].amount <= 0 or hits[2].amount <= 0 then return nil end
    return { key = "set:pyrebrand", name = "pyrebrand", cooldown = 0,
        trigger = { event = "pyrebrand" }, effects = {}, pyrebrandRule = {
            light = hits[1].amount, duration = duration, cooldown = cooldown, consume = consume,
            heavy = hits[2].amount, execute = execute / 100, threshold = threshold / 100, bonus = bonus / 100 } }
end
function B.ProjectPyrebrandLight(state, chance)
    local proc = state.procs and state.procs["set:pyrebrand"]
    local rule = proc and proc.pyrebrandRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or chance <= 0 then return end
    local key = "set:pyrebrand:light"
    local old = state.effects[key]
    local nextTick = old and old.expires > state.t and old.nextTick and old.nextTick > state.t and old.nextTick or state.t + 2
    for i = #state.pending, 1, -1 do
        local event = state.pending[i]
        if event.component.kind == "wildfireTrigger" and event.component.effectKey == key then table.remove(state.pending, i) end
    end
    local expires = state.t + rule.duration
    local landslide = state.effects["passive:landslide"]
    state.effects[key] = { expires = expires, nextTick = nextTick, interval = 2, multiplier = math.min(1, chance),
        sourceId = key, projected = true, pyrebrand = true, wildfireSource = true, wildfireHit = false,
        component = { kind = "direct", damageClass = "periodic", damageType = "fire", amount = rule.light / 3,
            isProc = true, procSource = "set", weaponPowerScaling = true, statusEligible = false,
            landslideExtra = landslide and landslide.landslide and landslide.landslide.mastery == true } }
    state.pending[#state.pending + 1] = { time = expires, component = { kind = "wildfireTrigger",
        effectKey = key, expires = expires, sourceId = key } }
end
-- Restore only a visible, player-owned light-attack effect. The set may be on
-- the other bar when the effect expires.
function B.RestorePyrebrand(snapshot, visible)
    local proc = snapshot.procs and snapshot.procs["set:pyrebrand"]
    local rule = proc and proc.pyrebrandRule
    if not rule or not visible or visible.mine ~= true or not CombatCueState.Finite(visible.remaining)
        or visible.remaining <= 0 or visible.remaining > rule.duration then return end
    local key = "set:pyrebrand:light"
    snapshot.effects = snapshot.effects or {}
    snapshot.pending = snapshot.pending or {}
    local elapsed = rule.duration - visible.remaining
    local landslide = snapshot.effects["passive:landslide"]
    snapshot.effects[key] = { expires = visible.remaining, nextTick = 2 - elapsed % 2, interval = 2,
        sourceId = key, pyrebrand = true, wildfireSource = true, wildfireHit = true,
        component = { kind = "direct", damageClass = "periodic", damageType = "fire", amount = rule.light / 3,
            isProc = true, procSource = "set", weaponPowerScaling = true, statusEligible = false,
            landslideExtra = landslide and landslide.landslide and landslide.landslide.mastery == true } }
    snapshot.pending[#snapshot.pending + 1] = { time = visible.remaining, component = { kind = "wildfireTrigger",
        effectKey = key, expires = visible.remaining, sourceId = key } }
end
function B.ProjectPyrebrandHeavy(state, chance)
    local proc = state.procs and state.procs["set:pyrebrand"]
    local rule = proc and proc.pyrebrandRule
    local ember = state.effects["passive:wildfire:dot"]
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or chance < (state.procConfidence or 0.8)
        or not ember or ember.expires <= state.t or not ember.wildfireStacks then return nil end
    local count = math.min(rule.consume, ember.wildfireStacks)
    ember.wildfireStacks = ember.wildfireStacks - count
    if ember.wildfireStacks <= 0 then state.effects["passive:wildfire:dot"] = nil
    else ember.stackCount = 1 + (ember.wildfireStacks - 1) * (state.wildfire and state.wildfire.rule.bonus or 0.25) end
    return { kind = "direct", amount = rule.heavy * (1 + count * rule.bonus), damageType = "fire",
        targetMode = "area", isProc = true, procSource = "set", weaponPowerScaling = true, statusEligible = false,
        execute = { threshold = rule.threshold, maxMultiplier = 1 + rule.execute } }
end
function B.Azureblight(description)
    local text = plain(description)
    local cap = tonumber(text:match("at%s+(%d+)%s+stacks"))
    local duration = tonumber(text:match("blight seed to the target for%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("can occur once every%s+([%d%.]+)%s+seconds?"))
    local extra = tonumber(text:match("require%s+(%d+)%s+more stacks per group member")) or 0
    local perMonster = tonumber(text:match("increasing by%s+([%d%.]+)%%%s+per additional monster")) or 0
    local maxBonus = tonumber(text:match("up to%s+([%d%.]+)%%")) or 0
    local hits = CombatCueDefinitions.Hits(description)
    if not text:find("dealing damage over time", 1, true) or not cap or cap < 1 or cap > 100
        or not duration or duration < 1 or duration > 30 or not cooldown or cooldown < 0.1 or cooldown > 60
        or not hits or #hits ~= 1 or hits[1].damageType ~= "disease" then return nil end
    return { key = "set:azureblight", name = "azureblight reaper", cooldown = cooldown,
        seedRule = { cap = cap, baseCap = cap, duration = duration, extraStacks = extra,
            perMonster = perMonster / 100, maxBonus = maxBonus / 100 }, trigger = { event = "seed-explosion" }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "disease", isProc = true,
                statusEligible = false, weaponPowerScaling = true, procSource = "set" } } }
end
function B.ConfigureAzureblight(snapshot, wearers, monsters)
    local proc = snapshot.procs and snapshot.procs["set:azureblight"]
    if not proc or not proc.seedRule then return end
    local rule = proc.seedRule
    wearers = math.max(1, math.min(12, math.floor(tonumber(wearers) or 1)))
    monsters = math.max(1, math.min(5, math.floor(tonumber(monsters) or 1)))
    rule.cap = math.min(240, (rule.baseCap or rule.cap) + (rule.extraStacks or 0) * (wearers - 1))
    rule.monsters = monsters
end
-- Only the tracked target and the local player's contributions are projected.
-- Group wearers and nearby monsters use explicit user assumptions.
function B.ProjectAzureblight(state)
    local proc = state.procs and state.procs["set:azureblight"]
    if not proc or not proc.seedRule or not proc.activeBars or not proc.activeBars[state.bar] then return nil end
    local key, rule = "set:azureblight:seed", proc.seedRule
    local seed = state.effects[key]
    if not seed or seed.expires <= state.t then seed = { stackCount = 0 }; state.effects[key] = seed end
    seed.stackCount, seed.expires = math.min(rule.cap, (seed.stackCount or 0) + 1), state.t + rule.duration
    local ready = state.procCooldowns[proc.key] or proc.readyAt or 0
    if seed.stackCount >= rule.cap and ready <= state.t then
        state.effects[key] = nil
        state.procCooldowns[proc.key] = state.t + proc.cooldown
        local bonus = state.target.kind == "npc" and math.min(rule.maxBonus or 0,
            (rule.perMonster or 0) * math.max(0, (rule.monsters or 1) - 1)) or 0
        if bonus > 0 then
            local effect = CombatCueState.Copy(proc.effects[1])
            effect.amount = effect.amount * (1 + bonus)
            return effect
        end
        return proc.effects[1]
    end
end
function B.RestoreAzureblight(snapshot, observed)
    local proc = snapshot.procs and snapshot.procs["set:azureblight"]
    if not proc or not proc.seedRule or not observed or observed.mine ~= true or not observed.remaining
        or observed.remaining <= 0 or not observed.stacks or observed.stacks <= 0 then return end
    snapshot.effects = snapshot.effects or {}
    snapshot.effects["set:azureblight:seed"] = { expires = observed.remaining,
        stackCount = math.min(proc.seedRule.cap, observed.stacks), projected = false }
end

function B.LegacyOfKarth(description)
    local text = plain(description):gsub("alchemical poisons", "alchemic poisons")
    local raw, seconds = text:match("^enemies affected by your alchemic poisons take%s+([%d,]+)%s+disease damage every%s+([%d%.]+)%s+seconds?%.%s*this effect scales off the higher of your weapon or spell damage%.?$")
    local amount = raw and tonumber((raw:gsub(",", "")))
    local interval = tonumber(seconds)
    if not amount or amount <= 0 or amount > 5000 or interval ~= 1 then return nil end
    return { key = "set:legacy-of-karth", name = "legacy of karth", cooldown = 0, effects = {},
        trigger = { event = "passive" }, karthRule = { amount = amount, interval = interval } }
end

function B.Hexos(description)
    local text = plain(description)
    if not text:find("direct critical damage", 1, true) then return nil end
    local raw, seconds = text:match("damage shield that absorbs up to%s+([%d,]+)%s+damage for%s+([%d%.]+)%s+seconds")
    local amount = raw and tonumber((raw:gsub(",", "")))
    local duration = tonumber(seconds)
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not amount or amount <= 0 or not duration or duration <= 0 or duration > 30
        or not cooldown or cooldown <= 0 or cooldown > 60 then return nil end
    return { key = "set:hexos", name = "hexos' ward", cooldown = cooldown,
        trigger = { event = "damage", damageClass = "direct", critical = true },
        effects = { { kind = "shield", key = "set:hexos:shield", amount = amount, duration = duration,
            canCrit = false, isProc = true, procSource = "set" } } }
end

function B.ViciousSerpent(description)
    local rule = CombatCueBuild.ViciousSerpentRule(description)
    if not rule then return nil end
    -- Only deaths caused by the simulated player are attributable. Movement is unscored.
    return { key = "set:vicious-serpent", name = "vicious serpent", cooldown = 1,
        trigger = { event = "kill" }, effects = { { kind = "resource", pool = "stamina", amount = rule.refund,
            isProc = true, procSource = "set" } } }
end

-- A soul must be collected manually. Future pickups are opt-in and only
-- projected for the simulated death of the current target.
function B.SulXan(description)
    local text = plain(description)
    local soul = tonumber(text:match("leave behind a vengeful soul for%s+(%d+)%s+seconds"))
    local rating = tonumber(text:match("critical chance by%s+([%d,]+)") and
        (text:match("critical chance by%s+([%d,]+)"):gsub(",", "")))
    local critical = tonumber(text:match("critical damage by%s+([%d%.]+)%%"))
    local duration = tonumber(text:match("critical damage by.- for%s+(%d+)%s+seconds"))
    if soul ~= 6 or rating ~= 2160 or critical ~= 12 or duration ~= 30
        or not text:find("only create one vengeful soul", 1, true)
        or not text:find("touching the soul", 1, true) then return nil end
    return { key = "set:sulxan", name = "sul-xan's torment", cooldown = 0, sulxanRule = {
        rating = rating, crit = critical / 100, duration = duration },
        trigger = { event = "kill" }, effects = {
            { kind = "buff", key = "set:sulxan:soul", duration = duration, delay = 1,
                critRatingBonus = rating, critBonus = critical / 100 } } }
end
function B.SetSulXan(value, now)
    if value == "auto" then sulxanObservation = nil
    elseif value == "off" then sulxanObservation = false
    elseif CombatCueState.Finite(value) and value > 0 and value <= 30 and CombatCueState.Finite(now) then
        sulxanObservation = now + value
    else return false end
    return true
end
function B.SetSulXanPickup(enabled)
    if type(enabled) ~= "boolean" then return false end
    sulxanPickup = enabled
    return true
end
function B.RestoreSulXan(state, observed, now)
    state.sulxanPickup = sulxanPickup
    local proc = state.procs and state.procs["set:sulxan"]
    local rule = proc and proc.sulxanRule
    if not rule then return end
    local remaining
    if sulxanObservation == nil then remaining = observed and observed.remaining
    elseif sulxanObservation ~= false then remaining = math.max(0, sulxanObservation - now) end
    if not remaining or remaining <= 0 then return end
    local chance = rule.rating * ((state.stats or {}).critRatingScale or 0)
    state.effects = state.effects or {}
    state.effects["set:sulxan:soul"] = { expires = math.min(rule.duration, remaining),
        critChanceBonus = chance, critBonus = rule.crit }
    return chance, rule.crit
end
function B.FalseGod(description)
    local text = plain(description):gsub("you have recently damaged", "you recently damaged")
    if not text:find("when an enemy you recently damaged dies", 1, true) then return nil end
    local raw = text:match("restore%s+([%d,]+)%s+magicka")
    local amount = raw and tonumber((raw:gsub(",", "")))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
        or (text:find("once every second", 1, true) and 1)
    if not amount or amount <= 0 or not cooldown or cooldown <= 0 or cooldown > 60 then return nil end
    -- Only the current target's predicted death can be attributed to the player.
    -- Movement speed and cross-target kill credit are not modeled here.
    return { key = "set:false-god", name = "false god's devotion", cooldown = cooldown,
        trigger = { event = "kill" }, effects = { { kind = "resource", pool = "magicka", amount = amount,
            isProc = true, procSource = "set" } } }
end

function B.Roaring(description)
    local text = plain(description)
    local prefix = "^after completing a fully%-charged heavy attack, you and up to 5 group members gain major slayer, increasing damage done to monsters by 10%% for 1 second for every 600 spell damage or 6300 magicka you have%.%s*"
    if not text:match(prefix .. "roaring opportunist can only affect a target every 22 seconds%.%s*maximum duration 12 seconds%.?%s*$")
        and not text:match(prefix .. "perfected roaring opportunist can only affect a target every 22 seconds%.%s*maximum duration 12 seconds%.?%s*$") then return nil end
    return { key = "set:roaring-opportunist", name = "roaring opportunist", cooldown = 22,
        trigger = { event = "roaring-heavy" }, effects = { CombatCueEffects.NamedBuff("major slayer", 1) },
        roaringRule = { spellPerSecond = 600, magickaPerSecond = 6300, maximum = 12 } }
end
function B.ProjectRoaring(state, component, chance, modifiers)
    local key = "set:roaring-opportunist"
    local proc = state.procs and state.procs[key]
    local rule = proc and proc.roaringRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or component.isProc
        or not component.heavyAttack or not component.fullyChargedHeavy
        or chance < (state.procConfidence or 0.8) then return nil end
    local stats, m = state.stats, modifiers or {}
    local power = math.max(0, (stats.spellDamage or 0) + (m.powerBonus or 0) - (stats.baselinePowerBonus or 0))
    local duration = math.min(rule.maximum, power / rule.spellPerSecond + math.max(0, stats.maxMagicka or 0) / rule.magickaPerSecond)
    if duration <= 0 then return nil end
    local buff = CombatCueEffects.NamedBuff("major slayer", duration)
    buff.isProc, buff.procSource = true, "set"
    local value = state.groupSlayerValue or 0
    if value > 0 then
        local candidates, seen = {}, {}
        for _, ally in ipairs(state.groupPools or {}) do
            if CombatCueState.Finite(ally.index) and ally.index >= 1 and ally.index <= 12
                and ally.index % 1 == 0 and not seen[ally.index] and ally.current > 0
                and not ally.projectedDead and CombatCueState.Finite(ally.distanceMeters)
                and (ally.roaringReadyAt or 0) <= state.t then
                seen[ally.index] = true
                candidates[#candidates + 1] = ally
            end
        end
        table.sort(candidates, function(a, b) return a.index < b.index end)
        local finish = math.min(state.horizon, state.t + B.ExtendedDuration(state, buff, duration))
        for i = 1, math.min(5, #candidates) do
            local ally = candidates[i]
            ally.effects = ally.effects or {}
            local previous = ally.effects["major-slayer"]
            local oldEnd = previous and previous.expires or 0
            local added = math.max(0, finish - math.max(state.t, oldEnd))
            state.utility = state.utility + added * value
            state.contributions.groupSlayerSeconds = (state.contributions.groupSlayerSeconds or 0) + added
            ally.effects["major-slayer"] = { expires = math.max(oldEnd, state.t + B.ExtendedDuration(state, buff, duration)),
                trackName = "major slayer", namedBuff = true, monsterDamageBonus = 0.10 }
            ally.roaringReadyAt = state.t + proc.cooldown
        end
    end
    if state.t < (state.procCooldowns[key] or proc.readyAt or 0) then return nil end
    state.procCooldowns[key] = state.t + proc.cooldown
    return buff
end
function B.ObserveRoaringHeavy(bar, english, now)
    local proc = B.Sets(bar, english)["set:roaring-opportunist"]
    if proc and CombatCueState.Finite(now) then roaringHeavyAt = now end
end
function B.ObserveRoaringEffect(name, ownSource, bar, english, now)
    if plain(name) ~= "major slayer" or not ownSource or not roaringHeavyAt
        or not CombatCueState.Finite(now) or now < roaringHeavyAt or now - roaringHeavyAt > 1 then return end
    if B.Sets(bar, english)["set:roaring-opportunist"] then
        B.ObserveProc("roaring opportunist", now)
    end
end
function B.ObserveRoaringGroup(name, ownSource, bar, english, now, index, history)
    if plain(name) ~= "major slayer" or not ownSource or not roaringHeavyAt
        or not CombatCueState.Finite(now) or now < roaringHeavyAt or now - roaringHeavyAt > 1
        or not B.Sets(bar, english)["set:roaring-opportunist"] then return end
    local id = history and history[index] and history[index].identity
    if type(id) ~= "string" or #id == 0 or #id > 128 then return end
    local observed = B.roaringGroupObserved or {}
    B.roaringGroupObserved = observed
    for identity, expires in pairs(observed) do if expires <= now then observed[identity] = nil end end
    if not observed[id] then observed[id] = now + 22 end
    local count, oldestId, oldest = 0, nil, math.huge
    for identity, expires in pairs(observed) do
        count = count + 1
        if expires < oldest then oldestId, oldest = identity, expires end
    end
    if count > 64 and oldestId then observed[oldestId] = nil end
end
function B.RestoreRoaringGroup(snapshot, history, now)
    for _, ally in ipairs(snapshot.groupPools or {}) do
        local id = history and history[ally.index] and history[ally.index].identity
        local expires = id and B.roaringGroupObserved and B.roaringGroupObserved[id]
        if expires and expires > now then ally.roaringReadyAt = (snapshot.t or 0) + expires - now end
    end
end
function B.UltimateBuff(description, name)
    local text = plain(description)
    local force = name == "saxhleel champion" or name == "perfected saxhleel champion"
    local slayer = name == "master architect" or name == "war machine"
    if not force and not slayer then return nil end
    local buffName, expected = force and "major force" or "major slayer", force and 15 or 10
    local rate = tonumber(text:match("1 second per%s+(%d+)%s+ultimate spent"))
    if not text:find("when you use an ultimate ability while in combat", 1, true)
        or not text:find(buffName, 1, true) or rate ~= expected then return nil end
    local buff = CombatCueEffects.NamedBuff(buffName, 1)
    buff.durationPerSpent = 1 / rate
    buff.isProc, buff.procSource = true, "set"
    return { key = force and "set:saxhleel" or ("set:" .. name:gsub(" ", "-")), name = name, cooldown = 0,
        trigger = { event = "spend", pool = "ultimate", inCombat = true }, effects = { buff } }
end

function B.Pillager(description)
    local text = plain(description)
    if not text:find("casting an ultimate ability while in combat", 1, true)
        or not text:find("2% of ultimate spent as ultimate", 1, true)
        or not text:find("up to 11 other group members within 12 meters every 2 seconds over 10 seconds", 1, true)
        or not text:find("once every 45 seconds", 1, true) then return nil end
    return { key = "set:pillagers-profit", name = "pillager's profit", cooldown = 0,
        trigger = { event = "spend", pool = "ultimate", inCombat = true, ultimateAbility = true },
        effects = {}, pillagerRule = { fraction = 0.02, interval = 2, duration = 10, radius = 12, limit = 11, cooldown = 45 } }
end

-- Group indexes are transient. Live cooldown evidence is keyed by the
-- observed identity, and only relative times enter the simulation snapshot.
local function pillagerIdentity(history, index)
    local row = history and history[index]
    local id = row and row.identity
    return type(id) == "string" and #id > 0 and #id <= 128 and id or nil
end
local function pillagerAllies(group, ready)
    local rows, seen = {}, {}
    for _, ally in ipairs(group or {}) do
        if CombatCueState.Finite(ally.index) and ally.index > 0 and ally.index <= 12 and ally.index % 1 == 0
            and not seen[ally.index]
            and CombatCueState.Finite(ally.distanceMeters) and ally.distanceMeters >= 0 and ally.distanceMeters <= 12
            and ally.current and ally.current > 0 and not ally.projectedDead and ready(ally) then
            seen[ally.index] = true
            rows[#rows + 1] = ally
        end
    end
    table.sort(rows, function(a, b) return a.index < b.index end)
    while #rows > 11 do table.remove(rows) end
    return rows
end
function B.ObservePillager(now, group, history)
    if not CombatCueState.Finite(now) then return end
    local observed = B.pillagerObserved or {}
    B.pillagerObserved = observed
    for id, expires in pairs(observed) do if expires <= now then observed[id] = nil end end
    local rows = pillagerAllies(group, function(ally)
        local id = pillagerIdentity(history, ally.index)
        return id and not observed[id]
    end)
    for _, ally in ipairs(rows) do observed[pillagerIdentity(history, ally.index)] = now + 45 end
    local count = 0
    for _ in pairs(observed) do count = count + 1 end
    while count > 64 do
        local oldestId, oldest
        for id, expires in pairs(observed) do
            if not oldest or expires < oldest then oldestId, oldest = id, expires end
        end
        observed[oldestId], count = nil, count - 1
    end
end
function B.RestorePillager(snapshot, history, now)
    if not CombatCueState.Finite(now) then return end
    for _, ally in ipairs(snapshot.groupPools or {}) do
        local id = pillagerIdentity(history, ally.index)
        local expires = id and B.pillagerObserved and B.pillagerObserved[id]
        if expires and expires > now then ally.pillagerReadyAt = (snapshot.t or 0) + expires - now end
    end
end
function B.ProjectPillager(state, spent, rule)
    if not CombatCueState.Finite(spent) or spent <= 0 then return end
    local rows = pillagerAllies(state.groupPools, function(ally) return (ally.pillagerReadyAt or 0) <= state.t end)
    if #rows == 0 then return end
    local recipients = {}
    for _, ally in ipairs(rows) do
        ally.pillagerReadyAt = state.t + rule.cooldown
        recipients[#recipients + 1] = ally.index
    end
    for tick = 1, rule.duration / rule.interval do
        state.pending[#state.pending + 1] = { time = state.t + tick * rule.interval,
            component = { kind = "pillagerPulse", amount = spent * rule.fraction, recipients = recipients },
            key = "set:pillagers-profit:pulse" }
    end
end
function B.PillagerPulse(state, component)
    local recipients = {}
    for _, index in ipairs(component.recipients) do recipients[index] = true end
    for _, ally in ipairs(state.groupPools or {}) do
        if recipients[ally.index] and ally.current > 0 and not ally.projectedDead then
            local amount = component.amount
            if ally.ultimate and ally.ultimate.max and ally.ultimate.current then
                amount = math.min(amount, math.max(0, ally.ultimate.max - ally.ultimate.current))
                ally.ultimate.current = ally.ultimate.current + amount
            end
            ally.projectedUltimate = (ally.projectedUltimate or 0) + amount
            state.contributions.groupUltimate = (state.contributions.groupUltimate or 0) + amount
            state.utility = state.utility + amount * (state.groupUltimateValue or 0)
        end
    end
end

function B.Witchman(description)
    local text = plain(description)
    if not text:find("when you use an ultimate ability", 1, true)
        or not text:find("per ultimate spent", 1, true) then return nil end
    local health = tonumber(text:match("heal for%s+([%d,]+)%s+health") and
        (text:match("heal for%s+([%d,]+)%s+health"):gsub(",", "")))
    local resources = tonumber(text:match("restore%s+([%d,]+)%s+stamina and magicka") and
        (text:match("restore%s+([%d,]+)%s+stamina and magicka"):gsub(",", "")))
    if not health or health <= 0 or not resources or resources <= 0 then return nil end
    return { key = "set:witchman", name = "witchman armor", cooldown = 0,
        trigger = { event = "spend", pool = "ultimate" }, effects = {
            { kind = "heal", amount = health, canCrit = false, isProc = true, procSource = "set", scaleWithAmount = true },
            { kind = "resource", pool = "stamina", amount = resources, isProc = true, procSource = "set", scaleWithAmount = true },
            { kind = "resource", pool = "magicka", amount = resources, isProc = true, procSource = "set", scaleWithAmount = true },
        } }
end

function B.DeadWater(description)
    local text = plain(description)
    local amount = tonumber(text:match("whenever you kill an enemy, you gain%s+(%d+)%s+ultimate"))
    if not amount or amount <= 0 or amount > 500 then return nil end
    return { key = "set:dead-water", name = "dead-water's guile", cooldown = 0,
        trigger = { event = "kill" }, effects = { { kind = "resource", pool = "ultimate", amount = amount,
            isProc = true, procSource = "set" } } }
end

function B.DisciplinedSlash(description)
    local text = plain(description)
    local maximum = tonumber(text:match("deal damage with reverse slash, you generate up to%s+(%d+)%s+ultimate"))
    if not maximum or maximum < 1 or maximum > 100
        or not text:find("execute bonus damage", 1, true) then return nil end
    return { key = "set:disciplined-slash", name = "disciplined slash", cooldown = 0,
        trigger = { event = "reverse-execute" }, effects = {
            { kind = "resource", pool = "ultimate", amount = maximum, scaleWithAmount = true,
                decisiveEligible = true, isProc = true, procSource = "set" } } }
end
function B.Relequen(description)
    local text = plain(description)
    local hits = CombatCueDefinitions.Hits(description)
    local duration = tonumber(text:match("harmful winds to your target for%s+([%d%.]+)%s+seconds"))
    local interval = tonumber(text:match("damage per stack every%s+([%d%.]+)%s+second"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("up to%s+(%d+)%s+times"))
    if not hits or #hits ~= 1 or not text:find("light and heavy attacks", 1, true)
        or not duration or duration > 10 or not interval or interval < 0.1 or interval > 5
        or not cooldown or cooldown < 0.1 or cooldown > 5 or not cap or cap > 20 then return nil end
    return { key = "set:relequen", name = "harmful winds", cooldown = cooldown,
        trigger = { event = "relequen-weapon" }, effects = {}, stackRule = {
            duration = duration, interval = interval, cap = cap, amount = hits[1].amount, damageType = hits[1].damageType } }
end
function B.BerserkingWarrior(description)
    local text = plain(description)
    local rating, duration, cap = text:match("when you deal martial melee damage, your critical chance is increased by%s+([%d,]+) for%s+([%d%.]+) seconds, stacking up to%s+(%d+) times")
    local interval = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not interval and text:find("once every half second", 1, true) then interval = 0.5 end
    rating, duration, cap = rating and tonumber((rating:gsub(",", ""))), tonumber(duration), tonumber(cap)
    if not rating or rating <= 0 or rating > 2000 or not duration or duration <= 0 or duration > 30
        or not cap or cap < 2 or cap > 20 or not interval or interval < 0.1 or interval > 5 then return nil end
    return { key = "set:berserking-warrior", name = "berserking warrior", cooldown = interval,
        trigger = { event = "berserking-warrior" }, effects = {},
        berserkRule = { duration = duration, cap = cap, rating = rating } }
end
-- Hunter's Focus gains and losses have independent one-second gates.
function B.Kilt(description)
    local text = plain(description)
    local duration = tonumber(text:match("hunter's focus for%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("up to%s+(%d+)%s+stacks"))
    local rating = tonumber(text:match("critical chance by%s+(%d+)"))
    local crit = tonumber(text:match("critical damage by%s+([%d%.]+)%%"))
    local loss = tonumber(text:match("removes%s+(%d+)%s+stacks"))
    if duration ~= 20 or cap ~= 10 or not rating or rating <= 0 or rating > 200
        or not crit or crit <= 0 or crit > 5 or loss ~= 5
        or not text:find("dealing direct damage", 1, true) or not text:find("taking direct damage", 1, true)
        or not text:find("only gain 1 stack", 1, true) or not text:find("up to once per second", 1, true)
        or not text:find("removing harpooner's wading kilt removes all stacks", 1, true) then return nil end
    return { key = "set:harpooners-kilt", name = "hunter's focus", cooldown = 1,
        trigger = { event = "harpooners-kilt" }, effects = {},
        kiltRule = { duration = duration, cap = cap, rating = rating, crit = crit / 100, loss = loss } }
end
local function kiltEffects(state, rule, count, expires)
    local scale = state.stats and state.stats.critRatingScale or 0
    if count <= 0 then state.effects["set:harpooners-kilt:focus"] = nil; return 0, 0 end
    local chance, crit = count * rule.rating * scale, count * rule.crit
    state.effects["set:harpooners-kilt:focus"] = { expires = expires, critChanceBonus = chance, critBonus = crit }
    return chance, crit
end
function B.ProjectKilt(state, component, chance)
    local proc = state.procs and state.procs["set:harpooners-kilt"]
    local rule = proc and proc.kiltRule
    local class = component.damageClass or (component.kind == "dot" and "periodic" or "direct")
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or class ~= "direct"
        or component.isProc or component.statusEffect or component.pet or chance < (state.procConfidence or 0.8)
        or state.t < (state.procCooldowns[proc.key] or 0) then return false end
    CombatCueMechanics.Apply(state.stacks, { { key = proc.key, generate = 1, cap = rule.cap, duration = rule.duration } }, state.t)
    local stack = state.stacks[proc.key]
    state.procCooldowns[proc.key] = state.t + proc.cooldown
    kiltEffects(state, rule, stack.count, stack.expires)
    return true
end
function B.LoseKilt(state)
    local proc = state.procs and state.procs["set:harpooners-kilt"]
    local rule = proc and proc.kiltRule
    local stack = proc and state.stacks[proc.key]
    if not rule or not stack or stack.expires <= state.t then return end
    stack.count = math.max(0, stack.count - rule.loss)
    kiltEffects(state, rule, stack.count, stack.expires)
end
function B.RestoreKilt(state, observed)
    local proc = state.procs and state.procs["set:harpooners-kilt"]
    local rule = proc and proc.kiltRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0
        or not observed.reportedStacks or observed.reportedStacks <= 0 then return nil end
    local count = math.min(rule.cap, observed.reportedStacks)
    local remaining = math.min(rule.duration, observed.remaining)
    state.stacks, state.procCooldowns = state.stacks or {}, state.procCooldowns or {}
    state.stacks[proc.key] = { count = count, expires = remaining }
    state.procCooldowns[proc.key] = math.max(0, proc.cooldown - (rule.duration - remaining))
    return kiltEffects(state, rule, count, remaining)
end
function B.Acuity(description)
    local text = plain(description)
    local duration = tonumber(text:match("mechanical acuity for%s+([%d%.]+)%s+seconds"))
    local crit = tonumber(text:match("([%d%.]+)%% critical strike chance per stack"))
    local interval = tonumber(text:match("once every%s+([%d%.]+)%s+seconds?"))
    local cap = tonumber(text:match("stacking up to%s+(%d+)%s+times"))
    local lock = tonumber(text:match("again for%s+([%d%.]+)%s+seconds"))
    if not text:find("non critical damage", 1, true) or duration ~= 4 or interval ~= 1 or cap ~= 5
        or not crit or crit <= 0 or crit > 20 or not lock or lock < 20 or lock > 60 then return nil end
    return { key = "set:mechanical-acuity", name = "mechanical acuity", cooldown = interval,
        trigger = { event = "mechanical-acuity" }, effects = {},
        acuityRule = { duration = duration, crit = crit / 100, cap = cap, lock = lock } }
end
function B.AcuityAt(branches, time)
    local count = 0
    for _, branch in ipairs(branches or {}) do
        if branch.expires > time then count = count + branch.count * branch.weight end
    end
    return count
end
-- Branches retain independent expiry and lockout times. Bound the state size
-- and renormalize after dropping very small probabilities.
function B.AdvanceAcuity(branches, rule, time, probability)
    local merged, order = {}, {}
    local function add(count, expires, ready, lock, weight)
        if weight < 0.00001 then return end
        local key = string.format("%d:%.3f:%.3f:%.3f", count, expires, ready, lock)
        if not merged[key] then
            merged[key] = { count = count, expires = expires, ready = ready, lock = lock, weight = 0 }
            order[#order + 1] = key
        end
        merged[key].weight = merged[key].weight + weight
    end
    probability = math.max(0, math.min(1, probability or 0))
    for _, b in ipairs(branches or { { count = 0, expires = 0, ready = 0, lock = 0, weight = 1 } }) do
        local count, expires, ready, lock = b.count, b.expires, b.ready, b.lock
        if count > 0 and expires <= time then
            lock, count, expires, ready = (lock > 0 and lock or expires + rule.lock), 0, 0, 0
        end
        if count == 0 and lock <= time then lock = 0 end
        if time >= ready and time >= lock and probability > 0 then
            add(count, expires, ready, lock, b.weight * (1 - probability))
            local nextCount = math.min(rule.cap, count + 1)
            add(nextCount, time + rule.duration, time + 1,
                nextCount == rule.cap and time + rule.lock or 0, b.weight * probability)
        else add(count, expires, ready, lock, b.weight) end
    end
    table.sort(order, function(a, b)
        if merged[a].weight == merged[b].weight then return a < b end
        return merged[a].weight > merged[b].weight
    end)
    local result, total = {}, 0
    for i = 1, math.min(32, #order) do
        local b = merged[order[i]]
        result[#result + 1], total = b, total + b.weight
    end
    if total > 0 then for _, b in ipairs(result) do b.weight = b.weight / total end end
    return result
end
function B.ProjectAcuity(state, probability)
    local proc = state.procs and state.procs["set:mechanical-acuity"]
    local rule = proc and proc.acuityRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or probability <= 0 then return end
    local key = "set:mechanical-acuity:stacks"
    local effect = state.effects[key]
    local branches = B.AdvanceAcuity(effect and effect.acuityBranches, rule, state.t, probability)
    state.effects[key] = { expires = state.t + rule.duration + rule.lock + 1, acuityBranches = branches, acuityCrit = rule.crit }
end
function B.RestoreAcuity(state, observed, now)
    local proc = state.procs and state.procs["set:mechanical-acuity"]
    local rule = proc and proc.acuityRule
    if not rule then return nil end
    local count = observed and observed.reportedStacks
    local remaining = observed and observed.remaining
    if count and count > 0 and remaining and remaining > 0 then
        count = math.min(rule.cap, count)
        remaining = math.min(rule.duration, remaining)
        local gained = now - math.max(0, rule.duration - remaining)
        if not acuityObservation or count ~= acuityObservation.count then
            acuityObservation = { count = count, expires = now + remaining,
                lock = count >= rule.cap and gained + rule.lock or (acuityObservation and acuityObservation.lock or 0) }
        end
        state.effects["set:mechanical-acuity:stacks"] = { expires = remaining + rule.lock + 1,
            acuityCrit = rule.crit, acuityBranches = { { count = count, expires = remaining, ready = math.max(0, 1 - (rule.duration - remaining)),
                lock = math.max(0, (acuityObservation.lock or 0) - now), weight = 1 } } }
        return count * rule.crit
    end
    if acuityObservation and acuityObservation.expires <= now then
        if not acuityObservation.lock or acuityObservation.lock <= 0 then
            acuityObservation.lock = acuityObservation.expires + rule.lock
        end
        acuityObservation.count = 0
    end
    local lock = acuityObservation and math.max(0, (acuityObservation.lock or 0) - now) or 0
    if lock > 0 then
        state.effects["set:mechanical-acuity:stacks"] = { expires = lock + 1,
            acuityBranches = { { count = 0, expires = 0, ready = 0, lock = lock, weight = 1 } } }
    end
    return nil
end
function B.ProjectBerserking(state, component, chance)
    local proc = state.procs and state.procs["set:berserking-warrior"]
    local rule = proc and proc.berserkRule
    if not rule or not proc.activeBars or not proc.activeBars[state.bar] or not component.martialMelee
        or component.isProc or component.pet or chance < (state.procConfidence or 0.8)
        or state.t < (state.procCooldowns[proc.key] or proc.readyAt or 0) then return false end
    CombatCueMechanics.Apply(state.stacks, { { key = proc.key, generate = 1, cap = rule.cap, duration = rule.duration } }, state.t)
    local stack = state.stacks[proc.key]
    state.procCooldowns[proc.key] = state.t + proc.cooldown
    state.effects["set:berserking-warrior:critical"] = { expires = stack.expires,
        critChanceBonus = stack.count * rule.rating * (state.stats.critRatingScale or 0), projected = true }
    return true
end
function B.RestoreBerserking(state, observed)
    local proc = state.procs and state.procs["set:berserking-warrior"]
    local rule = proc and proc.berserkRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return nil end
    local count = math.min(rule.cap, math.max(0, observed.stacks or 1))
    local bonus = count * rule.rating * (state.stats.critRatingScale or 0)
    state.stacks = state.stacks or {}
    state.stacks[proc.key] = { count = count, expires = observed.remaining }
    state.effects["set:berserking-warrior:critical"] = { expires = observed.remaining, critChanceBonus = bonus }
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[proc.key] = math.max(0, proc.cooldown - (rule.duration - observed.remaining))
    return bonus
end
function B.Tzogvin(description)
    local text = plain(description)
    local rating = tonumber(text:match("critical chance by%s+(%d+)"))
        or tonumber(text:match("weapon and spell critical by%s+(%d+)"))
    local duration = tonumber(text:match("stack of precision.-for%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("up to%s+(%d+)%s+stacks"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if not cooldown and text:find("once every half second", 1, true) then cooldown = 0.5 end
    if not rating or rating <= 0 or rating > 2000 or not duration or duration <= 0 or duration > 15
        or not cap or cap < 2 or cap > 20 or not cooldown or cooldown < 0.1 or cooldown > 5
        or not text:find("critical damage", 1, true) or not text:find("minor force", 1, true) then return nil end
    return { key = "set:tzogvin", name = "precision", cooldown = cooldown, effects = {},
        trigger = { event = "tzogvin-critical" }, tzogvinRule = { duration = duration, cap = cap, rating = rating } }
end
local function tzogvinEffects(state, rule, count, expires)
    local scale = state.stats and state.stats.critRatingScale or 0
    state.effects["set:tzogvin:precision"] = { expires = expires, critChanceBonus = count * rule.rating * scale }
    if count >= rule.cap then
        state.effects["set:tzogvin:force"] = { trackName = "minor force", expires = expires, critBonus = 0.10 }
    end
end
function B.RestoreTzogvin(state, observed, scale)
    local proc = state.procs and state.procs["set:tzogvin"]
    local rule = proc and proc.tzogvinRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return end
    local count = math.min(rule.cap, math.max(0, observed.stacks or 1))
    state.stacks = state.stacks or {}
    state.stacks[proc.key] = { count = count, expires = observed.remaining }
    tzogvinEffects(state, rule, count, observed.remaining)
    local bonus = count * rule.rating * (scale or 0)
    state.effects["set:tzogvin:precision"].critChanceBonus = bonus
    state.procCooldowns = state.procCooldowns or {}
    state.procCooldowns[proc.key] = math.max(0, proc.cooldown - (rule.duration - observed.remaining))
    return bonus
end
function B.ProjectTzogvin(state, bar, chance)
    local proc = state.procs and state.procs["set:tzogvin"]
    local rule = proc and proc.tzogvinRule
    if not rule or not proc.activeBars or not proc.activeBars[bar] or chance <= 0
        or state.t < (state.procCooldowns[proc.key] or 0) then return end
    CombatCueMechanics.GenerateChance(state.stacks, proc.key, math.min(1, chance), rule.cap, state.t, state.procConfidence or 0.8)
    local stack = state.stacks[proc.key]
    stack.expires = state.t + rule.duration
    state.procCooldowns[proc.key] = state.t + proc.cooldown
    tzogvinEffects(state, rule, stack.count, stack.expires)
end
-- Rallying Cry is gated by Battle Spirit. The tooltip supplies the values;
-- nearby affected group members are an explicit user estimate.
function B.RallyingCry(description)
    local text = plain(description):gsub("weapon and spell damage,", "weapon and spell damage")
    local power, resistance, duration = text:match("^when your healing critically strikes while battle spirit is active, you and group members within 12 meters of you gain ([%d,]+) critical resistance and ([%d,]+) weapon and spell damage for ([%d%.]+) seconds")
    if power then power, resistance = resistance, power
    else
        power, resistance, duration = text:match("^while battle spirit is active, critically healing yourself or an ally causes you and up to 11 other group members within 12 meters to gain ([%d,]+) weapon and spell damage and ([%d,]+) critical resistance for ([%d%.]+) seconds")
    end
    local powerStep = text:match("each group member affected reduces the weapon and spell damage by ([%d,]+)")
    local resistStep = text:match("critical resistance by ([%d,]+)")
    local cooldown = tonumber(text:match("this effect can occur once every ([%d%.]+) seconds"))
    local function number(raw) return raw and tonumber((raw:gsub(",", ""))) end
    power, resistance, duration = number(power), number(resistance), tonumber(duration)
    powerStep, resistStep = number(powerStep), number(resistStep)
    if not power or power <= 0 or power > 5000 or not resistance or resistance <= 0 or resistance > 10000
        or not duration or duration <= 0 or duration > 60 or not cooldown or cooldown < 1 or cooldown > 120
        or not powerStep or powerStep <= 0 or powerStep > power or not resistStep or resistStep <= 0 or resistStep > resistance then return nil end
    return { key = "set:rallying-cry", name = "rallying cry", cooldown = cooldown,
        trigger = { event = "heal", critical = true, battleSpirit = true },
        rallyingRule = { power = power, resistance = resistance, powerStep = powerStep, resistStep = resistStep },
        effects = { { kind = "buff", key = "set:rallying-cry:buff", trackName = "rallying cry",
            duration = duration, powerBonus = power, critResistanceBonus = resistance } } }
end
function B.ConfigureRallyingCry(state, members)
    local proc = state.procs and state.procs["set:rallying-cry"]
    if not proc or not proc.rallyingRule then return end
    local rule, buff = proc.rallyingRule, proc.effects[1]
    members = math.max(0, math.min(11, math.floor(members or 0)))
    buff.powerBonus = math.max(0, rule.power - rule.powerStep * members)
    buff.critResistanceBonus = math.max(0, rule.resistance - rule.resistStep * members)
end
function B.RestoreRallyingCry(state, observed)
    local proc = state.procs and state.procs["set:rallying-cry"]
    local buff = proc and proc.effects[1]
    if not buff or not observed or not observed.remaining or observed.remaining <= 0 then return nil end
    state.effects[buff.key] = { trackName = buff.trackName, expires = math.min(buff.duration, observed.remaining),
        powerBonus = buff.powerBonus, critResistanceBonus = buff.critResistanceBonus }
    proc.readyAt = math.max(0, proc.cooldown - (buff.duration - observed.remaining))
    return buff.critResistanceBonus
end
function B.Kinras(description)
    local text = plain(description)
    local duration = tonumber(text:match("stack of burning heart for%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("up to%s+(%d+)%s+stacks"))
    if not duration or duration <= 0 or duration > 15 or not cap or cap < 2 or cap > 10
        or not text:find("light or heavy attack", 1, true)
        or not text:find("major berserk", 1, true) then return nil end
    return { key = "set:kinras", name = "burning heart", cooldown = 0, effects = {},
        trigger = { event = "kinras-weapon" }, kinrasRule = { duration = duration, cap = cap } }
end
function B.Zens(description)
    local text = plain(description)
    local duration = tonumber(text:match("touch of z'en on enemies for%s+([%d%.]+)%s+seconds"))
    local perDot = tonumber(text:match("([%d%.]+)%%%s+more damage for each damage over time"))
    local cap = tonumber(text:match("up to%s+([%d%.]+)%%"))
    if not text:find("light attacks apply", 1, true) or not duration or duration <= 0 or duration > 60
        or not perDot or perDot <= 0 or perDot > 5 or not cap or cap < perDot or cap > 10 then return nil end
    return { key = "set:zens", name = "touch of z'en", cooldown = 0, effects = {},
        trigger = { event = "zens-light" }, zenRule = { duration = duration,
            perDot = perDot / 100, cap = math.floor(cap / perDot) } }
end
local function zenMark(state, rule, expires, projected)
    state.effects = state.effects or {}
    state.effects["set:zens:touch"] = { target = true, trackName = "touch of z'en",
        expires = expires, zenRule = rule, projected = projected }
end
function B.ProjectZens(state, bar, chance)
    local proc = state.procs and state.procs["set:zens"]
    local rule = proc and proc.zenRule
    if not rule or not proc.activeBars or not proc.activeBars[bar] or not chance or chance <= 0 then return end
    chance = math.min(1, chance)
    if state.randomState then
        if not CombatCueProbability.Roll(state.randomState, chance) then return end
    elseif chance < 1 then
        local accumulated = 1 - (1 - (state.procProbability[proc.key] or 0)) * (1 - chance)
        state.procProbability[proc.key] = accumulated
        if accumulated < (state.procConfidence or 0.8) then return end
        state.procProbability[proc.key] = nil
    end
    zenMark(state, rule, state.t + rule.duration, true)
end
function B.ObserveZens(target, bar, english, now)
    if not CombatCueState.Finite(target) or target <= 0 or not CombatCueState.Finite(now) then return end
    local proc = B.Sets(bar, english)["set:zens"]
    if not proc or not proc.zenRule then return end
    local count, oldestId, oldest = 0, nil, math.huge
    for id, entry in pairs(zenObservations) do
        if entry.expires <= now then zenObservations[id] = nil
        else
            count = count + 1
            if entry.expires < oldest then oldestId, oldest = id, entry.expires end
        end
    end
    if not zenObservations[target] and count >= 16 and oldestId then zenObservations[oldestId] = nil end
    zenObservations[target] = { expires = now + proc.zenRule.duration }
end
function B.RestoreZens(snapshot, target, now)
    local entry = target and zenObservations[target]
    local proc = snapshot.procs and snapshot.procs["set:zens"]
    if entry and entry.expires > now and proc and proc.zenRule then
        zenMark(snapshot, proc.zenRule, entry.expires - now, false)
    end
end
function B.RestoreKinras(state, observed)
    local proc = state.procs and state.procs["set:kinras"]
    local rule = proc and proc.kinrasRule
    if not rule or not observed or not observed.remaining or observed.remaining <= 0 then return end
    local count = math.min(rule.cap, math.max(0, observed.stacks or 1))
    state.stacks = state.stacks or {}
    state.stacks[proc.key] = { count = count, expires = observed.remaining }
    if count >= rule.cap then
        state.effects["set:kinras:berserk"] = { trackName = "major berserk",
            expires = observed.remaining, damageMultiplier = 1.10 }
    end
end
function B.ProjectKinras(state, bar, chance)
    local proc = state.procs and state.procs["set:kinras"]
    local rule = proc and proc.kinrasRule
    if not rule or not proc.activeBars or not proc.activeBars[bar] or chance <= 0 then return end
    CombatCueMechanics.GenerateChance(state.stacks, proc.key, chance, rule.cap, state.t, state.procConfidence or 0.8)
    local stack = state.stacks[proc.key]
    stack.expires = state.t + rule.duration
    if stack.count >= rule.cap then
        state.effects["set:kinras:berserk"] = { trackName = "major berserk",
            expires = stack.expires, damageMultiplier = 1.10, projected = true }
    end
end
function B.Kjalnar(description)
    local text = plain(description)
    local duration = tonumber(text:match("bone stack on them for%s+([%d%.]+)%s+seconds"))
    local interval = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("at%s+(%d+)%s+stacks"))
    local delay = tonumber(text:match("attacks your enemy after%s+([%d%.]+)%s+second"))
    local immunity = tonumber(text:match("immune to kjalnar's nightmare stacks for%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if not duration or duration <= 0 or duration > 10 or not interval or interval < 0.1 or interval > 5
        or not cap or cap < 2 or cap > 10 or not delay or delay <= 0 or delay > 5
        or not immunity or immunity <= 0 or immunity > 15 or not hits or #hits ~= 1
        or not text:find("light attack", 1, true) or not text:find("cannot be stunned", 1, true) then return nil end
    return { key = "set:kjalnar", name = "kjalnar's nightmare", cooldown = interval,
        trigger = { event = "kjalnar-light" }, effects = {}, boneRule = { duration = duration, cap = cap,
            delay = delay, immunity = immunity, amount = hits[1].amount, damageType = hits[1].damageType } }
end
-- Consume the target's stacks on the final light attack. Damage requires an
-- explicitly identified stun-immune target.
function B.ProjectKjalnar(state, bar, chance)
    local proc = state.procs and state.procs["set:kjalnar"]
    if not proc or not proc.boneRule or not proc.activeBars or not proc.activeBars[bar] or chance <= 0 then return end
    local rule, key, t = proc.boneRule, proc.key, state.t
    state.boneReady = state.boneReady or {}
    if t < (state.boneReady[key] or 0) then return end
    local stackKey = "bone:" .. key
    CombatCueMechanics.GenerateChance(state.stacks, stackKey, chance, rule.cap, t, state.procConfidence or 0.8)
    state.stacks[stackKey].expires = t + rule.duration
    state.boneReady[key] = t + proc.cooldown
    if CombatCueMechanics.Count(state.stacks, stackKey, t) < rule.cap then return end
    CombatCueMechanics.Apply(state.stacks, { { key = stackKey, consumeAll = true } }, t)
    state.boneReady[key] = t + rule.delay + rule.immunity
    if state.target.controlImmune == true then
        state.pending[#state.pending + 1] = { time = t + rule.delay, sourceId = key, key = key,
            component = { kind = "direct", amount = rule.amount, damageType = rule.damageType,
                canCrit = false, isProc = true, procSource = "set" }, multiplier = 1 }
    end
end
-- Track observed player light attacks on a bounded set of targets. These are
-- inferred stacks because other players can grant immunity independently.
function B.ObserveKjalnar(targetId, bar, english, now)
    if not CombatCueState.Finite(targetId) or targetId <= 0 then return end
    local proc = B.Sets(bar, english)["set:kjalnar"]
    if not proc or not proc.boneRule then return end
    local count, oldestId, oldest = 0, nil, math.huge
    for id, entry in pairs(boneObservations) do
        if now - entry.seen > 20 then boneObservations[id] = nil
        else
            count = count + 1
            if entry.seen < oldest then oldestId, oldest = id, entry.seen end
        end
    end
    if not boneObservations[targetId] and count >= 16 then boneObservations[oldestId] = nil end
    local entry = boneObservations[targetId] or { count = 0, ready = 0, expires = 0 }
    boneObservations[targetId] = entry
    entry.seen = now
    if now < entry.ready then return end
    if now >= entry.expires then entry.count = 0 end
    entry.count, entry.expires, entry.ready = entry.count + 1, now + proc.boneRule.duration, now + proc.cooldown
    if entry.count >= proc.boneRule.cap then
        entry.fireAt = now + proc.boneRule.delay
        entry.count, entry.ready = 0, now + proc.boneRule.delay + proc.boneRule.immunity
    end
end
function B.ResetKjalnar() boneObservations = {} end
function B.RestoreKjalnar(snapshot, targetId, now)
    local entry = targetId and boneObservations[targetId]
    if not entry or not snapshot.procs or not snapshot.procs["set:kjalnar"] then return end
    local proc = snapshot.procs["set:kjalnar"]
    snapshot.boneReady = { ["set:kjalnar"] = math.max(0, entry.ready - now) }
    if entry.expires > now and entry.count > 0 then
        snapshot.stacks = snapshot.stacks or {}
        snapshot.stacks["bone:set:kjalnar"] = { count = entry.count, expires = entry.expires - now }
    end
    if entry.fireAt and entry.fireAt > now and snapshot.target and snapshot.target.controlImmune == true then
        snapshot.pending = snapshot.pending or {}
        snapshot.pending[#snapshot.pending + 1] = { time = entry.fireAt - now, sourceId = proc.key, key = proc.key,
            component = { kind = "direct", amount = proc.boneRule.amount, damageType = proc.boneRule.damageType,
                canCrit = false, isProc = true, procSource = "set" }, multiplier = 1 }
    end
end
function B.Tremorscale(description)
    local text = plain(description)
    local delay = tonumber(text:match("after%s+([%d%.]+)%s+second"))
    local armor = tonumber(((text:match("reducing their armor by%s+([%d,]+)") or ""):gsub(",", "")))
    local duration = tonumber(text:match("armor by%s+[%d,]+%s+for%s+([%d%.]+)%s+seconds"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    local hits = CombatCueDefinitions.Hits(description)
    if delay ~= 1 or armor ~= 880 or duration ~= 15 or cooldown ~= 10 or not hits or #hits ~= 1
        or hits[1].damageType ~= "physical" or not text:find("activate a taunt ability", 1, true)
        or not text:find("higher of your physical or spell resistance", 1, true) then return nil end
    return { key = "set:tremorscale", name = "tremorscale", cooldown = cooldown, delay = delay,
        trigger = { event = "taunt" }, effects = {
            { kind = "direct", amount = hits[1].amount, damageType = "physical", delay = delay, targetMode = "area",
                isProc = true, procSource = "set", armorScale = true },
            { kind = "debuff", key = "set:tremorscale:armor", duration = duration, delay = delay,
                armorReduction = armor, target = true, targetMode = "area" } } }
end
function B.ConfigureTremorscale(state, observed)
    local proc = state.procs and state.procs["set:tremorscale"]
    if not proc then return end
    local armor = state.stats and state.stats.armor
    if armor and armor > 0 and proc.effects[1] then proc.effects[1].armorScaleBaseline = armor end
    if observed and observed.mine and observed.remaining and observed.remaining > 0 then
        local debuff = proc.effects[2]
        state.effects[debuff.key] = { expires = math.min(debuff.duration, observed.remaining), target = true,
            armorReduction = debuff.armorReduction, trackName = "tremorscale" }
    end
end
function B.Yolnahkriin(description)
    local text = plain(description)
    local duration = tonumber(text:match("minor courage for%s+([%d%.]+)%s+seconds"))
    local power = tonumber(text:match("weapon and spell damage by%s+([%d,]+)"))
    local cooldown = tonumber(text:match("once every%s+([%d%.]+)%s+seconds"))
    if duration ~= 15 or power ~= 215 or cooldown ~= 8 or not text:find("when you taunt an enemy", 1, true) then return nil end
    local buff = CombatCueEffects.NamedBuff("minor courage", duration)
    buff.isProc, buff.procSource = true, "set"
    return { key = "set:yolnahkriin", name = "claw of yolnahkriin", cooldown = cooldown,
        trigger = { event = "taunt" }, effects = { buff } }
end
function B.Markyn(description)
    local text = plain(description)
    local power, armor, pieces = text:match("^gain%s+([%d,]+)%s+weapon and spell damage and%s+([%d,]+)%s+armor for every set you are wearing%s+([%d,]+)%s+or more pieces of[%.!]?%s*$")
    power, armor, pieces = tonumber(power), tonumber(armor), tonumber(pieces)
    if power ~= 100 or armor ~= 1157 or pieces ~= 3 then return nil end
    return { key = "set:markyn", name = "markyn ring of majesty", cooldown = 0, effects = {}, trigger = { event = "passive" },
        markynRule = { power = power, armor = armor, pieces = pieces } }
end
function B.RestoreMarkyn(state, gear)
    local proc = state.procs and state.procs["set:markyn"]
    if not proc or not proc.markynRule or not gear then return end
    for bar, active in pairs(proc.activeBars or {}) do
        if active and gear.bars and gear.bars[bar] then
            local count = 0
            for _, set in pairs(gear.bars[bar].sets or {}) do
                if not set.suppressed and (set.total or 0) >= proc.markynRule.pieces then count = count + 1 end
            end
            count = math.min(3, count)
            state.effects["set:markyn:" .. tostring(bar)] = { expires = 1000000, slotted = true, activeBars = { [bar] = true },
                powerBonus = count * proc.markynRule.power, armorBonus = count * proc.markynRule.armor }
        end
    end
end
function B.Pearlescent(description)
    local text = plain(description)
    local power = tonumber(text:match("weapon and spell damage by up to%s+([%d,]+)"))
    local reduction = tonumber(text:match("damage reduction from non%-player enemies out of%s+([%d%.]+)%%"))
    if not power or power <= 0 or power > 500 or reduction ~= 66
        or not text:find("group members that are alive", 1, true) or not text:find("group members that are dead", 1, true) then return nil end
    return { key = "set:pearlescent", name = "pearlescent ward", cooldown = 0, effects = {}, trigger = { event = "passive" },
        pearlescentRule = { power = power, reduction = reduction / 100 } }
end
function B.RestorePearlescent(state)
    local proc = state.procs and state.procs["set:pearlescent"]
    if not proc or not proc.pearlescentRule or state.groupAllyCount == nil or state.groupDeadCount == nil then return end
    local size = 1 + math.max(0, math.min(11, state.groupAllyCount))
    local dead = math.max(0, math.min(size - 1, state.groupDeadCount))
    local rule = proc.pearlescentRule
    state.effects["set:pearlescent"] = { expires = 1000000, slotted = true, activeBars = proc.activeBars,
        powerBonus = rule.power * (size - dead) / size, monsterTakenMultiplier = 1 - rule.reduction * dead / size }
end
function B.SeaSerpent(description)
    local text = plain(description)
    local reduction = tonumber(text:match("at full health, you gain%s+([%d%.]+)%% damage reduction"))
    local duration = tonumber(text:match("serpent's rebuke for%s+([%d%.]+)%s+seconds"))
    if reduction ~= 40 or duration ~= 10 or not text:find("after taking damage", 1, true)
        or not text:find("major berserk and major courage", 1, true)
        or not text:find("does not apply while serpent's rebuke is active", 1, true) then return nil end
    return { key = "set:sea-serpent", name = "sea-serpent's coil", cooldown = 0, effects = {}, trigger = { event = "passive" },
        seaSerpentRule = { reduction = reduction / 100, duration = duration } }
end
function B.RestoreSeaSerpent(state, observed)
    local proc = state.procs and state.procs["set:sea-serpent"]
    if not proc or not proc.seaSerpentRule then return end
    state.effects[proc.key] = { expires = 1000000, slotted = true, activeBars = proc.activeBars, seaSerpentRule = proc.seaSerpentRule }
    if observed and observed.remaining and observed.remaining > 0 then B.TriggerSeaSerpent(state, observed.remaining, 0) end
end
function B.TriggerSeaSerpent(state, duration, time)
    state.effects["set:serpents-rebuke"] = { expires = time + duration }
    for _, name in ipairs({ "major berserk", "major courage" }) do
        local buff = CombatCueEffects.NamedBuff(name, duration)
        buff.expires, buff.appliedAt, buff.projected = time + duration, time, true
        state.effects[buff.key] = buff
    end
end
function B.Draugrkin(description)
    local text = plain(description):gsub("%s+", " ")
    local damage, healing = text:match("^increases your damage done by%s+([%d,]+) but reduces your healing received by%s+([%d%.]+)%%[%.!]%s*the bonuses are halved against targets with battle spirit[%.!]?%s*$")
    damage, healing = damage and tonumber((damage:gsub(",", ""))), tonumber(healing)
    if not damage or damage <= 0 or damage > 1000 or not healing or healing <= 0 or healing > 50 then return nil end
    return { key = "set:draugrkin", name = "draugrkin's grip", cooldown = 0, effects = {},
        trigger = { event = "passive" }, draugrkinRule = { damage = damage, healing = healing / 100 } }
end
function B.RestoreDraugrkin(state)
    local proc = state.procs and state.procs["set:draugrkin"]
    if not proc or not proc.draugrkinRule then return end
    state.effects = state.effects or {}
    state.effects[proc.key] = { expires = 1000000, activeBars = proc.activeBars, draugrkinRule = proc.draugrkinRule }
end
function B.Titanborn(description)
    local text = plain(description):gsub("%s+", " ")
    local power, pen = text:match("^adds%s+([%d,]+)%s+weapon and spell damage and%s+([%d,]+)%s+offensive penetration[%.!]%s*while in combat, this bonus doubles when you are under 75%% health and quadruples when you are under 50%% health[%.!]?%s*$")
    power, pen = power and tonumber((power:gsub(",", ""))), pen and tonumber((pen:gsub(",", "")))
    if not power or power <= 0 or power > 1000 or not pen or pen <= 0 or pen > 5000 then return nil end
    return { key = "set:titanborn", name = "titanborn strength", cooldown = 0, effects = {},
        trigger = { event = "passive" }, titanbornRule = { power = power, penetration = pen } }
end
function B.RestoreTitanborn(state)
    local proc = state.procs and state.procs["set:titanborn"]
    if not proc or not proc.titanbornRule then return end
    state.effects = state.effects or {}
    state.effects[proc.key] = { expires = 1000000, activeBars = proc.activeBars,
        titanbornRule = proc.titanbornRule, inCombat = state.inCombat == true }
end
function B.Bahsei(description)
    local text = plain(description)
    local maximum = tonumber(text:match("damage done against monsters by up to%s+([%d%.]+)%%"))
    local threshold = tonumber(text:match("reaching the maximum at%s+([%d%.]+)%% magicka"))
    if not maximum or maximum <= 0 or maximum > 100 or not threshold or threshold <= 0 or threshold >= 100
        or not text:find("missing magicka", 1, true) then return nil end
    return { key = "set:bahsei", name = "bahsei's mania", cooldown = 0, effects = {}, trigger = { event = "passive" },
        resourceScaledMonster = { pool = "magicka", maximum = maximum / 100, threshold = threshold / 100 } }
end
function B.CoralRiptide(description)
    local text = plain(description)
    local raw = text:match("weapon and spell damage by up to%s+([%d,]+)")
    local maximum = raw and tonumber((raw:gsub(",", "")))
    local threshold = tonumber(text:match("reaching the maximum at%s+([%d%.]+)%% stamina"))
    if not maximum or maximum <= 0 or not threshold or threshold <= 0 or threshold >= 100
        or not text:find("missing stamina", 1, true) then return nil end
    return { key = "set:coral", name = "coral riptide", cooldown = 0, effects = {}, trigger = { event = "passive" },
        resourceScaledPower = { pool = "stamina", maximum = maximum, threshold = threshold / 100 } }
end
function B.RestoreCoral(state)
    local proc = state.procs and state.procs["set:coral"]
    if proc and proc.resourceScaledPower then
        state.effects[proc.key] = { expires = 1000000, activeBars = proc.activeBars,
            resourceScaledPower = proc.resourceScaledPower }
    end
end
function B.RestoreBahsei(state)
    local proc = state.procs and state.procs["set:bahsei"]
    if proc and proc.resourceScaledMonster then
        state.effects[proc.key] = { expires = 1000000, activeBars = proc.activeBars,
            resourceScaledMonster = proc.resourceScaledMonster }
    end
end
local function windEffect(rule, t, duration, stacks)
    return { expires = t + duration, nextTick = t + rule.interval, interval = rule.interval,
        stackCount = stacks, appliedAt = t, projected = true, target = true, sourceId = "set:relequen",
        component = { kind = "direct", damageClass = "periodic", targetMode = "single", amount = rule.amount,
            damageType = rule.damageType, isProc = true, procSource = "set" } }
end
function B.RestoreRelequen(state, observed)
    local proc = state.procs and state.procs["set:relequen"]
    if not proc or not proc.stackRule or not observed or not observed.mine or observed.remaining <= 0 then return end
    local rule = proc.stackRule
    state.effects[proc.key] = windEffect(rule, 0, observed.remaining, math.min(rule.cap, observed.stacks or 1))
    state.effects[proc.key].projected = false
end
function B.ProjectRelequen(state, bar, chance)
    local proc = state.procs and state.procs["set:relequen"]
    if not proc or not proc.stackRule or not proc.activeBars or not proc.activeBars[bar] or chance <= 0 then return end
    local rule, old = proc.stackRule, state.effects[proc.key]
    if old and old.expires > state.t and state.t - (old.lastAttempt or -math.huge) < proc.cooldown then return end
    local duration = state.target.kind == "player" and 1 or rule.duration
    if not old or old.expires <= state.t then
        old = windEffect(rule, state.t, duration, 0)
        state.effects[proc.key] = old
    end
    -- Fractional stacks approximate independent weave success and refresh uptime.
    old.stackCount = math.min(rule.cap, (old.stackCount or 0) + chance)
    old.expires, old.lastAttempt, old.projected = state.t + duration, state.t, true
end
-- Arena weapon modifiers attach to the cast. The tooltip baseline is the
-- currently active bar; the alternate bar is estimated from its set.
-- Update 51 direct-damage arena bonus. The official cap is reached at
-- 6,666 Weapon or Spell Damage. Linear scaling is an estimate.
function B.SpectralRule(description)
    local text = plain(description)
    if not text:find("activating blade cloak while in combat", 1, true)
        or not text:find("whenever blade cloak deals damage", 1, true)
        or not text:find("reducing your damage taken and increasing your damage done", 1, true) then return nil end
    local duration = tonumber(text:match("deals damage for%s+([%d%.]+)%s+seconds"))
    local percent = tonumber(text:match("damage done by%s+([%d%.]+)%%"))
    if duration ~= 2 or percent ~= 6 then return nil end
    return { duration = duration, bonus = percent / 100 }
end
function B.ProjectSpectralCloak(state, bar, sourceId, chance)
    if CombatCuePatch51.Family(sourceId) ~= "bladecloak" then return end
    local rule = state.arenaBonuses and (state.arenaBonuses[bar] or {}).spectral
    if not rule then return end
    chance = CombatCueState.Clamp(chance or 1, 0, 1)
    local previous = state.effects["set:spectral-cloak"]
    local uptime = previous and previous.expires > state.t and (previous.spectralChance or 1) or 0
    chance = 1 - (1 - chance) * (1 - uptime)
    state.effects["set:spectral-cloak"] = { expires = state.t + rule.duration, trackName = "spectral cloak",
        spectralChance = chance, damageMultiplier = 1 + rule.bonus * chance,
        damageTakenMultiplier = 1 - rule.bonus * chance, projected = true }
end
function B.RestoreSpectralCloak(snapshot, names)
    local visible = names and names["spectral cloak"]
    if not visible or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0
        or visible.remaining > 2.05 then return false end
    local rule
    for _, bar in pairs(snapshot.arenaBonuses or {}) do if bar.spectral then rule = bar.spectral; break end end
    if not rule then return false end
    snapshot.effects["set:spectral-cloak"] = { expires = math.min(rule.duration, visible.remaining),
        trackName = "spectral cloak", damageMultiplier = 1 + rule.bonus, damageTakenMultiplier = 1 - rule.bonus }
    return true
end
function B.MercilessRule(description)
    local text = plain(description)
    if not text:find("activating critical charge", 1, true)
        or not text:find("direct damage attacks", 1, true)
        or not text:find("scales off the higher", 1, true) then return nil end
    local duration = tonumber(text:match("for%s+([%d%.]+)%s+seconds"))
    local cap = tonumber(text:match("up to a maximum of%s+([%d%.]+)%%"))
    if duration ~= 18 or cap ~= 12 then return nil end
    return { duration = duration, maximum = cap / 100, capPower = 6666 }
end
function B.MercilessAmount(rule, stats)
    if not rule then return 0 end
    local power = math.max(stats.weaponDamage or 0, stats.spellDamage or 0)
    return rule.maximum * math.max(0, math.min(1, power / rule.capPower))
end
function B.ActivateMerciless(state, action)
    local family = CombatCuePatch51.Family(action.id)
    local rule = state.arenaBonuses and (state.arenaBonuses[action.bar] or {}).merciless
    if not rule or (family ~= "charge" and family ~= "stampede") then return end
    state.effects["set:merciless:direct"] = { expires = state.t + rule.duration, appliedAt = state.t,
        directDamageBonus = B.MercilessAmount(rule, state.stats), projected = true }
end
function B.RestoreMerciless(snapshot, names)
    local visible = names and (names["merciless charge"] or names["perfected merciless charge"])
    if not visible or not CombatCueState.Finite(visible.remaining) or visible.remaining <= 0
        or visible.remaining > 18.05 then return end
    local rule
    for _, bar in pairs(snapshot.arenaBonuses or {}) do if bar.merciless then rule = bar.merciless; break end end
    if not rule then return end
    snapshot.effects["set:merciless:direct"] = { expires = math.min(18, visible.remaining),
        directDamageBonus = B.MercilessAmount(rule, snapshot.stats), trackName = "merciless charge" }
end
function B.Arena(bar, english)
    local equipment = CombatCueEquipment.Get()
    if arenaGear ~= equipment or arenaLanguage ~= english then
        arenaGear, arenaLanguage, arenaBars = equipment, english, {}
    end
    if arenaBars[bar] then return arenaBars[bar] end
    local result = {}
    arenaBars[bar] = result
    if not english then return result end
    local gear = CombatCueEquipment.Bar(bar)
    for _, set in pairs(gear and gear.sets or {}) do
        local name = plain(set.name)
        if not set.suppressed and (name == "spectral cloak" or name == "perfected spectral cloak") then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 2 and not bonus.perfected then
                    result.spectral = B.SpectralRule(bonus.description) or result.spectral
                end
            end
        end
        if not set.suppressed and (name == "merciless charge" or name == "perfected merciless charge") then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 2 and not bonus.perfected then
                    result.merciless = B.MercilessRule(bonus.description) or result.merciless
                end
            end
        end
        if name == "crushing wall" or name == "perfected crushing wall" then
            for _, bonus in pairs(set.bonuses) do
                if bonus.active then
                    local raw = plain(bonus.description):match("damage wall of elements deals by%s+([%d,]+)")
                    if raw then result.wall = tonumber((raw:gsub(",", ""))) end
                end
            end
        end
    end
    return result
end
local function describeSetProc(proc, id, name, required, custom)
    proc.setId, proc.requiredPieces, proc.targetApi = id, required, 101051
    proc.evidence = custom and { status = "local definition" } or B.SetSource(name) or { status = "unverified" }
    return proc
end
function B.Sets(bar, english)
    if setsLanguage ~= english then setsByBar, setsLanguage = {}, english end
    if setsByBar[bar] then return setsByBar[bar] end
    local procs = {}
    setsByBar[bar] = procs
    local gear = CombatCueEquipment and CombatCueEquipment.Bar(bar)
    for id, set in pairs(gear and gear.sets or {}) do
        local custom = B.registered[id]
        if not set.suppressed and custom and set.total >= (custom.pieces or 5) then
            local proc = CombatCueState.Copy(custom)
            proc.key = proc.key or "set:" .. tostring(id)
            for _, effect in ipairs(proc.effects) do effect.isProc, effect.procSource = true, "set" end
            describeSetProc(proc, id, set.name, custom.pieces or 5, true)
            procs[proc.key] = proc
        elseif not set.suppressed and english and plain(set.name) == "clever alchemist" then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    local rule = B.CleverAlchemist(bonus.description)
                    if rule then
                        local proc = { key = "set:clever-alchemist", name = "clever alchemist", cooldown = 0,
                            trigger = { event = "manual-potion" }, effects = {}, cleverRule = rule }
                        describeSetProc(proc, id, set.name, 5, false)
                        procs[proc.key] = proc
                    end
                end
            end
        elseif not set.suppressed and english and plain(set.name) == "elemental succession" then
            for _, bonus in pairs(set.bonuses or {}) do
                if bonus.active and bonus.required == 5 and not bonus.perfected then
                    local proc = B.ElementalSuccession(bonus.description)
                    if proc then
                        describeSetProc(proc, id, set.name, 5, false)
                        procs[proc.key] = proc
                    end
                end
            end
        elseif not set.suppressed and english and (plain(set.name) == "legacy of karth" or plain(set.name) == "sul-xan's torment" or plain(set.name) == "perfected sul-xan's torment"
            or plain(set.name) == "tremorscale" or plain(set.name) == "claw of yolnahkriin" or plain(set.name) == "perfected claw of yolnahkriin" or plain(set.name) == "markyn ring of majesty" or plain(set.name) == "pearlescent ward" or plain(set.name) == "perfected pearlescent ward" or plain(set.name) == "sea-serpent's coil" or plain(set.name) == "mechanical acuity" or plain(set.name) == "harpooner's wading kilt" or plain(set.name) == "berserking warrior" or plain(set.name) == "armor of truth" or plain(set.name) == "the morag tong" or plain(set.name) == "ansuul's torment"
            or plain(set.name) == "perfected ansuul's torment" or plain(set.name) == "pillar of nirn"
            or plain(set.name) == "pillager's profit" or plain(set.name) == "perfected pillager's profit"
            or plain(set.name) == "roaring opportunist" or plain(set.name) == "perfected roaring opportunist"
            or plain(set.name) == "storm master" or plain(set.name) == "noble duelist's silks" or plain(set.name) == "viper's sting"
            or plain(set.name) == "infallible mage" or plain(set.name) == "twice-fanged serpent" or plain(set.name) == "queen's elegance" or plain(set.name) == "undaunted infiltrator" or plain(set.name) == "undaunted unweaver"
or plain(set.name) == "way of fire" or plain(set.name) == "powerful assault" or plain(set.name) == "sergeant's mail" or plain(set.name) == "spell power cure" or plain(set.name) == "aegis caller" or plain(set.name) == "overwhelming surge"
            or plain(set.name) == "whorl of the depths" or plain(set.name) == "perfected whorl of the depths"
            or plain(set.name) == "briarheart" or plain(set.name) == "burning spellweave" or plain(set.name) == "elemental catalyst" or plain(set.name) == "stuhn's favor" or plain(set.name) == "stormfist" or plain(set.name) == "selene" or plain(set.name) == "jorvuld's guidance" or plain(set.name) == "hexos' ward"
            or plain(set.name) == "vicious serpent" or plain(set.name) == "false god's devotion" or plain(set.name) == "perfected false god's devotion"
            or plain(set.name) == "saxhleel champion" or plain(set.name) == "perfected saxhleel champion"
            or plain(set.name) == "master architect" or plain(set.name) == "war machine"
            or plain(set.name) == "witchman armor" or plain(set.name) == "disciplined slash"
            or plain(set.name) == "perfected disciplined slash"
            or plain(set.name) == "venomous smite" or plain(set.name) == "kinras's wrath"
            or plain(set.name) == "tzogvin's warband" or plain(set.name) == "rallying cry"
            or plain(set.name) == "nerien'eth" or plain(set.name) == "zaan"
            or plain(set.name) == "runecarver's blaze"
            or plain(set.name) == "azureblight reaper" or plain(set.name) == "pyrebrand"
              or plain(set.name) == "z'en's redress"
            or plain(set.name) == "draugrkin's grip"
            or plain(set.name) == "spell strategist" or plain(set.name) == "titanborn strength"
            or plain(set.name) == "shadow of the red mountain"
            or plain(set.name) == "velidreth" or plain(set.name) == "defiler" or plain(set.name) == "eye of the grasp"
            or plain(set.name) == "dead-water's guile" or plain(set.name) == "kjalnar's nightmare"
            or plain(set.name) == "arms of relequen" or plain(set.name) == "perfected arms of relequen"
            or plain(set.name) == "bahsei's mania" or plain(set.name) == "perfected bahsei's mania"
            or plain(set.name) == "coral riptide" or plain(set.name) == "perfected coral riptide") then
            for _, bonus in pairs(set.bonuses) do
                local name = plain(set.name)
                if bonus.active and bonus.required == ((name == "harpooner's wading kilt" or name == "sea-serpent's coil" or name == "markyn ring of majesty") and 1 or ((name == "tremorscale" or name == "velidreth" or name == "stormfist" or name == "selene" or name == "kjalnar's nightmare" or name == "nerien'eth" or name == "zaan"
                    or name == "disciplined slash" or name == "perfected disciplined slash") and 2 or 5)) and not bonus.perfected then
                    local proc
                    if name == "legacy of karth" then proc = B.LegacyOfKarth(bonus.description)
                    elseif name == "tremorscale" then proc = B.Tremorscale(bonus.description)
                    elseif name == "claw of yolnahkriin" or name == "perfected claw of yolnahkriin" then proc = B.Yolnahkriin(bonus.description)
                    elseif name == "markyn ring of majesty" then proc = B.Markyn(bonus.description)
                    elseif name == "pearlescent ward" or name == "perfected pearlescent ward" then proc = B.Pearlescent(bonus.description)
                    elseif name == "sea-serpent's coil" then proc = B.SeaSerpent(bonus.description)
                    elseif name == "the morag tong" then proc = B.MoragTong(bonus.description)
                    elseif name == "ansuul's torment" or name == "perfected ansuul's torment" then proc = B.Ansuul(bonus.description)
                    elseif name == "eye of the grasp" then proc = B.EyeOfGrasp(bonus.description)
                    elseif name == "velidreth" or name == "defiler" then proc = B.DirectionalSet(bonus.description, name)
                    elseif name == "viper's sting" then proc = B.VipersSting(bonus.description)
                    elseif name == "way of fire" then proc = B.WayOfFire(bonus.description)
                    elseif name == "powerful assault" then proc = B.PowerfulAssault(bonus.description)
                    elseif name == "storm master" or name == "noble duelist's silks" then proc = B.MonsterWeaponSet(bonus.description, name)
                    elseif name == "infallible mage" then proc = B.Infallible(bonus.description)
                    elseif name == "twice-fanged serpent" then proc = B.TwiceFanged(bonus.description)
                    elseif name == "queen's elegance" then proc = B.Queens(bonus.description)
                    elseif name == "undaunted infiltrator" or name == "undaunted unweaver" then proc = B.UndauntedWeapon(bonus.description, name)
                    elseif name == "sergeant's mail" then proc = B.Sergeant(bonus.description)
                    elseif name == "spell power cure" then proc = B.SpellPowerCure(bonus.description)
                    elseif name == "sul-xan's torment" or name == "perfected sul-xan's torment" then proc = B.SulXan(bonus.description)
                    elseif name == "aegis caller" then proc = B.AegisCaller(bonus.description)
                    elseif name == "overwhelming surge" then proc = B.OverwhelmingSurge(bonus.description)
                    elseif name == "whorl of the depths" or name == "perfected whorl of the depths" then proc = B.Whorl(bonus.description)
                    elseif name == "kjalnar's nightmare" then proc = B.Kjalnar(bonus.description)
                    elseif name == "nerien'eth" then proc = B.Nerieneth(bonus.description)
                    elseif name == "zaan" then proc = B.Zaan(bonus.description)
                    elseif name == "runecarver's blaze" then proc = B.Runecarver(bonus.description)
                    elseif name == "azureblight reaper" then proc = B.Azureblight(bonus.description)
                    elseif name == "pyrebrand" then proc = B.Pyrebrand(bonus.description)
                      elseif name == "z'en's redress" then proc = B.Zens(bonus.description)
                    elseif name == "rallying cry" then proc = B.RallyingCry(bonus.description)
                    elseif name == "kinras's wrath" then proc = B.Kinras(bonus.description)
                    elseif name == "tzogvin's warband" then proc = B.Tzogvin(bonus.description)
                    elseif name == "venomous smite" then proc = B.VenomousSmite(bonus.description)
                    elseif name == "shadow of the red mountain" then proc = B.RedMountain(bonus.description)
                    elseif name == "draugrkin's grip" then proc = B.Draugrkin(bonus.description)
                    elseif name == "titanborn strength" then proc = B.Titanborn(bonus.description)
                    elseif name == "spell strategist" then proc = B.SpellStrategist(bonus.description)
                    elseif name == "briarheart" then proc = B.Briarheart(bonus.description)
                    elseif name == "burning spellweave" then proc = B.Spellweave(bonus.description)
                    elseif name == "elemental catalyst" then proc = B.ElementalCatalyst(bonus.description)
                    elseif name == "stuhn's favor" then proc = B.StuhnsFavor(bonus.description)
                    elseif name == "armor of truth" then proc = B.ArmorOfTruth(bonus.description)
                    elseif name == "mechanical acuity" then proc = B.Acuity(bonus.description)
                    elseif name == "harpooner's wading kilt" then proc = B.Kilt(bonus.description)
                    elseif name == "berserking warrior" then proc = B.BerserkingWarrior(bonus.description)
                    elseif name == "stormfist" then proc = B.Stormfist(bonus.description)
                    elseif name == "selene" then proc = B.Selene(bonus.description)
                    elseif name == "jorvuld's guidance" then proc = B.Jorvuld(bonus.description)
                    elseif name == "hexos' ward" then proc = B.Hexos(bonus.description)
                    elseif name == "vicious serpent" then proc = B.ViciousSerpent(bonus.description)
                    elseif name == "false god's devotion" or name == "perfected false god's devotion" then proc = B.FalseGod(bonus.description)
                    elseif name == "pillager's profit" or name == "perfected pillager's profit" then proc = B.Pillager(bonus.description)
                    elseif name == "roaring opportunist" or name == "perfected roaring opportunist" then proc = B.Roaring(bonus.description)
                    elseif name == "saxhleel champion" or name == "perfected saxhleel champion"
                        or name == "master architect" or name == "war machine" then proc = B.UltimateBuff(bonus.description, name)
                    elseif name == "witchman armor" then proc = B.Witchman(bonus.description)
                    elseif name == "disciplined slash" or name == "perfected disciplined slash" then proc = B.DisciplinedSlash(bonus.description)
                    elseif name == "dead-water's guile" then proc = B.DeadWater(bonus.description)
                    elseif name == "arms of relequen" or name == "perfected arms of relequen" then proc = B.Relequen(bonus.description)
                    elseif name == "bahsei's mania" or name == "perfected bahsei's mania" then proc = B.Bahsei(bonus.description)
                    elseif name == "coral riptide" or name == "perfected coral riptide" then proc = B.CoralRiptide(bonus.description)
                    else proc = B.Pillar(bonus.description) end
                    if proc then
                        describeSetProc(proc, id, set.name, bonus.required, false)
                        procs[proc.key] = proc
                    end
                    if plain(set.name) == "briarheart" then
                        local heal = B.BriarheartHeal(bonus.description)
                        if heal then
                            describeSetProc(heal, id, set.name, bonus.required, false)
                            procs[heal.key] = heal
                        end
                    end
                end
            end
        end
        if not set.suppressed and not custom and english then
            for _, bonus in pairs(set.bonuses) do
                if bonus.active and not bonus.perfected then
                    local modeled = false
                    for _, existing in pairs(procs) do
                        if existing.setId == id and existing.requiredPieces == bonus.required then modeled = true; break end
                    end
                    local proc = not modeled and B.TooltipProc(bonus.description)
                    if proc then
                        proc.key = "set:tooltip:" .. tostring(id) .. ":" .. tostring(bonus.required)
                        proc.name = plain(set.name)
                        describeSetProc(proc, id, set.name, bonus.required, false)
                        proc.evidence = { status = "live tooltip", api = 101051 }
                        procs[proc.key] = proc
                    end
                end
            end
        end
    end
    return procs
end
-- Describe only bonuses for which the prediction engine has a model.
-- A visible live statistic can still include an unclassified bonus on the active bar.
function B.BonusStatus(set, bonus, english)
    if not bonus.active then return "inactive" end
    if not english or not bonus.description or bonus.description == "" then return "unknown" end
    local text = plain(bonus.description)
    if plain(set.name) == "tide-born wildstalker" and bonus.required == 5
        and CombatCueBuild.DirectMonsterRule(bonus.description) then return "conditional" end
    if plain(set.name) == "highland sentinel" and bonus.required == 5
        and CombatCueBuild.HighlandRule(bonus.description) then return "partial proc" end
    if plain(set.name) == "clever alchemist" and bonus.required == 5
        and B.CleverAlchemist(bonus.description) then return "conditional" end
    if plain(set.name) == "heartland conqueror" and bonus.required == 5
        and CombatCueBuild.HeartlandRule(bonus.description) then return "conditional" end
    if plain(set.name) == "elemental succession" and bonus.required == 5 and B.ElementalSuccession(bonus.description) then
        return "partial proc"
    end
    if plain(set.name) == "legacy of karth" and bonus.required == 5
        and B.LegacyOfKarth(bonus.description) then return "partial proc" end
    if (plain(set.name) == "roaring opportunist" or plain(set.name) == "perfected roaring opportunist")
        and bonus.required == 5 and B.Roaring(bonus.description) then return "partial proc" end
    if plain(set.name) == "assassin's guile" and bonus.required == 5
        and CombatCueEnchants and CombatCueEnchants.PoisonDurationBonus(bonus.description) then return "conditional" end
    if plain(set.name) == "vicious serpent" and bonus.required == 5 and B.ViciousSerpent(bonus.description) then return "partial proc" end
    if plain(set.name) == "new moon acolyte" and bonus.required == 5
        and CombatCueBuild.NewMoonRule(bonus.description) then return "conditional" end
    if plain(set.name) == "oakensoul ring" and bonus.required == 1
        and B.OakensoulRule(bonus.description) then return "conditional" end
    if (plain(set.name) == "mora scribe's thesis" or plain(set.name) == "perfected mora scribe's thesis")
        and bonus.required == 5 and CombatCueBuild.MoraScribeRule(bonus.description) then return "conditional" end
    if plain(set.name) == "ring of the pale order" and bonus.required == 1
        and CombatCueBuild.PaleOrderRule(bonus.description) then return "conditional" end
    if plain(set.name) == "velothi ur-mage's amulet"
        and text:match("damage done to monsters by%s+([%d%.]+)%%")
        and text:match("damage done with light and heavy attacks by%s+([%d%.]+)%%") then
        return "conditional"
    end
    if plain(set.name) == "night mother's gaze" and bonus.required == 5
        and CombatCueBuild.NightMotherRule(bonus.description) then return "conditional" end
    if (plain(set.name) == "storm master" or plain(set.name) == "noble duelist's silks") and bonus.required == 5 and B.MonsterWeaponSet(bonus.description, plain(set.name)) then return "partial proc" end
    if plain(set.name) == "infallible mage" and bonus.required == 5 and B.Infallible(bonus.description) then return "partial proc" end
    if plain(set.name) == "twice-fanged serpent" and bonus.required == 5 and B.TwiceFanged(bonus.description) then return "partial proc" end
    if CombatCueBuild.PermanentSetRule(bonus.description) then return "conditional" end
    local stat = CombatCueBuild.ParseStatic(bonus.description)
    if stat or CombatCueBuild.CriticalDamage(bonus.description) then return "static" end
    if CombatCueBuild.TypePower(bonus.description) or CombatCueBuild.ClassPower(bonus.description)
        or CombatCueBuild.PeriodicSetBonus(bonus.description) then
        return "conditional"
    end
    if plain(set.name) == "frostbite" and bonus.required == 5 and CombatCueBuild.FrostbiteRule(bonus.description) then
        return "conditional"
    end
    local name = plain(set.name)
    if name == "oakfather's retribution" and bonus.required == 5 and CombatCueBuild.OakfatherRule(bonus.description) then
        return "conditional"
    end
    if name == "necropotence" and bonus.required == 5 and CombatCueBuild.NecropotenceRule(bonus.description) then
        return "conditional"
    end
    if name == "draugrkin's grip" and bonus.required == 5 and B.Draugrkin(bonus.description) then return "conditional" end
    if name == "titanborn strength" and bonus.required == 5 and B.Titanborn(bonus.description) then return "conditional" end
    if name == "spell strategist" and bonus.required == 5 and B.SpellStrategist(bonus.description) then return "estimated proc" end
    if name == "tremorscale" and bonus.required == 2 and B.Tremorscale(bonus.description) then return "estimated proc" end
    if name == "eye of the grasp" and bonus.required == 5 and B.EyeOfGrasp(bonus.description) then return "estimated proc" end
    if ((name == "velidreth" and bonus.required == 2) or (name == "defiler" and bonus.required == 5))
        and B.DirectionalSet(bonus.description, name) then return "estimated proc" end
    if name == "mechanical acuity" and bonus.required == 5 and B.Acuity(bonus.description) then return "partial proc" end
    if name == "markyn ring of majesty" and bonus.required == 1 and B.Markyn(bonus.description) then return "conditional" end
    if name == "sea-serpent's coil" and bonus.required == 1 and B.SeaSerpent(bonus.description) then return "conditional" end
    if name == "harpooner's wading kilt" and bonus.required == 1 and B.Kilt(bonus.description) then return "partial proc" end
    if (name == "disciplined slash" or name == "perfected disciplined slash")
        and bonus.required == 2 and B.DisciplinedSlash(bonus.description) then return "estimated proc" end
    if name == "the morag tong" and bonus.required == 5 and B.MoragTong(bonus.description) then return "estimated proc" end
    if (name == "ansuul's torment" or name == "perfected ansuul's torment")
        and bonus.required == 5 and B.Ansuul(bonus.description) then return "partial proc" end
    if name == "venomous smite" and bonus.required == 5 and B.VenomousSmite(bonus.description) then
        return "estimated proc"
    end
    if name == "shadow of the red mountain" and bonus.required == 5 and B.RedMountain(bonus.description) then
        return "estimated proc"
    end
    if name == "burning spellweave" and bonus.required == 5 and B.Spellweave(bonus.description) then
        return "partial proc"
    end
        if name == "berserking warrior" and bonus.required == 5 and B.BerserkingWarrior(bonus.description) then return "partial proc" end
        if name == "armor of truth" and bonus.required == 5 and B.ArmorOfTruth(bonus.description) then return "partial proc" end
        if name == "stuhn's favor" and bonus.required == 5 and B.StuhnsFavor(bonus.description) then return "partial proc" end
        if name == "elemental catalyst" and bonus.required == 5 and B.ElementalCatalyst(bonus.description) then
        return "partial proc"
    end
    if name == "rallying cry" and bonus.required == 5 and B.RallyingCry(bonus.description) then return "partial proc" end
    if name == "kinras's wrath" and bonus.required == 5 and B.Kinras(bonus.description) then
        return "partial proc"
    end
    if name == "tzogvin's warband" and bonus.required == 5 and B.Tzogvin(bonus.description) then
        return "partial proc"
    end
    if name == "z'en's redress" and bonus.required == 5 and B.Zens(bonus.description) then return "estimated proc" end
    if name == "stormfist" and bonus.required == 2 and B.Stormfist(bonus.description) then return "estimated proc" end
    if name == "selene" and bonus.required == 2 and B.Selene(bonus.description) then return "partial proc" end
    if name == "jorvuld's guidance" and bonus.required == 5 and B.Jorvuld(bonus.description) then return "conditional" end
    if name == "zaan" and bonus.required == 2 and B.Zaan(bonus.description) then return "partial proc" end
    if name == "nerien'eth" and bonus.required == 2 and B.Nerieneth(bonus.description) then return "estimated proc" end
    if name == "kjalnar's nightmare" and bonus.required == 2 and B.Kjalnar(bonus.description) then return "partial proc" end
    if (name == "sul-xan's torment" or name == "perfected sul-xan's torment")
        and bonus.required == 5 and B.SulXan(bonus.description) then return "partial proc" end
    if bonus.required == 5 and not bonus.perfected then
        if (name == "claw of yolnahkriin" or name == "perfected claw of yolnahkriin") and B.Yolnahkriin(bonus.description) then return "estimated proc" end
        if (name == "pearlescent ward" or name == "perfected pearlescent ward") and B.Pearlescent(bonus.description) then return "conditional" end
    if name == "aegis caller" and B.AegisCaller(bonus.description) then return "estimated proc" end
    if name == "overwhelming surge" and B.OverwhelmingSurge(bonus.description) then return "estimated proc" end
        if (name == "whorl of the depths" or name == "perfected whorl of the depths") and B.Whorl(bonus.description) then
            return "estimated proc"
        end
        if name == "runecarver's blaze" and B.Runecarver(bonus.description) then return "estimated proc" end
        if name == "azureblight reaper" and B.Azureblight(bonus.description) then return "estimated proc" end
    if name == "pyrebrand" and bonus.required == 5 and B.Pyrebrand(bonus.description) then return "partial proc" end
        if name == "hexos' ward" and B.Hexos(bonus.description) then return "estimated proc" end
        if (name == "false god's devotion" or name == "perfected false god's devotion")
            and B.FalseGod(bonus.description) then return "partial proc" end
        if bonus.required == 5 and (name == "pillager's profit" or name == "perfected pillager's profit")
            and B.Pillager(bonus.description) then return "partial proc" end
        if bonus.required == 5 and B.UltimateBuff(bonus.description, name) then return "partial proc" end
    if name == "witchman armor" and B.Witchman(bonus.description) then return "estimated proc" end
        if name == "dead-water's guile" and B.DeadWater(bonus.description) then return "estimated proc" end
        if name == "viper's sting" and bonus.required == 5 and B.VipersSting(bonus.description) then return "estimated proc" end
        if name == "way of fire" and B.WayOfFire(bonus.description) then return "estimated proc" end
        if name == "powerful assault" and B.PowerfulAssault(bonus.description) then return "partial proc" end
        if name == "twice-fanged serpent" and B.TwiceFanged(bonus.description) then return "partial proc" end
        if name == "queen's elegance" and B.Queens(bonus.description) then return "partial proc" end
        if (name == "undaunted infiltrator" or name == "undaunted unweaver") and B.UndauntedWeapon(bonus.description, name) then return "partial proc" end
        if name == "sergeant's mail" and B.Sergeant(bonus.description) then return "partial proc" end
        if name == "spell power cure" and B.SpellPowerCure(bonus.description) then return "partial proc" end
        if name == "pillar of nirn" and B.Pillar(bonus.description) then return "estimated proc" end
        if name == "briarheart" and B.Briarheart(bonus.description) then return "partial proc" end
        if (name == "arms of relequen" or name == "perfected arms of relequen") and B.Relequen(bonus.description) then
            return "estimated proc"
        end
        if (name == "bahsei's mania" or name == "perfected bahsei's mania") and B.Bahsei(bonus.description) then
            return "conditional"
        end
        if (name == "coral riptide" or name == "perfected coral riptide") and B.CoralRiptide(bonus.description) then
            return "conditional"
        end
    end
    if (name == "spectral cloak" or name == "perfected spectral cloak") and bonus.required == 2
        and B.SpectralRule(bonus.description) then return "estimated arena" end
    if (name == "merciless charge" or name == "perfected merciless charge") and bonus.required == 2
        and B.MercilessRule(bonus.description) then return "estimated arena" end
    if (name == "crushing wall" or name == "perfected crushing wall")
        and text:match("damage wall of elements deals by%s+([%d,]+)") then return "estimated arena" end
    local custom = B.registered[set.id]
    if custom and bonus.required == (custom.pieces or 5) then return "custom proc" end
    if not bonus.perfected and B.TooltipProc(bonus.description) then return "estimated proc" end
    return "unknown"
end
function B.ProcState(bar, english, now)
    B.Sets(HOTBAR_CATEGORY_PRIMARY or 1, english)
    B.Sets(HOTBAR_CATEGORY_BACKUP or 2, english)
    local result = {}
    for activeBar, procs in pairs(setsByBar) do
        for key, proc in pairs(procs) do
            if not result[key] then
                result[key] = CombatCueState.Copy(proc)
                result[key].activeBars = {}
                result[key].readyAt = math.max(0, (triggered[key] or -math.huge) + proc.cooldown - now)
            end
            result[key].activeBars[activeBar] = true
        end
    end
    return result
end
function B.ProcLines(english, now)
    local procs, keys, lines = B.ProcState(HOTBAR_CATEGORY_PRIMARY or 1, english, now), {}, {}
    for key in pairs(procs) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local proc, bars, conditions = procs[key], {}, {}
        for bar, active in pairs(proc.activeBars or {}) do if active then bars[#bars + 1] = tostring(bar) end end
        table.sort(bars)
        local trigger = proc.trigger or {}
        for _, field in ipairs({ "event", "damageType", "damageClass", "abilityId", "pool", "chance", "minAmount",
            "critical", "battleSpirit", "lightAttack", "martialMelee", "weaponAttack", "weaponSkill", "weaponDamage", "enchantment", "poison",
            "activeEffect", "persistWhileActive", "targetKind", "assaultSkill", "inCombat" }) do
            if trigger[field] ~= nil and trigger[field] ~= false then
                conditions[#conditions + 1] = field .. "=" .. tostring(trigger[field])
            end
        end
        lines[#lines + 1] = tostring(key) .. " · set " .. tostring(proc.setId or "?") .. " · "
            .. tostring(proc.requiredPieces or "?") .. "pc · bars " .. table.concat(bars, ",")
            .. " · cooldown " .. tostring(proc.cooldown) .. "s · ready in " .. string.format("%.1fs", proc.readyAt or 0)
        lines[#lines + 1] = "Trigger " .. (#conditions > 0 and table.concat(conditions, ", ") or "damage")
            .. " · API " .. tostring(proc.targetApi or "?") .. " · " .. tostring((proc.evidence or {}).status or "unverified")
        if proc.durationBonus then lines[#lines + 1] = "In-combat duration bonus " .. tostring(proc.durationBonus) end
        for _, effect in ipairs(proc.effects or {}) do
            lines[#lines + 1] = "Effect " .. tostring(effect.kind) .. " · " .. tostring(effect.damageType or effect.pool or "")
                .. " · amount " .. tostring(effect.amount or "—") .. " · duration " .. tostring(effect.duration or "—")
                .. " · interval " .. tostring(effect.interval or "—") .. " · delay " .. tostring(effect.delay or "—")
            for _, field in ipairs({ "powerBonus", "armorReduction", "damageMultiplier", "critBonus", "shieldMultiplier", "monsterDamageBonus" }) do
                if effect[field] ~= nil then lines[#lines + 1] = field .. "=" .. tostring(effect[field]) end
            end
        end
        for _, name in ipairs({ "stackRule", "boneRule", "kinrasRule", "rallyingRule", "tzogvinRule", "kiltRule", "acuityRule", "zenRule", "resourceScaledMonster", "resourceScaledPower", "titanbornRule", "draugrkinRule", "karthRule" }) do
            if proc[name] then
                local values = {}
                for _, field in ipairs({ "duration", "interval", "cap", "amount", "delay", "immunity", "rating",
                    "damageType", "pool", "maximum", "threshold", "power", "penetration", "damage", "healing" }) do
                    if proc[name][field] ~= nil then values[#values + 1] = field .. "=" .. tostring(proc[name][field]) end
                end
                lines[#lines + 1] = name .. " · " .. table.concat(values, ", ")
            end
        end
        if proc.evidence and proc.evidence.url then lines[#lines + 1] = proc.evidence.url end
    end
    if #lines == 0 then lines[1] = "No supported equipped set procs are available." end
    return lines
end
function B.ChampionProcs(now)
    local rule = B.Champion().salve
    if not rule then return {} end
    return { ["champion:salve"] = { key = "champion:salve", name = "salve of renewal", cooldown = rule.cooldown,
        readyAt = math.max(0, (championTriggered.salve or -math.huge) + rule.cooldown - now),
        activeBars = { [HOTBAR_CATEGORY_PRIMARY or 1] = true, [HOTBAR_CATEGORY_BACKUP or 2] = true },
        trigger = { event = "cleanse", minAmount = 1 }, effects = {
            { kind = "heal", amount = rule.amount, canCrit = false, isProc = true } } } }
end
function B.ObserveProc(name, now, origin)
    name = plain(name)
    if name == "salve of renewal" and (not championTriggered.salve
        or now - championTriggered.salve >= ((B.Champion().salve or {}).cooldown or 10) - 0.1) then
        championTriggered.salve = now
    end
    for _, procs in pairs(setsByBar) do
        for key, proc in pairs(procs) do
            if name == proc.name or name == proc.observeName then
                local started = now - (origin == "damage" and (proc.observeDamageDelay or proc.delay or 0) or (proc.delay or 0))
                if not triggered[key] or started - triggered[key] >= proc.cooldown - 0.1 then
                    triggered[key] = started
                end
            end
        end
    end
end
