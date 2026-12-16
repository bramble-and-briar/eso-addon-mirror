local ME = AllinOne
local Builds = ME.Builds
local Shared = Builds.share

--------------------------------------------------
-- Skills
--------------------------------------------------
local function BaseKey(skillData)
    if skillData:IsPassive() then return 1 end
    if skillData.IsCraftedAbility and skillData:IsCraftedAbility() then return nil end
    return MORPH_SLOT_BASE
end

local function BaseAbility(skillData)
    local progression = skillData:GetProgressionData(BaseKey(skillData))
    return progression and progression:GetAbilityId() or 0
end

function Shared.IsCrafted(skillData)
    return skillData.IsCraftedAbility ~= nil and skillData:IsCraftedAbility() == true
end

function Shared.EachSkill(callback)
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, lineData in typeData:SkillLineIterator() do
            for _, skillData in lineData:SkillIterator() do
                callback(skillData, lineData)
            end
        end
    end
end

function Shared.FindSkill(entry)
    if type(entry) ~= "table" then return nil end
    local lineData = entry.l and SKILLS_DATA_MANAGER:GetSkillLineDataById(entry.l)
    local skillData = lineData and lineData:GetSkillDataByIndex(entry.i)
    if skillData and (not entry.a or entry.a == 0 or BaseAbility(skillData) == entry.a) then
        return skillData
    end
    if entry.a and entry.a ~= 0 then
        local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(entry.a)
        if progression then return progression:GetSkillData() end
    end
    return skillData
end

local function SkillEntry(skillData)
    local lineData = skillData:GetSkillLineData()
    local _, _, skillIndex = skillData:GetIndices()
    return { l = lineData:GetId(), i = skillIndex, a = BaseAbility(skillData) }
end

--------------------------------------------------
-- Compact Skills
--------------------------------------------------
local decoded = setmetatable({}, { __mode = "kv" })

local function Num(text)
    if text == "" then return nil end
    return tonumber(text)
end

function Shared.EncodeSkills(skills)
    local parts = {}
    for i = 1, #skills do
        local e = skills[i]
        parts[i] = (e.l or "") .. "," .. (e.i or "") .. "," .. (e.a or "") .. "," .. (e.r or "") .. "," .. (e.m or "")
    end
    return table.concat(parts, ";")
end

local function DecodeSkills(text)
    local skills = {}
    for l, i, a, r, m in string.gmatch(text, "([^,;]*),([^,;]*),([^,;]*),([^,;]*),([^,;]*)") do
        skills[#skills + 1] = { l = Num(l), i = Num(i), a = Num(a), r = Num(r), m = Num(m) }
    end
    return skills
end

function Shared.Skills(build)
    if type(build) ~= "table" then return {} end
    if type(build.skills) == "table" then return build.skills end
    if type(build.skillText) ~= "string" then return {} end
    local skills = decoded[build]
    if not skills or skills.text ~= build.skillText then
        skills = { text = build.skillText, list = DecodeSkills(build.skillText) }
        decoded[build] = skills
    end
    return skills.list
end

function Shared.CompactBuild(build)
    if type(build) ~= "table" or type(build.skills) ~= "table" then return end
    build.skillText = Shared.EncodeSkills(build.skills)
    build.skills = nil
end

function Shared.CompactAll()
    local raw = rawget(_G, "AllinOne_CharVars")
    local profile = type(raw) == "table" and raw.Default
    local account = type(profile) == "table" and profile[GetDisplayName()]
    if type(account) ~= "table" then return end
    for _, data in pairs(account) do
        local builds = type(data) == "table" and data.builds
        if type(builds) == "table" then
            for i = 1, #builds do Shared.CompactBuild(builds[i]) end
        end
    end
end

local function ReadSkills()
    local skills = {}
    Shared.EachSkill(function(skillData)
        if Shared.IsCrafted(skillData) or not skillData:IsPurchased() then return end
        if skillData:IsPassive() then
            local rank = skillData:GetCurrentRank() or 1
            if not skillData:IsAutoGrant() or rank > 1 then
                local entry = SkillEntry(skillData)
                entry.r = rank
                skills[#skills + 1] = entry
            end
        else
            local morph = skillData:GetCurrentMorphSlot()
            if not skillData:IsAutoGrant() or morph ~= MORPH_SLOT_BASE then
                local entry = SkillEntry(skillData)
                entry.m = morph
                skills[#skills + 1] = entry
            end
        end
    end)
    return skills
end

function Shared.ClassLines()
    local lines = {}
    local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if not typeData then return lines end
    for _, lineData in typeData:SkillLineIterator() do
        local isMastery = lineData.IsClassMastery and lineData:IsClassMastery()
        if not isMastery and lineData:IsActive() then lines[#lines + 1] = lineData:GetId() end
    end
    return lines
end

function Shared.SlotRange()
    if GetAssignableAbilityBarStartAndEndSlots then
        local first, last = GetAssignableAbilityBarStartAndEndSlots()
        if first and last then return first, last end
    end
    return ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
end

local function ReadBars()
    local bars = {}
    local first, last = Shared.SlotRange()
    for _, category in ipairs(Shared.BAR_CATEGORIES) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
        local bar = {}
        if hotbar then
            for slot = first, last do
                local slotData = hotbar:GetSlotData(slot)
                local skillData = slotData and slotData.GetPlayerSkillData and slotData:GetPlayerSkillData()
                if skillData then
                    local entry = SkillEntry(skillData)
                    if Shared.IsCrafted(skillData) then
                        local craftedId = skillData:GetCraftedAbilityId()
                        entry.s = GetAbilityIdForCraftedAbilityId(craftedId) or 0
                        entry.sc = { GetCraftedAbilityActiveScriptIds(craftedId) }
                    else
                        entry.s = GetSlotBoundId(slot, category) or 0
                    end
                    bar[slot] = entry
                end
            end
        end
        bars[category] = bar
    end
    return bars
end

--------------------------------------------------
-- Attributes and Mundus
--------------------------------------------------
local function ReadAttributes()
    local points = {}
    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        points[attribute] = GetAttributeSpentPoints(attribute) or 0
    end
    return points
end

function Shared.MundusBuffs()
    local buffs = {}
    local indices = { GetUnitActiveMundusStoneBuffIndices("player") }
    for i = 1, #indices do
        local _, _, _, _, _, _, _, _, _, _, abilityId, canClickOff = GetUnitBuffInfo("player", indices[i])
        buffs[#buffs + 1] = {
            stone       = GetAbilityMundusStoneType(abilityId),
            buffIndex   = indices[i],
            canClickOff = canClickOff == true,
        }
    end
    return buffs
end

function Shared.ReadMundus()
    local stones = {}
    local buffs = Shared.MundusBuffs()
    for i = 1, #buffs do
        if buffs[i].stone ~= MUNDUS_STONE_INVALID then stones[#stones + 1] = buffs[i].stone end
    end
    return stones
end

--------------------------------------------------
-- Gear, Quickslots and Champion Points
--------------------------------------------------
Shared.WEAPON_SLOTS  = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_POISON,
                        EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF, EQUIP_SLOT_BACKUP_POISON }
Shared.ARMOR_SLOTS   = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND,
                        EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET }
Shared.JEWELRY_SLOTS = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 }
Shared.QUICKSLOT_ORDER = { 4, 3, 2, 1, 8, 7, 6, 5 }

local function ReadGear()
    local gear = {}
    local function Add(list)
        for _, slot in ipairs(list) do
            local link = GetItemLink(BAG_WORN, slot)
            if link and link ~= "" then
                gear[slot] = { link = link, id = Id64ToString(GetItemUniqueId(BAG_WORN, slot)) }
            end
        end
    end
    Add(Shared.WEAPON_SLOTS)
    Add(Shared.ARMOR_SLOTS)
    Add(Shared.JEWELRY_SLOTS)
    return gear
end

local function ReadQuickslots()
    local slots = {}
    for slot = 1, ACTION_BAR_UTILITY_BAR_SIZE or 8 do
        local slotType = GetSlotType(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
        if slotType and slotType ~= ACTION_TYPE_NOTHING then
            local entry = {
                t    = slotType,
                id   = GetSlotBoundId(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or 0,
                n    = GetSlotName(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or "",
                icon = GetSlotTexture(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or "",
            }
            if slotType == ACTION_TYPE_ITEM then
                entry.link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or ""
            end
            slots[slot] = entry
        end
    end
    return slots
end

local function ReadChampion()
    local champion = { stars = {}, spent = {}, points = {} }
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    if first and last then
        for slot = first, last do
            local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) or 0
            if id ~= 0 then champion.stars[slot] = id end
        end
    end
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        champion.spent[disciplineId] = GetNumSpentChampionPoints(disciplineId) or 0
        for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
            local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
            local points = skillId and GetNumPointsSpentOnChampionSkill(skillId) or 0
            if points > 0 then champion.points[skillId] = points end
        end
    end
    return champion
end

--------------------------------------------------
-- Snapshot
--------------------------------------------------
function Shared.Snapshot(name)
    local stats = {}
    for _, stat in ipairs({ STAT_HEALTH_MAX, STAT_MAGICKA_MAX, STAT_STAMINA_MAX, STAT_POWER, STAT_SPELL_POWER,
                            STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_PHYSICAL_PENETRATION,
                            STAT_SPELL_PENETRATION, STAT_PHYSICAL_RESIST, STAT_SPELL_RESIST }) do
        stats[stat] = GetPlayerStat(stat, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    end
    local effects = {}
    for i = 1, GetNumBuffs("player") do
        local buffName, timeStarted, timeEnding, _, stackCount, icon, _, effectType, abilityType, _, abilityId = GetUnitBuffInfo("player", i)
        local isFood = ME.IsFoodBuff and ME.IsFoodBuff(abilityId, abilityType, effectType) or false
        if isFood or (timeStarted and timeEnding and timeEnding > timeStarted) then
            effects[#effects + 1] = {
                id     = abilityId,
                name   = buffName,
                icon   = icon,
                debuff = effectType == BUFF_EFFECT_TYPE_DEBUFF or nil,
                food   = isFood or nil,
                stacks = (stackCount or 0) > 1 and stackCount or nil,
            }
        end
    end
    table.sort(effects, function(a, b)
        if (a.food or false) ~= (b.food or false) then return a.food == true end
        if (a.debuff or false) ~= (b.debuff or false) then return not a.debuff end
        return (a.name or "") < (b.name or "")
    end)
    return {
        name       = name,
        saved      = GetTimeStamp(),
        skillText  = Shared.EncodeSkills(ReadSkills()),
        lines      = Shared.ClassLines(),
        bars       = ReadBars(),
        attributes = ReadAttributes(),
        mundus     = Shared.ReadMundus(),
        gear       = ReadGear(),
        quickslots = ReadQuickslots(),
        champion   = ReadChampion(),
        stats      = stats,
        effects    = effects,
    }
end

function Shared.CleanBuild()
    local attributes = {}
    for _, attribute in ipairs(Shared.ATTRIBUTES) do attributes[attribute] = 0 end
    return {
        name       = Shared.CLEAN_NAME,
        clean      = true,
        skillText  = "",
        bars       = { [HOTBAR_CATEGORY_PRIMARY] = {}, [HOTBAR_CATEGORY_BACKUP] = {} },
        attributes = attributes,
        mundus     = {},
        gear       = {},
        quickslots = {},
        champion   = { stars = {}, spent = {}, points = {} },
    }
end
