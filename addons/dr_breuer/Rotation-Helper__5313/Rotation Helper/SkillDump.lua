-- 0.11.70: "/rh skilldump" writes every skill the game lists for this
-- character (all skill lines it knows, unpurchased skills and both morphs
-- included, every passive rank) with the game's own tooltip data into the
-- saved variable RotationHelperSkillDump, one entry per character. The numbers
-- are the game's, computed for this character. Nothing runs until the command.
local RH = RotationHelper
local Dump = {}
RH.SkillDump = Dump
local T = RH.T or function(text) return text end
local F = RH.F or string.format

local MECHANICS = {
    {"magicka", "COMBAT_MECHANIC_FLAGS_MAGICKA"}, {"stamina", "COMBAT_MECHANIC_FLAGS_STAMINA"},
    {"ultimate", "COMBAT_MECHANIC_FLAGS_ULTIMATE"}, {"health", "COMBAT_MECHANIC_FLAGS_HEALTH"},
}

local function Pack(fn, ...)
    if type(fn) ~= "function" then return {} end
    local result = {pcall(fn, ...)}
    if not result[1] then return {} end
    table.remove(result, 1)
    return result
end

local function First(fn, ...) return Pack(fn, ...)[1] end

local function Text(value)
    if type(value) ~= "string" or value == "" then return nil end
    if zo_strformat then
        local ok, formatted = pcall(zo_strformat, "<<1>>", value)
        if ok and type(formatted) == "string" then return formatted end
    end
    return value
end

-- Everything the tooltip shows, read for one ability ID.
function Dump.Ability(id)
    local entry = {id = id, name = Text(First(GetAbilityName, id))}
    entry.description = Text(First(GetAbilityDescription, id, nil, "player")) or Text(First(GetAbilityDescription, id))
    local effects = Pack(GetAbilityNewEffectLines, id)
    if #effects > 0 then
        entry.newEffects = {}
        for _, line in ipairs(effects) do
            if type(line) == "string" and line ~= "" then entry.newEffects[#entry.newEffects + 1] = Text(line) end
        end
    end
    -- Costs as the game's tooltip reads them (abilitytooltips.lua): the base
    -- cost info gives the mechanics in use; GetAbilityCost per mechanic.
    local costAbility = First(GetCurrentChainedAbility, id) or id
    local base = Pack(GetAbilityBaseCostInfo, costAbility, nil, "player")
    local mask = base[2]
    if base[1] ~= nil then entry.baseCost, entry.costPerTick = base[1], base[3] end
    for _, mechanic in ipairs(MECHANICS) do
        local flag = _G[mechanic[2]]
        local used = false
        if flag and type(mask) == "number" then
            if ZO_FlagHelpers and ZO_FlagHelpers.MaskHasFlag then used = First(ZO_FlagHelpers.MaskHasFlag, mask, flag)
            elseif BitAnd then used = (First(BitAnd, mask, flag) or 0) ~= 0
            else used = mask % (flag * 2) >= flag end
        end
        if used then
            local cost = First(GetAbilityCost, costAbility, flag, nil, "player")
            if type(cost) == "number" then
                entry.cost = entry.cost or {}
                entry.cost[mechanic[1]] = cost
            end
        end
    end
    local cast = Pack(GetAbilityCastInfo, id, nil, "player")
    if #cast > 0 then entry.channeled, entry.castTime, entry.channelTime = cast[1], cast[2], cast[3] end
    entry.target = Text(First(GetAbilityTargetDescription, id, nil, "player"))
    local range = Pack(GetAbilityRange, id, nil, "player")
    if #range > 0 then entry.minRange, entry.maxRange = range[1], range[2] end
    entry.radius = First(GetAbilityRadius, id, nil, "player")
    entry.duration = First(GetAbilityDuration, id, nil, "player")
    entry.cooldown = First(GetAbilityCooldown, id, nil, "player")
    entry.passive = First(IsAbilityPassive, id)
    entry.icon = First(GetAbilityIcon, id)
    return entry
end

local function AddSkill(line, skill, ids, push)
    for _, item in ipairs(ids) do
        if type(item.id) == "number" and item.id > 0 then
            local entry = Dump.Ability(item.id)
            entry.morph, entry.rank = item.morph, item.rank
            entry.skill = skill
            push(line, entry)
        end
    end
end

-- Preferred: the same data the Skills window uses (subclass lines included
-- when the game lists them).
local function WalkManager(push)
    if not SKILLS_DATA_MANAGER or not SKILLS_DATA_MANAGER.SkillTypeIterator then return false end
    local ok, problem = pcall(function()
        for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
            for _, lineData in typeData:SkillLineIterator() do
                local line = {
                    name = Text(lineData:GetName()), id = lineData.GetId and lineData:GetId() or nil,
                    skillType = typeData.GetSkillType and typeData:GetSkillType() or nil,
                    available = lineData.IsAvailable and lineData:IsAvailable() or nil,
                    discovered = lineData.IsDiscovered and lineData:IsDiscovered() or nil,
                    rank = lineData.GetCurrentRank and lineData:GetCurrentRank() or nil,
                }
                for _, skillData in lineData:SkillIterator() do
                    -- One odd entry (a scribed skill, say) must not stop the walk.
                    pcall(function()
                    local ids, passive = {}, skillData.IsPassive and skillData:IsPassive()
                    if passive and skillData.GetNumRanks then
                        for rank = 1, skillData:GetNumRanks() do
                            local data = skillData:GetRankData(rank)
                            ids[#ids + 1] = {id = data and data:GetAbilityId(), rank = rank}
                        end
                    elseif skillData.GetMorphData then
                        for morph = MORPH_SLOT_BASE or 0, MORPH_SLOT_MORPH_2 or 2 do
                            local data = skillData:GetMorphData(morph)
                            ids[#ids + 1] = {id = data and data:GetAbilityId(), morph = morph}
                        end
                    end
                    local skill = {
                        passive = passive == true,
                        ultimate = skillData.IsUltimate and skillData:IsUltimate() or nil,
                        purchased = skillData.IsPurchased and skillData:IsPurchased() or nil,
                    }
                    AddSkill(line, skill, ids, push)
                    end)
                end
            end
        end
    end)
    Dump.managerError = not ok and tostring(problem) or nil
    return ok
end

-- Fallback: the plain skill API.
local function WalkApi(push)
    for skillType = 1, First(GetNumSkillTypes) or 0 do
        for lineIndex = 1, First(GetNumSkillLines, skillType) or 0 do
            local info = Pack(GetSkillLineInfo, skillType, lineIndex)
            local line = {name = Text(info[1]), rank = info[2], skillType = skillType}
            for index = 1, First(GetNumSkillAbilities, skillType, lineIndex) or 0 do
                local abilityInfo = Pack(GetSkillAbilityInfo, skillType, lineIndex, index)
                local passive, ultimate, purchased = abilityInfo[4], abilityInfo[5], abilityInfo[6]
                local ids = {}
                local progression = First(GetProgressionSkillProgressionId, skillType, lineIndex, index)
                if not passive and progression and progression > 0 then
                    for morph = 0, 2 do
                        ids[#ids + 1] = {id = First(GetProgressionSkillMorphSlotAbilityId, progression, morph), morph = morph}
                    end
                else
                    ids[1] = {id = First(GetSkillAbilityId, skillType, lineIndex, index, false)}
                end
                AddSkill(line, {passive = passive == true, ultimate = ultimate, purchased = purchased}, ids, push)
            end
        end
    end
end

-- 0.11.77: stat samples. Tooltip numbers are linear in the stats, so a few
-- dumps taken with different gear give the scaling coefficients. Each sample
-- keeps the stats and every tooltip text, keyed by ability ID.
local MAX_SAMPLES = 12
local STATS = {
    {"maxMagicka", "STAT_MAGICKA_MAX"}, {"maxStamina", "STAT_STAMINA_MAX"}, {"maxHealth", "STAT_HEALTH_MAX"},
    {"spellDamage", "STAT_SPELL_POWER"}, {"weaponDamage", "STAT_POWER"},
    {"spellCrit", "STAT_SPELL_CRITICAL"}, {"weaponCrit", "STAT_CRITICAL_STRIKE"},
}

function Dump.Stats()
    local stats = {}
    for _, stat in ipairs(STATS) do
        local id = _G[stat[2]]
        if id ~= nil then stats[stat[1]] = First(GetPlayerStat, id, STAT_BONUS_OPTION_APPLY_BONUS) end
    end
    return stats
end

local function AddSample(store, result)
    store.samples = type(store.samples) == "table" and store.samples or {}
    local tooltips = {}
    for _, line in ipairs(result) do
        for _, entry in ipairs(line.abilities) do
            if entry.description then tooltips[entry.id] = entry.description end
        end
    end
    local sample = {stats = Dump.Stats(), date = First(GetDate), time = First(GetTimeString), tooltips = tooltips}
    table.insert(store.samples, sample)
    while #store.samples > MAX_SAMPLES do table.remove(store.samples, 1) end
    return sample, #store.samples
end

function Dump.ClearSamples()
    local character = Text(First(GetUnitName, "player")) or "?"
    local store = type(RotationHelperSkillDump) == "table" and RotationHelperSkillDump[character]
    if type(store) == "table" then store.samples = nil end
end

function Dump.Run()
    local lines, order, count = {}, {}, 0
    local function push(line, entry)
        local key = tostring(line.skillType) .. ":" .. tostring(line.id or line.name)
        if not lines[key] then
            lines[key] = {name = line.name, id = line.id, skillType = line.skillType, rank = line.rank,
                available = line.available, discovered = line.discovered, abilities = {}}
            order[#order + 1] = key
        end
        table.insert(lines[key].abilities, entry)
        count = count + 1
    end
    local source = "manager"
    if not WalkManager(push) or count == 0 then
        lines, order, count, source = {}, {}, 0, "api"
        WalkApi(push)
    end
    local result = {}
    for _, key in ipairs(order) do result[#result + 1] = lines[key] end
    local character = Text(First(GetUnitName, "player")) or "?"
    RotationHelperSkillDump = type(RotationHelperSkillDump) == "table" and RotationHelperSkillDump or {}
    local previous = RotationHelperSkillDump[character]
    RotationHelperSkillDump[character] = {
        character = character, class = Text(First(GetUnitClass, "player")), race = Text(First(GetUnitRace, "player")),
        level = First(GetUnitLevel, "player"), championPoints = First(GetPlayerChampionPointsEarned),
        api = First(GetAPIVersion), game = First(GetESOVersionString), date = First(GetDate), time = First(GetTimeString),
        rhVersion = RH.version, source = source, managerError = Dump.managerError, abilityCount = count, lineCount = #result, lines = result,
    }
    local store = RotationHelperSkillDump[character]
    store.samples = type(previous) == "table" and previous.samples or nil
    local sample, samples = AddSample(store, result)
    return count, #result, sample, samples
end

function Dump.Command(argument)
    if argument == "sil" or argument == "reset" then
        Dump.ClearSamples()
        RH.Print(T("Skill dökümü: stat örnekleri silindi."))
        return
    end
    local ok, count, lineCount, sample, samples = pcall(Dump.Run)
    if not ok then
        RH.Print(F("Skill dökümü yapılamadı: %s", tostring(count)))
    else
        RH.Print(F("Skill dökümü: %d skill hattı, %d yetenek kaydedildi. Dosyaya yazılması için /reloadui yap.", lineCount, count))
        local st = sample.stats
        local function n(v) return v and tostring(v) or "?" end
        RH.Print(F("Örnek %d: Magicka %s · Stamina %s · Health %s · Spell Dmg %s · Weapon Dmg %s",
            samples, n(st.maxMagicka), n(st.maxStamina), n(st.maxHealth), n(st.spellDamage), n(st.weaponDamage)))
    end
end
